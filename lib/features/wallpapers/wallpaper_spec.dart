import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';

/// نوع الخلفية: شكل هندسي، أو شكل هندسي معاه نص سورة.
enum WallpaperKind { geometric, calligraphic }

/// الشكل الأساسي اللي بيترسم في الخلفية.
enum WallpaperPattern {
  /// شبكة نجوم ثمانية (خاتم) زي أرابيسك المساجد.
  starField,

  /// محراب مدبّب بقنديل معلّق.
  mihrabArch,

  /// حلقات وأوراق متحدة المركز.
  arabesqueRings,

  /// هلال ونجوم على أفق.
  crescentNight,

  /// برواز وميدالية في النص.
  borderMedallion,
}

/// خلفية واحدة: الهوية، والشكل، واللون، والنص لو فيه.
class WallpaperSpec {
  const WallpaperSpec({
    required this.id,
    required this.title,
    required this.caption,
    required this.kind,
    required this.pattern,
    this.surah,
    this.accent = RedaColors.gold,
  });

  final String id;
  final String title;
  final String caption;
  final WallpaperKind kind;
  final WallpaperPattern pattern;

  /// رقم السورة اللي نصها بيتعرض، أو null لو الخلفية من غير نص.
  final int? surah;

  final Color accent;

  bool get hasText => surah != null;
}

/// كل الخلفيات. كلها مرسومة بالكود جوه التطبيق: مفيش صورة منزّلة من النت،
/// ومفيش خدمة خلفيات خارجية.
const List<WallpaperSpec> kWallpapers = <WallpaperSpec>[
  WallpaperSpec(
    id: 'khatam',
    title: 'خاتم',
    caption: 'شبكة نجوم ثمانية بالذهبي على الزمردي.',
    kind: WallpaperKind.geometric,
    pattern: WallpaperPattern.starField,
  ),
  WallpaperSpec(
    id: 'mihrab',
    title: 'محراب',
    caption: 'محراب مدبّب وقنديل معلّق، من زخارف المساجد.',
    kind: WallpaperKind.geometric,
    pattern: WallpaperPattern.mihrabArch,
  ),
  WallpaperSpec(
    id: 'rings',
    title: 'دوائر',
    caption: 'حلقات وأوراق متحدة المركز.',
    kind: WallpaperKind.geometric,
    pattern: WallpaperPattern.arabesqueRings,
  ),
  WallpaperSpec(
    id: 'hilal',
    title: 'هلال',
    caption: 'هلال ونجوم على أفق زمردي.',
    kind: WallpaperKind.geometric,
    pattern: WallpaperPattern.crescentNight,
  ),
  WallpaperSpec(
    id: 'ikhlas',
    title: 'سورة الإخلاص',
    caption: 'السورة كاملة بالنص العثماني جوه ميدالية.',
    kind: WallpaperKind.calligraphic,
    pattern: WallpaperPattern.borderMedallion,
    surah: 112,
  ),
  WallpaperSpec(
    id: 'kawthar',
    title: 'سورة الكوثر',
    caption: 'السورة كاملة بالنص العثماني جوه محراب.',
    kind: WallpaperKind.calligraphic,
    pattern: WallpaperPattern.mihrabArch,
    surah: 108,
  ),
  WallpaperSpec(
    id: 'asr',
    title: 'سورة العصر',
    caption: 'السورة كاملة بالنص العثماني على زخرفة نجوم.',
    kind: WallpaperKind.calligraphic,
    pattern: WallpaperPattern.starField,
    surah: 103,
  ),
];

/// أرقام السور المستخدمة في الخلفيات، عشان النص يتحمّل مرة واحدة.
List<int> get kWallpaperSurahs => kWallpapers
    .where((WallpaperSpec spec) => spec.surah != null)
    .map((WallpaperSpec spec) => spec.surah!)
    .toList(growable: false);
