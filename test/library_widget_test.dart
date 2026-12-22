import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/app/theme/reda_theme.dart';
import 'package:reda/library/book_reader_screen.dart';
import 'package:reda/app/connection_guard.dart';
import 'package:reda/library/library_home_screen.dart';
import 'package:reda/library/library_models.dart';
import 'package:reda/library/library_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'library_test_support.dart';
import 'test_helpers.dart';

/// بيجهّز مخزن مكتبة بمستودع وهمي فوق بيانات المخرجات التجريبية.
Future<({LibraryStore store, FakeLibraryRepository repository, LibraryBook book})>
    buildStore({ConnectionKind kind = ConnectionKind.wifi}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final LibraryManifest manifest = SamplePipelineOutput.read().manifest;
  final LibraryBook book = manifest.books.first;
  final FakeLibraryRepository repository = FakeLibraryRepository(
    manifest: manifest,
    volumes: fakeVolumes(book.id),
  );
  return (
    store: LibraryStore(
      repository: repository,
      prefs: prefs,
      connection: FakeConnectionProbe(kind),
    ),
    repository: repository,
    book: book,
  );
}

Future<void> pumpScreen(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildRedaTheme(),
      locale: const Locale('ar'),
      builder: (BuildContext context, Widget? inner) => Directionality(
        textDirection: TextDirection.rtl,
        child: inner ?? const SizedBox.shrink(),
      ),
      home: child,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  testWidgets('المكتبة بتعرض الكتاب وحجمه قبل أي تنزيل', (WidgetTester tester) async {
    final ({LibraryStore store, FakeLibraryRepository repository, LibraryBook book})
        setup = await buildStore();
    await setup.store.load();

    await pumpScreen(tester, LibraryHomeScreen(store: setup.store));

    expect(find.text(setup.book.title), findsOneWidget);
    expect(find.textContaining('نزّل'), findsOneWidget);
    // الحجم ظاهر قبل التنزيل، مش بعده.
    expect(find.textContaining(formatBytes(setup.book.totalBytes)), findsWidgets);
    expect(find.textContaining('اقرأ'), findsNothing);
  });

  testWidgets('التنزيل بيحوّل الزر لقراءة، والقراءة بتفتح القارئ', (
    WidgetTester tester,
  ) async {
    final ({LibraryStore store, FakeLibraryRepository repository, LibraryBook book})
        setup = await buildStore();
    await setup.store.load();
    await pumpScreen(tester, LibraryHomeScreen(store: setup.store));

    await tester.tap(find.textContaining('نزّل').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(setup.store.availabilityOf(setup.book.id), BookAvailability.ready);
    expect(find.textContaining('اقرأ'), findsOneWidget);

    await tester.tap(find.textContaining('اقرأ').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(BookReaderScreen), findsOneWidget);
    expect(find.text('باب أول'), findsOneWidget);
    expect(find.text('الحمد لله رب العالمين'), findsOneWidget);
  });

  testWidgets('القارئ بيفتح على آخر جزء وقف عنده المستخدم', (
    WidgetTester tester,
  ) async {
    final ({LibraryStore store, FakeLibraryRepository repository, LibraryBook book})
        setup = await buildStore();
    await setup.store.load();
    setup.repository.downloaded.add(setup.book.id);
    await setup.store.savePosition(
      bookId: setup.book.id,
      volume: 2,
      chapterIndex: 0,
    );

    await pumpScreen(
      tester,
      BookReaderScreen(store: setup.store, book: setup.book),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('الجزء ٢ من ٢'), findsOneWidget);
    expect(find.text('باب تاني'), findsOneWidget);
  });

  testWidgets('حجم الخط بيتغيّر من القارئ وبيأثر على النص', (
    WidgetTester tester,
  ) async {
    final ({LibraryStore store, FakeLibraryRepository repository, LibraryBook book})
        setup = await buildStore();
    await setup.store.load();
    setup.repository.downloaded.add(setup.book.id);

    await pumpScreen(
      tester,
      BookReaderScreen(store: setup.store, book: setup.book),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final Text paragraph = tester.widget<Text>(find.text('الحمد لله رب العالمين'));
    final double before = paragraph.style!.fontSize!;

    await tester.tap(find.byIcon(Icons.format_size_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('حجم الخط'), findsOneWidget);
    await setup.store.setFontSize(before + 4);
    await tester.pump();

    final Text after = tester.widget<Text>(find.text('الحمد لله رب العالمين'));
    expect(after.style!.fontSize, before + 4);
  });

  testWidgets('العلامة بتتحفظ من القارئ وبتظهر في قايمة العلامات', (
    WidgetTester tester,
  ) async {
    final ({LibraryStore store, FakeLibraryRepository repository, LibraryBook book})
        setup = await buildStore();
    await setup.store.load();
    setup.repository.downloaded.add(setup.book.id);

    await pumpScreen(
      tester,
      BookReaderScreen(store: setup.store, book: setup.book),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byIcon(Icons.bookmark_border_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(setup.store.bookmarksFor(setup.book.id), hasLength(1));
    expect(find.byIcon(Icons.bookmark_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.bookmarks_outlined));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('العلامات'), findsOneWidget);
    expect(find.text('باب أول'), findsWidgets);
  });

  testWidgets('البحث جوه الكتاب بيلاقي الكلمة ويفتح مكانها', (
    WidgetTester tester,
  ) async {
    final ({LibraryStore store, FakeLibraryRepository repository, LibraryBook book})
        setup = await buildStore();
    await setup.store.load();
    setup.repository.downloaded.add(setup.book.id);

    await pumpScreen(
      tester,
      BookReaderScreen(store: setup.store, book: setup.book),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byIcon(Icons.search_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.enterText(find.byType(TextField), 'البحث');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('فقرة فيها كلمة البحث'), findsOneWidget);
  });

  testWidgets('الفهرس بيعرض العناوين وبينقّل بينها', (WidgetTester tester) async {
    final ({LibraryStore store, FakeLibraryRepository repository, LibraryBook book})
        setup = await buildStore();
    await setup.store.load();
    setup.repository.downloaded.add(setup.book.id);

    await pumpScreen(
      tester,
      BookReaderScreen(store: setup.store, book: setup.book),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byIcon(Icons.list_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('الفهرس'), findsOneWidget);
    expect(find.text('فصل فرعي'), findsWidgets);
  });

  testWidgets('حذف الكتاب بيسأل الأول وبعدين بيمسحه', (WidgetTester tester) async {
    final ({LibraryStore store, FakeLibraryRepository repository, LibraryBook book})
        setup = await buildStore();
    await setup.store.load();
    setup.repository.downloaded.add(setup.book.id);
    await setup.store.load(refresh: true);

    await pumpScreen(tester, LibraryHomeScreen(store: setup.store));

    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('حذف الكتاب؟'), findsOneWidget);

    await tester.tap(find.text('امسح'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(setup.store.availabilityOf(setup.book.id), BookAvailability.notDownloaded);
    expect(find.textContaining('نزّل'), findsOneWidget);
  });
  testWidgets('على البيانات: الزر بيسأل الأول والحجم ظاهر في السؤال', (
    WidgetTester tester,
  ) async {
    final ({LibraryStore store, FakeLibraryRepository repository, LibraryBook book})
        setup = await buildStore(kind: ConnectionKind.mobile);
    await setup.store.load();

    await pumpScreen(tester, LibraryHomeScreen(store: setup.store));

    // الحجم على الزر نفسه قبل أي لمسة.
    expect(find.textContaining(formatBytes(setup.book.totalBytes)), findsWidgets);

    await tester.tap(find.textContaining('نزّل').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('الكتاب محتاج واي فاي'), findsOneWidget);
    expect(find.textContaining(formatBytes(setup.book.totalBytes)), findsWidgets);
    expect(find.text('نزّل على البيانات'), findsOneWidget);
    expect(find.text('استنى الواي فاي'), findsOneWidget);

    // لسه مفيش تنزيل حصل.
    expect(setup.repository.downloaded, isEmpty);
    expect(setup.store.availabilityOf(setup.book.id), BookAvailability.notDownloaded);
  });

  testWidgets('الموافقة على البيانات بتنزّل الكتاب', (WidgetTester tester) async {
    final ({LibraryStore store, FakeLibraryRepository repository, LibraryBook book})
        setup = await buildStore(kind: ConnectionKind.mobile);
    await setup.store.load();

    await pumpScreen(tester, LibraryHomeScreen(store: setup.store));

    await tester.tap(find.textContaining('نزّل').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('نزّل على البيانات'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(setup.store.availabilityOf(setup.book.id), BookAvailability.ready);
    expect(setup.repository.downloaded, contains(setup.book.id));
    expect(find.textContaining('اقرأ'), findsOneWidget);
  });

  testWidgets('رفض التنزيل على البيانات بيسيب الكتاب مش منزّل ويقول السبب', (
    WidgetTester tester,
  ) async {
    final ({LibraryStore store, FakeLibraryRepository repository, LibraryBook book})
        setup = await buildStore(kind: ConnectionKind.mobile);
    await setup.store.load();

    await pumpScreen(tester, LibraryHomeScreen(store: setup.store));

    await tester.tap(find.textContaining('نزّل').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('استنى الواي فاي'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('الكتاب محتاج واي فاي'), findsNothing);
    expect(setup.store.availabilityOf(setup.book.id), BookAvailability.notDownloaded);
    expect(setup.repository.downloaded, isEmpty);
    expect(find.textContaining('محتاج واي فاي'), findsWidgets);
    expect(find.textContaining('اقرأ'), findsNothing);
  });

  testWidgets('لو نوع الاتصال مش معروف، مفيش تنزيل من غير سؤال', (
    WidgetTester tester,
  ) async {
    final ({LibraryStore store, FakeLibraryRepository repository, LibraryBook book})
        setup = await buildStore(kind: ConnectionKind.unknown);
    await setup.store.load();

    await pumpScreen(tester, LibraryHomeScreen(store: setup.store));

    await tester.tap(find.textContaining('نزّل').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('الكتاب محتاج واي فاي'), findsOneWidget);
    expect(setup.repository.downloaded, isEmpty);
  });
}
