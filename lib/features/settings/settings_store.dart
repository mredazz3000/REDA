import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// إعدادات التطبيق المحفوظة على الجهاز.
class SettingsStore extends ChangeNotifier {
  SettingsStore(this._prefs);

  static const String _showGuideKey = 'settings.showGuide';

  final SharedPreferences _prefs;

  /// إظهار بطاقة «مرشدك رضا» في الرئيسية (قسم ١١.٧ في المواصفات).
  bool get showGuide => _prefs.getBool(_showGuideKey) ?? true;

  Future<void> setShowGuide(bool value) async {
    await _prefs.setBool(_showGuideKey, value);
    notifyListeners();
  }

  /// بيمسح كل البيانات المحلية (المواقيت المحفوظة، العلامات، عدادات الأذكار).
  Future<void> resetLocalData() async {
    await _prefs.clear();
    notifyListeners();
  }

  static Future<SettingsStore> instance() async =>
      SettingsStore(await SharedPreferences.getInstance());
}
