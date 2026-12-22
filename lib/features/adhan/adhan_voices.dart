/// أصوات الأذان اللي التطبيق بيشغّلها، ورخصة كل واحد منها.
///
/// كل الأصوات متحمّلة مع التطبيق، فالأذان مش محتاج نت ولا تنزيل. الرخصة
/// والنسبة كاملين في assets/adhan/LICENCE.txt، واللي بيتعرض في الشاشة جنب
/// كل صوت هو سطر الرخصة المختصر.
library;

import 'adhan_models.dart';

/// صوت أذان واحد.
class AdhanVoice {
  const AdhanVoice({
    required this.id,
    required this.name,
    required this.asset,
    required this.licence,
    required this.length,
  });

  /// معرّف ثابت بيتحفظ في الإعدادات.
  final String id;

  /// الاسم اللي المستخدم بيشوفه في القايمة.
  final String name;

  /// مسار الملف جوه أصول التطبيق (زي ما هو مكتوب في pubspec).
  final String asset;

  /// سطر الرخصة اللي بيتعرض جنب الصوت.
  final String licence;

  /// طول التسجيل بأرقام عربية، زي ما اتقاس على الملف نفسه.
  final String length;

  /// المسار اللي أندرويد بيفتحه من أصول الـAPK.
  String get bundledAsset => 'flutter_assets/$asset';

  @override
  String toString() => 'AdhanVoice($id)';
}

/// أذان عاقب عزيز: CC0، والصوت الافتراضي.
const AdhanVoice kAdhanVoiceAaqib = AdhanVoice(
  id: 'aaqib',
  name: 'عاقب عزيز',
  asset: 'assets/adhan/adhan.mp3',
  licence: 'CC0 1.0 (ملكية عامة) — ويكيميديا كومنز',
  length: '١:٢٦',
);

/// أذان عاصم جاويد: CC0، تسجيل من أرشيف الإنترنت.
const AdhanVoice kAdhanVoiceAsim = AdhanVoice(
  id: 'asim',
  name: 'عاصم جاويد',
  asset: 'assets/adhan/adhan_asim.mp3',
  licence: 'CC0 1.0 (ملكية عامة) — أرشيف الإنترنت',
  length: '١:١٥',
);

/// تسجيل إسحاق أيوديلي: CC BY-SA 4.0، فلازم النسبة والرخصة معاه.
const AdhanVoice kAdhanVoiceIsaac = AdhanVoice(
  id: 'isaac',
  name: 'إسحاق أيوديلي',
  asset: 'assets/adhan/adhan_isaac.ogg',
  licence: 'CC BY-SA 4.0 — ويكيميديا كومنز، نسبة إلى إسحاق أيوديلي',
  length: '١:٠٥',
);

/// أذان الفجر من الدوحة: فيه «الصلاة خير من النوم» بعد «حي على الفلاح»،
/// فهو للفجر بس.
const AdhanVoice kAdhanVoiceFajr = AdhanVoice(
  id: 'doha_fajr',
  name: 'أذان الفجر — الدوحة',
  asset: 'assets/adhan/adhan_fajr.mp3',
  licence: 'Public Domain Mark 1.0 — أرشيف الإنترنت',
  length: '٢:٤٦',
);

/// الأصوات اللي المستخدم بيختار منها للصلوات الخمس.
const List<AdhanVoice> kAdhanVoices = <AdhanVoice>[
  kAdhanVoiceAaqib,
  kAdhanVoiceAsim,
  kAdhanVoiceIsaac,
];

/// الصوت اللي بيختاره المستخدم. لو المعرّف مش معروف (نسخة قديمة أو قيمة
/// غلط)، بنرجّع الصوت الافتراضي بدل ما نكسر الشاشة.
AdhanVoice adhanVoiceFor(String? id) {
  for (final AdhanVoice voice in kAdhanVoices) {
    if (voice.id == id) return voice;
  }
  return kAdhanVoiceAaqib;
}

/// بيحط الصوت على كل أذان قبل ما يتسجّل في النظام.
///
/// الفجر بياخد تسجيل الفجر لو الخيار مفعّل، وغيره بياخد الصوت المختار.
/// المسار بيتحفظ مع كل أذان، فلو المستخدم غيّر صوته بعدين، إعادة التسجيل
/// هي اللي بتغيّر الأذانات الجاية — والنظام مش بيشغّل صوت تاني من نفسه.
List<AdhanSlot> adhanSlotsWithVoices(
  List<AdhanSlot> slots, {
  required String voiceId,
  required bool fajrVoice,
}) {
  final String normal = adhanVoiceFor(voiceId).bundledAsset;
  final String fajr = kAdhanVoiceFajr.bundledAsset;
  return slots
      .map(
        (AdhanSlot slot) => slot.copyWith(
          voice: (fajrVoice && slot.prayer == 'Fajr') ? fajr : normal,
        ),
      )
      .toList(growable: false);
}
