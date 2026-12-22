import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../prayer/prayer_location.dart';

/// App settings and selected prayer location persisted on this device.
class SettingsStore extends ChangeNotifier {
  SettingsStore(this._prefs) : _prayerLocation = _readPrayerLocation(_prefs);

  static const String _showGuideKey = 'settings.showGuide';
  static const String _prayerLocationKey = 'settings.prayerLocation.v1';
  static const String _adhanEnabledKey = 'settings.adhanEnabled';
  static const String _adhanRingThroughSilentKey = 'settings.adhanRingThroughSilent';
  static const String _adhanVoiceKey = 'settings.adhanVoice.v1';
  static const String _adhanFajrVoiceKey = 'settings.adhanFajrVoice.v1';

  final SharedPreferences _prefs;
  PrayerLocation _prayerLocation;

  bool get showGuide => _prefs.getBool(_showGuideKey) ?? true;
  PrayerLocation get prayerLocation => _prayerLocation;

  /// أذان الصلوات الخمس متفعّل.
  bool get adhanEnabled => _prefs.getBool(_adhanEnabledKey) ?? false;

  /// الأذان يرن حتى لو الموبايل صامت أو على وضع عدم الإزعاج.
  bool get adhanRingThroughSilent =>
      _prefs.getBool(_adhanRingThroughSilentKey) ?? false;

  /// معرّف صوت الأذان اللي المستخدم اختاره (شوف adhan_voices.dart).
  String get adhanVoiceId => _prefs.getString(_adhanVoiceKey) ?? 'aaqib';

  /// الفجر له أذان مختلف فيه «الصلاة خير من النوم».
  bool get adhanFajrVoice => _prefs.getBool(_adhanFajrVoiceKey) ?? true;

  Future<void> setAdhanEnabled(bool value) async {
    await _prefs.setBool(_adhanEnabledKey, value);
    notifyListeners();
  }

  Future<void> setAdhanRingThroughSilent(bool value) async {
    await _prefs.setBool(_adhanRingThroughSilentKey, value);
    notifyListeners();
  }

  Future<void> setAdhanVoiceId(String value) async {
    await _prefs.setString(_adhanVoiceKey, value);
    notifyListeners();
  }

  Future<void> setAdhanFajrVoice(bool value) async {
    await _prefs.setBool(_adhanFajrVoiceKey, value);
    notifyListeners();
  }

  Future<void> setShowGuide(bool value) async {
    await _prefs.setBool(_showGuideKey, value);
    notifyListeners();
  }

  Future<void> setPrayerLocation(PrayerLocation value) async {
    _prayerLocation = value;
    await _prefs.setString(_prayerLocationKey, jsonEncode(value.toJson()));
    notifyListeners();
  }

  /// Persist a fresh fix without treating it as a user selection change.
  Future<void> saveResolvedDeviceLocation(PrayerLocation value) async {
    if (!value.followsDevice) return;
    _prayerLocation = value;
    await _prefs.setString(_prayerLocationKey, jsonEncode(value.toJson()));
  }

  Future<void> resetLocalData() async {
    await _prefs.clear();
    _prayerLocation = PrayerLocation.cairo;
    notifyListeners();
  }

  static PrayerLocation _readPrayerLocation(SharedPreferences prefs) {
    try {
      final String? raw = prefs.getString(_prayerLocationKey);
      if (raw == null) return PrayerLocation.cairo;
      return PrayerLocation.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return PrayerLocation.cairo;
    }
  }

  static Future<SettingsStore> instance() async =>
      SettingsStore(await SharedPreferences.getInstance());
}
