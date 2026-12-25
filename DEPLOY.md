# نشر شفاء على الإنترنت

ثلاث مواقع، وكل واحد إله شغلة:

| الموقع | شو بيعمل | الرابط اللي بيطلع |
|---|---|---|
| **Aiven** | قاعدة البيانات (MySQL) | ما إلها رابط للناس، بس عنوان بيستعمله الخادم |
| **Render** | الخادم (الباك) | مثل `https://shifa-api.onrender.com` |
| **Netlify** | الموقع نفسه (الفرونت) | مثل `https://shifa-app.netlify.app`، وهاد اللي بتبعته للناس |

امشِ بالترتيب: القاعدة، بعدين الخادم، بعدين الموقع. كل خطوة بتحتاج شي من اللي قبلها.

> أسماء الأزرار بالمواقع بتتغير أحيانًا. إذا ما لقيت زر، ابعت صورة للصفحة.
> المفاتيح والكلمات السرية ما بتنكتب بأي ملف بالمشروع، ولا بتنبعت لحدا.

---

## قبل ما تبدأ

1. **الكود لازم يكون على GitHub**، لأن Render بياخده من هناك.
2. **جدّد المفاتيح اللي ظهرت بالصورة قبل:** Gemini، وFacebook App Secret، ورايح وين؟. واستعمل الجديدة هون.
3. **جهّز سر تسجيل دخول جديد** للخادم. اكتب هالأمر بالطرفية وانسخ النتيجة:
   ```
   node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"
   ```

---

## 1) قاعدة البيانات على Aiven

1. ادخل على <https://console.aiven.io> واعمل حساب.
2. اكبس **Create service**، واختار **MySQL**.
3. اختار الخطة **Free**، واختار منطقة قريبة (أوروبا مثلًا). سمّيها `shifa-db`.
4. اكبس **Create service** واستنى لحد ما تصير الحالة **Running** (كم دقيقة).
5. بصفحة الخدمة (**Overview**)، بقسم **Connection information**، بتلاقي:
   - **Host**: عنوان طويل.
   - **Port**: رقم مثل `12345`.
   - **User**: غالبًا `avnadmin`.
   - **Password**: اكبس العين لتشوفه.
   - **CA certificate**: اكبس **Download**، وبينزل ملف `ca.pem`.

خلّي هالصفحة مفتوحة، رح تحتاجها بالخطوة الجاية.

---

## 2) الخادم على Render

1. ادخل على <https://render.com> واعمل حساب **بحساب GitHub** (Sign in with GitHub).
2. اكبس **New +** ← **Web Service**.
3. اختار مستودع `Shifa-Graduation-Project`.
   - **إذا ما ظهر:** المستودع لشريكتك. يا هي بتعطي Render صلاحية عليه، يا إذا المستودع عام (Public)، بتلصق رابطه بخانة **Public Git Repository**.
4. عبّي الإعدادات:

   | الخانة | القيمة |
   |---|---|
   | **Name** | `shifa-api` |
   | **Region** | Frankfurt |
   | **Branch** | `main` (أو `health-and-ai-features` إذا لسا ما اندمج) |
   | **Root Directory** | `backend` |
   | **Runtime** | Node |
   | **Build Command** | `npm install && npm run migrate` |
   | **Start Command** | `npm start` |
   | **Instance Type** | Free |

   أمر `npm run migrate` بيعمل الجداول بالقاعدة مع كل نشر، وما بيمسح إشي.

5. انزل لـ**Environment Variables** واكبس **Add Environment Variable** لكل سطر:

   | Key | Value |
   |---|---|
   | `DB_HOST` | الـHost من Aiven |
   | `DB_PORT` | الـPort من Aiven |
   | `DB_USER` | الـUser من Aiven |
   | `DB_PASSWORD` | الـPassword من Aiven |
   | `DB_NAME` | `shifa` |
   | `DB_SSL_CA` | `/etc/secrets/ca.pem` |
   | `JWT_SECRET` | السر الجديد اللي ولّدته |
   | `TRUST_PROXY` | `1` |
   | `GEMINI_API_KEY` | مفتاح Gemini الجديد |
   | `GEMINI_MODEL` | `gemini-4-helium` |
   | `GOOGLE_CLIENT_IDS` | نفس القيمة اللي بـ`.env` عندك |
   | `FACEBOOK_APP_ID` | نفس القيمة اللي بـ`.env` عندك |
   | `FACEBOOK_APP_SECRET` | السر الجديد من فيسبوك |
   | `AWEENRAYEH_API_KEY` | مفتاح رايح وين؟ |
   | `ADMIN_EMAIL` | إيميل حساب الأدمن |
   | `ADMIN_PASSWORD` | كلمة مرور الأدمن (8 أحرف أو أكثر) |
   | `ADMIN_NAME` | اسمك |

   **لا تضيف `PORT`**، لأن Render بيحطه لحاله.

6. **ملف الشهادة:** بنفس الصفحة، تحت **Secret Files**، اكبس **Add Secret File**:
   - **Filename**: `ca.pem`
   - **Contents**: افتح ملف `ca.pem` اللي نزّلته بالـNotepad، وانسخ كل اللي فيه هون.
7. من **Advanced**، حط **Health Check Path**: `/api/health`.
8. اكبس **Create Web Service** (أو **Deploy**)، واستنى. السجل بيطلع قدامك.
   - **إذا نجح:** بتشوف `Shifa API listening` و`Admin setup: created the platform admin ...`.
   - **إذا فشل:** انسخ آخر 20 سطر من السجل وابعتهم (بدون أي مفتاح).
9. فوق بالصفحة بتلاقي عنوان الخادم، مثل `https://shifa-api.onrender.com`. افتح:
   `https://shifa-api.onrender.com/api/health`
   لازم يطلع `{"status":"ok","database":"up"}`.
10. بعد ما تتأكد إنك بتقدر تدخل كأدمن (بالخطوة 5 تحت)، ارجع على **Environment** واحذف `ADMIN_PASSWORD` و`ADMIN_EMAIL`.

---

## 3) الموقع على Netlify

1. **ابنِ الموقع على جهازك**، من مجلد المشروع، مع عنوان الخادم من Render:
   ```
   powershell -ExecutionPolicy Bypass -File build-web.ps1 https://shifa-api.onrender.com
   ```
   - بيأخذ دقيقتين لخمسة.
   - بالآخر بيفتح مجلد `shifa-web` لحاله.
2. ادخل على <https://app.netlify.com> واعمل حساب.
3. افتح <https://app.netlify.com/drop>، واسحب **مجلد `shifa-web` كله** على الصفحة.
4. بعد ثواني بيطلعلك رابط الموقع.
5. **غيّر الاسم:** من **Site configuration** ← **Change site name**، سمّيه مثلًا `shifa-app`. الرابط بيصير `https://shifa-app.netlify.app`.

**لما تعدّل الكود بعدين:** أعد الخطوة 1، وبعدين من صفحة الموقع على Netlify ← **Deploys**، اسحب المجلد الجديد بالمربع اللي تحت.

---

## 4) اربط الموقع بالخادم وبالدخول

1. **Render:** بـ**Environment**، أضف `CORS_ORIGINS` = `https://shifa-app.netlify.app` (رابط موقعك بالضبط، بدون `/` بالآخر)، واكبس **Save**. الخادم بيعيد التشغيل لحاله.
2. **Google:**
   1. افتح <https://console.cloud.google.com/apis/credentials>.
   2. افتح الـ**OAuth 2.0 Client ID** تبع الويب.
   3. بـ**Authorized JavaScript origins** اكبس **Add URI**، وحط `https://shifa-app.netlify.app`، واكبس **Save**. ممكن ياخد كم دقيقة ليشتغل.
3. **Facebook:**
   1. افتح تطبيقك على <https://developers.facebook.com/apps>.
   2. من **Facebook Login** ← **Settings**، أضف `https://shifa-app.netlify.app` بـ**Allowed Domains for the JavaScript SDK**.
   3. من **App settings** ← **Basic**، أضف `shifa-app.netlify.app` بـ**App domains**، واحفظ.

---

## 5) جرّب

1. افتح رابط Netlify.
2. سجّل دخول كأدمن بالإيميل وكلمة المرور اللي حطيتهم بـRender.
3. جرّب تعمل حساب مريض، والمساعد الصحي، والدخول بـGoogle.

---

## لازم تعرف (الخطط المجانية)

- **الخادم بينام:** Render المجاني بيوقف الخادم إذا ما حدا استعمله فترة. أول فتح بعدها بياخد لحد دقيقة، والتطبيق بيستناه. قبل العرض قدام الدكتور، افتح الموقع بدقيقتين.
- **الصور المرفوعة بتنمسح:** صور الوصفات والتبرعات بتنحفظ على الخادم، وبتنمسح كل ما ينعاد تشغيله أو نشره. باقي البيانات بالقاعدة وما بتنمسح.
- **القاعدة اللي على الإنترنت فاضية:** بياناتك اللي على جهازك ما بتنتقل لحالها. لتضيف أدوية وصيدليات تجريبية، غيّر **Build Command** بـRender لـ`npm install && npm run migrate && npm run seed` مرة وحدة.
- **الحدود بتتغير:** حدود الخطط المجانية بـAiven وRender وNetlify بتتغير. تأكد منها بصفحات الأسعار عندهم.
- **فيسبوك بوضع التطوير:** بس الحسابات المضافة بـ**App roles** بتقدر تدخل فيه.
