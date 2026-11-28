enum AppRisk { essential, normal, review, removed }

class AppClassification {
  static const _essentialPrefixes = <String>[
    'com.android.systemui',
    'com.android.phone',
    'com.android.server.telecom',
    'com.android.settings',
    'com.android.permissioncontroller',
    'com.google.android.permissioncontroller',
    'com.google.android.gms',
    'com.google.android.gsf',
    'com.android.providers.',
    'com.android.packageinstaller',
    'com.google.android.packageinstaller',
    'com.sec.android.app.launcher',
    'com.samsung.android.app.telephonyui',
    'com.samsung.android.dialer',
    'com.samsung.android.incallui',
  ];

  static AppRisk forPackage(Map<String, dynamic> app) {
    if (app['removed'] == true) return AppRisk.removed;
    final packageName = app['packageName'] as String? ?? '';
    if (app['protected'] == true ||
        _essentialPrefixes.any((prefix) => packageName == prefix || packageName.startsWith(prefix))) {
      return AppRisk.essential;
    }
    if (app['system'] != true) return AppRisk.normal;
    return AppRisk.review;
  }

  static String title(AppRisk risk) => switch (risk) {
        AppRisk.essential => 'مهمة جدًا · محمية احترازيًا',
        AppRisk.normal => 'عادية · تطبيق مستخدم',
        AppRisk.review => 'غير معروف · راجعه قبل الإزالة',
        AppRisk.removed => 'مزالة بواسطة JARVIS',
      };

  static String explanation(AppRisk risk) => switch (risk) {
        AppRisk.essential => 'مكوّن أساسي أو محمي احترازيًا. لا يتيح JARVIS إزالته.',
        AppRisk.normal => 'تطبيق مستخدم. تأكد من أنك لا تحتاجه قبل الإزالة.',
        AppRisk.review => 'حزمة نظام غير مصنفة؛ قد تعتمد عليها ميزات الهاتف. راجع اسم الحزمة وابحث عنها قبل أي إجراء.',
        AppRisk.removed => 'أُخفيت عن المستخدم الحالي، ويمكن محاولة استعادتها.',
      };
}
