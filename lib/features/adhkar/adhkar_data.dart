/// نصوص الأذكار، مكتوبة من «حصن المسلم».
///
/// النصوص من غير تشكيل كامل عن قصد: الشكل ده أقل عرضة لخطأ النسخ، وبيتقري
/// بسهولة. اللي عايز يتأكد من التشكيل يراجع النسخة المطبوعة.
library;

/// ذكر واحد: نصه، وعدد المرات المسنونة.
class Dhikr {
  const Dhikr({
    required this.id,
    required this.text,
    required this.target,
    this.note,
    this.reference,
    this.passage,
  });

  final String id;
  final String text;

  /// عدد المرات المسنونة. لو ١ يبقى يتقال مرة واحدة.
  final int target;

  /// ملاحظة قصيرة توضّح وقت الذكر أو سببه.
  final String? note;

  /// مرجع الذكر لو كان من القرآن: «سورة البقرة، الآية ٢٥٥».
  final String? reference;

  /// مكان الذكر في المصحف، لو كان آية. النص نفسه بيتقرأ من ملف القرآن.
  final QuranPassage? passage;

  /// هل الذكر ده قرآن؟ الشاشة بتعرض له شارة «قرآن» ومرجعه.
  bool get isQuran => passage != null;
}

/// مقطع قرآني جوّه الأذكار: مكانه في المصحف وعدد مرات قراءته.
///
/// **مفيش نص هنا.** النص بيتقرأ آية آية من `assets/quran/quran-uthmani.txt`
/// عن طريق `QuranRepository` في `adhkar_quran.dart`، فمفيش آية بتتكتب بالإيد
/// ولا بتتصحّح ولا بتتلخّص.
class QuranPassage {
  const QuranPassage({
    required this.id,
    required this.surah,
    required this.fromAyah,
    required this.toAyah,
    required this.target,
    this.note,
  });

  final String id;

  /// رقم السورة (١ إلى ١١٤).
  final int surah;

  /// أول آية في المقطع.
  final int fromAyah;

  /// آخر آية في المقطع.
  final int toAyah;

  /// عدد المرات المسنونة.
  final int target;

  /// ملاحظة قصيرة عن وقت القراءة، لو المصدر ذكرها.
  final String? note;
}

/// مجموعة أذكار (صباح، مساء، نوم، بعد الصلاة).
class AdhkarCategory {
  const AdhkarCategory({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.items,
  });

  final String id;
  final String title;
  final String subtitle;
  final List<Dhikr> items;
}

const List<AdhkarCategory> kAdhkar = <AdhkarCategory>[
  AdhkarCategory(
    id: 'morning',
    title: 'أذكار الصباح',
    subtitle: 'من بعد الفجر لحد الضحى',
    items: <Dhikr>[
      Dhikr(
        id: 'morning_1',
        text: 'اللهم بك أصبحنا، وبك أمسينا، وبك نحيا، وبك نموت، وإليك النشور.',
        target: 1,
      ),
      Dhikr(
        id: 'morning_2',
        text: 'أصبحنا على فطرة الإسلام، وعلى كلمة الإخلاص، وعلى دين نبينا محمد صلى الله عليه وسلم، '
            'وعلى ملة أبينا إبراهيم حنيفًا مسلمًا وما كان من المشركين.',
        target: 1,
      ),
      Dhikr(
        id: 'morning_3',
        text: 'اللهم أنت ربي لا إله إلا أنت، خلقتني وأنا عبدك، وأنا على عهدك ووعدك ما استطعت، '
            'أعوذ بك من شر ما صنعت، أبوء لك بنعمتك علي، وأبوء بذنبي فاغفر لي، '
            'فإنه لا يغفر الذنوب إلا أنت.',
        target: 1,
        note: 'سيد الاستغفار',
      ),
      Dhikr(
        id: 'morning_4',
        text: 'حسبي الله لا إله إلا هو، عليه توكلت، وهو رب العرش العظيم.',
        // حصن المسلم: مرة واحدة.
        target: 1,
      ),
      Dhikr(
        id: 'morning_5',
        text: 'بسم الله الذي لا يضر مع اسمه شيء في الأرض ولا في السماء، وهو السميع العليم.',
        target: 3,
      ),
      Dhikr(
        id: 'morning_6',
        text: 'رضيت بالله ربًا، وبالإسلام دينًا، وبمحمد صلى الله عليه وسلم نبيًا.',
        target: 3,
      ),
      Dhikr(
        id: 'morning_7',
        text: 'سبحان الله وبحمده.',
        target: 100,
      ),
      Dhikr(
        id: 'morning_8',
        text: 'لا إله إلا الله وحده لا شريك له، له الملك وله الحمد، وهو على كل شيء قدير.',
        target: 10,
      ),
    ],
  ),
  AdhkarCategory(
    id: 'evening',
    title: 'أذكار المساء',
    subtitle: 'من بعد العصر لحد المغرب',
    items: <Dhikr>[
      Dhikr(
        id: 'evening_1',
        text: 'اللهم بك أمسينا، وبك أصبحنا، وبك نحيا، وبك نموت، وإليك المصير.',
        target: 1,
      ),
      Dhikr(
        id: 'evening_2',
        text: 'أمسينا على فطرة الإسلام، وعلى كلمة الإخلاص، وعلى دين نبينا محمد صلى الله عليه وسلم، '
            'وعلى ملة أبينا إبراهيم حنيفًا مسلمًا وما كان من المشركين.',
        target: 1,
      ),
      Dhikr(
        id: 'evening_3',
        text: 'اللهم أنت ربي لا إله إلا أنت، خلقتني وأنا عبدك، وأنا على عهدك ووعدك ما استطعت، '
            'أعوذ بك من شر ما صنعت، أبوء لك بنعمتك علي، وأبوء بذنبي فاغفر لي، '
            'فإنه لا يغفر الذنوب إلا أنت.',
        target: 1,
        note: 'سيد الاستغفار',
      ),
      Dhikr(
        id: 'evening_4',
        text: 'أعوذ بكلمات الله التامات من شر ما خلق.',
        target: 3,
      ),
      Dhikr(
        id: 'evening_5',
        text: 'حسبي الله لا إله إلا هو، عليه توكلت، وهو رب العرش العظيم.',
        // حصن المسلم: مرة واحدة.
        target: 1,
      ),
      Dhikr(
        id: 'evening_6',
        text: 'سبحان الله وبحمده.',
        target: 100,
      ),
    ],
  ),
  AdhkarCategory(
    id: 'sleep',
    title: 'أذكار النوم',
    subtitle: 'قبل ما تنام',
    items: <Dhikr>[
      Dhikr(
        id: 'sleep_1',
        text: 'باسمك اللهم أموت وأحيا.',
        target: 1,
      ),
      Dhikr(
        id: 'sleep_2',
        text: 'اللهم قني عذابك يوم تبعث عبادك.',
        target: 3,
      ),
      Dhikr(
        id: 'sleep_3',
        text: 'سبحان الله.',
        target: 33,
      ),
      Dhikr(
        id: 'sleep_4',
        text: 'الحمد لله.',
        target: 33,
      ),
      Dhikr(
        id: 'sleep_5',
        text: 'الله أكبر.',
        target: 34,
      ),
    ],
  ),
  AdhkarCategory(
    id: 'after_prayer',
    title: 'بعد الصلاة',
    subtitle: 'أدبار الصلوات الخمس',
    items: <Dhikr>[
      Dhikr(
        id: 'prayer_1',
        text: 'أستغفر الله.',
        target: 3,
      ),
      Dhikr(
        id: 'prayer_2',
        text: 'اللهم أنت السلام ومنك السلام، تباركت يا ذا الجلال والإكرام.',
        target: 1,
      ),
      Dhikr(
        id: 'prayer_3',
        text: 'سبحان الله.',
        target: 33,
      ),
      Dhikr(
        id: 'prayer_4',
        text: 'الحمد لله.',
        target: 33,
      ),
      Dhikr(
        id: 'prayer_5',
        text: 'الله أكبر.',
        target: 34,
      ),
    ],
  ),
];

/// كل الأذكار في قائمة واحدة، مفيدة للاختبارات وللعدّاد.
List<Dhikr> get kAllAdhkar => <Dhikr>[
      for (final AdhkarCategory category in kAdhkar) ...category.items,
    ];

/// الآيات اللي في أذكار الصباح عند «حصن المسلم» (باب أذكار الصباح والمساء).
///
/// الترتيب زي الباب نفسه: آية الكرسي مرة واحدة، وبعدها المعوذات الثلاث
/// ثلاث مرات لكل سورة.
const List<QuranPassage> kMorningQuran = <QuranPassage>[
  QuranPassage(id: 'morning_quran_kursi', surah: 2, fromAyah: 255, toAyah: 255, target: 1),
  QuranPassage(id: 'morning_quran_ikhlas', surah: 112, fromAyah: 1, toAyah: 4, target: 3),
  QuranPassage(id: 'morning_quran_falaq', surah: 113, fromAyah: 1, toAyah: 5, target: 3),
  QuranPassage(id: 'morning_quran_nas', surah: 114, fromAyah: 1, toAyah: 6, target: 3),
];

/// نفس الآيات في أذكار المساء، بنفس ترتيب حصن المسلم.
const List<QuranPassage> kEveningQuran = <QuranPassage>[
  QuranPassage(id: 'evening_quran_kursi', surah: 2, fromAyah: 255, toAyah: 255, target: 1),
  QuranPassage(id: 'evening_quran_ikhlas', surah: 112, fromAyah: 1, toAyah: 4, target: 3),
  QuranPassage(id: 'evening_quran_falaq', surah: 113, fromAyah: 1, toAyah: 5, target: 3),
  QuranPassage(id: 'evening_quran_nas', surah: 114, fromAyah: 1, toAyah: 6, target: 3),
];

/// خاتمة سورة البقرة (٢٨٥-٢٨٦). حصن المسلم بيحطها في أذكار النوم، مش في
/// الصباح والمساء، فمكانها هنا زي المصدر.
const List<QuranPassage> kSleepQuran = <QuranPassage>[
  QuranPassage(
    id: 'sleep_quran_baqarah_end',
    surah: 2,
    fromAyah: 285,
    toAyah: 286,
    target: 1,
    note: 'من قرأ بالآيتين من آخر سورة البقرة في ليلة كفتاه',
  ),
];

/// الآيات اللي بتتضاف في أول كل مجموعة، بمفتاح المجموعة.
const Map<String, List<QuranPassage>> kQuranByCategory = <String, List<QuranPassage>>{
  'morning': kMorningQuran,
  'evening': kEveningQuran,
  'sleep': kSleepQuran,
};
