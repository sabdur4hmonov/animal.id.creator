# Tumshuqni belgilash va model o‘qitish

1. [Dala yo‘riqnomasi](DATA_COLLECTION_GUIDE.md) bo‘yicha birka bilan tekshirilgan
   mollarni bir necha sessiyada suratga oling. L→MAA ro‘yxatlashni operator
   tasdiqlaydi. Yuklangan originalning holati model kelguncha `pending_model`.
2. Admin sifatida HTTPS panelga kiring, mol profilidan tumshuq ko‘ringan
   asl suratni tanlang va **Tumshuqni belgilash**ni oching. Tumshuqning butun
   ko‘rinadigan chegarasini bitta to‘rtburchak bilan belgilang. To‘silgan,
   kesilgan yoki hayvoni shubhali suratni chetga qo‘ying. Xatoni yangi ramka
   bilan tuzating. Oldingi reviziya, aktor va server vaqti saqlanadi.
3. Belgilashlar tasdiqlangach, vakolatli lokal o‘qish muhitida yangi papkaga
   COCO eksport qiling. Eksport sozlangan PostgreSQL va asl JPEGlar joylashgan
   saqlash papkasidan foydalanadi. `SPECIES_CONFIG_DIR`, `DATABASE_URL_FILE`
   yoki mahalliy konfiguratsiyadagi DSN va `STORAGE_ROOT` mos bo‘lishi kerak.
   Kalitlarni buyruq qatori yoki eksportga yozmang.

   ```powershell
   python tools/export_muzzle_coco.py --species cattle --seed pilot-01 --output data/muzzle/pilot-01
   ```

   Kamida uchta alohida ID uchta bo‘limni yaratishga yetadi. Baholash uchun
   [dala qo‘llanmasidagi](DATA_COLLECTION_GUIDE.md) kattaroq tanlanma kerak.
   Bir hayvonning barcha sessiyalari bitta splitda qoladi. Siyosat yoki ID
   mapping o‘zgarsa, eksportdan oldin identifikatsiyani tekshiring. Fayl va
   piksel xeshi turli IDlar bilan takrorlansa eksport to‘xtaydi. U faqat oxirgi
   reviziya va tasdiqlangan JPEG baytlarini, ID va xeshlarni yozadi. `complete.json`
   yakuniy marker. Uzilgan eksportni saqlang va yangi nom bilan qayta boshlang.
4. Mavjud PyTorch/torchvision juftligi bilan o‘qiting. `auto` mavjud CUDA’ni
   tanlaydi, aks holda CPU. GPU uchun oldindan mos GPU wheel o‘rnating.

   ```powershell
   python tools/train_muzzle.py --dataset data/muzzle/pilot-01 --output data/muzzle/run-01 --dataset-kind field --device auto --image-size 640
   ```

   `metrics.json` har bir held-out splitda mol/rasm/ground-truth soni, TP/FP/FN,
   precision/recall @ IoU 0.50 va 101 nuqtali mAP 0.50:0.95 beradi. Bashorat
   bo‘lmasa precision `null`. Validation bilan sozlang. Testni yakuniy mustaqil
   baholashga saqlang. Hozirgi protokol har kadrda bitta belgilangan tumshuq
   kutadi, shuning uchun no-muzzle va multi-muzzle holatlarini keyin alohida
   tekshiring. Sintetik ishga `--dataset-kind synthetic-only` bering.
5. Faqat haqiqiy mustaqil sinov va model/dataset huquqlari tekshirilgach,
   ishonchli checkpointni konfiguratsiyadagi `models/cattle/fasterrcnn-muzzle.pt`
   joyiga atomik o‘rnating va aynan qayd qilingan SHA-256ni tasdiqlang. Ruxsatli
   izolyatsiyalangan yuklash bilan 422/503/crop QC va provenance’ni tekshiring.
   Eski `pending_model` yozuvlari o‘z holatida qoladi. `data/` va model fayllarini
   Git yoki taqdimotga qo‘shmang.
