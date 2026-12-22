import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/reda_page.dart';
import '../../quran/quran_models.dart' show arabicNumber;

/// السبحة الإلكترونية: عدّاد بيتحفظ على الجهاز، بأهداف ٣٣ و٩٩ و١٠٠ وبدون حد.
class TasbihScreen extends StatefulWidget {
  const TasbihScreen({super.key});

  @override
  State<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends State<TasbihScreen> {
  static const String _countKey = 'tasbih.count';
  static const String _targetKey = 'tasbih.target';

  /// عدّاد كل يوم على حدة: «سنة-شهر-يوم» → أعلى رقم وصل له اليوم.
  /// عشان المزامنة متضيّعش يوم، والشاشة ترجع من الأول مع يوم جديد.
  static const String _daysKey = 'tasbih.days';

  static const List<int> _targets = <int>[33, 99, 100, 0];

  SharedPreferences? _prefs;
  int _count = 0;
  int _target = 33;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _prefs = prefs;
      final String day = _todayKey();
      _count = _daysOf(prefs)[day] ?? 0;
      final int? savedTarget = prefs.getInt(_targetKey);
      _target = savedTarget ?? 33;
      if (_target != 0 && !_targets.contains(_target)) _target = 33;
      _loaded = true;
    });
  }

  static String _todayKey() {
    final DateTime now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  static Map<String, int> _daysOf(SharedPreferences prefs) {
    final String? raw = prefs.getString(_daysKey);
    if (raw == null || raw.isEmpty) return <String, int>{};
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map) {
        return <String, int>{
          for (final MapEntry<Object?, Object?> entry in decoded.entries)
            if (entry.value is num) entry.key.toString(): (entry.value! as num).toInt(),
        };
      }
    } catch (_) {
      // عدّاد قديم أو تالف: بنبدأ من الصفر لليوم ده.
    }
    return <String, int>{};
  }

  Future<void> _save() async {
    final SharedPreferences? prefs = _prefs;
    if (prefs == null) return;
    final Map<String, int> days = _daysOf(prefs);
    final String day = _todayKey();
    if (_count > (days[day] ?? 0)) days[day] = _count;
    await prefs.setString(_daysKey, jsonEncode(days));
    await prefs.setInt(_countKey, _count);
    await prefs.setInt(_targetKey, _target);
  }

  void _tap() {
    setState(() {
      _count++;
      if (_target != 0 && _count > _target) _count = _target;
    });
    _save();
  }

  void _reset() {
    setState(() => _count = 0);
    _save();
  }

  void _setTarget(int target) {
    setState(() {
      _target = target;
      if (target != 0 && _count > target) _count = target;
    });
    _save();
  }

  bool get _done => _target != 0 && _count >= _target;

  @override
  Widget build(BuildContext context) {
    return RedaPage(
      title: 'السبحة الإلكترونية',
      subtitle: 'بتتحفظ على جهازك',
      child: _loaded
          ? Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                children: <Widget>[
                  const Spacer(),
                  GestureDetector(
                    onTap: _tap,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 230,
                      height: 230,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const RadialGradient(
                          colors: <Color>[Color(0xFF11402F), RedaColors.card],
                        ),
                        border: Border.all(
                          color: _done
                              ? RedaColors.success.withValues(alpha: 0.8)
                              : RedaColors.gold.withValues(alpha: 0.55),
                          width: 2,
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: (_done ? RedaColors.success : RedaColors.gold)
                                .withValues(alpha: 0.12),
                            blurRadius: 30,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Text(
                            arabicNumber(_count),
                            style: TextStyle(
                              color: _done ? RedaColors.success : RedaColors.ink,
                              fontSize: 68,
                              fontWeight: FontWeight.w800,
                              height: 1,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _target == 0 ? 'بدون حد' : 'من ${arabicNumber(_target)}',
                            style: const TextStyle(color: RedaColors.muted, fontSize: 13),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _done ? 'خلصت' : 'اضغط',
                            style: TextStyle(
                              color: _done ? RedaColors.success : RedaColors.gold,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: <Widget>[
                      for (final int target in _targets) ...<Widget>[
                        if (target != _targets.first) const SizedBox(width: 8),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _setTarget(target),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: _target == target
                                    ? RedaColors.greenDeep
                                    : RedaColors.card,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: _target == target
                                      ? RedaColors.gold.withValues(alpha: 0.65)
                                      : RedaColors.gold.withValues(alpha: 0.14),
                                ),
                              ),
                              child: Text(
                                target == 0 ? '∞' : arabicNumber(target),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: _target == target ? RedaColors.gold : RedaColors.muted,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: _reset,
                    style: TextButton.styleFrom(foregroundColor: RedaColors.muted),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('ابدأ من جديد', style: TextStyle(fontSize: 13)),
                  ),
                ],
              ),
            )
          : const Center(child: CircularProgressIndicator(color: RedaColors.gold)),
    );
  }
}
