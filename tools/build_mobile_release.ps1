param(
    [ValidateSet('prod','demo')][string]$Flavor='prod',
    [Parameter(Mandatory=$true)][ValidatePattern('^chorvam-[a-z0-9-]+$')][string]$Milestone,
    [ValidateRange(0,2100000000)][int]$PreviousVersionCode=0
)
$ErrorActionPreference='Stop'
$repository=Split-Path $PSScriptRoot -Parent
$versionLine=@(Select-String -LiteralPath (Join-Path $repository 'mobile/pubspec.yaml') -Pattern '^version:\s*(?<name>\d+\.\d+\.\d+)\+(?<code>[1-9]\d*)\s*$')
if($versionLine.Count -ne 1){throw 'Set pubspec version to MAJOR.MINOR.PATCH+VERSION_CODE'}
$match=$versionLine[0].Matches[0]
$expectedVersion=$match.Groups['name'].Value
$expectedVersionCode=[long]$match.Groups['code'].Value
if($expectedVersionCode -gt 2100000000 -or $expectedVersionCode -le $PreviousVersionCode){
    throw 'The Android version code must be greater than the last distributed build and within the Play limit'
}
$destination=Join-Path $repository "data/artifacts/$Milestone"
if(Test-Path -LiteralPath $destination){throw 'Choose a new artifact folder; existing artifacts are retained'}
$androidSdk=$env:ANDROID_SDK_ROOT
if(-not $androidSdk){$androidSdk=Join-Path $env:LOCALAPPDATA 'Android/Sdk'}
$buildTools=Get-ChildItem -LiteralPath (Join-Path $androidSdk 'build-tools') -Directory |
    Where-Object Name -Match '^\d+\.\d+\.\d+$' |
    Sort-Object {[version]$_.Name} -Descending | Select-Object -First 1
if(-not $buildTools){throw 'Android SDK build-tools not found'}
Push-Location (Join-Path $repository 'mobile')
try {
    # Flutter refreshes its version metadata before Gradle reads it.
    $flutterArgs=@(
        '--no-version-check','build','apk','--no-pub','--release','--flavor',$Flavor,
        "--build-name=$expectedVersion","--build-number=$expectedVersionCode",
        '--target-platform=android-arm64','--split-per-abi',
        '--android-project-arg=force-version-code-ignoring-abi=true'
    )
    & flutter @flutterArgs
    if($LASTEXITCODE -ne 0){throw 'Release build failed'}
} finally {Pop-Location}
$source=Join-Path $repository "mobile/build/app/outputs/apk/$Flavor/release/app-$Flavor-arm64-v8a-release.apk"
$expectedPackage='ai.biolivestock.biolivestock_capture'
if($Flavor -eq 'demo'){$expectedPackage+='.demo'}
$manifest=& (Join-Path $buildTools.FullName 'aapt.exe') dump badging $source
if($LASTEXITCODE -ne 0){throw 'APK manifest unavailable'}
$packageLine=($manifest | Select-String '^package:').Line
$expected="name='$([regex]::Escape($expectedPackage))' versionCode='$expectedVersionCode' versionName='$([regex]::Escape($expectedVersion))'"
if($packageLine -notmatch $expected){throw 'Unexpected package/version'}
$permissions=& (Join-Path $buildTools.FullName 'aapt.exe') dump permissions $source
if($LASTEXITCODE -ne 0){throw 'APK permissions unavailable'}
$internet=($permissions -join "`n") -match 'android.permission.INTERNET'
if(($Flavor -eq 'demo' -and $internet) -or ($Flavor -eq 'prod' -and -not $internet)){throw 'Incorrect network permission isolation'}
$signature=& (Join-Path $buildTools.FullName 'apksigner.bat') verify --verbose --print-certs $source
if($LASTEXITCODE -ne 0 -or ($signature -join "`n") -notmatch '8e43cfb55a120f18a62cf955d19a5ed40816f34a96c1416b27644b08de500c90'){throw 'Original APK signer not verified'}
New-Item -ItemType Directory -Path $destination | Out-Null
$apk=Join-Path $destination "app-$Flavor-release.apk"
Copy-Item -LiteralPath $source -Destination $apk
$manifest | Set-Content -LiteralPath (Join-Path $destination 'manifest.txt')
$permissions | Set-Content -LiteralPath (Join-Path $destination 'permissions.txt')
$signature | Set-Content -LiteralPath (Join-Path $destination 'signature.txt')
$digest=(Get-FileHash -LiteralPath $apk -Algorithm SHA256).Hash.ToLowerInvariant()
"$digest  app-$Flavor-release.apk" | Set-Content -LiteralPath (Join-Path $destination 'SHA256SUMS.txt')
Write-Output "$apk`nSHA256: $digest`nPackage/version/signer/network permissions verified. No device access."
