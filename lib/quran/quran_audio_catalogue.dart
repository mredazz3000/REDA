/// كتالوج القرّاء: قائمة رضا نفسه، بنفس تقسيمها (مرتل / مجود)، مربوطة بتلاوات
/// حقيقية على mp3quran.net.
///
/// كل تلاوة هنا ليها ملف صوت كامل للسورة، ومعظمها فيه توقيت آيات وتوقيت كلمات
/// من نفس المصدر. التوقيت بيتحمّل وقت التشغيل؛ لو التلاوة أو السورة مفيهاش
/// توقيت، التشغيل بيكمل من غير تتبّع، والشاشة بتقول «بدون تتبع آية» زي ما
/// التطبيق القديم كان بيعمل.
///
/// المصدر: https://api.mp3quran.net/v4 — مستندات على https://docs.mp3quran.net/
/// وموقع mp3quran بيسمح صراحةً بنسخ المواد واستخدام الروابط
/// (https://www.mp3quran.net/privacy-en.html، قسم Copyrights).
library;

/// نوع التلاوة كما يقسّمها التطبيق.
enum ReciterStyle {
  /// مرتل: قراءة مرتّلة.
  murattal('مرتل'),

  /// مجود: قراءة مجوّدة.
  mujawwad('مجود');

  const ReciterStyle(this.label);

  /// الكلمة المعروضة للمستخدم.
  final String label;
}

/// النص اللي بيتكتب جانب أي تلاوة مفيهاش توقيت آيات.
const String kNoAyahTrackingLabel = 'بدون تتبع آية';

/// قارئ واحد وتلاوته.
///
/// [code] هو معرّف التلاوة عند mp3quran (مثل `mahmoud-husary/r1`)، وهو اللي
/// بيتحفظ في الإعدادات. الأرقام الرقمية للمعرّفات بتتغيّر، فمش بنحفظها.
class QuranReciter {
  const QuranReciter({
    required this.code,
    required this.name,
    required this.style,
    required this.reciterName,
    required this.hasTimings,
  });

  /// معرّف التلاوة عند المصدر.
  final String code;

  /// الاسم اللي رضا كتبه بنفسه.
  final String name;

  final ReciterStyle style;

  /// اسم القارئ في كتالوج المصدر، لو الاسم المعروض مختلف.
  final String reciterName;

  /// المصدر بيقول إن التلاوة دي فيها توقيت آيات. الحقيقة النهائية بتتأكد
  /// لكل سورة وقت التشغيل، لأن ده مجرد إعلان.
  final bool hasTimings;

  /// معرّف القارئ بدون رقم الرواية، مثل `mahmoud-husary`.
  String get reciterCode => code.split('/').first;

  /// رقم الرواية، مثل `r1`.
  String get recitationCode => code.contains('/') ? code.split('/')[1] : 'r1';

  /// قاعدة روابط الصوت. دي نفس الوجهة اللي روابط المصدر بتحوّل ليها،
  /// ومتأكدين منها لكل التلاوات اللي فوق (٢٠٠ لكل سورة).
  static const String cdnBase = 'https://cdn.mp3quran.net/audio/';

  /// رابط ملف السورة كامل.
  String surahAudioUrl(int surah) =>
      '$cdnBase$code/${surah.toString().padLeft(3, '0')}.mp3';

  @override
  bool operator ==(Object other) => other is QuranReciter && other.code == code;

  @override
  int get hashCode => code.hashCode;

  @override
  String toString() => 'QuranReciter($code)';
}

/// تلاوات مرتلة، بنفس ترتيب قائمة رضا.
const List<QuranReciter> kMurattalReciters = <QuranReciter>[
  QuranReciter(
    code: 'abubakr-shatri/r1',
    name: 'أبو بكر الشاطري',
    style: ReciterStyle.murattal,
    reciterName: 'شيخ أبو بكر الشاطري',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'mahmoud-husary/r1',
    name: 'محمود خليل الحصري',
    style: ReciterStyle.murattal,
    reciterName: 'محمود خليل الحصري',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'ahmad-ajmi/r1',
    name: 'أحمد بن علي العجمي',
    style: ReciterStyle.murattal,
    reciterName: 'أحمد بن علي العجمي',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'abdullah-juhani/r1',
    name: 'عبدالله عواد الجهني',
    style: ReciterStyle.murattal,
    reciterName: 'عبدالله عواد الجهني',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'saud-shuraim/r1',
    name: 'سعود الشريم',
    style: ReciterStyle.murattal,
    reciterName: 'سعود الشريم',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'abdulbasit-abdulsamad/r3',
    name: 'عبدالباسط عبدالصمد',
    style: ReciterStyle.murattal,
    reciterName: 'عبدالباسط عبدالصمد',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'khalid-jalil/r1',
    name: 'خالد الجليل',
    style: ReciterStyle.murattal,
    reciterName: 'خالد الجليل',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'muhammad-minshawi/r1',
    name: 'محمد صديق المنشاوي',
    style: ReciterStyle.murattal,
    reciterName: 'محمد صديق المنشاوي',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'yasser-dosari/r1',
    name: 'ياسر الدوسري',
    style: ReciterStyle.murattal,
    reciterName: 'ياسر الدوسري',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'mishary-alafasy/r1',
    name: 'مشاري راشد العفاسي',
    style: ReciterStyle.murattal,
    reciterName: 'مشاري العفاسي',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'abdulrahman-sudais/r1',
    name: 'عبدالرحمن السديس',
    style: ReciterStyle.murattal,
    reciterName: 'عبدالرحمن السديس',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'maher-muaiqly/r1',
    name: 'ماهر المعيقلي',
    style: ReciterStyle.murattal,
    reciterName: 'ماهر المعيقلي',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'saad-ghamdi/r1',
    name: 'سعد الغامدي',
    style: ReciterStyle.murattal,
    reciterName: 'سعد الغامدي',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'muhammad-ayyub/r1',
    name: 'محمد أيوب',
    style: ReciterStyle.murattal,
    reciterName: 'محمد أيوب',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'ali-hudhaifi/r1',
    name: 'علي بن عبدالرحمن الحذيفي',
    style: ReciterStyle.murattal,
    reciterName: 'علي بن عبدالرحمن الحذيفي',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'hani-rifai/r1',
    name: 'هاني الرفاعي',
    style: ReciterStyle.murattal,
    reciterName: 'هاني الرفاعي',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'mahmoud-banna/r1',
    name: 'محمود علي البنا',
    style: ReciterStyle.murattal,
    reciterName: 'محمود علي البنا',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'idrees-abkar/r1',
    name: 'إدريس أبكر',
    style: ReciterStyle.murattal,
    reciterName: 'إدريس أبكر',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'ali-jaber/r1',
    name: 'علي جابر',
    style: ReciterStyle.murattal,
    reciterName: 'علي جابر',
    hasTimings: true,
  ),
];

/// تلاوات مجودة، بنفس ترتيب قائمة رضا.
const List<QuranReciter> kMujawwadReciters = <QuranReciter>[
  QuranReciter(
    code: 'muhammad-minshawi/r2',
    name: 'محمد صديق المنشاوي',
    style: ReciterStyle.mujawwad,
    reciterName: 'محمد صديق المنشاوي',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'mahmoud-husary/r2',
    name: 'محمود خليل الحصري',
    style: ReciterStyle.mujawwad,
    reciterName: 'محمود خليل الحصري',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'abdulbasit-abdulsamad/r1',
    name: 'عبدالباسط عبدالصمد',
    style: ReciterStyle.mujawwad,
    reciterName: 'عبدالباسط عبدالصمد',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'mahmoud-banna/r2',
    name: 'محمود علي البنا',
    style: ReciterStyle.mujawwad,
    reciterName: 'محمود علي البنا',
    hasTimings: true,
  ),
  QuranReciter(
    code: 'maher-muaiqly/r3',
    name: 'ماهر المعيقلي',
    style: ReciterStyle.mujawwad,
    reciterName: 'ماهر المعيقلي',
    hasTimings: true,
  ),
];

/// كل التلاوات في مجموعتين، للعرض في شاشة الاختيار.
const List<({ReciterStyle style, List<QuranReciter> reciters})> kReciterGroups =
    <({ReciterStyle style, List<QuranReciter> reciters})>[
  (style: ReciterStyle.murattal, reciters: kMurattalReciters),
  (style: ReciterStyle.mujawwad, reciters: kMujawwadReciters),
];

/// القارئ الافتراضي: أول تلاوة في قائمة رضا المرتلة.
final QuranReciter kDefaultReciter = kMurattalReciters.first;

/// يدوّر على تلاوة بمعرّفها.
QuranReciter? reciterByCode(String? code) {
  if (code == null || code.isEmpty) return null;
  for (final QuranReciter reciter in kMurattalReciters) {
    if (reciter.code == code) return reciter;
  }
  for (final QuranReciter reciter in kMujawwadReciters) {
    if (reciter.code == code) return reciter;
  }
  return null;
}
