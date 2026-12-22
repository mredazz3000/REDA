import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// موضع في المصحف: سورة ورقم آية.
@immutable
class QuranPosition {
  const QuranPosition(this.surah, this.ayah);

  final int surah;
  final int ayah;

  String get key => '$surah:$ayah';

  static QuranPosition? parse(String? raw) {
    if (raw == null) return null;
    final List<String> parts = raw.split(':');
    if (parts.length != 2) return null;
    final int? surah = int.tryParse(parts[0]);
    final int? ayah = int.tryParse(parts[1]);
    if (surah == null || ayah == null) return null;
    return QuranPosition(surah, ayah);
  }

  @override
  bool operator ==(Object other) =>
      other is QuranPosition && other.surah == surah && other.ayah == ayah;

  @override
  int get hashCode => Object.hash(surah, ayah);

  @override
  String toString() => key;
}

/// حالة القارئ المحفوظة على الجهاز: العلامات، آخر موضع قراءة، وحجم الخط.
///
/// كلها في SharedPreferences، فبتفضل موجودة بعد قفل التطبيق وبعد التحديث.
class QuranStore extends ChangeNotifier {
  QuranStore(this._prefs) {
    _readFromPrefs();
  }

  static const String _bookmarksKey = 'quran.bookmarks';
  static const String _lastReadKey = 'quran.lastRead';
  static const String _fontSizeKey = 'quran.fontSize';
  static const String _reciterKey = 'quran.reciter';

  /// بصمات العلامات: وقت آخر تغيير على كل علامة، عشان المزامنة تعرف
  /// الأحدث. مفاتيحها زي مفاتيح العلامات «سورة:آية».
  static const String _stampsKey = 'sync.quran.stamps';

  /// وقت آخر قراءة، عشان المزامنة تاخد الأحدث.
  static const String _lastReadAtKey = 'sync.quran.lastReadAt';

  static const double minFontSize = 18;
  static const double maxFontSize = 44;
  static const double defaultFontSize = 26;

  static QuranStore? _cached;

  static Future<QuranStore> instance() async {
    final QuranStore? cached = _cached;
    if (cached != null) return cached;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return _cached ??= QuranStore(prefs);
  }

  /// للاختبارات فقط: بيمسح النسخة المحفوظة في الذاكرة.
  @visibleForTesting
  static void resetForTest() {
    _cached = null;
  }

  final SharedPreferences _prefs;

  final List<QuranPosition> _bookmarks = <QuranPosition>[];
  final Map<String, int> _bookmarkStamps = <String, int>{};
  QuranPosition? _lastRead;
  double _fontSize = defaultFontSize;
  String? _reciterCode;

  List<QuranPosition> get bookmarks => List<QuranPosition>.unmodifiable(_bookmarks);
  QuranPosition? get lastRead => _lastRead;
  double get fontSize => _fontSize;

  /// معرّف تلاوة القارئ اللي اختاره المستخدم، أو null لو لسه ما اختارش.
  String? get reciterCode => _reciterCode;

  bool isBookmarked(int surah, int ayah) =>
      _bookmarks.any((QuranPosition p) => p.surah == surah && p.ayah == ayah);

  void _readFromPrefs() {
    final List<String> raw = _prefs.getStringList(_bookmarksKey) ?? const <String>[];
    _bookmarks
      ..clear()
      ..addAll(raw.map(QuranPosition.parse).whereType<QuranPosition>());
    _lastRead = QuranPosition.parse(_prefs.getString(_lastReadKey));
    _bookmarkStamps.clear();
    final String? rawStamps = _prefs.getString(_stampsKey);
    if (rawStamps != null && rawStamps.isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(rawStamps);
        if (decoded is Map) {
          decoded.forEach((Object? key, Object? value) {
            if (value is num) _bookmarkStamps[key.toString()] = value.toInt();
          });
        }
      } catch (_) {
        // بصمات تالفة: بنتجاهلها، والمزامنة بتتعامل مع الغياب كـ«أقدم».
      }
    }
    final double? size = _prefs.getDouble(_fontSizeKey);
    if (size != null) _fontSize = size.clamp(minFontSize, maxFontSize);
    _reciterCode = _prefs.getString(_reciterKey);
  }

  Future<void> setFontSize(double value) async {
    final double next = value.clamp(minFontSize, maxFontSize);
    if (next == _fontSize) return;
    _fontSize = next;
    notifyListeners();
    await _prefs.setDouble(_fontSizeKey, next);
  }

  /// يحفظ القارئ المختار، فالتلاوة تفضل هي هي بعد قفل التطبيق.
  Future<void> setReciterCode(String code) async {
    if (code == _reciterCode) return;
    _reciterCode = code;
    notifyListeners();
    await _prefs.setString(_reciterKey, code);
  }

  Future<void> increaseFontSize([double step = 2]) => setFontSize(_fontSize + step);

  Future<void> decreaseFontSize([double step = 2]) => setFontSize(_fontSize - step);

  Future<void> setLastRead(int surah, int ayah) async {
    final QuranPosition position = QuranPosition(surah, ayah);
    if (_lastRead == position) return;
    _lastRead = position;
    notifyListeners();
    await _prefs.setString(_lastReadKey, position.key);
    await _prefs.setInt(_lastReadAtKey, DateTime.now().millisecondsSinceEpoch);
  }

  Future<bool> toggleBookmark(int surah, int ayah) async {
    final QuranPosition position = QuranPosition(surah, ayah);
    final bool wasBookmarked = _bookmarks.contains(position);
    if (wasBookmarked) {
      _bookmarks.remove(position);
    } else {
      _bookmarks.add(position);
    }
    _bookmarkStamps[position.key] = DateTime.now().millisecondsSinceEpoch;
    notifyListeners();
    await _prefs.setStringList(
      _bookmarksKey,
      _bookmarks.map((QuranPosition p) => p.key).toList(growable: false),
    );
    await _prefs.setString(_stampsKey, jsonEncode(_bookmarkStamps));
    return !wasBookmarked;
  }
}
