# Chorvamni Google Play uchun tayyorlash

Ko‘rib chiqilgan sana **2026-11-26**. Hozirgi APKlar ichki pilot va taqdimot
uchun yig‘iladi. Play akkaunti, upload kaliti, ommaviy siyosat URL manzili va
tarqatish qarori Sardorbek bilan kelishilgach ushbu tartib bajariladi.

1. `mobile/pubspec.yaml`dagi `version: MAJOR.MINOR.PATCH+CODE`ni yangilang.
   Ko‘rinadigan `versionName` semantik versiya. Har tarqatiladigan release uchun
   `versionCode` oldingi ikkalasidan, pilot APK va Play track'dagi eng yuqori
   qiymatdan ham katta bo‘lsin. Bir source versiyasining test buildlarini
   boshqa release qilib tarqatmang. Prod va NAMUNA bir source versiyasidan yig‘iladi.
   `tools/build_mobile_release.ps1` haqiqiy APK manifesti va imzosini tekshiradi.
   Oldingi tarqatilgan build raqamini `-PreviousVersionCode` bilan bering.
   Masalan, 1-kodli ichki APKdan keyingi pilot versiyasi `0.2.0+2`. Bir xil
   kodni qayta yig‘ish faqat o‘sha versiyani tekshirish uchun ishlatiladi.
   Skript nom va kodni Flutter’ga uzatadi. Flutter Gradle uchun versiya
   ma’lumotini yangilaydi. Reliz uchun `android/local.properties`ni qo‘lda
   tahrirlash shart emas.
2. Play Console akkauntini va kerakli tekshiruvlarni Sardorbek rasmiylashtiradi.
   Prod paket `ai.biolivestock.biolivestock_capture`. `demo` alohida paket va
   namoyish uchun. Yangi Play listing uchun imzolangan **AAB**, upload key va
   **Play App Signing** konfiguratsiyasi kerak. Upload key yuborishni tasdiqlaydi,
   foydalanuvchiga yetadigan APKga app signing key imzo qo‘yadi. [Android rasmiy yo‘riqnomasi](https://developer.android.com/studio/publish/app-signing)
3. Mavjud APKlar joriy debug sertifikati bilan imzolangan. O‘sha paketga boshqa
   app signing sertifikati bilan berilgan APK odatdagi in-place yangilanishni
   bajarmaydi. `versionCode`ni oshirish imzo farqini bartaraf qilmaydi. Eski
   ma’lumotni eksport va migratsiya qilish yo‘lini oldindan sinang. Imzoni
   almashtirish, keystore yaratish yoki Play akkaunti ochish Sardorbekning qarori.
   [Android imzo qoidalari](https://developer.android.com/studio/publish/app-signing)
4. Siyosatni ommaga ochiq HTTPS sahifada (masalan `/privacy`), ilovada va
   Play Console’da bir xil versiyada ko‘rsating. Pilot ma’lumot egasining rasmiy
   aloqasi va saqlash muddati tasdiqlansin. App ichidagi aloqa va o‘chirish
   so‘rovi jarayoni tarqatish turiga mos bo‘lsin. [Play User Data](https://support.google.com/googleplay/android-developer/answer/10144311)
5. Data safety formasini real release xulqidan to‘ldiring. Ushbu builddagi
   operator/ega identifikatorlari, surat, GPS, serverga uzatish, ZIP ulashish,
   SDK va ruxsatlarni tekshiring. Kamera mol suratiga, lokatsiya ixtiyoriy
   capture GPS uchun ishlaydi. Fon sinxronlash saqlangan yozuvlarni yuboradi.
   Eski Android uchun saqlash ruxsati gallery nusxasiga tegishli. Play talabi
   bo‘lsa ruxsat asosini va yaroqli reviewer kirishini taqdim eting.
   [Data safety](https://support.google.com/googleplay/android-developer/answer/10787469)
6. App content bo‘limida auditoriya, reklama, kontent reytingi va ruxsatlar
   haqidagi anketalarni mavjud funksiyaga mos to‘ldiring. Kamera, AR/Depth va
   oflayn qayta ochish mos Android telefonda sinovdan o‘tkazilsin. 2026-11-26da
   yangi telefon ilovalari va yangilanishlari uchun Play talabi Android 16,
   API 36. AAB manifestidagi raqamni yuborish oldidan yana tekshiring.
   [App content](https://support.google.com/googleplay/android-developer/answer/9859455) · [Target API talabi](https://support.google.com/googleplay/android-developer/answer/11926878)
7. Store listing uchun belgi, feature graphic va real UI skrinshotlarini
   tayyorlang. Sintetik mollar bo‘lsa NAMUNA yozuvi ko‘rinsin. Telefon raqami,
   GPS, kalit yoki egalar ma’lumotini ko‘rsatmang. Personal akkauntlar uchun
   closed test talabi tegishli bo‘lsa testerlar va muddatni oldindan rejalang.
   [Listing materiallari](https://support.google.com/googleplay/android-developer/answer/9866151) · [Personal akkaunt test talablari](https://support.google.com/googleplay/android-developer/answer/14151465)
