import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../../quran/quran_models.dart' show arabicNumber;
import 'book_reader_screen.dart';
import 'library_catalogue.dart';
import 'library_models.dart';
import 'library_repository.dart';
import 'library_store.dart';

/// «المكتبة الإسلامية»: قائمة الكتب، حجم كل كتاب، وحالة تنزيله.
///
/// مفيش كتاب جوه الـAPK، ومفيش تنزيل بيحصل من غير ما المستخدم يشوف الحجم
/// ويطلب التنزيل بنفسه.
class LibraryHomeScreen extends StatefulWidget {
  const LibraryHomeScreen({super.key, required this.store});

  final LibraryStore store;

  @override
  State<LibraryHomeScreen> createState() => _LibraryHomeScreenState();
}

class _LibraryHomeScreenState extends State<LibraryHomeScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.store.manifest == null) {
      widget.store.load();
    }
  }

  Future<void> _openBook(LibraryBook book) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BookReaderScreen(store: widget.store, book: book),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RedaPage(
      title: 'المكتبة الإسلامية',
      subtitle: 'كتب كاملة للقراءة بدون إنترنت',
      child: AnimatedBuilder(
        animation: widget.store,
        builder: (BuildContext context, _) {
          final LibraryManifest? manifest = widget.store.manifest;
          if (manifest == null) {
            return _LibraryPlaceholder(
              loading: widget.store.loading,
              error: widget.store.loadError,
              onRetry: () => widget.store.load(refresh: true),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: <Widget>[
              for (final LibraryBook book in manifest.books)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _BookCard(
                    book: book,
                    store: widget.store,
                    onOpen: () => _openBook(book),
                  ),
                ),
              const SizedBox(height: 8),
              const _LicenceCard(),
            ],
          );
        },
      ),
    );
  }
}

class _LibraryPlaceholder extends StatelessWidget {
  const _LibraryPlaceholder({
    required this.loading,
    required this.error,
    required this.onRetry,
  });

  final bool loading;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2, color: RedaColors.gold),
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.cloud_off_rounded, color: RedaColors.muted, size: 34),
            const SizedBox(height: 12),
            Text(
              error ?? 'محتاجين نت مرة واحدة عشان نعرف الكتب وأحجامها.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: RedaColors.muted, height: 1.8),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: onRetry,
              child: const Text('جرّب تاني', style: TextStyle(color: RedaColors.gold)),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookCard extends StatelessWidget {
  const _BookCard({
    required this.book,
    required this.store,
    required this.onOpen,
  });

  final LibraryBook book;
  final LibraryStore store;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final BookAvailability availability = store.availabilityOf(book.id);
    final ReadingPosition? position = store.positionOf(book.id);
    return RedaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            book.title,
            style: const TextStyle(
              color: RedaColors.ink,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            book.author,
            style: const TextStyle(color: RedaColors.gold, fontSize: 13),
          ),
          if (book.editionLine.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              book.editionLine,
              style: const TextStyle(color: RedaColors.muted, fontSize: 11, height: 1.6),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              _Fact(label: '${arabicNumber(book.volumes)} جزء'),
              _Fact(label: '${arabicNumber(book.chapters)} فصل'),
              _Fact(label: '${arabicNumber(book.words)} كلمة'),
              _Fact(label: formatBytes(book.totalBytes)),
            ],
          ),
          const SizedBox(height: 12),
          _BookAction(
            book: book,
            store: store,
            availability: availability,
            onOpen: onOpen,
          ),
          if (availability == BookAvailability.ready && position != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'آخر وقفة: الجزء ${arabicNumber(position.volume)}، الفصل ${arabicNumber(position.chapterIndex + 1)}',
              style: const TextStyle(color: RedaColors.muted, fontSize: 11),
            ),
          ],
          if (availability == BookAvailability.failed &&
              store.errorOf(book.id) != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              store.errorOf(book.id)!,
              style: const TextStyle(color: RedaColors.danger, fontSize: 11, height: 1.6),
            ),
          ],
          if (availability != BookAvailability.downloading &&
              store.noticeOf(book.id) != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              store.noticeOf(book.id)!,
              style: const TextStyle(color: RedaColors.muted, fontSize: 11, height: 1.6),
            ),
          ],
        ],
      ),
    );
  }
}

class _BookAction extends StatelessWidget {
  const _BookAction({
    required this.book,
    required this.store,
    required this.availability,
    required this.onOpen,
  });

  final LibraryBook book;
  final LibraryStore store;
  final BookAvailability availability;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    switch (availability) {
      case BookAvailability.downloading:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: store.progressOf(book.id),
                minHeight: 6,
                backgroundColor: RedaColors.bgDeep,
                valueColor: const AlwaysStoppedAnimation<Color>(RedaColors.gold),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'بينزل… ${arabicNumber((store.progressOf(book.id) * 100).round())}%',
              style: const TextStyle(color: RedaColors.muted, fontSize: 11),
            ),
          ],
        );
      case BookAvailability.ready:
        return Row(
          children: <Widget>[
            Expanded(
              child: ElevatedButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.menu_book_rounded, size: 18),
                label: const Text('اقرأ'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'حذف من الجهاز',
              onPressed: () => _confirmRemove(context),
              icon: const Icon(Icons.delete_outline_rounded, color: RedaColors.muted),
            ),
          ],
        );
      case BookAvailability.failed:
      case BookAvailability.notDownloaded:
      case BookAvailability.unknown:
        return ElevatedButton.icon(
          onPressed: () => _startDownload(context),
          icon: const Icon(Icons.download_rounded, size: 18),
          label: Text('نزّل (${formatBytes(book.totalBytes)})'),
        );
    }
  }

  /// الحجم اللي هيتنزّل فعلًا، وعدد الأجزاء لو الكتاب أكتر من جزء.
  String get _sizeLine {
    final String size = formatBytes(book.totalBytes);
    if (book.volumes <= 1) return 'حجمه $size';
    return 'حجمه $size في ${arabicNumber(book.volumes)} جزء';
  }

  /// طلب تنزيل. لو الاتصال مش واي فاي، مفيش تنزيل غير بعد ما المستخدم يوافق
  /// على البيانات بنفسه، والحجم بيتقال قبل ما يوافق.
  Future<void> _startDownload(BuildContext context) async {
    final DownloadStart start = await store.requestDownload(book);
    if (start != DownloadStart.needsWifi || !context.mounted) return;

    final bool? onMobileData = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('الكتاب محتاج واي فاي'),
        content: Text(
          '«${book.title}» $_sizeLine. التنزيل على بيانات الموبايل بياخد من باقة النت بتاعتك.',
          style: const TextStyle(height: 1.8),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('استنى الواي فاي'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('نزّل على البيانات', style: TextStyle(color: RedaColors.gold)),
          ),
        ],
      ),
    );
    if (!context.mounted) return;
    if (onMobileData ?? false) {
      await store.downloadOnMobileData(book);
    } else {
      store.declineDownload(book);
    }
  }

  Future<void> _confirmRemove(BuildContext context) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('حذف الكتاب؟'),
        content: Text(
          'هنمسح نسخة «${book.title}» من الجهاز (${formatBytes(book.totalBytes)}). '
          'العلامات وآخر مكان وقفت عنده بيتشالوا معاها. تقدر تنزّله تاني في أي وقت.',
          style: const TextStyle(height: 1.8),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('رجوع'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('امسح', style: TextStyle(color: RedaColors.danger)),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      await store.removeBook(book);
    }
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: RedaColors.bgDeep.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: RedaColors.green.withValues(alpha: 0.3)),
      ),
      child: Text(label, style: const TextStyle(color: RedaColors.muted, fontSize: 11)),
    );
  }
}

/// إقرار المصدر والرخصة: شرط من شروط ترخيص النصوص، ومعلومة للمستخدم.
class _LicenceCard extends StatelessWidget {
  const _LicenceCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: RedaColors.cardAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: RedaColors.gold.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const <Widget>[
          Text(
            'المصدر والرخصة',
            style: TextStyle(
              color: RedaColors.gold,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 8),
          Text(
            LibraryCatalogue.licenceNote,
            style: TextStyle(color: RedaColors.muted, fontSize: 11, height: 1.9),
          ),
          SizedBox(height: 8),
          Text(
            LibraryCatalogue.shareAlikeNote,
            style: TextStyle(color: RedaColors.muted, fontSize: 11, height: 1.9),
          ),
          SizedBox(height: 8),
          Text(
            'النصوص من مدونة OpenITI النصية (openiti.org)، والنسبة لمؤلفيها الأصليين.',
            style: TextStyle(color: RedaColors.muted, fontSize: 11, height: 1.9),
          ),
        ],
      ),
    );
  }
}

/// يستخدمه اختبار الواجهة عشان يتأكد إن القارئ بيفتح.
Future<void> openBookForTest(BuildContext context, LibraryStore store, LibraryBook book) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => BookReaderScreen(store: store, book: book),
    ),
  );
}

/// مكان الفهرس اللي بيتفتح من القارئ.
List<({int index, BookChapter chapter})> chapterEntries(BookVolume volume) {
  final List<({int index, BookChapter chapter})> entries =
      <({int index, BookChapter chapter})>[];
  for (int i = 0; i < volume.chapters.length; i++) {
    entries.add((index: i, chapter: volume.chapters[i]));
  }
  return entries;
}

/// مدخل المكتبة من شاشة «المزيد»: بيجهّز المخزن (ملفات + تفضيلات) مرة واحدة.
///
/// لو التخزين المحلي مش متاح لأي سبب، بنقول الحقيقة بدل ما نعرض مكتبة فاضية.
class LibraryEntry extends StatefulWidget {
  const LibraryEntry({super.key, this.store});

  /// الاختبارات بتبعت مخزن جاهز، والتطبيق بيجهّز واحد بنفسه.
  final LibraryStore? store;

  @override
  State<LibraryEntry> createState() => _LibraryEntryState();
}

class _LibraryEntryState extends State<LibraryEntry> {
  LibraryStore? _store;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (widget.store != null) {
      _store = widget.store;
    } else {
      unawaited(_prepare());
    }
  }

  Future<void> _prepare() async {
    try {
      final Directory root = await getApplicationSupportDirectory();
      final Directory libraryRoot = Directory('${root.path}/library');
      await libraryRoot.create(recursive: true);
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _store = LibraryStore(
          repository: LibraryLocalStore(root: libraryRoot, prefs: prefs),
          prefs: prefs,
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final LibraryStore? store = _store;
    if (store != null) return LibraryHomeScreen(store: store);
    return RedaPage(
      title: 'المكتبة الإسلامية',
      subtitle: 'كتب كاملة للقراءة بدون إنترنت',
      child: Center(
        child: _failed
            ? const Padding(
                padding: EdgeInsets.symmetric(horizontal: 30),
                child: Text(
                  'تخزين الكتب على الجهاز مش متاح دلوقتي، فمفيش تنزيل.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: RedaColors.muted, height: 1.9),
                ),
              )
            : const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: RedaColors.gold,
                ),
              ),
      ),
    );
  }
}
