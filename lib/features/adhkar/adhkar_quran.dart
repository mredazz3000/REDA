/// يبني الأذكار القرآنية من نص القرآن المدمج في التطبيق.
///
/// **القاعدة:** مفيش آية مكتوبة بالإيد في أي مكان. كل نص هنا بيتقرأ آية آية
/// من `assets/quran/quran-uthmani.txt` (نص تنزيل العثماني) عن طريق
/// [QuranRepository]، زي شاشة القرآن بالظبط. المراجع (اسم السورة ورقم الآية)
/// بتتحسب من `quran-meta.json`، والعدد المسنون من [QuranPassage].
library;

import '../../quran/quran_models.dart' show Ayah, arabicNumber;
import '../../quran/quran_repository.dart';
import 'adhkar_data.dart';

/// بيحوّل [QuranPassage] لـ[Dhikr] بنصه من ملف القرآن.
class QuranAdhkarBuilder {
  const QuranAdhkarBuilder(this.repository);

  final QuranRepository repository;

  /// بيقرأ الآيات من الملف ويرجّع ذكر جاهز بالنص والمرجع والعدد.
  ///
  /// لو الآية مش موجودة في الملف بيرمي [StateError] بدل ما يعرض ذكر فاضي أو
  /// نص من مكان تاني.
  Dhikr build(QuranPassage passage) {
    final List<Ayah> ayahs = <Ayah>[];
    for (int number = passage.fromAyah; number <= passage.toAyah; number++) {
      final Ayah? ayah = repository.ayah(passage.surah, number);
      if (ayah == null || ayah.surah != passage.surah || ayah.number != number) {
        throw StateError(
          'الآية ${passage.surah}:$number مش موجودة في نص القرآن المدمج '
          '(المطلوبة في ${passage.id}).',
        );
      }
      ayahs.add(ayah);
    }
    return Dhikr(
      id: passage.id,
      text: ayahs.map((Ayah ayah) => ayah.text).join(' '),
      target: passage.target,
      note: passage.note,
      reference: referenceOf(passage),
      passage: passage,
    );
  }

  /// «سورة البقرة، الآية ٢٥٥» أو «سورة البقرة، الآيتان ٢٨٥-٢٨٦».
  String referenceOf(QuranPassage passage) {
    final String surahName = repository.meta.surah(passage.surah).name;
    if (passage.fromAyah == passage.toAyah) {
      return 'سورة $surahName، الآية ${arabicNumber(passage.fromAyah)}';
    }
    final String label =
        passage.toAyah - passage.fromAyah == 1 ? 'الآيتان' : 'الآيات';
    return 'سورة $surahName، $label '
        '${arabicNumber(passage.fromAyah)}-${arabicNumber(passage.toAyah)}';
  }
}

/// كل الأذكار ومعاها الآيات في أول كل مجموعة، بترتيب «حصن المسلم».
///
/// المجموعات اللي ملهاش آيات بتفضل زي ما هي.
List<AdhkarCategory> adhkarWithQuran(QuranRepository repository) {
  final QuranAdhkarBuilder builder = QuranAdhkarBuilder(repository);
  return <AdhkarCategory>[
    for (final AdhkarCategory category in kAdhkar)
      AdhkarCategory(
        id: category.id,
        title: category.title,
        subtitle: category.subtitle,
        items: <Dhikr>[
          for (final QuranPassage passage
              in kQuranByCategory[category.id] ?? const <QuranPassage>[])
            builder.build(passage),
          ...category.items,
        ],
      ),
  ];
}

/// كل الأذكار القرآنية في قسم الأذكار، بعد ما تتبني من الملف.
List<Dhikr> quranAdhkarOf(QuranRepository repository) => <Dhikr>[
      for (final AdhkarCategory category in adhkarWithQuran(repository))
        ...category.items.where((Dhikr dhikr) => dhikr.isQuran),
    ];
