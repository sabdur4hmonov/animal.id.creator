# Chorvam — taqdimot uchun haqiqiy holat

Kod ko‘rib chiqilgan sana **2026-11-27**. Yakuniy auditda 229 Flutter
va 264 backend testi o‘tdi. Analyzer va Ruff xato topmadi. APK xeshi va
ichidagi konfiguratsiyalar tekshirildi. Deck Sardorbek bergan
“Chorvam — har bir molga raqamli pasport” (15 sahifa). Shaxsiy kontaktlar
bu hujjatga ko‘chirilmagan. PDF o‘zgartirilmagan.

**Hozir** = kod va test mavjud; bu dala aniqligi yoki ishlab chiqarish kafolati
emas. **Sinovda** = hisoblash/signal bor, amaliy foyda yoki aniqlik o‘lchanishi
kerak. **Rejada** = mahsulot va’dasi hali amalga oshmagan. Quyidagi dalillar
repo ichidagi fayllar; test rasmlari va server yozuvlari sintetik.

| Deckdagi imkoniyat | Holat va aniq chegarasi | Kod / tekshiruv dalili |
|---|---|---|
| Tumshuqni kamerada olish, xira/qorong‘i kadrni tekshirish | **Hozir:** native kamera, 4 soniyali kadrlar to‘plami, eng tiniq 3 JPEGgacha; MP4 yozilmaydi. Haqiqiy dala reject chegaralari kalibrlanmagan. | `mobile/lib/burst_capture.dart`, `quality_control.dart`; `mobile/test/burst_capture_test.dart`, `burst_screen_test.dart`; `backend/tests/test_quality.py` |
| Mol IDsi va profil/rasmlar tarixi | **Hozir:** lokal L-ID, birka/laqab, suratlar, o‘lchov/tarozi tarixi. Kanonik server MAA-seriyasi, reset/reuse yo‘q. ID raqami biometrik isbot emas. | `mobile/lib/field_store.dart`, `local_profiles.dart`, `profile_views.dart`; `mobile/test/field_home_test.dart`; `backend/tests/test_registry.py` |
| Qayta skanda o‘sha molni topish | **Sinovda:** oflayn ORB geometrik signal, top nomzodlarni odam tasdiqlaydi; avtomatik ID tanlash/birlashtirish yo‘q. Haqiqiy TP/FP/FN va tezlik hali o‘lchanmagan. | `mobile/lib/advisory_scan.dart`; Android `AdvisoryOrb.kt`; `mobile/test/advisory_scan_test.dart`; `business_configs/cattle.yaml` |
| Chuqur AI/biometrik matching | **Rejada (mahsulotda):** `research/`da alohida offline embedding/evaluation vositalari bor. Tayyor model, ishlab chiqarish endpointi yoki tekshirilgan aniqlik yo‘q. | `research/biolivestock_research/embedding.py`, `matching.py`; `research/tests/test_embedding.py`, `test_matching.py` |
| Tumshuqni avtomatik kesish | **Sinovda:** species-aware torchvision Faster R-CNN wrapper bor; trained muzzle checkpoint yo‘q, sifatdan o‘tgan original `pending_model` saqlanadi. Oddiy cow detector nose modeli o‘rniga ishlatilmaydi. | `backend/app/services/detection.py`, `species_configs/cattle.yaml`; `backend/tests/test_detection.py`; `tools/verify_pilot_deployment.py` |
| Tumshuqni belgilash va modelga tayyorlash | **Hozir:** admin asl suratga ramka belgilaydi, eski belgi va surat saqlanadi. COCO eksporti hayvonlarni alohida guruhlarga ajratadi. O‘qitish va baholash yo‘li sintetik namunalarda ishladi. Haqiqiy model va aniqlik uchun belgilangan dala suratlari kerak. | `backend/tests/test_muzzle_annotations.py`; `tools/export_muzzle_coco.py`, `tools/train_muzzle.py`; `docs/MUZZLE_TRAINING.md` |
| Internetsiz ishlash va kechqurun serverga yuborish | **Hozir:** lokal saqlash, ZIP/CSV va ixtiyoriy Android fon sinxronlash. Serverga bog‘langan surat, sog‘liq, egalik va tug‘ilish qaydlari saqlangan so‘rovlar bilan yuboriladi. L→MAA va profil xulosasi operator amali. Qayta yuborish sintetik sinovda o‘tdi. Fon jadvali jismoniy telefonda hali tekshirilmagan. | `mobile/lib/background_sync.dart`, `offline_queue.dart`, `local_registration.dart`; `mobile/test/background_sync_test.dart` |
| Tug‘ilish va vazn tarixi | **Hozir:** aniq yoki taxminiy tug‘ilgan sana, jins, zot, ona IDsi va tuzatish tarixi. Tarozi natijasi va AR taxmini alohida ko‘rinadi. Oflayn qayd, ZIP/CSV va MAAga takroriy yuborish sintetik ma’lumotlarda tekshirildi. **Rejada:** mahsulot partiyasining farm-to-table zanjiri. | `mobile/lib/birth_records.dart`, `mobile/lib/growth_chart.dart`, `backend/app/api/birth.py`; `mobile/test/birth_records_test.dart`, `backend/tests/test_birth.py` |
| Kasallik, emlash, davolash, veterinar ko‘rigi | **Hozir:** oflayn append-only hodisalar va tuzatuvchi qaydlar, MAA uchun idempotent sync. Tasdiqlangan belgi faqat serverning `veterinar` roli yozganida; ism kiritishning o‘zi tasdiq emas. Tashxis modeli yo‘q. | `mobile/lib/health_records.dart`, `health_screen.dart`; `backend/app/api/health.py`; `mobile/test/health_sync_test.dart`; `backend/tests/test_health.py`, `test_roles.py` |
| Kimdan kimga sotilgani/egalik | **Hozir:** ega ID/ism, sana, ixtiyoriy butun UZS narx, izoh; append-only tarix va server expected_version nazorati. Huquqiy mulk reyestriga integratsiya emas. | `mobile/lib/ownership_records.dart`, `ownership_screen.dart`; `backend/app/api/registry.py`; `mobile/test/ownership_records_test.dart`; `backend/tests/test_ownership_sale.py` |
| Ilova ichida savdo bozori/to‘lov | **Rejada:** savdo qaydi marketplace, e’lonlar, escrow yoki to‘lov tizimi degani emas. | Mavjud modul chegarasi: `ownership_records.dart`; marketplace/payment moduli yo‘q |
| O‘lim va so‘yish qaydi | **Hozir:** terminal holat, ID va oldingi rasmlar saqlanadi; mol jismonan so‘yilganini mustaqil isbotlamaydi. | `backend/app/api/registry.py`; `backend/tests/test_registry.py`; `mobile/test/animal_registry_test.dart` |
| Go‘sht QR tekshiruvi | **Hozir:** tasodifiy bekor qilinadigan kod, QR ulashish, public sahifa faqat ID/so‘yish sana/facility/oxirgi tasdiqlangan vet ko‘rik. Ega/GPS/narx yashirin. Laboratoriya tahlili yoki oziq-ovqat xavfsizligi kafolati emas. Ochiq domen hali yo‘q. | `backend/app/api/public_verification.py`; `mobile/lib/verification_codes.dart`; `backend/tests/test_public_verification.py`; `mobile/test/verification_codes_test.dart`; TLS Docker proof |
| Vaznni o‘lchash va go‘sht qiymati | **Sinovda:** Trukhanovsky/Schoorl matematikasi, fast/contour/same-frame-depth snapshot, repeat qoidasi, bozor narxi va carcass yield ssenariylari bor. Tarozi korreksiyasi versiyali; rejimlar aralashmaydi. Haqiqiy aniqlik kalibrlanmagan; yon suratning o‘zidan vazn chiqarilmaydi, AR hamma telefonda ishlamaydi. | `mobile/lib/ar_math.dart`, `depth_snapshot.dart`, `ar_records.dart`; `mobile/test/depth_snapshot_test.dart`, `ar_records_test.dart`, `snapshot_screen_test.dart`; `backend/tests/test_valuation.py`; `business_configs/cattle.yaml` |
| Garov/sug‘urta, bank monitoringi | **Hozir:** ruxsatli moliyaviy status qaydi, sabab/version/audit, private panel. **Rejada:** bank/sug‘urta API, avtomatik kredit qarori, polis yoki to‘lov. Kredit olishni kafolatlamaydi. | `backend/app/api/panel.py`, `registry.py`; `backend/tests/test_panel.py`, `test_roles.py`; `docs/ACCESS_ROLES.md` |
| Foydalanuvchilar va hamkorlar kirishi | **Hozir:** 5 rol, Argon2 parol, Secure/HttpOnly cookie, CSRF, urinish cheklovi, CLI foydalanuvchilar, UZ/RU panel. Bitta kelishilgan pilot doirasi; ko‘p bankli tenant isolation hali yo‘q. | `backend/app/core/roles.py`, `backend/app/api/login.py`, `tools/manage_users.py`; `backend/tests/test_roles.py`, `test_panel.py` |
| Aldov/liveness/GPS tekshiruvi | **Sinovda:** Moiré/reflection/boundary va root/emulator/mock-GPS review signallari. Liveness `not_assessed`; haqiqiy hayvon yoki go‘sht tasdig‘i emas. Nafas/mikroharakat modeli dataset kutmoqda. | `backend/app/services/anti_spoofing.py`; `backend/tests/test_anti_spoofing.py`; `docs/ANTI_SPOOF_GROUNDWORK.md` |
| Davlat birkasi va registrlar bilan ishlash | **Rejada:** birka matni saqlanadi, lekin UzChorva/VIS-CHINOR/davlat/bank reyestrlariga integratsiya yo‘q. Davlat IDsi o‘rnini bosmaydi. | `mobile/lib/field_store.dart`, `backend/app/api/panel.py`; tashqi registry connector yo‘q |
| Qo‘y va echki | **Rejada:** sheep enum/config tayyor, disabled. Qo‘y dataset/modeli va dala kalibratsiyasi kerak; echki hozirgi enumda ham yo‘q. | `species_configs/sheep.yaml`, `business_configs/sheep.yaml`; generic species konfiguratsiya testlari |
| To‘rt til, yo‘riqnoma va namoyish | **Hozir:** uz-Latn/uz-Cyrl/RU/EN; 4 qadamli guide, alohida `.demo` NAMUNA, 6 original chizma; demo upload yo‘q. Bu farm accuracy dalili emas. | `mobile/lib/field_guide.dart`, `demo_home.dart`, `app_mode.dart`; `mobile/test/field_guide_test.dart`, `demo_mode_test.dart`; APK manifest/network permission tekshiruvi |
| Dala sinovi hisoboti | **Hozir:** sanaga qarab saqlangan suratlar, urinishlar, sifat sabablari, kadrlar, tasdiqlangan qayta skanlar va bog‘langan tarozi farqlari. CSV va PNG eksporti sintetik qaydda tekshirildi. NAMUNA bo‘sh hisobot ko‘rsatadi. Dala natijalari uchun pilot qaydlari kerak. | `mobile/lib/field_report.dart`, `field_report_screen.dart`; `mobile/test/field_report_test.dart` |
| Maxfiylik va rozilik | **Hozir:** ilova, hujjat va panelda to‘rt tildagi siyosat. Operator tasdig‘i birinchi ishga tushishda saqlanadi. Yangi ega qaydi uchun rozilik tasdig‘i talab qilinadi va dalil mahalliy jurnalda saqlanadi. Haqiqiy pilot uchun mas’ul aloqa va saqlash muddati tasdiqlanishi kerak. | `docs/PRIVACY_POLICY.md`; `mobile/lib/privacy_policy.dart`; `mobile/test/privacy_policy_test.dart`; `backend/tests/test_privacy_policy.py` |
| Android relizi | **Hozir:** 0.2.1+3 versiyali ARM64 prod va NAMUNA APKlari, target API 36. Paket va avvalgi imzo saqlandi. Play Console orqali tarqatish uchun alohida imzo va akkaunt qarori kerak. | `tools/build_mobile_release.ps1`; `docs/PLAY_STORE_READINESS.md`; APK manifesti, versiyasi va imzo dalili `PROGRESS.md`da |
| Pilot server, zaxira va monitoring | **Hozir (tayyorlash):** HTTPS Compose, file secrets, restore tekshiruvi, log aylanishi, monitor va UZ runbook. Lokal ajratilgan Docker/TLS/PostgreSQL tekshirildi. **Rejada:** haqiqiy server/domen, off-site saqlash va production yuklama sinovi. | `backend/docker-compose.prod.yml`; `tools/pilot_backup.py`, `pilot_monitor.py`, `verify_pilot_deployment.py`; `backend/tests/test_pilot_deployment.py`; `docs/DEPLOY_RUNBOOK.md` |

## Deckda ishlatish mumkin bo‘lgan qisqa gap

“Chorvamning oflayn yig‘ish MVPsi qurilgan: surat, ID, profil, sog‘liq/egalik
tarixi, qo‘lda tasdiqlanadigan qayta skan signali va hamkorlar paneli bor.
Biometrik tanish va vaznning dala aniqligini pilotda o‘lchaymiz.”

## Tajriba va biznes raqamlarini aytish qoidasi

- Founder xabari: **2026-11-06** kuni harakat/xiralik sabab ikki haqiqiy molda
  to‘liqroq sinab ko‘rilgan. Urinishlar va to‘g‘ri/noto‘g‘ri natijalar sanalmagan.
  “6-noyabr” — sana; “6 mol muvaffaqiyatli tanildi” yoki foiz deyilmaydi.
- 2 ferma / 100 mol / 3 tashrif / 90% qayta topish — taklif etilgan pilot
  **maqsadlari**, bajarilgan natija emas. TP, missed, false warning va vaqtni
  qo‘lda tasdiqlangan ID bilan har urinishda yozing; denominatorlarni ko‘rsating.
- $30,000 — so‘ralayotgan byudjet; olingan investitsiya emas. Agrobank bilan
  amaldagi shartnoma yoki pullik mijoz borligi tasdiqlanmagan.
- Deckdagi bozor statistikasi va dastur muddatlari alohida sanali manbalardan;
  ushbu kod auditi ularni bugungi holat sifatida qayta tekshirmagan.
- Eng yangi APKlar telefonda tekshirilmagan. Lokal test, sintetik Docker proof
  va founderning avvalgi dala xabari bir xil darajadagi dalil emas.

Keyingi dala vazifalari: haqiqiy mollarni birka bilan bog‘lab, ikki sessiyada
JPEGlar va qayta skan qarorlarini yig‘ish; tiniqlik/rad etish/vaqtni sanash;
mustaqil tarozi va o‘lchovlarni yozish. Pul/akkaunt talab qiladigan server va
hamkor ruxsatlari kelishilgach runbook orqali alohida deploy qilinadi.

Tumshuq detektori BSD-3-Clause litsenziyali torchvision Faster R-CNN’ga o‘tdi.
Ultralytics backend Python lockidan olib tashlandi. Qolgan OS va binary
komponentlar litsenziyalari alohida. Haqiqiy tumshuq modeli uchun belgilangan
dala ma’lumoti kerak. [Torchvision litsenziyasi](https://github.com/pytorch/vision/blob/v0.29.1/LICENSE)
