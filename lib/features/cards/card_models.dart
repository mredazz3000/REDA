/// مناسبات كروت التهنئة وقالب التصميم.
///
/// **مصدر النصوص:** أسماء المناسبات الإسلامية هنا هي نفس الأسماء الموجودة في
/// بيانات التقويم الهجري في التطبيق (`lib/features/hijri/islamic_occasions.dart`)،
/// فمفيش اسم مناسبة مكتوب من الذاكرة. الكارت نفسه مفيهوش أي نص قرآني ولا حديث:
/// العنوان بييجي من القايمة دي، والرسالة والاسم بيكتبهم المستخدم بنفسه.
library;

/// مناسبة كارت.
class CardOccasion {
  const CardOccasion({required this.key, required this.title});

  /// مفتاح ثابت للاختبارات والتخزين.
  final String key;

  /// العنوان اللي بيتكتب على الكارت.
  final String title;
}

/// المناسبات المتاحة.
///
/// الخمسة الأولى أسماؤها منقولة حرفيًا من `kIslamicOccasions` في بيانات
/// التقويم الهجري. الباقي مناسبات عادية (زي النجاح والشفاء) ودي كلمات واجهة
/// عادية في التطبيق، مش نصوص دينية.
const List<CardOccasion> kCardOccasions = <CardOccasion>[
  CardOccasion(key: 'eid-fitr', title: 'عيد الفطر'),
  CardOccasion(key: 'eid-adha', title: 'عيد الأضحى'),
  CardOccasion(key: 'ramadan', title: 'أول رمضان'),
  CardOccasion(key: 'arafah', title: 'يوم عرفة'),
  CardOccasion(key: 'hijri-new-year', title: 'بداية السنة الهجرية'),
  CardOccasion(key: 'friday', title: 'الجمعة'),
  CardOccasion(key: 'success', title: 'نجاح'),
  CardOccasion(key: 'newborn', title: 'مولود جديد'),
  CardOccasion(key: 'recovery', title: 'شفاء'),
  CardOccasion(key: 'thanks', title: 'شكر'),
];

/// قوالب التصميم. كلها مرسومة بالكود بهوية REDA (زمردي وذهبي)، ومفيش أي
/// صورة أو خط خارجي.
enum CardTemplate { medallion, arches, lattice }

extension CardTemplateText on CardTemplate {
  String get label {
    switch (this) {
      case CardTemplate.medallion:
        return 'ميدالية';
      case CardTemplate.arches:
        return 'أقواس';
      case CardTemplate.lattice:
        return 'شبكة';
    }
  }

  String get storageKey => name;

  static CardTemplate fromStorageKey(String? key) {
    for (final CardTemplate template in CardTemplate.values) {
      if (template.storageKey == key) return template;
    }
    return CardTemplate.medallion;
  }
}

/// محتوى الكارت اللي بيترسم.
class CardContent {
  const CardContent({
    required this.occasion,
    required this.template,
    this.message = '',
    this.sender = '',
  });

  final CardOccasion occasion;
  final CardTemplate template;
  final String message;
  final String sender;

  CardContent copyWith({
    CardOccasion? occasion,
    CardTemplate? template,
    String? message,
    String? sender,
  }) {
    return CardContent(
      occasion: occasion ?? this.occasion,
      template: template ?? this.template,
      message: message ?? this.message,
      sender: sender ?? this.sender,
    );
  }
}
