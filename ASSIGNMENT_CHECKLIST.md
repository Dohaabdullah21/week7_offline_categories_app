# قائمة مطابقة واجب Week 7

| # | المتطلب | الملف أو المكوّن | التحقق |
| --- | --- | --- | --- |
| 1 | الترقية من Week 6 المصحّح في نسخة مستقلة | كود التطبيق والاختبارات الأصلية في مجلد Week 7 | اختبارات الانحدار مرفقة |
| 2 | Drift وSQLite وHive وconnectivity_plus وأدوات التوليد مع Dio وGetX وGetStorage | `pubspec.yaml`، `pubspec.lock` | حل الاعتماديات والتوليد |
| 3 | مخزنان بعقد موحد، معاملات وبيانات التراجع والإخفاء | `lib/data/datasources/category_local_source.dart` والمصدران، `lib/data/local/drift/app_database.dart` | اختبار العقد وإعادة الفتح لكل محرك |
| 4 | مفتاح التخزين ومحرك نشط واحد | `lib/main.dart`، `lib/data/datasources/open_category_local_source.dart` | اختبار المفتاح واختبارات التكوينين |
| 5 | المعرّف المحلي ومعرّف الخادم وحالات المزامنة الأربع | `lib/domain/entities/category.dart`، `sync_status.dart`، `lib/data/models/category_model.dart` | اختبار JSON والمعرّفات والحالات |
| 6 | قراءة محلية وCRUD دون اتصال وتعديل وإلغاء المسودة | `lib/data/repositories/category_repository_impl.dart` | اختبارات CRUD المحلي والمسودة والطابور |
| 7 | Push Pending ثم Pull and Merge ومنع التداخل وPOST غير المؤكد | `lib/data/repositories/category_repository_impl.dart`، `lib/data/datasources/category_remote_data_source.dart` | اختبارات الدفع والسحب والتداخل والردود غير المؤكدة |
| 8 | تراجع نهائي و401 و429 و404 و5xx | `lib/data/repositories/category_repository_impl.dart`، `lib/core/network/` | اختبارات الرفض والتراجع ومهلة الخادم وتجديد المصادقة |
| 9 | NetworkService وفحص HEAD ثم GET بلا توكن | `lib/core/services/network_service.dart` | فحص عام للخادم واختبارات الشبكة |
| 10 | `ever` والمزامنة الآلية واليدوية والسحب للتحديث | `lib/presentation/controllers/category_controller.dart`، `lib/core/services/sync_service.dart` | اختبار إعادة الاتصال وتجديد العرض |
| 11 | عزل الحسابات والجلسة المحلية وإبقاء الطابور عند الخروج | `lib/presentation/bindings/initial_binding.dart`، `lib/core/network/auth_interceptor.dart`، `lib/data/repositories/category_repository_impl.dart` | اختبارات الحماية وعزل المخازن والطلبات بين الجلسات |
| 12 | لافتة عامة تفاعلية | `lib/app.dart`، `lib/presentation/widgets/global_connection_banner.dart` | اختبار التبديل والمحافظة على نص النموذج |
| 13 | واجهة التصنيفات والشارات والإحصاءات والأخطاء | `lib/presentation/views/categories_view.dart`، `sync_status_badge.dart`، `sync_statistics.dart` | اختبارات القائمة والإحصاءات والتحميل والخطأ |
| 14 | خيارا الحذف وآثار منفصلة والإخفاء المستمر | `lib/presentation/widgets/delete_options_dialog.dart`، مستودع التصنيفات | اختبار اختيار كل زر وحفظ الإخفاء بعد السحب |
| 15 | Clean Architecture وحقن GetX | `lib/domain/`، `lib/data/`، `lib/presentation/bindings/` | تحليل ساكن واختبارات المستودع والواجهة |
| 16 | اختبارات Week 6 وWeek 7 | `test/` | العدد والنتائج في تقرير الاختبارات |
| 17 | التوليد وpub get وformat وanalyze وtest | `app_database.g.dart`، `TEST_REPORT.md` | نتائج الأوامر والتكوينين في التقرير |
| 18 | خطوات القبول اليدوي لحساب مأذون | `README.md` | الخطوات مرفقة، التنفيذ على جهاز وحساب مأذون قيد التحقق |
| 19 | وثائق عربية وعقد API وتقرير الاختبارات | `README.md`، `API_CONTRACT.md`، `TEST_REPORT.md`، هذا الملف | الملفات مرفقة |
| 20 | ZIP مصدر قابل للتعديل وإعداد Android | `week7_offline_categories_app.zip` | تحقق من الأرشيف وفحوص المصدر |

راجع [النتائج الفعلية وحدود التحقق](TEST_REPORT.md).
