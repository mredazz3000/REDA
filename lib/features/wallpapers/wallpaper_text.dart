import '../../quran/quran_models.dart';
import '../../quran/quran_repository.dart';

/// نص سورة كامل للخلفيات، مقروء من ملف المصحف المدمج في التطبيق.
///
/// مفيش أي حرف قرآن مكتوب في كود الخلفيات. كل النص بييجي من
/// `assets/quran/quran-uthmani.txt`، والسورة بتتاخد كاملة بكل آياتها، عشان
/// ما ينفعش نعرض جزء من آية معناها بيتغيّر.
class WallpaperText {
  const WallpaperText({
    required this.surah,
    required this.surahName,
    required this.ayahs,
  });

  final int surah;

  /// اسم السورة من بيانات المصحف المدمجة.
  final String surahName;

  /// آيات السورة كاملة، كل آية كنص مستقل زي ما هي في الملف.
  final List<String> ayahs;

  bool get isComplete => ayahs.isNotEmpty;

  static Future<WallpaperText> load(QuranRepository repository, int surah) async {
    final List<Ayah> verses = repository.ayahsOfSurah(surah);
    return WallpaperText(
      surah: surah,
      surahName: repository.meta.surah(surah).name,
      ayahs: verses.map((Ayah ayah) => ayah.text).toList(growable: false),
    );
  }

  /// بيحمّل كل السور المطلوبة مرة واحدة من الملف المدمج.
  static Future<Map<int, WallpaperText>> loadAll(Iterable<int> surahs) async {
    final QuranRepository repository = await QuranRepository.load();
    final Map<int, WallpaperText> result = <int, WallpaperText>{};
    for (final int surah in surahs) {
      result[surah] = await load(repository, surah);
    }
    return result;
  }
}
