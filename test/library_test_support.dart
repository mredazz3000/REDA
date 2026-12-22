import 'dart:convert';
import 'dart:io';

import 'package:reda/library/library_connection.dart';
import 'package:reda/library/library_models.dart';
import 'package:reda/library/library_repository.dart';

/// بيقرا المخرجات اللي خط الإنتاج (tool/library_build.py) طلعها من نص تجريبي.
///
/// الاختبار ده بيثبت إن شكل الـJSON اللي بايثون بيكتبه هو نفسه اللي دارت بتقراه،
/// وإن أي تغيير في خط الإنتاج من غير تغيير القارئ بيفشل هنا.
class SamplePipelineOutput {
  SamplePipelineOutput._(this.manifest, this.volumes);

  final LibraryManifest manifest;
  final Map<int, BookVolume> volumes;

  static const String _root = 'test/fixtures/sample';

  static SamplePipelineOutput read() {
    final File manifestFile = File('$_root/library-index.json');
    if (!manifestFile.existsSync()) {
      throw StateError(
        'مخرجات خط الإنتاج مش موجودة. شغّل: '
        'python3 tool/library_build.py --sources tool/fixtures/sample_sources.json '
        '--out test/fixtures/sample',
      );
    }
    final LibraryManifest? manifest = LibraryManifest.fromJson(
      jsonDecode(manifestFile.readAsStringSync()),
    );
    if (manifest == null) throw StateError('manifest خط الإنتاج مش مقروء');
    final Map<int, BookVolume> volumes = <int, BookVolume>{};
    for (final LibraryVolumeFile file in manifest.books.first.files) {
      final String body = File('$_root/${file.name}').readAsStringSync();
      final BookVolume? volume = BookVolume.fromJson(jsonDecode(body));
      if (volume == null) throw StateError('جزء ${file.name} مش مقروء');
      volumes[volume.volume] = volume;
    }
    return SamplePipelineOutput._(manifest, volumes);
  }
}

/// مستودع وهمي: بيحاكي التنزيل والحذف من غير شبكة ولا ملفات.
class FakeLibraryRepository implements LibraryRepository {
  FakeLibraryRepository({
    required this.manifest,
    required this.volumes,
    this.failWith,
  });

  final LibraryManifest manifest;
  final Map<String, Map<int, BookVolume>> volumes;

  /// لو مش null، التنزيل بيفشل بالرسالة دي.
  final String? failWith;

  final Set<String> downloaded = <String>{};
  int manifestCalls = 0;

  @override
  Future<LibraryManifest> loadManifest({bool refresh = false}) async {
    manifestCalls++;
    return manifest;
  }

  @override
  bool isDownloaded(String bookId) => downloaded.contains(bookId);

  @override
  int downloadedBytes(String bookId) {
    if (!downloaded.contains(bookId)) return 0;
    final LibraryBook? book = manifest.book(bookId);
    return book?.totalBytes ?? 0;
  }

  @override
  Future<BookVolume> loadVolume(String bookId, int volume) async {
    final BookVolume? found = volumes[bookId]?[volume];
    if (found == null) {
      throw const LibraryException('الجزء ده مش منزّل على الجهاز.');
    }
    return found;
  }

  @override
  Future<List<BookVolume>> loadBook(String bookId) async {
    final Map<int, BookVolume>? book = volumes[bookId];
    if (book == null) return <BookVolume>[];
    final List<int> order = book.keys.toList()..sort();
    return <BookVolume>[for (final int volume in order) book[volume]!];
  }

  @override
  Future<void> download(
    LibraryBook book, {
    void Function(int done, int total)? onProgress,
  }) async {
    final String? failure = failWith;
    if (failure != null) throw LibraryException(failure);
    onProgress?.call(book.totalBytes ~/ 2, book.totalBytes);
    onProgress?.call(book.totalBytes, book.totalBytes);
    downloaded.add(book.id);
  }

  @override
  Future<void> remove(String bookId) async {
    downloaded.remove(bookId);
  }
}

/// أجزاء وهمية مطابقة لشكل المخرجات الحقيقية.
Map<String, Map<int, BookVolume>> fakeVolumes(String bookId) {
  return <String, Map<int, BookVolume>>{
    bookId: <int, BookVolume>{
      1: BookVolume(
        bookId: bookId,
        volume: 1,
        chapters: <BookChapter>[
          const BookChapter(
            level: 1,
            title: 'باب أول',
            paragraphs: <String>['الحمد لله رب العالمين', 'فقرة فيها كلمة البحث'],
            page: 3,
          ),
          const BookChapter(
            level: 2,
            title: 'فصل فرعي',
            paragraphs: <String>['نص الفصل الفرعي'],
            page: 9,
          ),
        ],
      ),
      2: BookVolume(
        bookId: bookId,
        volume: 2,
        chapters: <BookChapter>[
          const BookChapter(
            level: 1,
            title: 'باب تاني',
            paragraphs: <String>['أول فقرة في الجزء التاني'],
            page: 1,
          ),
        ],
      ),
    },
  };
}

/// اتصال وهمي: بيرد بالحالة اللي الاختبار عايزها، وبيسجّل كل سؤال.
class FakeConnectionProbe implements LibraryConnectionProbe {
  FakeConnectionProbe(this.kind);

  /// الحالة اللي بيرد بيها دلوقتي. الاختبار يقدر يغيّرها في النص.
  LibraryConnection kind;

  /// عدد المرات اللي المكتبة سألت فيها عن الاتصال.
  int checks = 0;

  @override
  Future<LibraryConnection> check() async {
    checks++;
    return kind;
  }
}
