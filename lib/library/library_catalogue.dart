/// مكان ملفات المكتبة، ونصوص الرخصة اللي لازم تظهر للمستخدم.
library;

/// فهرس المكتبة وملفات الكتب.
///
/// الملفات مش جوه الـAPK: `al-Bidaya wa al-Nihaya` لوحده ٢٠ جزء، فبينزل على
/// الجهاز لما المستخدم يطلبه، ومحدش بينزّل حاجة من غير ما يشوف حجمها الأول.
class LibraryCatalogue {
  const LibraryCatalogue._();

  /// جذر ملفات المكتبة: أصول إصدار `library-content-v1` على GitHub، وبتتولّد
  /// بـ `tool/library_build.py`.
  ///
  /// أصول الإصدار مابتروحش لو الفرع اتمسح، فالمكتبة مش معتمدة على فرع في
  /// الريبو. اللي بيفضل شرط واحد: الريبو موجود ومتاح للعامة.
  static const String baseUrl =
      'https://github.com/mredazz3000/REDA/releases/download/library-content-v1';

  /// أقل وأكبر حجم خط للقراءة.
  static const double minFontSize = 16;
  static const double maxFontSize = 32;
  static const double defaultFontSize = 21;

  /// نص الإقرار اللي بيتعرض في شاشة المكتبة عن المصدر والرخصة.
  static const String licenceNote =
      'نصوص الكتب دي متاخدة من مدونة OpenITI النصية بترخيص CC BY-NC-SA 4.0: '
      'النسبة لمؤلفيها، بدون استخدام تجاري، والمشاركة بنفس الترخيص. '
      'الاستخدام هنا شخصي وغير تجاري، والتطبيق مش بيبيع الكتب ولا بيحط إعلانات عليها.';

  /// شرط المشاركة بالمثل: أي نص بيتوزّع من المكتبة لازم يفضل بنفس الترخيص.
  static const String shareAlikeNote =
      'الترخيص بيسمح بإعادة التوزيع بشرط النسبة وعدم الاستخدام التجاري '
      'والمشاركة بالمثل (CC BY-NC-SA 4.0).';
}
