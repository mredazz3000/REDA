import 'package:material_ui/material_ui.dart';

import '../../app/app_info.dart';
import '../../app/theme/reda_theme.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../../quran/quran_store.dart';
import '../../quran/quran_theme.dart' show showFontSizeSheet;
import 'account_section.dart';
import 'settings_store.dart';

/// إعدادات التطبيق: كل اللي هنا بيشتغل فعلاً وبيتحفظ على الجهاز.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.settings});

  final SettingsStore settings;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  QuranStore? _quran;

  @override
  void initState() {
    super.initState();
    QuranStore.instance().then((QuranStore store) {
      if (mounted) setState(() => _quran = store);
    });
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
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('عن التطبيق', style: TextStyle(color: RedaColors.ink)),
          content: const SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('REDA | رضا', style: TextStyle(color: RedaColors.gold, fontSize: 16)),
                SizedBox(height: 6),
                Text(kAppVersionLabel, style: TextStyle(color: RedaColors.muted, fontSize: 12)),
                SizedBox(height: 14),
                Text(
                  'تطبيق إسلامي للمسلم المصري: مواقيت الصلاة، القرآن الكريم كامل '
                  'بدون إنترنت، والأذكار.',
                  style: TextStyle(color: RedaColors.ink, height: 1.8, fontSize: 13),
                ),
                SizedBox(height: 14),
                Text(
                  'المصادر:\n'
                  '• مواقيت الصلاة: Aladhan API (طريقة رابطة العالم الإسلامي).\n'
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
                subtitle: '$kAppName · $kAppVersionLabel',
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
              const RedaCard(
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
                      'المواقيت دلوقتي محسوبة على القاهرة. اختيار مدينة تانية جاي '
                      'في المرحلة الجاية.',
                      style: TextStyle(color: RedaColors.muted, fontSize: 12.5, height: 1.8),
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
