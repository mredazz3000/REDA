import 'package:material_ui/material_ui.dart';

import '../../app/app_info.dart';
import '../../app/theme/reda_theme.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../prayer/prayer_controller.dart';
import 'prayer_location_picker_screen.dart';
import '../../quran/quran_store.dart';
import '../../quran/quran_theme.dart' show showFontSizeSheet;
import 'account_section.dart';
import 'settings_store.dart';

/// إعدادات التطبيق: كل اللي هنا بيشتغل فعلاً وبيتحفظ على الجهاز.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.prayers,
  });

  final SettingsStore settings;
  final PrayerController prayers;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  QuranStore? _quran;
  String _versionLabel = 'نسخة غير متاحة';

  @override
  void initState() {
    super.initState();
    loadAppVersionLabel().then((String label) {
      if (mounted) setState(() => _versionLabel = label);
    });
    QuranStore.instance().then((QuranStore store) {
      if (mounted) setState(() => _quran = store);
    });
  }

  Future<void> _openCityPicker() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PrayerLocationPickerScreen(
          settings: widget.settings,
          prayers: widget.prayers,
        ),
      ),
    );
  }

  Future<void> _openFontSheet() async {
    final QuranStore? store = _quran;
    if (store == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('بيتجهّز، جرّب تاني بعد لحظة.')),
      );
      return;
    }
    await showFontSizeSheet(context, store);
  }

  Future<void> _showAbout() async {
    final String versionLabel = await loadAppVersionLabel();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('عن التطبيق', style: TextStyle(color: RedaColors.ink)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text('REDA | رضا', style: TextStyle(color: RedaColors.gold, fontSize: 16)),
                const SizedBox(height: 6),
                Text(versionLabel, style: const TextStyle(color: RedaColors.muted, fontSize: 12)),
                const SizedBox(height: 14),
                const Text(
                  'تطبيق إسلامي للمسلم المصري: مواقيت الصلاة، القرآن الكريم كامل '
                  'بدون إنترنت، والأذكار.',
                  style: TextStyle(color: RedaColors.ink, height: 1.8, fontSize: 13),
                ),
                const SizedBox(height: 14),
                const Text(
                  'المصادر:\n'
                  '• مواقيت الصلاة: Aladhan API بإحداثيات المدينة وطريقة الحساب المناسبة للبلد. '
                  'البلدان غير المدرجة تستخدم طريقة رابطة العالم الإسلامي.\n'
                  '• نص القرآن: مشروع تنزيل (tanzil.net) برخصة CC-BY 3.0.\n'
                  '• التقويم الهجري: تقويم أم القرى (HJCoSA).\n'
                  '• الأدعية: الصحيحان (المتن العربي) بمراجع من sunnah.com، وآيات من نص تنزيل.\n'
                  '• الخط: Tajawal برخصة SIL Open Font License.',
                  style: TextStyle(color: RedaColors.muted, height: 1.8, fontSize: 12),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('تمام', style: TextStyle(color: RedaColors.gold)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmReset() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('مسح البيانات المحلية', style: TextStyle(color: RedaColors.ink)),
          content: const Text(
            'هيمسح مواقيت الصلاة المحفوظة، علامات القرآن، آخر موضع قراءة، '
            'وعدّادات الأذكار من على الجهاز. مفيش حاجة بتتمسح من حسابك لأن مفيش حساب.',
            style: TextStyle(color: RedaColors.muted, height: 1.8, fontSize: 13),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('إلغاء', style: TextStyle(color: RedaColors.muted)),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('امسح', style: TextStyle(color: RedaColors.danger)),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;
    await widget.settings.resetLocalData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('اتمسحت البيانات المحلية.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RedaPage(
      title: 'الإعدادات',
      child: AnimatedBuilder(
        animation: widget.settings,
        builder: (BuildContext context, _) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: <Widget>[
              const AccountSection(),
              const SizedBox(height: 14),
              _SwitchRow(
                icon: Icons.view_in_ar_rounded,
                title: 'إظهار مرشدك رضا',
                subtitle: 'بطاقة المرشد في الصفحة الرئيسية',
                value: widget.settings.showGuide,
                onChanged: widget.settings.setShowGuide,
              ),
              const SizedBox(height: 10),
              _TapRow(
                icon: Icons.text_increase_rounded,
                title: 'حجم خط القرآن',
                subtitle: 'بيتحفظ ويطبق على شاشة القراءة',
                onTap: _openFontSheet,
              ),
              const SizedBox(height: 10),
              _TapRow(
                icon: Icons.info_outline_rounded,
                title: 'عن التطبيق',
                subtitle: '$kAppName · $_versionLabel',
                onTap: _showAbout,
              ),
              const SizedBox(height: 10),
              _TapRow(
                icon: Icons.delete_outline_rounded,
                title: 'مسح البيانات المحلية',
                subtitle: 'بيمسح كل حاجة محفوظة على الجهاز',
                onTap: _confirmReset,
                danger: true,
              ),
              const SizedBox(height: 18),
              RedaCard(
                onTap: _openCityPicker,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'المدينة',
                      style: TextStyle(
                        color: RedaColors.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      widget.settings.prayerLocation.displayName,
                      style: const TextStyle(color: RedaColors.muted, fontSize: 12.5, height: 1.8),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'اختار مدينة من القائمة أو فعّل موقعك الحالي. طريقة الحساب بتتحدد حسب البلد.',
                      style: TextStyle(color: RedaColors.muted, fontSize: 11, height: 1.7),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Row(
        children: <Widget>[
          Icon(icon, color: RedaColors.gold, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    color: RedaColors.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(color: RedaColors.muted, fontSize: 11.5),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: kOnGold,
            activeTrackColor: RedaColors.gold,
            inactiveThumbColor: RedaColors.muted,
            inactiveTrackColor: RedaColors.greenDeep,
          ),
        ],
      ),
    );
  }
}

class _TapRow extends StatelessWidget {
  const _TapRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final Color accent = danger ? RedaColors.danger : RedaColors.gold;
    return RedaCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Icon(icon, color: accent, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    color: danger ? RedaColors.danger : RedaColors.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(color: RedaColors.muted, fontSize: 11.5),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_left_rounded, color: RedaColors.muted, size: 18),
        ],
      ),
    );
  }
}
