/// مصدر محتوى المكتبة: منين بنجيب الملفات وإزاي بنحفظها على الجهاز.
///
/// نص الكتب مش جوه الـAPK. كل كتاب بيتنزّل مرة واحدة بطلب من المستخدم بعد ما
/// يشوف حجمه، وبعد كده بيتقرأ من الجهاز بدون إنترنت.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'library_catalogue.dart';
import 'library_models.dart';

/// خطأ في المكتبة برسالة عربية تتعرض للمستخدم زي ما هي.
class LibraryException implements Exception {
  const LibraryException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// دالة تنزيل، بتاعة الاختبارات تحل محلها.
typedef LibraryFetcher = Future<List<int>> Function(
  Uri uri, {
  void Function(int received, int? total)? onProgress,
});

/// العقد اللي شاشات المكتبة بتتعامل معاه.
abstract class LibraryRepository {
  /// فهرس الكتب. بيرجع المحفوظ لو الشبكة وقعت.
  Future<LibraryManifest> loadManifest({bool refresh = false});

  /// هل الكتاب كامل على الجهاز.
  bool isDownloaded(String bookId);

  /// المساحة اللي الكتاب واخدها على الجهاز.
  int downloadedBytes(String bookId);

  /// جزء واحد. بيرمي [LibraryException] لو مش منزّل.
  Future<BookVolume> loadVolume(String bookId, int volume);

  /// كل أجزاء الكتاب بالترتيب. مستخدمة في البحث جوه الكتاب.
  Future<List<BookVolume>> loadBook(String bookId);

  /// تنزيل كتاب كامل. بيرمي [LibraryException] لو حصل خطأ.
  Future<void> download(
    LibraryBook book, {
    void Function(int done, int total)? onProgress,
  });

  /// حذف نسخة الكتاب من الجهاز.
  Future<void> remove(String bookId);
}

/// تنفيذ حقيقي: HTTP للتنزيل، وملفات على الجهاز، وفهرس محفوظ في التفضيلات.
class LibraryLocalStore implements LibraryRepository {
  LibraryLocalStore({
    required this.root,
    required this.prefs,
    this.baseUrl = LibraryCatalogue.baseUrl,
    LibraryFetcher? fetcher,
  }) : _fetcher = fetcher ?? _httpFetch;

  /// مجلد المكتبة على الجهاز.
  final Directory root;
  final SharedPreferences prefs;
  final String baseUrl;
  final LibraryFetcher _fetcher;

  static const String _manifestKey = 'library.manifest.v1';

  static Future<List<int>> _httpFetch(
    Uri uri, {
    void Function(int received, int? total)? onProgress,
  }) async {
    final http.Client client = http.Client();
    try {
      final http.StreamedResponse response =
          await client.send(http.Request('GET', uri));
      if (response.statusCode != 200) {
        throw LibraryException('السيرفر رجّع ${response.statusCode}. جرّب تاني بعد شوية.');
      }
      final int? total = response.contentLength;
      final List<int> bytes = <int>[];
      await for (final List<int> chunk in response.stream) {
        bytes.addAll(chunk);
        onProgress?.call(bytes.length, total);
      }
      return bytes;
    } on SocketException {
      throw const LibraryException('مفيش اتصال بالإنترنت. الكتاب محتاج نت مرة واحدة بس وقت التنزيل.');
    } finally {
      client.close();
    }
  }

  Directory _bookDir(String bookId) => Directory('${root.path}/$bookId');

  File _volumeFile(String bookId, String name) => File('${root.path}/$bookId/$name');

  @override
  bool isDownloaded(String bookId) {
    final File marker = File('${_bookDir(bookId).path}/.complete');
    return marker.existsSync();
  }

  @override
  int downloadedBytes(String bookId) {
    final Directory dir = _bookDir(bookId);
    if (!dir.existsSync()) return 0;
    int total = 0;
    for (final FileSystemEntity entity in dir.listSync()) {
      if (entity is File) total += entity.lengthSync();
    }
    return total;
  }

  @override
  Future<LibraryManifest> loadManifest({bool refresh = false}) async {
    if (!refresh) {
      final String? cached = prefs.getString(_manifestKey);
      if (cached != null) {
        final LibraryManifest? manifest =
            LibraryManifest.fromJson(jsonDecode(cached));
        if (manifest != null) return manifest;
      }
    }
    final Uri uri = Uri.parse('$baseUrl/library-index.json');
    final List<int> bytes = await _fetcher(uri);
    final String body = utf8.decode(bytes);
    final LibraryManifest? manifest =
        LibraryManifest.fromJson(jsonDecode(body));
    if (manifest == null) {
      throw const LibraryException('فهرس المكتبة اللي وصل مش سليم.');
    }
    await prefs.setString(_manifestKey, body);
    return manifest;
  }

  @override
  Future<BookVolume> loadVolume(String bookId, int volume) async {
    final File file = _volumeFile(bookId, 'v${volume.toString().padLeft(2, '0')}.json');
    if (!file.existsSync()) {
      throw const LibraryException('الجزء ده مش منزّل على الجهاز.');
    }
    final BookVolume? parsed =
        BookVolume.fromJson(jsonDecode(await file.readAsString()));
    if (parsed == null) {
      throw const LibraryException('ملف الجزء تالف. امسح الكتاب ونزّله تاني.');
    }
    return parsed;
  }

  @override
  Future<List<BookVolume>> loadBook(String bookId) async {
    final Directory dir = _bookDir(bookId);
    if (!dir.existsSync()) return <BookVolume>[];
    final List<File> files = dir
        .listSync()
        .whereType<File>()
        .where((File file) => file.path.endsWith('.json'))
        .toList()
      ..sort((File a, File b) => a.path.compareTo(b.path));
    final List<BookVolume> volumes = <BookVolume>[];
    for (final File file in files) {
      final BookVolume? parsed =
          BookVolume.fromJson(jsonDecode(await file.readAsString()));
      if (parsed != null) volumes.add(parsed);
    }
    return volumes;
  }

  @override
  Future<void> download(
    LibraryBook book, {
    void Function(int done, int total)? onProgress,
  }) async {
    final Directory dir = _bookDir(book.id);
    await dir.create(recursive: true);
    final int total = book.totalBytes;
    int done = 0;
    try {
      for (final LibraryVolumeFile file in book.files) {
        final Uri uri = Uri.parse('$baseUrl/${book.id}/${file.name}');
        final List<int> bytes = await _fetcher(uri);
        if (bytes.length != file.bytes) {
          throw LibraryException(
            'ملف الجزء ${file.volume} ناقص: ${bytes.length} بايت بدل ${file.bytes}.',
          );
        }
        if (file.sha256.isNotEmpty) {
          final String digest = sha256.convert(bytes).toString();
          if (digest != file.sha256) {
            throw LibraryException('ملف الجزء ${file.volume} وصل تالف. جرّب التنزيل تاني.');
          }
        }
        await _volumeFile(book.id, file.name).writeAsBytes(bytes, flush: true);
        done += bytes.length;
        onProgress?.call(done, total);
      }
      // علامة إن الكتاب كامل. مش بنكتبها غير لما كل الأجزاء تخلص.
      await File('${dir.path}/.complete').writeAsString(
        jsonEncode(<String, dynamic>{
          'bytes': done,
          'at': DateTime.now().toUtc().toIso8601String(),
        }),
      );
    } catch (_) {
      // تنزيل ناقص مايتسابش على الجهاز كإنه كتاب جاهز.
      final File marker = File('${dir.path}/.complete');
      if (marker.existsSync()) await marker.delete();
      rethrow;
    }
  }

  @override
  Future<void> remove(String bookId) async {
    final Directory dir = _bookDir(bookId);
    if (dir.existsSync()) await dir.delete(recursive: true);
  }
}
