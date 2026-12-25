# تشغيل شفاء على جهاز جديد

## قبل ما تبدأ
ثبّت هدول مرة وحدة:
- **Node.js 18 أو أحدث**: <https://nodejs.org>
- **Flutter**: <https://flutter.dev>
- **MySQL 8 Server**: احفظ كلمة مرور المستخدم `root` اللي بتختارها وقت التثبيت.
- **VS Code** مع إضافة Flutter (اختياري، بس أسهل).

## الإعداد بأمر واحد
افتح PowerShell داخل مجلد المشروع (`Shifa-Graduation-Project`) واكتب:

```
powershell -ExecutionPolicy Bypass -File setup.ps1
```

السكربت بيعمل هالأشياء بالترتيب:
1. بيتأكد إن Node وFlutter وMySQL موجودين.
2. بيثبّت مكتبات الخادم (`npm install`).
3. إذا ما في `backend\.env`، بيعمله من `backend\.env.example`. بيولّد سر تسجيل الدخول لحاله، وبيسألك عن كلمة مرور MySQL. الكتابة ما بتظهر وإنت بتكتبها.
4. بينشئ قاعدة البيانات أو بيحدّثها (`npm run migrate`). بيضيف الناقص بس، وما بيمسح إشي.
5. بيثبّت مكتبات التطبيق (`flutter pub get`).
6. بيوريك أي مفاتيح اختيارية لسا فاضية.

بتقدر تعيده كل ما تسحب تحديثات جديدة. ما بيلمس `.env` إذا كان موجود.

## المفاتيح (اختيارية)
بتنحط بملف `backend\.env`. كل مفتاح فاضي بيطفي ميزته بس، والباقي بيشتغل.

| المفتاح | الميزة |
|---|---|
| `GEMINI_API_KEY` | المساعدات الذكية: الصحي، الوجبات، التطعيمات، قراءة الوصفة، التقرير الشهري |
| `GOOGLE_CLIENT_IDS` | الدخول بـGoogle |
| `FACEBOOK_APP_ID` و`FACEBOOK_APP_SECRET` | الدخول بفيسبوك |
| `AWEENRAYEH_API_KEY` | حالة الحواجز من "رايح وين؟" |

**المفاتيح ما بتنرفع على GitHub أبدًا**، وما بتنبعت بجروبات. ملف `.env` مستثنى من git.

## التشغيل كل مرة
1. الخادم:
   ```
   cd backend
   npm run dev
   ```
   افتح <http://localhost:3000/api/health>، ولازم يطلع `"database":"up"`.
2. التطبيق: بـVS Code افتح مجلد `Shifa-Graduation-Project`، ومن **Run and Debug** (`Ctrl+Shift+D`) اختار **Shifa (Chrome, port 8080)** واكبس `F5`.
   أو من الطرفية:
   ```
   cd shifa_app
   flutter run -d chrome --web-port 8080 --web-hostname localhost
   ```
   لازم المنفذ يكون 8080، لأن الدخول بـGoogle بيقبل `http://localhost:8080` بس.

## حساب أدمن
```
cd backend
npm run create-admin -- "الاسم" email@example.com كلمة_المرور
```

## مشاكل معروفة
- **`EADDRINUSE ... 3000`**: في خادم ثاني شغّال. سكّر النافذة اللي فيها، أو أوقفه:
  `Stop-Process -Id (Get-NetTCPConnection -LocalPort 3000 -State Listen).OwningProcess`
- **`"database":"down"`**: خدمة MySQL واقفة. شغّلها من PowerShell كمدير: `net start MySQL80`
- **Google بيقول `origin_mismatch`**: التطبيق مش على المنفذ 8080.
- **السكربت ما بيشتغل (running scripts is disabled)**: استعمل الأمر بالضبط زي فوق، مع `-ExecutionPolicy Bypass`.
