# Chorvam — persistent project memory

Updated **2026-11-27, Asia/Tashkent**. Root: `D:\Coding projects\moliddetector`.
At every new session read this file and `docs/OFFLINE_FIELD_GUIDE.md`, inspect live
Git, and update this file before stopping/context exhaustion. Past contradictory
snapshots are preserved in `docs/history/PROGRESS_THROUGH_2026-11-12.md`.

## Exact current stop point

All eight items below are implemented and have passed the local verification
cycle. The final Android artifacts are version 0.2.1+3. Stop expanding features
after the Git publication checkpoint below. The next meaningful work is a
physical-device acceptance run and a consented cattle pilot with independently
known IDs, labeled muzzle images and paired scale weights.

**Eight-item backlog authorized 2026-11-26**, attachment
`48c9bdd0-d83f-4558-a927-3a2d271a8909/Pasted text.txt`. The old stop instruction
applied only to the completed nine-item backlog below. Live Git initially clean,
HEAD bb5d380, fetched origin/main 0/0. No AGENTS.md found.
Work in order: (1) permissive detector replacing Ultralytics; (2) admin append-only
muzzle annotations/animal-disjoint COCO export/training/evaluation; (3) corrected
birth records and separate scale/AR growth lines; (4) opt-in constrained background
sync, never automatic L→MAA; (5) evidence-only field reports/export; (6) four-language
privacy/consent; (7) monotonic release versions, existing signer; (8) final audit.
Each milestone: all Flutter/backend tests/analyze/Ruff, both release flavors/SHA,
local commit, publication audit, fetch gate, ordinary origin main push. No adb,
phone, purchase/account, data deletion, real-ID/live-stack/signing-key changes.

**Item 1 implemented and Docker-verified.** Torchvision Faster R-CNN MobileNetV3
320 FPN BSD-3 replaces Ultralytics. Versioned strict state_dict checkpoint and
both pretrained weight sources disabled. Existing CPU torch/vision pins remain.
Species config v4 has fasterrcnn-muzzle.pt paths and unchanged QC/crop rules.
Cattle active, sheep disabled. No actual trained checkpoint; pending_model.
Linux lock recomputed from installed metadata and Linux CPython 3.12 extras.
Removed 22 obsolete pins. The pinned apt libexpat1 version had disappeared from
Debian repositories. Switched OpenCV to its same-version headless wheel and
removed obsolete GUI apt lock. Fresh pinned-base Docker build and pip check pass.
Image `chorvam-permissive-detector:20261126`, `sha256:4f9b78129603cfe18e509f16d94597f3643638c6e0f0648e2e1a349ecba68466`.
Linux network-disabled synthetic inference and QR decode pass; missing/corrupt
checkpoints distinguished. Loopback :18001 isolated Docker/PostgreSQL health,
synthetic JPEG QC, original SHA, pending_model and exact retry verified.
Logs `data/dev/permissive-detector-{image-build,runtime}.log` and
`data/dev/chorvam-detector-20261126-{health,upload}.log`. No normal stack changes.
Exact stage 1 snapshot: 257 pytest passed, Ruff and Flutter analyzer clean,
210 Flutter tests passed. Demo widget test now scrolls to the target and
checks hit testing at large text size. Flutter's bundle uses hashes of the raw
YAML bytes. Final release used Git's LF YAML and the regenerated manifest.
Three focused config/hash tests passed again with the LF bytes.
Both APKs verified against all four source configs and four locales, with
package IDs, version, existing signer and demo INTERNET removal checked.

| Stage 1 APK (under ignored data/artifacts) | SHA-256 |
|---|---|
| `chorvam-detector-prod-lf-20261126/app-prod-release.apk` | `6f22aa2a52a6fb9cf62d83d9c0dd9959944bbb9a1ec780669a34e495a648d4a1` |
| `chorvam-detector-demo-lf-20261126/app-demo-release.apk` | `e8b845194b955287877d782a515a7241861db306cb7b1b0c14f17c2ae6eb2496` |

Physical device behavior remains unverified. Earlier build artifacts before
the LF fix are superseded. Commit `5f99de4` passed publication audit and
fast-forward push. `git rev-list --left-right --count HEAD...origin/main`
returned `0  0` after push. Evidence `data/dev/chorvam-detector-20261126-git-audit.json`.

**Item 2 built and synthetic-only validated.** Admin-only original JPEG frame
annotation with pointer and manual coordinates, append-only migration 0010,
actor/time/revision/original SHA, idempotent frozen payload. COCO export latest
revision with animal-disjoint splits and cross-ID image digest rejection, CPU/CUDA
trainer gives checkpoint/SHA/precision/recall/mAP with denominators. Linux CPU
smoke trained one synthetic box and evaluated two separate synthetic boxes. Test
mAP 0; tiny geometry fixture is only a pipeline smoke, no real training or
accuracy. Proof `data/dev/muzzle-synthetic-training.log`; outputs ignored under
`data/muzzle/synthetic-run-20261126`. Dedicated PostgreSQL :18001 (migration 0010)
admin denial/replay/three-identity COCO export and append-only UPDATE rejection
pass. Actual browser drag and phone runtime unverified. Stage 2 exact source
snapshot 260 pytest, clean Ruff and analyzer, all 210 Flutter tests pass.
Stage 2 production and demo builds in `data/artifacts/chorvam-muzzle-{prod,demo}-20261126`
are byte-identical to the two verified stage 1 APKs. Four locale catalogs and
all four bundled YAMLs match. Commit `6d2bb1f` passed the publication audit
and fast-forward push. The live count against origin/main immediately after
push was `0  0`. Evidence `data/dev/chorvam-muzzle-20261126-git-audit.json`.

**Item 3 backend implemented**, with additive birth API/model/migration and
panel lineage/chart. Exact source: 261 pytest and Ruff clean. Dedicated
PostgreSQL migration 0011, stable replay, latest offspring link, cycle 422,
two retained revisions and an UPDATE rejected by the SQL trigger verified on
synthetic records. `data/dev/birth-stage3-postgres.log`. Mobile birth/offspring
and growth screens, four languages, and `ledger/birth.csv` now integrated.
The layout passed at 320×720 and 200% text in all locales. A Flutter fixture
checked replay across store reopen, original request body/key, and server
mother mapping. The first export review found both ZIP verifiers needed the
new birth ledger name. Final mobile and Python tests read the verified ZIP
inventory, preserving the earlier revision. Final 217 Flutter and 261 pytest
pass, analyzer and Ruff clean. Both APK manifests, signers and copies of the
bundle were checked. Logs `data/dev/birth-stage3-*`. Device use unverified.

| Stage 3 APK (under ignored data/artifacts) | SHA-256 |
|---|---|
| `chorvam-birth-prod-20261126/app-prod-release.apk` | `05e33b6b71646f9d8a26ca3fdc56207e7592f53d6494ed1181a67643bd4f4448` |
| `chorvam-birth-demo-20261126/app-demo-release.apk` | `af44b696dda0501e7a211a0af39d529bde16f881b29451e150c3a64a4a9c37f8` |

Commit `5d0eefe` passed the publication audit and fast-forward push. Live
origin comparison after push `0  0`. GitHub's anonymous repository API
confirmed public visibility and `main` as the default branch.

**Item 4 implemented and release-verified.** AndroidX WorkManager 2.12.0
(Apache-2.0, minimum Android API 24) with explicit opt-in, Wi-Fi-only default,
unique schedule, battery restriction, exponential retry and local status.
The worker and foreground share an Android upload lease. Journal writes use
an exclusive staging file and publish after flush, so a concurrent reader
cannot read a partial immutable record. Existing mapped photos, health,
ownership and birth reuse existing immutable requests. Earlier queue uploads
require a saved permanent-ID issuance receipt for that backend and operator.
L-ID to MAA remains an operator action. Background excludes expected
out-of-scope queue entries from its error counter. Offline, lost reply,
reopen, replay and 409 preservation tests pass. Final 219 Flutter and 261
pytest, analyzer and Ruff clean. Both APKs match their source configuration
and language bundles. Compiled production manifest has the WorkManager
initializer and network permissions. The demo removes all three. Logs
`data/dev/background-*`. Android scheduling on a phone remains unverified.

| Stage 4 APK (under ignored data/artifacts) | SHA-256 |
|---|---|
| `chorvam-background-prod-20261126/app-prod-release.apk` | `abb3eac53b3dad84b2c80f7d56cad3e157db26b95020508401c9d5e70bffe0db` |
| `chorvam-background-demo-20261126/app-demo-release.apk` | `30d1f4b78dc269c6a8ea4166124f1b1676825bdcebe0bbf0a490e0bb4e7b7959` |

Commit `c1b284d` passed the public-repo audit and ordinary push. Live
ahead/behind after publication `0  0`.

**Item 5 implemented and APK-verified.** Each single or burst shutter press
records an append-only start and a separate completion. A report groups by
local visit date, distinguishes unfinished attempts, counts QC and raw/reviewed
burst frames, and preserves original capture confirmation behavior. Assignment
timing uses attempts tied to only one animal. Rescan denominators are based on
operator decisions. Both formulas' scale differences use linked valid AR and
scale rows. Standalone CSV and PNG were exercised with synthetic evidence
through the app's share callback. The demo report ignores the demo roster.
Older unrecorded attempts and time stay unknown. QC reason aggregation maps to
known localized labels. Analyzer clean and 221 Flutter tests passed after
fixing the locale catalog check, plus 261 backend tests and clean Ruff. Both
APKs preserve package and signer, and
all four locale catalogs and bundled YAMLs match. Logs `data/dev/field-report-*`.
Physical camera, share sheet and real field metrics remain unverified.

| Stage 5 APK (under ignored data/artifacts) | SHA-256 |
|---|---|
| `chorvam-field-report-prod-20261126/app-prod-release.apk` | `edbb9ee7c367ae998471be0df5f54d57ba672c7b4ebe57a2025af4f90c20acf3` |
| `chorvam-field-report-demo-20261126/app-demo-release.apk` | `96253cf87ffd55390dca5275475d005c65e105885b5e9420f9fb175726374928` |

Commit `094c24a` passed the public-repo audit and fast-forward push. The
live ahead/behind after publication was `0  0`.

**Item 6 implemented and release-verified.** Four public policy routes and
login link worked in the dedicated Docker loopback stack. Privacy app tests
passed storage append-only/reopen and four languages at 320×720/200%.
Existing owner forms passed focused updates on the same isolated candidate.
Startup consent now gates the normal Android collection UI and headless sync.
Fresh legacy and offline owner details require direct attestation. Proof is
kept in the local immutable journal outside the server request body, and old
frozen requests retain their old scope. The startup regression caught a
`setState` callback returning a Future. The gate now updates state in a void
callback after the receipt is durable. Final focused consent tests pass (7),
including fresh/reopened gate, four locales and append-only evidence. Full
228 Flutter and 262 pytest pass, analyzer and Ruff clean. Both APKs retain
their package IDs and signer. The four locale catalogs, YAML bundles and
policy asset match source bytes. Docker public route evidence
`data/dev/privacy-stage6-route.log`, release logs `data/dev/privacy-*`.
Phone behavior remains unverified.

| Stage 6 APK (under ignored data/artifacts) | SHA-256 |
|---|---|
| `chorvam-privacy-prod-20261126/app-prod-release.apk` | `80eba825e46b7692884be47532143b5f5801ca689b879e9681b28caf3e635baa` |
| `chorvam-privacy-demo-20261126/app-demo-release.apk` | `76b28813df415dba4bac9db598b64f41aed21f59701ae881c01b49a08fdc5e70` |

Commit `12f39e2` passed the security audit and fast-forward push. The live
ahead/behind after push was `0  0`.

**Item 7 implemented and release-verified.** Exact source snapshot
`data/dev/release-stage7-source-20261127`. The version guard rejects a
repeated code before Gradle. 228 Flutter and 262 pytest pass, analyzer and
Ruff clean. Dart source and assets match the verified snapshot byte-for-byte.
The first direct Gradle attempt could read the old ignored local.properties
version. The helper now passes both pubspec values to Flutter, which updates
its version metadata before Gradle. Repeated versionCode still fails before
starting a build. Both actual APKs report 0.2.0 with code 2, min API 24 and
target API 36. Package IDs and the original signing certificate match the
earlier builds. APK bundles match source. Play Console, new signing keys
and actual distribution remain decisions for Sardorbek.

| Stage 7 APK (under ignored data/artifacts) | SHA-256 |
|---|---|
| `chorvam-version-prod-20261127/app-prod-release.apk` | `63e7ae607098f9aa3c99162523326e1de5aa31ef0973d2524c8aaf6e30238b61` |
| `chorvam-version-demo-20261127/app-demo-release.apk` | `0439e66c5261ff42622114909d5cf5cf6e2c238aa6837f5aaad801e906310f4e` |

Commit `a7eaf0b` passed publication audit and fast-forward push. The live
ahead/behind count afterward was `0  0`.

**Item 8 integrated and test-verified.** The detector distinguishes an absent
checkpoint from an existing non-regular path. The latter is unavailable.
Inference's score prefilter now preserves the configured inclusive boundary.
Accepted crops carry the checkpoint byte digest and file fingerprint. Native
background mode rechecks constraints before every request, including just
before the multipart JPEG transfer. The network fixture disables the guard
after the health response and confirms no upload request and unchanged local
bytes. WorkManager's Apache license is included in the APK asset bundle.

Current source matches the audit snapshots `data/dev/audit-stage8-source-20261126`
and `data/dev/audit-stage8-mobile-20261127`. We directly ran 264 backend tests,
Ruff, Flutter analyzer, 229 Flutter tests and network-disabled CPU Docker
detector/QR smoke. Alembic has a single head 0011. Cattle is active and sheep
disabled. Kotlin incremental compilation remains off.

Both arm64 APKs were built and archived. Actual manifest checks confirmed
versionName 0.2.1, versionCode 3, min API 24, target API 36 and the original
signer. Prod includes the WorkManager initializer and network permissions.
NAMUNA has the separate .demo package and omits the initializer, INTERNET and
ACCESS_NETWORK_STATE. ZIP integrity, all four config and locale bundles, the
privacy policy, and the WorkManager license match the source.

| Final APK (under ignored data/artifacts) | SHA-256 |
|---|---|
| `chorvam-audit-prod-20261127/app-prod-release.apk` | `f41532201555da5e37b97c80df8154482878122548a1bebd7cd0ae57fc454d88` |
| `chorvam-audit-demo-20261127/app-demo-release.apk` | `593f8ad7bc4ac1afe5c83fe30e43421fc6d374e922b53823afba4a24fe9ab6f3` |

Release and test logs: `data/dev/audit-stage8-*.log`.
Device runtime, camera/AR, actual Android background scheduling and biometric
or weight accuracy remain unverified for this build. No adb or phone testing.

## Earlier completed backlog

| Item | Published commit | Built / verification boundary |
|---|---|---|
| 1 Health | d422ea2 | Four offline event types/correcting records, CSV, idempotent MAA sync, immutable SQL history; synthetic tests and dedicated PostgreSQL proof. |
| 2 Ownership | a20a9f2 | Offline owner ID/name/date/optional whole UZS price/notes, predecessor chain, frozen expected_version sync; no legal title/payment claim. |
| 3 Slaughter QR | 5ad683e | Random revocable capability, private mobile share, strict public projection/rate limit; synthetic QR decode/privacy/revoke and SQL immutability proof. |
| 4 Partner panel | bc80f8b | UZ/RU SSR search/profile/photos/audit/finance, immutable explicit field-summary sync; synthetic PostgreSQL/API tests. Browser visual/JS unverified. |
| 5 Access roles | 727d3b3 | Five roles, Argon2id CLI/password login, session revocation, Secure cookies/CSRF/shared limits and RBAC; real isolated CLI/DB proof. |
| 6 Deploy kit | 7bfc55c | HTTPS Caddy/private DB+API/file secrets, rotated redacted logs, guarded backup/clone verification, monitor/systemd templates/UZ runbook. Actual local TLS/restore/monitor proof; no VPS/systemd/public-domain deployment. |
| 7 First-run guide | 3b01d78 | Four original-vector pages, four locales, durable UI preference and Tools replay; analyzer + 202 Flutter tests, release/package/signer/bundles verified. |
| 8 Separate demo | aa83963 | prod/.demo flavors, distinct OS sandbox and demo_capture_queue, six original NAMUNA JPEGs/read-only profiles, all-route banner, native mode fail-closed, no INTERNET permission plus Dart HTTP denial; analyzer + 209 Flutter tests/Ruff and both releases verified. |
| 9 Final cleanup | ece14c8 | Truthful roadmap/architecture/pitch status, concise persistent memory with preserved history, scoped receipt-backed mobile vet badge. Full analyzer/210 Flutter/253 backend/Ruff and both release APKs verified. |

Final completed backend/tool suite: **253 passed**, canonical Ruff clean.
Final item 9 Flutter suite: **210 passed**, analyzer clean (item 8 had 209).
Synthetic widget tests are not physical Android camera/AR/biometric field results.

## Direct evidence and isolated stacks

- Backlog Docker: `chorvam-backlog-20261111`, `backend/docker-compose.verify.yml`,
  loopback **18001**, private `data/verification-backlog-20261111` bind/credentials.
  `tools/verify_backlog_docker.py --stage health|ownership|qr|panel|roles` guards
  bindings before mutating. No normal stack touched.
- Real panel proof: `data/verification-backlog-20261111/evidence-panel-458fddd9ee5f4edfa8e2c0d333e56d1a.json`.
  Roles: `.../evidence-roles-ff81b44f236e4f7e9d8cf68ff6e65784.json`.
- Production test: `chorvam-prodverify-20261112`, loopback HTTPS **18443** / HTTP
  **18480**, separate DB/Caddy volumes and `data/verification-prod-20261112`.
  Actual CA+hostname-verified TLS, automatic Secure-cookie jar login, CSRF deny /
  authorized vet write, private photo, real synthetic JPEG QC/upload/replay/SHA /
  PostgreSQL `pending_model`, public QR privacy and log redaction passed:
  `data/verification-prod-20261112/evidence-https-6f96d87da3a9421dbeeed4ac1631397e.json`.
  No verify=False, forced cookie header or global Windows trust changes. This is
  HTTP client transport proof, not browser visual/JS or device verification.
- Backup `20261112T065444Z-5a866c04` restored into fresh
  `biolivestock_restore_be3e9ee9050340598bc1` and a new clone folder; schema,
  counters, table counts and all file hashes matched. Receipt:
  `data/verification-prod-20261112/backups/20261112T065444Z-5a866c04-verified.json`.
  API restarted; no clone promoted, counters reset or evidence purged.
- Monitor HTTPS/disk/backup age healthy: `data/dev/prod-monitor-verification.log`.
  Local proof used explicit 1 GiB minimum (D: had ~3.6 GiB free), production
  default remains **10 GiB**. Do not delete retained data/artifacts/backups to
  make space without authorization.
- Historical report: Sardorbek visually confirmed both Docker Desktop containers
  healthy and repeated health 200 responses. New isolated checks above were
  personally executed; neither implies tests on the ordinary stack/real cattle.

## Key Decisions & Config — do not re-litigate

- Current user task explicitly forbids adb/install/device testing. Earlier phone
  repair/connected-phone reports in history are historical, not current commands.
- Ordinary origin main fast-forward push is authorized after each milestone and
  publication audit. No force/rebase/history rewrite. Unexpected remote commits
  or an actual secret discovery => stop publication and report. Data/artifacts,
  credentials, model weights, real images and backup/restore files stay ignored.
- Muzzle checkpoint absent: **pending_model**, no COCO cow substitute, no fake
  crop/detection/automatic identity/weight/liveness. Human-confirmed ORB is advisory.
- Cattle active, sheep config/enum present **disabled**; no sheep model/crop code.
  Species/business/security YAML is authoritative and bundled/hash-checked.
- Canonical MAA counters never reset/reuse; local random L IDs are provisional.
  L→MAA mapping/operator/intents and original scan JSON stay immutable. Authorize
  before receipt replay; client assertions/GPS are not server attestations.
- Health is append-only: name alone is not vet confirmation. Server veterinarian
  role alone gives badge; mobile uses matching immutable scope/body/role receipt.
  Mobile does not fetch every remote vet event; private panel reads server history.
- Five roles: admin/operator/veterinar/bank_viewer/bank_officer. Partner panel reads
  one agreed pilot registry, not bank-isolated tenants. Status != loan/policy/title.
  Public QR exposes only ID/slaughter date/facility/latest verified vet date;
  registry record, not laboratory food safety or physical slaughter proof.
- `mobile/android/gradle.properties`: **kotlin.incremental=false** remains required
  for D: project vs C: Pub/Gradle roots. Keep until a separately verified toolchain
  change resolves it; do not move/reset user caches to diagnose again.
- AR frozen same-frame raw depth/confidence/pose/intrinsics, no inter-frame point
  segments. Two sides / optional front, fast/contour kept; 5% repeats, learned
  ratio min 3 distinct animals and scale correction min 10 are config values.
  Mode/width-source/config cohorts and raw/corrected estimates never mix.
  ar_policy_version 3 excludes unrelated config sections from AR correction keys.
- Native prod package **ai.biolivestock.biolivestock_capture** and original
  debug signer SHA256 **8e43cfb55a120f18a62cf955d19a5ed40816f34a96c1416b27644b08de500c90**
  remain fixed. `pubspec.yaml` governs a monotonic versionCode for released builds.
  The release script compares the requested previous code and actual APK manifest.
  Demo suffix .demo, no network/camera/AR actions. Sample dates/IDs/photos are not
  animal evidence; original vector/JPEG artwork, no third-party animal photos.
- HTTPS uses pinned Caddy 2.11.9 Apache-2.0; new backlog libraries are permissive.
  New detector uses BSD-3-Clause torchvision. Ultralytics removed from the Python
  runtime and lock. Other OS and binary component obligations are separate.
- Official ARCore sample code Apache-2.0 is distinct from SDK binary terms. NOTICE
  retains sources/licenses; renderer original, no unlicensed GitHub code copied.
- File-mounted DATABASE_URL_FILE must be read by API, Alembic and independent CLI.
  Preserve exact existing offline operator ID when making first pilot credentials;
  user CLI identities must not collide with bearer actors. Never print raw secrets.

## Artifacts and commands

The current eight-item backlog artifact receipts are above. Earlier verified
APKs from the November 12 backlog (ignored):
- `data/artifacts/chorvam-final-prod-20261112/app-prod-release.apk`
  SHA256 `ca96fef8d1b49f84eb3400fa997f3b8707f059d06e188e8847d2afd60d8a78e6`.
- `data/artifacts/chorvam-final-demo-20261112/app-demo-release.apk`
  SHA256 `1d81cea1703dc48f95684bea472843992bedf90f168324345ea92490bcd6ed49`.
No phone installation. Original signer/version and opposite network permissions
verified. All four YAML bundles and four locale catalogs byte-match source in
both actual APKs. Logs: `data/dev/chorvam-final-20261112-{analyze,flutter,pytest,ruff,prod-release,demo-release}.log`.
Build times: prod 2m49s, demo 2m09s. Existing dependency/Gradle deprecation warnings
are not failed checks; do not upgrade the toolchain as an unrelated final task.

Flutter `C:/src/flutter/bin/flutter.bat`, Python root `.venv/Scripts/python.exe`,
Java Android Studio `jbr`. Full Flutter tests use --no-pub --concurrency=4.
**Run Ruff from backend**: `../.venv/Scripts/python.exe -m ruff check . ../tools ../research --no-cache`.
Root --config changes import classification; do not mass-reorder unrelated files.
Backend pytest from backend: `../.venv/Scripts/python.exe -m pytest -q -p no:cacheprovider`.
Build and archive both flavors using `tools/build_mobile_release.ps1` with a
unique `-Milestone` folder and `-PreviousVersionCode` for the last distributed
APK. The helper checks the real package, version, signer and network permissions.

## Remaining gates and next real action

After the current eight-item backlog is published, stop new feature work.
Real animal sessions/ground-truth identities, TP/FP/FN/latency counts, labeled
muzzle model data and independent scale measurements are externally missing.
Founder reported two cattle properly tried on **2026-11-06**, movement/blur,
no counted attempts or accuracy. Six-November is a date, not six successes.
Latest-APK physical runtime/AR suitability remains unverified. Collect by
DATA_COLLECTION_GUIDE/OFFLINE_FIELD_GUIDE; do not invent accuracy or photo weight.
Public server, domain, offsite backup destination and partner access require
Sardorbek's decision. Before real collection, establish the pilot controller's
contact, retention schedule and response process. Play Console and signing
enrollment are external decisions. Real weights with training-data provenance
are required before model rollout.

Marketplace and payments require commercial and legal decisions. VIS-CHINOR,
bank and insurer integration require partner credentials and permission. Tenant
separation depends on the pilot partner's agreed boundary. Sheep remains disabled
and goats remain outside the registry until dedicated data and validation exist.
iOS release verification needs macOS and a signing environment.

## Final Git publication evidence

Captured live after publishing the Stage 8 code and release receipts.
This snapshot precedes the documentation-only commit that records it.
Publication audit found no forbidden paths, secret signatures, credential
assignments requiring review, or personal phone numbers in the reviewed
tracked and outgoing blobs. APKs, checkpoint weights and field data stay
ignored. The main branch was updated by ordinary fast-forward.

```text
git status --short --branch
## main...origin/main

git log -3 --oneline
30e0bc2 Audit detector thresholds and enforce background network constraints
a7eaf0b Use monotonic Android release versions and document Play readiness
12f39e2 Require local consent and serve a four-language privacy policy

git remote -v
origin	https://github.com/sabdur4hmonov/animal.id.creator.git (fetch)
origin	https://github.com/sabdur4hmonov/animal.id.creator.git (push)

git rev-list --left-right --count HEAD...origin/main
0	0
```

Recheck clean status and 0/0 after the memory commit. The backlog ends here.

## Historical Git evidence — 2026-11-13

Captured live before this documentation-only memory checkpoint. No assumption
from an older report; commit/push this checkpoint normally, then recheck clean
status and 0/0 without creating an endless series of self-referential commits.

```text
git status --short --branch
## main...origin/main

git log -3 --oneline
ece14c8 Finalize pilot evidence and derive mobile vet badges from scoped server receipts
aa83963 Isolate synthetic presentation demo with native flavor and network denial
3b01d78 Add persistent four-language first-run field guide and replay

git remote -v
origin	https://github.com/sabdur4hmonov/animal.id.creator.git (fetch)
origin	https://github.com/sabdur4hmonov/animal.id.creator.git (push)

git rev-list --left-right --count HEAD...origin/main
0	0
```
