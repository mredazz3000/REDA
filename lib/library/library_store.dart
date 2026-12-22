/// حالة المكتبة: الفهرس، التنزيلات، العلامات، وآخر مكان وقف عنده المستخدم.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'library_catalogue.dart';
import 'library_connection.dart';
import 'library_models.dart';
import 'library_repository.dart';

/// حالة كتاب على الجهاز.
enum BookAvailability {
  /// لسه ما عرفناش (الفهرس لسه بيحمّل).
  unknown,

  /// مش منزّل.
  notDownloaded,

  /// بينزل دلوقتي.
  downloading,

  /// منزّل وجاهز للقراءة بدون إنترنت.
  ready,

  /// التنزيل فشل.
  failed,
}

/// نتيجة طلب تنزيل جاي من الواجهة.
enum DownloadStart {
  /// التنزيل بدأ.
  started,

  /// محتاج واي فاي: مفيش تنزيل لحد ما المستخدم يوافق على البيانات بنفسه.
  needsWifi,

  /// فيه تنزيل شغال للكتاب ده بالفعل.
  busy,
}

/// مستودع حالة المكتبة، بيستخدمه الواجهة كلها.
class LibraryStore extends ChangeNotifier {
  LibraryStore({
    required this.repository,
    required this.prefs,
    LibraryConnectionProbe? connection,
    DateTime Function()? clock,
  })  : _connection = connection ?? const DeviceConnectionProbe(),
        _clock = clock ?? DateTime.now {
    _fontSize = prefs.getDouble(_fontKey) ?? LibraryCatalogue.defaultFontSize;
    _loadBookmarks();
    _loadPositions();
    _refreshAvailability();
  }

  final LibraryRepository repository;
  final SharedPreferences prefs;
  final DateTime Function() _clock;

  /// اللي بنسأله قبل أي تنزيل: واي فاي، بيانات موبايل، ولا مفيش نت.
  final LibraryConnectionProbe _connection;

  static const String _fontKey = 'library.fontSize.v1';
  static const String _bookmarksKey = 'library.bookmarks.v1';
  static const String _positionsKey = 'library.positions.v1';

  LibraryManifest? _manifest;
  bool _loading = false;
  String? _loadError;
  final Map<String, BookAvailability> _availability = <String, BookAvailability>{};
  final Map<String, int> _progressDone = <String, int>{};
  final Map<String, int> _progressTotal = <String, int>{};
  final Map<String, String> _errors = <String, String>{};
  final Map<String, String> _notices = <String, String>{};
  final List<Bookmark> _bookmarks = <Bookmark>[];
  final Map<String, ReadingPosition> _positions = <String, ReadingPosition>{};
  double _fontSize = LibraryCatalogue.defaultFontSize;

  LibraryManifest? get manifest => _manifest;
  bool get loading => _loading;
  String? get loadError => _loadError;
  List<Bookmark> get bookmarks => List<Bookmark>.unmodifiable(_bookmarks);
  double get fontSize => _fontSize;

  /// بيحمّل الفهرس. لو الشبكة وقعت والفهرس محفوظ من قبل، بيكمّل بيه.
  Future<void> load({bool refresh = false}) async {
    _loading = true;
    _loadError = null;
    notifyListeners();
    try {
      _manifest = await repository.loadManifest(refresh: refresh);
      _refreshAvailability();
    } on LibraryException catch (error) {
      _loadError = error.message;
    } catch (_) {
      _loadError = 'مش عارفين نحمّل فهرس المكتبة دلوقتي.';
    }
    _loading = false;
    notifyListeners();
  }

  void _refreshAvailability() {
    final LibraryManifest? manifest = _manifest;
    if (manifest == null) return;
    for (final LibraryBook book in manifest.books) {
      if (_availability[book.id] == BookAvailability.downloading) continue;
      _availability[book.id] = repository.isDownloaded(book.id)
          ? BookAvailability.ready
          : BookAvailability.notDownloaded;
    }
  }

  BookAvailability availabilityOf(String bookId) =>
      _availability[bookId] ?? BookAvailability.unknown;

  /// هل فيه تنزيل شغال للكتاب ده دلوقتي.
  bool isDownloading(String bookId) =>
      _availability[bookId] == BookAvailability.downloading;

  /// تقدّم التنزيل من ٠ لـ١.
  double progressOf(String bookId) {
    final int total = _progressTotal[bookId] ?? 0;
    if (total <= 0) return 0;
    return ((_progressDone[bookId] ?? 0) / total).clamp(0, 1).toDouble();
  }

  String? errorOf(String bookId) => _errors[bookId];

  /// رسالة عادية (مش خطأ أحمر) عن آخر محاولة تنزيل، زي «مفيش تنزيل، محتاج واي فاي».
  String? noticeOf(String bookId) => _notices[bookId];

  /// طلب تنزيل جاي من الواجهة: بيسأل عن نوع الاتصال الأول.
  ///
  /// لو الاتصال مش واي فاي بيرجع [DownloadStart.needsWifi] من غير ما يبدأ أي
  /// تنزيل، والواجهة بتسأل المستخدم ساعتها. مفيش تنزيل على بيانات الموبايل غير
  /// بـ[downloadOnMobileData]، وده بيتنادى بعد موافقة صريحة.
  Future<DownloadStart> requestDownload(LibraryBook book) async {
    if (_availability[book.id] == BookAvailability.downloading) {
      return DownloadStart.busy;
    }
    final LibraryConnection connection = await _connection.check();
    if (connection != LibraryConnection.wifi) return DownloadStart.needsWifi;
    // السؤال حصل حالاً، فالتنزيل بيكمّل من غير ما يسأل تاني.
    unawaited(downloadBook(book, allowMobileData: true));
    return DownloadStart.started;
  }

  /// تنزيل على بيانات الموبايل، بعد ما المستخدم وافق عليه بنفسه.
  Future<void> downloadOnMobileData(LibraryBook book) {
    return downloadBook(book, allowMobileData: true);
  }

  /// المستخدم رفض التنزيل على البيانات: مفيش تنزيل، والكتاب بيفضل مش منزّل.
  void declineDownload(LibraryBook book) {
    _availability[book.id] = BookAvailability.notDownloaded;
    _progressDone[book.id] = 0;
    _progressTotal[book.id] = 0;
    _notices[book.id] = 'مفيش تنزيل. الكتاب محتاج واي فاي، أو موافقة منك على التنزيل بالبيانات.';
    notifyListeners();
  }

  /// بينزّل كتاب كامل.
  ///
  /// الحماية مش في الواجهة بس: أي تنزيل من غير [allowMobileData] بيتأكد إن
  /// الاتصال واي فاي، ولو مش كده مفيش تنزيل خالص.
  Future<void> downloadBook(LibraryBook book, {bool allowMobileData = false}) async {
    if (_availability[book.id] == BookAvailability.downloading) return;
    if (!allowMobileData) {
      final LibraryConnection connection = await _connection.check();
      if (connection != LibraryConnection.wifi) {
        _notices[book.id] = _connectionMessage(connection);
        notifyListeners();
        return;
      }
    }
    await _download(book);
  }

  /// سبب إن مفيش تنزيل دلوقتي، حسب نوع الاتصال.
  String _connectionMessage(LibraryConnection connection) {
    switch (connection) {
      case LibraryConnection.mobile:
        return 'التنزيل على بيانات الموبايل مش بيبدأ من غير موافقتك.';
      case LibraryConnection.none:
        return 'مفيش اتصال بالإنترنت دلوقتي. الكتاب محتاج نت مرة واحدة وقت التنزيل.';
      case LibraryConnection.unknown:
        return 'مش عارفين نوع الاتصال، فمش بننزّل من غير واي فاي.';
      case LibraryConnection.wifi:
        return '';
    }
  }

  Future<void> _download(LibraryBook book) async {
    if (_availability[book.id] == BookAvailability.downloading) return;
    _availability[book.id] = BookAvailability.downloading;
    _progressDone[book.id] = 0;
    _progressTotal[book.id] = book.totalBytes;
    _errors.remove(book.id);
    _notices.remove(book.id);
    notifyListeners();
    try {
      await repository.download(
        book,
        onProgress: (int done, int total) {
          _progressDone[book.id] = done;
          if (total > 0) _progressTotal[book.id] = total;
          notifyListeners();
        },
      );
      _availability[book.id] = BookAvailability.ready;
    } on LibraryException catch (error) {
      _availability[book.id] = BookAvailability.failed;
      _errors[book.id] = error.message;
    } catch (_) {
      _availability[book.id] = BookAvailability.failed;
      _errors[book.id] = 'التنزيل وقف في النص. جرّب تاني.';
    }
    notifyListeners();
  }

  /// بيحذف نسخة الكتاب من الجهاز، والعلامات وآخر مكان وقف بتتشال معاه.
  Future<void> removeBook(LibraryBook book) async {
    await repository.remove(book.id);
    _availability[book.id] = BookAvailability.notDownloaded;
    _progressDone[book.id] = 0;
    _progressTotal[book.id] = 0;
    _notices.remove(book.id);
    _errors.remove(book.id);
    _bookmarks.removeWhere((Bookmark mark) => mark.bookId == book.id);
    _positions.remove(book.id);
    await _saveBookmarks();
    await _savePositions();
    notifyListeners();
  }

  /// آخر مكان وقف عنده المستخدم في الكتاب.
  ReadingPosition? positionOf(String bookId) => _positions[bookId];

  /// بيحفظ مكان الوقوف. بيتنادى مع كل تغيير فصل، مش مع كل حركة تمرير.
  Future<void> savePosition({
    required String bookId,
    required int volume,
    required int chapterIndex,
  }) async {
    final ReadingPosition? current = _positions[bookId];
    if (current != null &&
        current.volume == volume &&
        current.chapterIndex == chapterIndex) {
      return;
    }
    _positions[bookId] = ReadingPosition(
      bookId: bookId,
      volume: volume,
      chapterIndex: chapterIndex,
      updatedAtMs: _clock().millisecondsSinceEpoch,
    );
    await _savePositions();
    notifyListeners();
  }

  bool isBookmarked(String bookId, int volume, int chapterIndex) {
    return _bookmarks.any(
      (Bookmark mark) =>
          mark.bookId == bookId &&
          mark.volume == volume &&
          mark.chapterIndex == chapterIndex,
    );
  }

  /// بيضيف علامة أو بيشيلها، وبيرجّع الحالة الجديدة.
  Future<bool> toggleBookmark({
    required String bookId,
    required String bookTitle,
    required int volume,
    required int chapterIndex,
    required String chapterTitle,
    required String snippet,
  }) async {
    final bool exists = isBookmarked(bookId, volume, chapterIndex);
    if (exists) {
      _bookmarks.removeWhere(
        (Bookmark mark) =>
            mark.bookId == bookId &&
            mark.volume == volume &&
            mark.chapterIndex == chapterIndex,
      );
    } else {
      _bookmarks.insert(
        0,
        Bookmark(
          bookId: bookId,
          volume: volume,
          chapterIndex: chapterIndex,
          chapterTitle: chapterTitle,
          bookTitle: bookTitle,
          snippet: snippet,
          createdAtMs: _clock().millisecondsSinceEpoch,
        ),
      );
    }
    await _saveBookmarks();
    notifyListeners();
    return !exists;
  }

  Future<void> removeBookmark(Bookmark bookmark) async {
    _bookmarks.removeWhere((Bookmark mark) => mark.key == bookmark.key);
    await _saveBookmarks();
    notifyListeners();
  }

  List<Bookmark> bookmarksFor(String bookId) => _bookmarks
      .where((Bookmark mark) => mark.bookId == bookId)
      .toList(growable: false);

  /// حجم الخط في القارئ.
  Future<void> setFontSize(double size) async {
    _fontSize = size.clamp(
      LibraryCatalogue.minFontSize,
      LibraryCatalogue.maxFontSize,
    );
    await prefs.setDouble(_fontKey, _fontSize);
    notifyListeners();
  }

  void _loadBookmarks() {
    final String? raw = prefs.getString(_bookmarksKey);
    if (raw == null) return;
    final Object? decoded = jsonDecode(raw);
    if (decoded is! List) return;
    _bookmarks
      ..clear()
      ..addAll(
        decoded
            .map(Bookmark.fromJson)
            .whereType<Bookmark>(),
      );
  }

  void _loadPositions() {
    final String? raw = prefs.getString(_positionsKey);
    if (raw == null) return;
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map) return;
    for (final Object? value in decoded.values) {
      final ReadingPosition? position = ReadingPosition.fromJson(value);
      if (position != null) _positions[position.bookId] = position;
    }
  }

  Future<void> _saveBookmarks() async {
    await prefs.setString(
      _bookmarksKey,
      jsonEncode(_bookmarks.map((Bookmark mark) => mark.toJson()).toList()),
    );
  }

  Future<void> _savePositions() async {
    await prefs.setString(
      _positionsKey,
      jsonEncode(
        _positions.map(
          (String key, ReadingPosition value) =>
              MapEntry<String, Object?>(key, value.toJson()),
        ),
      ),
    );
  }
}
