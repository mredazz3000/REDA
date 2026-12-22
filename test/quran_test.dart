import 'package:flutter_test/flutter_test.dart';
import 'package:reda/quran/quran_models.dart';
import 'package:reda/quran/quran_repository.dart';
import 'package:reda/quran/quran_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('تطبيع البحث', () {
    test('بيشيل التشكيل وبيوحّد الألف', () {
      expect(QuranRepository.normalizeArabic('ٱلرَّحْمَٰنِ'), 'الرحمن');
      expect(QuranRepository.normalizeArabic('إِيَّاكَ نَعْبُدُ'), 'اياك نعبد');
      expect(QuranRepository.normalizeArabic('آمَنُوا۟'), 'امنوا');
      expect(QuranRepository.normalizeArabic('مُوسَىٰ'), 'موسي');
      expect(QuranRepository.normalizeArabic('  الْحَمْدُ   لِلَّهِ  '), 'الحمد لله');
    });

    test('ما بيمسّش النص الأصلي', () {
      const String original = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';
      expect(QuranRepository.normalizeArabic(original), isNot(original));
      expect(original, contains('ِ'));
    });
  });

  group('قراءة الملف', () {
    test('بتتخطى سطور حقوق النشر', () {
      const String raw = '1|1|بِسْمِ ٱللَّهِ\n'
          '# PLEASE DO NOT REMOVE OR CHANGE THIS COPYRIGHT BLOCK\n'
          '# Tanzil\n'
          '1|2|ٱلْحَمْدُ لِلَّهِ\n'
          '\n';
      final List<Ayah> ayahs = QuranRepository.parseAyahs(raw);
      expect(ayahs.length, 2);
      expect(ayahs.first.surah, 1);
      expect(ayahs.first.number, 1);
      expect(ayahs.first.index, 0);
      expect(ayahs.last.number, 2);
      expect(ayahs.last.text, 'ٱلْحَمْدُ لِلَّهِ');
    });
  });

  group('النص المدمج', () {
    late QuranRepository repository;

    setUpAll(() async {
      repository = await QuranRepository.load();
    });

    test('النص كامل: ٦٢٣٦ آية و١١٤ سورة و٣٠ جزء و٦٠٤ صفحات', () {
      expect(repository.ayahs.length, 6236);
      expect(repository.meta.surahs.length, 114);
      expect(repository.meta.juzs.length, 30);
      expect(repository.meta.pages.length, 604);
    });

    test('أول وآخر آية في المصحف', () {
      expect(repository.ayahs.first.surah, 1);
      expect(repository.ayahs.first.number, 1);
      expect(QuranRepository.normalizeArabic(repository.ayahs.first.text), contains('بسم'));
      expect(repository.ayahs.last.surah, 114);
      expect(repository.ayahs.last.number, 6);
      expect(QuranRepository.normalizeArabic(repository.ayahs.last.text), contains('الناس'));
    });

    test('السور والأجزاء والصفحات بتوصل لنفس الآيات', () {
      expect(repository.ayahsOfSurah(1).length, 7);
      expect(repository.ayahsOfSurah(2).length, 286);
      expect(repository.ayahsOfSurah(114).length, 6);
      expect(QuranRepository.normalizeArabic(repository.ayah(2, 255)!.text), startsWith('الله'));

      expect(repository.ayahsOfJuz(1).first.surah, 1);
      expect(repository.ayahsOfJuz(1).first.number, 1);
      expect(repository.ayahsOfJuz(2).first.surah, 2);
      expect(repository.ayahsOfJuz(2).first.number, 142);
      expect(repository.ayahsOfJuz(30).last.surah, 114);

      expect(repository.ayahsOfPage(1).first.surah, 1);
      expect(repository.ayahsOfPage(2).first.surah, 2);
      expect(repository.ayahsOfPage(2).first.number, 1);
      expect(repository.ayahsOfPage(604).last.surah, 114);
    });

    test('الأجزاء والصفحات متصلة بدون فراغات', () {
      for (int juz = 1; juz < 30; juz++) {
        expect(
          repository.ayahsOfJuz(juz).last.index + 1,
          repository.ayahsOfJuz(juz + 1).first.index,
          reason: 'الجزء $juz',
        );
      }
      for (int page = 1; page < 604; page++) {
        expect(
          repository.ayahsOfPage(page).last.index + 1,
          repository.ayahsOfPage(page + 1).first.index,
          reason: 'الصفحة $page',
        );
      }
    });
  });

  group('البحث', () {
    late QuranRepository repository;

    setUpAll(() async {
      repository = await QuranRepository.load();
    });

    test('بيلاقي الكلمة مهما كان تشكيلها', () {
      final List<QuranSearchHit> plain = repository.search('الرحمن');
      final List<QuranSearchHit> withDiacritics = repository.search('ٱلرَّحْمَٰنِ');
      expect(plain, isNotEmpty);
      expect(withDiacritics.length, plain.length);
      expect(plain.length, greaterThan(50));
    });

    test('أكتر من كلمة = لازم كلهم يكونوا موجودين', () {
      final List<QuranSearchHit> hits = repository.search('رب العالمين');
      expect(hits, isNotEmpty);
      for (final QuranSearchHit hit in hits.take(25)) {
        final String plain = QuranRepository.normalizeArabic(hit.ayah.text);
        final String withAlef =
            QuranRepository.normalizeArabic(hit.ayah.text, superscriptAlefAsAlif: true);
        for (final String token in <String>['رب', 'العالمين']) {
          expect(plain.contains(token) || withAlef.contains(token), isTrue,
              reason: '${hit.ayah.surah}:${hit.ayah.number} ناقص «$token»');
        }
      }
    });

    test('مفيش نتائج لكلام مش موجود', () {
      expect(repository.search('ززززز'), isEmpty);
      expect(repository.search('   '), isEmpty);
    });

    test('بيحترم حد النتائج', () {
      expect(repository.search('الله', limit: 10).length, 10);
    });
  });

  group('حفظ العلامات وآخر موضع القراءة وحجم الخط', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      QuranStore.resetForTest();
    });

    test('بتتحفظ وبتترجع تاني', () async {
      final QuranStore store = await QuranStore.instance();
      expect(store.bookmarks, isEmpty);
      expect(store.lastRead, isNull);
      expect(store.fontSize, QuranStore.defaultFontSize);

      await store.toggleBookmark(2, 255);
      await store.toggleBookmark(18, 10);
      await store.setLastRead(2, 255);
      await store.setFontSize(30);

      QuranStore.resetForTest();
      final QuranStore reloaded = await QuranStore.instance();
      expect(reloaded.isBookmarked(2, 255), isTrue);
      expect(reloaded.isBookmarked(18, 10), isTrue);
      expect(reloaded.bookmarks.length, 2);
      expect(reloaded.lastRead, const QuranPosition(2, 255));
      expect(reloaded.fontSize, 30);

      await reloaded.toggleBookmark(2, 255);
      expect(reloaded.isBookmarked(2, 255), isFalse);
    });

    test('حجم الخط محدود بين الحد الأدنى والأقصى', () async {
      final QuranStore store = await QuranStore.instance();
      await store.setFontSize(200);
      expect(store.fontSize, QuranStore.maxFontSize);
      await store.setFontSize(1);
      expect(store.fontSize, QuranStore.minFontSize);
    });
  });
}
