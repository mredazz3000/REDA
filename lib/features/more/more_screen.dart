import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/feature_info_screen.dart';
import '../../app/widgets/feature_state.dart';
import '../../app/widgets/feature_tile.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../cards/cards_screen.dart';
import '../duas/duas_screen.dart';
import '../fasting/fasting_screen.dart';
import '../fajr/fajr_screen.dart';
import '../guide/guide_screen.dart';
import '../../library/library_home_screen.dart';
import '../hijri/hijri_calendar_screen.dart';
import '../mosques/mosque_screen.dart';
import '../prayer/prayer_controller.dart';
import '../prayer/prayer_times_screen.dart';
import '../qibla/qibla_screen.dart';
import '../ramadan/ramadan_screen.dart';
import '../settings/settings_screen.dart';
import '../settings/settings_store.dart';
import '../tasbih/tasbih_screen.dart';
import '../wallpapers/wallpaper_screen.dart';

/// «المزيد»: كل الأدوات الإسلامية والإعدادات في مكان واحد.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, required this.prayers, required this.settings});

  final PrayerController prayers;
  final SettingsStore settings;

  @override
  Widget build(BuildContext context) {
    final List<_ToolSpec> tools = <_ToolSpec>[
      _ToolSpec(
        icon: Icons.schedule_rounded,
        label: 'أوقات الصلاة',
        state: FeatureState.ready,
        open: () => PrayerTimesScreen(prayers: prayers),
      ),
      _ToolSpec(
        icon: Icons.calendar_month_rounded,
        label: 'التقويم الهجري',
        state: FeatureState.ready,
        open: () => const HijriCalendarScreen(),
      ),
      _ToolSpec(
        icon: Icons.checklist_rounded,
        label: 'سجل الصيام',
        state: FeatureState.ready,
        open: () => const FastingScreen(),
      ),
      _ToolSpec(
        icon: Icons.explore_rounded,
        label: 'اتجاه القبلة',
        state: FeatureState.ready,
        open: () => const QiblaScreen(),
      ),
      _ToolSpec(
        icon: Icons.location_on_rounded,
        label: 'المساجد القريبة',
        state: FeatureState.ready,
        open: () => const MosqueScreen(),
      ),
      _ToolSpec(
        icon: Icons.fingerprint_rounded,
        label: 'السبحة الإلكترونية',
        state: FeatureState.ready,
        open: () => const TasbihScreen(),
      ),
      _ToolSpec(
        icon: Icons.image_rounded,
        label: 'الخلفيات الإسلامية',
        state: FeatureState.ready,
        open: () => const WallpaperScreen(),
      ),
      _ToolSpec(
        icon: Icons.card_giftcard_rounded,
        label: 'كروت التهنئة',
        state: FeatureState.ready,
        open: () => const CardsScreen(),
      ),
      _ToolSpec(
        icon: Icons.volunteer_activism_rounded,
        label: 'الأدعية',
        state: FeatureState.ready,
        open: () => const DuasScreen(),
      ),
      _ToolSpec(
        icon: Icons.library_books_rounded,
        label: 'المكتبة الإسلامية',
        state: FeatureState.ready,
        open: () => const LibraryEntry(),
      ),
      _ToolSpec(
        icon: Icons.nights_stay_rounded,
        label: 'رمضان',
        state: FeatureState.ready,
        open: () => RamadanScreen(prayers: prayers),
      ),
      _ToolSpec(
        icon: Icons.alarm_rounded,
        label: 'منبه الفجر',
        state: FeatureState.ready,
        open: () => FajrScreen(prayers: prayers),
      ),
      _ToolSpec(
        icon: Icons.settings_rounded,
        label: 'الإعدادات',
        state: FeatureState.ready,
        open: () => SettingsScreen(settings: settings),
      ),
    ];

    return RedaPage(
      title: 'الأدوات والإعدادات',
      subtitle: 'كل حاجة في مكان واحد',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: <Widget>[
          RedaCard(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const GuideScreen()),
            ),
            borderColor: RedaColors.gold.withValues(alpha: 0.38),
            child: Row(
              children: <Widget>[
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: RedaColors.bgDeep.withValues(alpha: 0.5),
                    border: Border.all(color: RedaColors.gold.withValues(alpha: 0.35)),
                  ),
                  child: const Icon(Icons.view_in_ar_rounded, color: RedaColors.gold, size: 24),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'مرشدك رضا',
                        style: TextStyle(
                          color: RedaColors.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 6),
                      StateChip(state: FeatureState.comingSoon),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_left_rounded, color: RedaColors.muted),
              ],
            ),
          ),
          const SizedBox(height: 18),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.74,
            ),
            itemCount: tools.length,
            itemBuilder: (BuildContext context, int index) {
              final _ToolSpec tool = tools[index];
              return FeatureTile(
                icon: tool.icon,
                label: tool.label,
                state: tool.state,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => tool.open()),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ToolSpec {
  const _ToolSpec({
    required this.icon,
    required this.label,
    required this.state,
    required this.open,
  });

  final IconData icon;
  final String label;
  final FeatureState state;
  final Widget Function() open;
}
