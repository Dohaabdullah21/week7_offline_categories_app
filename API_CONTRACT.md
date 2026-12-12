# عقد API — Categories Manager

تم الفحص في 5 ديسمبر 2026. أعاد [Swagger UI](http://testapi13.runasp.net/swagger/index.html) و[OpenAPI 3.0.1](http://testapi13.runasp.net/swagger/v1/swagger.json) الحالة `200` عبر HTTP. عنوان الوثيقة `My API` وإصدارها `v1`. أعادت محاولات HTTPS لمساري Swagger و`/openapi/v1.json` ومسار `/api/Categories` الحالة `503` من بوابة الاتصال مع الرسالة `upstream connect error or disconnect/reset before headers. reset reason: remote connection failure`. حالة HTTPS خارج هذه البيئة غير مؤكدة.

## العمليات الموثقة

كل أجسام الطلبات أدناه بصيغة JSON. أسماء الحقول حساسة في التطبيق وتطابق وثيقة OpenAPI.

| الطريقة والمسار | المصادقة | الطلب | نجاح Swagger |
| --- | --- | --- | --- |
| `POST /register` | عام | `email` و`password` سلسلتان مطلوبتان | `200` دون مخطط جلسة |
| `POST /login` | عام | `email` و`password` سلسلتان مطلوبتان. `twoFactorCode` و`twoFactorRecoveryCode` سلسلتان اختياريتان. معاملا الاستعلام `useCookies` و`useSessionCookies` من نوع boolean ويضبطهما التطبيق على false | `200` مع `AccessTokenResponse` |
| `POST /refresh` | توكن التجديد في الجسم | `refreshToken` سلسلة مطلوبة | `200` مع `AccessTokenResponse` |
| `GET /api/Categories` | Bearer | دون جسم | `200` مع مصفوفة `Category` مباشرة |
| `GET /api/Categories/{id}` | Bearer | `id` عدد صحيح int32 في المسار | `200` مع `Category` |
| `POST /api/Categories` | Bearer | جسم `Category`. يرسل التطبيق `name` و`createAt` ويترك توليد المعرّف للخادم | `200` مع `Category` في الوثيقة |
| `PUT /api/Categories/{id}` | Bearer | `id` int32 في المسار وجسم `Category`. يرسل التطبيق المعرّف نفسه مع الاسم والتاريخ الحالي للسجل عند توفره | `200` دون مخطط جسم |
| `DELETE /api/Categories/{id}` | Bearer | `id` int32 في المسار دون جسم | `200` دون مخطط جسم |

- `AccessTokenResponse` يتضمن `accessToken` و`refreshToken` كسلاسل قابلة لقيمة null في المخطط، و`expiresIn` كعدد صحيح int64، و`tokenType` كسلسلة للقراءة فقط. يحتاج التطبيق توكن وصول صالح للقراءة ويقبل غياب توكن التجديد. يعامل القيم كتوكِنات معتمة ويتحقق بالخادم عند استعادة الجلسة.
- `Category` يتضمن `id` من نوع int32، و`name` كسلسلة قابلة لقيمة null بحد أقصى 100، و`createAt` كسلسلة بصيغة date-time. لا تعرّف الوثيقة حقولاً إلزامية في هذا المخطط. يطلب التطبيق اسماً غير فارغ ويستخدم توقيت UTC عند الإنشاء. يحافظ PUT على لحظة الإنشاء المقروءة، ويحدد توقيتاً إذا كان الحقل غائباً.
- تقبل عمليات الكتابة الناجحة استجابات 2xx دون الاعتماد على جسم الاستجابة، بما فيها 201 و204. رموز النجاح الفعلية لعمليات الكتابة تحتاج اختباراً بحساب مأذون.
- بعد التسجيل يفتح التطبيق صفحة الدخول. تأكيد كلمة المرور جزء من التحقق المحلي. تدفق إدخال رمز العامل الثاني خارج شاشات الواجب، لذلك يحتاج الاختبار حساباً يسمح بالدخول بالبريد وكلمة المرور.

## نتائج الطلبات الفعلية دون حساب

| الطلب | النتيجة المرصودة |
| --- | --- |
| `GET /api/Categories` دون Authorization | `401 Unauthorized` مع `WWW-Authenticate: Bearer` |
| إرسال `{}` إلى `/register` و`/login` و`/refresh` | `400 Bad Request` دون جسم |
| `POST /register` ببريد غير صالح وكلمة مرور فارغة | `400` و`application/problem+json`، مع `type` و`title` و`status` و`errors.InvalidEmail` |

مخطط `HttpValidationProblemDetails` يوثّق `type` و`title` و`detail` و`instance` كسلاسل اختيارية، و`status` كعدد صحيح، و`errors` كقاموس قيمه مصفوفات سلاسل. التطبيق يجمع رسائل التحقق ويعرض رسالة مناسبة عند غياب جسم الطلب أو وجود نص غير JSON. يعامل 400 و401 و403 عند رفض طلب التجديد كرفض للجلسة، ويحافظ على الجلسة عند أخطاء الشبكة أو الخادم المؤقتة.

لم يتوفر حساب اختبار مأذون. نجاح التسجيل والدخول والتجديد وCRUD على الخدمة الحية قيد التحقق.

## تحديث Week 7 — 12 ديسمبر 2026

أعاد GET إلى وثيقة Swagger الحالة 200 عبر HTTP. أعاد `HEAD /api/Categories` الحالة 405 مع `Allow: GET, POST`، وأعاد `HEAD /` وHEAD على مسار JSON الحالة 404. أعاد `GET /api/Categories` دون توكن الحالة 401. يحاول التطبيق HEAD على مسار التصنيفات ثم يستخدم GET بلا اعتمادات وينتظر تحدي Bearer. هذا الفحص لا يطلب بيانات حساب. [وثيقة OpenAPI](http://testapi13.runasp.net/swagger/v1/swagger.json)

تعتمد المطابقة في Week 7 على `id` الخاص بالخادم، ويظل `localId` داخل الجهاز. نتيجة POST التي تحمل كيان التصنيف هي المسار الموثق لتعيين المعرّف. يمكن استخدام `Location` المطابق للمضيف والمسار نفسه إذا أعاده الخادم دون جسم. إذا غاب الإثبات تُعلّق إعادة الإنشاء لحين المراجعة. لا يوثّق العقد مفتاح idempotency أو إصداراً للصفوف أو آلية ملكية تصنيف لكل مستخدم. العزل في التطبيق خاص بذاكرة الجهاز وطابور كل حساب.
