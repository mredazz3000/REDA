import 'package:flutter_test/flutter_test.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:reda/library/book_reader_screen.dart';
import 'package:reda/library/library_catalogue.dart';
import 'package:reda/library/library_connection.dart';
import 'package:reda/library/library_models.dart';
import 'package:reda/library/library_repository.dart';
import 'package:reda/library/library_search.dart';
import 'package:reda/library/library_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'library_test_support.dart';

LibraryManifest testManifest() {
  final SamplePipelineOutput sample = SamplePipelineOutput.read();
  return sample.manifest;
}

void main() {
  group('خط الإنتاج والقارئ بيتكلموا بنفس الشكل', () {
    test('manifest المخرجات بيتقرا بالكامل', () {
      final LibraryManifest manifest = testManifest();
      expect(manifest.books, isNotEmpty);
      final LibraryBook book = manifest.books.first;
      expect(book.id, 'sample');
      expect(book.volumes, 2);
      expect(book.chapters, greaterThan(0));
      expect(book.files.length, 2);
      expect(book.totalBytes, book.files.fold<int>(0, (int a, LibraryVolumeFile f) => a + f.bytes));
      expect(book.licence.id, isNotEmpty);
      expect(book.source.corpus, isNotEmpty);
    });

    test('كل جزء بيتقرا وفيه فصول بنصوصها', () {
      final SamplePipelineOutput sample = SamplePipelineOutput.read();
      expect(sample.volumes.keys, containsAll(<int>[1, 2]));
      for (final BookVolume volume in sample.volumes.values) {
        expect(volume.chapters, isNotEmpty);
        expect(
          volume.chapters.any((BookChapter chapter) => chapter.hasText),
          isTrue,
          reason: 'الجزء ${volume.volume} مفيهوش نص',
        );
      }
    });

    test('آثار الصيغة الخام مش واصلة للقارئ', () {
      final SamplePipelineOutput sample = SamplePipelineOutput.read();
      final String text = sample.volumes.values
          .expand((BookVolume v) => v.chapters)
          .expand((BookChapter c) => c.paragraphs)
          .join(' ');
      expect(text.contains('PageV'), isFalse);
      expect(text.contains('~~'), isFalse);
      expect(text.contains('#META#'), isFalse);
      expect(text.contains('ms0'), isFalse);
      expect(text.contains('@HAD'), isFalse);
    });

    test('كلام المحقق (مقدمة الناشر والحواشي) بيتشال من المتن', () {
      final SamplePipelineOutput sample = SamplePipelineOutput.read();
      final String text = sample.volumes.values
          .expand((BookVolume v) => v.chapters)
          .expand((BookChapter c) => c.paragraphs)
          .join(' ');
      expect(text.contains('كلام الناشر'), isFalse);
      expect(text.contains('حاشية المحقق'), isFalse);
      expect(text.contains('تعليق المحقق'), isFalse);
      expect(text.contains('¬'), isFalse);
    });

    test('مستويات العناوين محفوظة عشان الفهرس يتدرّج', () {
      final BookVolume volume = SamplePipelineOutput.read().volumes[1]!;
      final Set<int> levels =
          volume.chapters.map((BookChapter c) => c.level).toSet();
      expect(levels.contains(1), isTrue);
      expect(levels.contains(2), isTrue);
    });
  });

  group('تنضيف النص العربي', () {
    test('التشكيل والتطويل بيتشالوا', () {
      expect(normalizeArabic('الرَّحْمَٰنُ'), 'الرحمن');
      expect(normalizeArabic('مـــحـــمـــد'), 'محمد');
    });

    test('الألف والياء والتاء المربوطة بيتوحّدوا', () {
      expect(normalizeArabic('إسلام'), normalizeArabic('اسلام'));
      expect(normalizeArabic('آمن'), normalizeArabic('امن'));
      expect(normalizeArabic('مصطفى'), normalizeArabic('مصطفي'));
      expect(normalizeArabic('صلاة'), normalizeArabic('صلاه'));
    });

    test('الأرقام العربية بتتحوّل والترقيم بيتشال', () {
      expect(normalizeArabic('الجزء ١٢، ص ٣'), 'الجزء 12 ص 3');
    });

    test('المسافات الزيادة بتتقلّص', () {
      expect(normalizeArabic('  كلمة   وكلمة  '), 'كلمه وكلمه');
    });
  });

  group('البحث جوه الكتاب', () {
    test('بيلاقي كلمة مهما كان التشكيل أو الهمزات', () {
      final BookVolume volume = BookVolume(
        bookId: 'b',
        volume: 1,
        chapters: const <BookChapter>[
          BookChapter(
            level: 1,
            title: 'باب',
            paragraphs: <String>['قال الإمام النَّوَوِيُّ رحمه الله في الأَذْكَارِ'],
            page: 1,
          ),
        ],
      );
      final BookSearchIndex index = BookSearchIndex('b', <BookVolume>[volume]);
      expect(index.search('النووي'), hasLength(1));
      expect(index.search('الأذكار'), hasLength(1));
      expect(index.search('اذكار'), hasLength(1));
    });

    test('بيرجّع مكان النتيجة والجزء بتاعها', () {
      final BookVolume volume = BookVolume(
        bookId: 'b',
        volume: 3,
        chapters: const <BookChapter>[
          BookChapter(level: 1, title: 'أ', paragraphs: <String>['كلام'], page: 1),
          BookChapter(
            level: 1,
            title: 'ب',
            paragraphs: <String>['وفيها الصبر على البلاء'],
            page: 2,
          ),
        ],
      );
      final BookSearchIndex index = BookSearchIndex('b', <BookVolume>[volume]);
      final List<SearchHit> hits = index.search('الصبر');
      expect(hits, hasLength(1));
      expect(hits.first.volume, 3);
      expect(hits.first.chapterIndex, 1);
      expect(hits.first.chapterTitle, 'ب');
    });

    test('كلمة قصيرة أوي مش بتدوّر', () {
      final BookSearchIndex index = BookSearchIndex(
        'b',
        <BookVolume>[
          const BookVolume(
            bookId: 'b',
            volume: 1,
            chapters: <BookChapter>[
              BookChapter(level: 1, title: 'أ', paragraphs: <String>['من'], page: 1),
            ],
          ),
        ],
      );
      expect(index.search('م'), isEmpty);
      expect(index.search('من'), hasLength(1));
    });

    test('حد النتايج بيشتغل', () {
      final BookVolume volume = BookVolume(
        bookId: 'b',
        volume: 1,
        chapters: <BookChapter>[
          BookChapter(
            level: 1,
            title: 'أ',
            paragraphs: List<String>.generate(50, (int i) => 'الصبر $i'),
            page: 1,
          ),
        ],
      );
      final BookSearchIndex index = BookSearchIndex('b', <BookVolume>[volume]);
      expect(index.search('الصبر', limit: 10), hasLength(10));
    });
  });

  group('عناصر قائمة القراءة', () {
    test('كل فصل بيطلع عنوانه وبعده فقراته', () {
      const BookVolume volume = BookVolume(
        bookId: 'b',
        volume: 1,
        chapters: <BookChapter>[
          BookChapter(
            level: 1,
            title: 'باب',
            paragraphs: <String>['فقرة ١', 'فقرة ٢'],
            page: 1,
          ),
          BookChapter(
            level: 2,
            title: 'فصل',
            paragraphs: <String>['فقرة ٣'],
            page: 5,
          ),
        ],
      );
      final List<ReaderItem> items = buildReaderItems(volume);
      expect(items, hasLength(5));
      expect(items[0].isHeading, isTrue);
      expect(items[0].chapter.title, 'باب');
      expect(items[1].paragraphIndex, 0);
      expect(items[3].isHeading, isTrue);
      expect(firstItemIndexOfChapter(items, 1), 3);
      expect(firstItemIndexOfChapter(items, 9), isNull);
    });
  });

  group('حالة المكتبة', () {
    late FakeLibraryRepository repository;
    late LibraryStore store;
    late LibraryBook book;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final LibraryManifest manifest = testManifest();
      book = manifest.books.first;
      repository = FakeLibraryRepository(
        manifest: manifest,
        volumes: fakeVolumes(book.id),
      );
      store = LibraryStore(
        repository: repository,
        prefs: prefs,
        connection: FakeConnectionProbe(LibraryConnection.wifi),
      );
    });

    test('الكتاب مش منزّل في الأول والحجم معروف', () async {
      await store.load();
      expect(store.availabilityOf(book.id), BookAvailability.notDownloaded);
      expect(book.totalBytes, greaterThan(0));
    });

    test('التنزيل بيمشي لآخره والكتاب يبقى جاهز', () async {
      await store.load();
      final List<double> steps = <double>[];
      store.addListener(() => steps.add(store.progressOf(book.id)));
      await store.downloadBook(book);
      expect(store.availabilityOf(book.id), BookAvailability.ready);
      expect(steps.any((double step) => step > 0.4 && step < 0.6), isTrue);
      expect(steps.last, 1.0);
    });

    test('فشل التنزيل بيقول السبب ومش بيدّعي إنه جاهز', () async {
      await store.load();
      final LibraryStore failing = LibraryStore(
        repository: FakeLibraryRepository(
          manifest: testManifest(),
          volumes: fakeVolumes(book.id),
          failWith: 'مفيش اتصال بالإنترنت.',
        ),
        prefs: await SharedPreferences.getInstance(),
        connection: FakeConnectionProbe(LibraryConnection.wifi),
      );
      await failing.load();
      await failing.downloadBook(book);
      expect(failing.availabilityOf(book.id), BookAvailability.failed);
      expect(failing.errorOf(book.id), 'مفيش اتصال بالإنترنت.');
    });

    test('الحذف بيرجّع الحالة ويمسح العلامات ومكان الوقوف', () async {
      await store.load();
      await store.downloadBook(book);
      await store.toggleBookmark(
        bookId: book.id,
        bookTitle: book.title,
        volume: 1,
        chapterIndex: 1,
        chapterTitle: 'فصل',
        snippet: 'نص',
      );
      await store.savePosition(bookId: book.id, volume: 1, chapterIndex: 1);
      expect(store.bookmarksFor(book.id), hasLength(1));

      await store.removeBook(book);
      expect(store.availabilityOf(book.id), BookAvailability.notDownloaded);
      expect(store.bookmarksFor(book.id), isEmpty);
      expect(store.positionOf(book.id), isNull);
    });

    test('العلامة بتتضاف وتتشال وبتتحفظ', () async {
      await store.load();
      final bool added = await store.toggleBookmark(
        bookId: book.id,
        bookTitle: book.title,
        volume: 2,
        chapterIndex: 0,
        chapterTitle: 'باب تاني',
        snippet: 'أول فقرة',
      );
      expect(added, isTrue);
      expect(store.isBookmarked(book.id, 2, 0), isTrue);

      final bool removed = await store.toggleBookmark(
        bookId: book.id,
        bookTitle: book.title,
        volume: 2,
        chapterIndex: 0,
        chapterTitle: 'باب تاني',
        snippet: 'أول فقرة',
      );
      expect(removed, isFalse);
      expect(store.isBookmarked(book.id, 2, 0), isFalse);
    });

    test('مكان الوقوف بيتحفظ وبيرجع بعد ما التطبيق يتقفل', () async {
      await store.load();
      await store.savePosition(bookId: book.id, volume: 2, chapterIndex: 0);
      final LibraryStore reopened = LibraryStore(
        repository: repository,
        prefs: await SharedPreferences.getInstance(),
      );
      expect(reopened.positionOf(book.id)?.volume, 2);
      expect(reopened.positionOf(book.id)?.chapterIndex, 0);
    });

    test('حجم الخط بيتحفظ ومحصور بين الحدود', () async {
      await store.load();
      await store.setFontSize(24);
      expect(store.fontSize, 24);
      await store.setFontSize(200);
      expect(store.fontSize, lessThanOrEqualTo(32));
      final LibraryStore reopened = LibraryStore(
        repository: repository,
        prefs: await SharedPreferences.getInstance(),
      );
      expect(reopened.fontSize, lessThanOrEqualTo(32));
      expect(reopened.fontSize, greaterThanOrEqualTo(16));
    });

    test('لو الشبكة وقعت والفهرس مش محفوظ، بنقول الحقيقة', () async {
      final LibraryStore failing = LibraryStore(
        repository: _BrokenRepository(),
        prefs: await SharedPreferences.getInstance(),
      );
      await failing.load();
      expect(failing.manifest, isNull);
      expect(failing.loadError, isNotNull);
    });
  });

  group('مكان ملفات المكتبة', () {
    test('الملفات من أصول إصدار مش من فرع في الريبو', () {
      expect(LibraryCatalogue.baseUrl, contains('/releases/download/'),
          reason: 'الفرع ممكن يتمسح؛ أصول الإصدار بتفضل');
      expect(LibraryCatalogue.baseUrl, isNot(contains('raw.githubusercontent.com')));
    });

    test('أسماء الملفات مسطّحة، لأن أصول الإصدار مابتدعمش الشرطة المائلة', () {
      final LibraryManifest manifest = testManifest();
      for (final LibraryBook book in manifest.books) {
        for (final LibraryVolumeFile file in book.files) {
          expect(file.name, isNot(contains('/')));
          expect(file.name, endsWith('.json'));
        }
      }
    });

    test('الفهرس نفسه بيتجاب من نفس الجذر', () {
      expect(LibraryCatalogue.baseUrl, endsWith('library-content-v1'));
    });
  });

  group('تنسيق الحجم', () {
    test('بايت وكيلوبايت وميجابايت، بأرقام عربية', () {
      expect(formatBytes(512), '٥١٢ بايت');
      expect(formatBytes(2048), '٢ ك.ب');
      expect(formatBytes(5 * 1024 * 1024), '٥.٠ م.ب');
      expect(formatBytes(21 * 1024 * 1024), '٢١ م.ب');
    });
  });

  group('تنزيل الكتب على الواي فاي بس', () {
    late LibraryManifest manifest;
    late LibraryBook book;
    late FakeLibraryRepository repository;
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      prefs = await SharedPreferences.getInstance();
      manifest = testManifest();
      book = manifest.books.first;
      repository = FakeLibraryRepository(
        manifest: manifest,
        volumes: fakeVolumes(book.id),
      );
    });

    LibraryStore storeWith(LibraryConnection kind) {
      return LibraryStore(
        repository: repository,
        prefs: prefs,
        connection: FakeConnectionProbe(kind),
      );
    }

    /// بيستنى التنزيل اللي بدأ في الخلفية لحد ما الكتاب يبقى جاهز.
    Future<void> waitForReady(LibraryStore store) async {
      for (int i = 0; i < 50; i++) {
        if (store.availabilityOf(book.id) == BookAvailability.ready) return;
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
    }

    test('على الواي فاي التنزيل بيمشي عادي', () async {
      final LibraryStore store = storeWith(LibraryConnection.wifi);
      await store.load();

      expect(await store.requestDownload(book), DownloadStart.started);
      await waitForReady(store);

      expect(store.availabilityOf(book.id), BookAvailability.ready);
      expect(repository.downloaded, contains(book.id));
    });

    test('على بيانات الموبايل مفيش تنزيل من غير سؤال', () async {
      final FakeConnectionProbe probe = FakeConnectionProbe(LibraryConnection.mobile);
      final LibraryStore store = LibraryStore(
        repository: repository,
        prefs: prefs,
        connection: probe,
      );
      await store.load();

      expect(await store.requestDownload(book), DownloadStart.needsWifi);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(probe.checks, 1);
      expect(repository.downloaded, isEmpty);
      expect(store.availabilityOf(book.id), BookAvailability.notDownloaded);
      expect(store.isDownloading(book.id), isFalse);
    });

    test('لو نوع الاتصال مش معروف، الأمان هو الافتراضي: مفيش تنزيل', () async {
      for (final LibraryConnection kind in <LibraryConnection>[
        LibraryConnection.unknown,
        LibraryConnection.none,
      ]) {
        final FakeLibraryRepository fresh = FakeLibraryRepository(
          manifest: manifest,
          volumes: fakeVolumes(book.id),
        );
        final LibraryStore store = LibraryStore(
          repository: fresh,
          prefs: prefs,
          connection: FakeConnectionProbe(kind),
        );
        await store.load();

        expect(await store.requestDownload(book), DownloadStart.needsWifi);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(fresh.downloaded, isEmpty, reason: 'الحالة $kind ماينفعش تنزّل');
        expect(store.availabilityOf(book.id), BookAvailability.notDownloaded);
      }
    });

    test('التنزيل المباشر من غير موافقة بيتوقف على البيانات', () async {
      final LibraryStore store = storeWith(LibraryConnection.mobile);
      await store.load();

      await store.downloadBook(book);

      expect(repository.downloaded, isEmpty);
      expect(store.availabilityOf(book.id), BookAvailability.notDownloaded);
      expect(store.noticeOf(book.id), contains('بيانات الموبايل'));
    });

    test('الموافقة الصريحة بتنزّل على البيانات', () async {
      final LibraryStore store = storeWith(LibraryConnection.mobile);
      await store.load();

      await store.downloadOnMobileData(book);

      expect(store.availabilityOf(book.id), BookAvailability.ready);
      expect(repository.downloaded, contains(book.id));
      expect(store.noticeOf(book.id), isNull);
    });

    test('رفض التنزيل على البيانات بيسيب الكتاب مش منزّل ويقول السبب', () async {
      final LibraryStore store = storeWith(LibraryConnection.mobile);
      await store.load();

      store.declineDownload(book);

      expect(store.availabilityOf(book.id), BookAvailability.notDownloaded);
      expect(store.noticeOf(book.id), contains('محتاج واي فاي'));
      expect(repository.downloaded, isEmpty);
    });

    test('تنزيل وقف في النص مايتسابش كإنه جاهز', () async {
      final LibraryStore store = LibraryStore(
        repository: FakeLibraryRepository(
          manifest: manifest,
          volumes: fakeVolumes(book.id),
          failWith: 'التنزيل وقف في النص.',
        ),
        prefs: prefs,
        connection: FakeConnectionProbe(LibraryConnection.wifi),
      );
      await store.load();

      await store.downloadBook(book);

      expect(store.availabilityOf(book.id), BookAvailability.failed);
      expect(store.errorOf(book.id), 'التنزيل وقف في النص.');
    });

    test('قراءة نوع الاتصال: الواي فاي بس هو اللي بيسمح', () {
      expect(classifyConnection(<ConnectivityResult>[ConnectivityResult.wifi]),
          LibraryConnection.wifi);
      expect(
          classifyConnection(
              <ConnectivityResult>[ConnectivityResult.wifi, ConnectivityResult.mobile]),
          LibraryConnection.wifi);
      expect(classifyConnection(<ConnectivityResult>[ConnectivityResult.ethernet]),
          LibraryConnection.wifi);
      expect(classifyConnection(<ConnectivityResult>[ConnectivityResult.mobile]),
          LibraryConnection.mobile);
      expect(
          classifyConnection(
              <ConnectivityResult>[ConnectivityResult.vpn, ConnectivityResult.mobile]),
          LibraryConnection.mobile);
      expect(classifyConnection(<ConnectivityResult>[ConnectivityResult.none]),
          LibraryConnection.none);
      expect(classifyConnection(<ConnectivityResult>[]), LibraryConnection.unknown);
      expect(classifyConnection(<ConnectivityResult>[ConnectivityResult.vpn]),
          LibraryConnection.unknown);
      expect(classifyConnection(<ConnectivityResult>[ConnectivityResult.bluetooth]),
          LibraryConnection.unknown);
    });
  });
}

class _BrokenRepository implements LibraryRepository {
  @override
  Future<LibraryManifest> loadManifest({bool refresh = false}) async {
    throw const LibraryException('مفيش اتصال بالإنترنت.');
  }

  @override
  bool isDownloaded(String bookId) => false;

  @override
  int downloadedBytes(String bookId) => 0;

  @override
  Future<BookVolume> loadVolume(String bookId, int volume) async {
    throw const LibraryException('مفيش');
  }

  @override
  Future<List<BookVolume>> loadBook(String bookId) async => <BookVolume>[];

  @override
  Future<void> download(
    LibraryBook book, {
    void Function(int done, int total)? onProgress,
  }) async {
    throw const LibraryException('مفيش');
  }

  @override
  Future<void> remove(String bookId) async {}
}
