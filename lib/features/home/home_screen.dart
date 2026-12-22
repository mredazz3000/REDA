import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/reda_tabs.dart';
import '../../app/theme/reda_theme.dart';
import '../../app/widgets/feature_state.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../../app/widgets/section_header.dart';
import '../guide/guide_screen.dart';
import '../prayer/prayer_controller.dart';
import '../prayer/prayer_models.dart';
import '../prayer/prayer_time.dart';
import '../settings/settings_screen.dart';
import '../settings/settings_store.dart';
import 'mosque_painter.dart';

/// الصفحة الرئيسية: الصلاة الجاية، مواقيت اليوم، المرشد، وروابط سريعة.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.prayers,
    required this.settings,
    required this.onOpenTab,
  });

  final PrayerController prayers;
  final SettingsStore settings;
  final ValueChanged<RedaTab> onOpenTab;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RedaColors.bg,
      body: RedaBackground(
        child: SafeArea(
          child: AnimatedBuilder(
            animation: Listenable.merge(<Listenable>[prayers, settings]),
            builder: (BuildContext context, _) {
              final PrayerTimes? times = prayers.times;
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                children: <Widget>[
                  _HomeHeader(
                    onSettings: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SettingsScreen(settings: settings),
                      ),
                    ),
                    onAccount: () => _showAccountSheet(context),
                  ),
                  const SizedBox(height: 14),
                  _DateLine(times: times),
                  const SizedBox(height: 18),
                  _HeroCard(
                    times: times,
                    loading: prayers.loading,
                    error: prayers.error,
                    onRetry: prayers.refresh,
                    onElapsed: prayers.refresh,
                  ),
                  const SizedBox(height: 20),
                  const SectionHeader(title: 'مواقيت الصلاة'),
                  _PrayerTimesRow(times: times),
                  const SizedBox(height: 22),
                  if (settings.showGuide) ...<Widget>[
                    _GuideCard(
                      key: const ValueKey<String>('homeGuideCard'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const GuideScreen()),
                      ),
                    ),
                    const SizedBox(height: 22),
                  ],
                  const SectionHeader(title: 'روابط سريعة'),
                  _QuickLinks(onOpenTab: onOpenTab),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  void _showAccountSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: RedaColors.card,
      builder: (BuildContext context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'حسابك',
                style: TextStyle(color: RedaColors.ink, fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              const Text(
                'لسه مفيش حساب متربط بالتطبيق. كل حاجة دلوقتي محفوظة على جهازك بس: '
                'آخر موضع قراءة، العلامات، وحجم الخط.',
                style: TextStyle(color: RedaColors.muted, fontSize: 13, height: 1.9),
              ),
              const SizedBox(height: 12),
              const Text(
                'الحساب والمزامنة بين الأجهزة في خطة المرحلة الجاية، وهتيجي مع نظام '
                'الحلقات الآمن.',
                style: TextStyle(color: RedaColors.muted, fontSize: 13, height: 1.9),
              ),
              const SizedBox(height: 18),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('تمام', style: TextStyle(color: RedaColors.gold)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.onSettings, required this.onAccount});

  final VoidCallback onSettings;
  final VoidCallback onAccount;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        _RoundIcon(icon: Icons.settings_rounded, onTap: onSettings, tooltip: 'الإعدادات'),
        const Expanded(
          child: Column(
            children: <Widget>[
              Text(
                'رضا',
                style: TextStyle(
                  color: RedaColors.gold,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'REDA',
                style: TextStyle(
                  color: RedaColors.muted,
                  fontSize: 10,
                  letterSpacing: 4,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        _RoundIcon(icon: Icons.person_rounded, onTap: onAccount, tooltip: 'حسابك'),
      ],
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.onTap, required this.tooltip});

  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: RedaColors.card,
              border: Border.all(color: RedaColors.gold.withValues(alpha: 0.28)),
            ),
            child: Icon(icon, size: 20, color: RedaColors.gold),
          ),
        ),
      ),
    );
  }
}

class _DateLine extends StatelessWidget {
  const _DateLine({required this.times});

  final PrayerTimes? times;

  @override
  Widget build(BuildContext context) {
    final String gregorian = formatGregorianShort(DateTime.now());
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: RedaColors.card.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: RedaColors.gold.withValues(alpha: 0.20)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.calendar_month_rounded, size: 13, color: RedaColors.gold),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                times?.hijri ?? gregorian,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: RedaColors.ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 3,
              height: 3,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: RedaColors.muted,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                gregorian,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: RedaColors.muted, fontSize: 11.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.times,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.onElapsed,
  });

  final PrayerTimes? times;
  final bool loading;
  final String? error;
  final Future<void> Function() onRetry;
  final Future<void> Function() onElapsed;

  @override
  Widget build(BuildContext context) {
    final NextPrayer? next = times == null ? null : nextPrayer(times!.timings);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[Color(0xFF12513F), Color(0xFF0A2E24)],
        ),
        border: Border.all(color: RedaColors.gold.withValues(alpha: 0.28)),
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 120,
            child: IgnorePointer(
              child: CustomPaint(
                painter: MosquePainter(
                  color: RedaColors.bgDeep.withValues(alpha: 0.55),
                  accent: RedaColors.gold.withValues(alpha: 0.55),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    const Text(
                      'الصلاة القادمة',
                      style: TextStyle(color: RedaColors.muted, fontSize: 12.5),
                    ),
                    Icon(
                      Icons.mosque,
                      size: 18,
                      color: RedaColors.gold.withValues(alpha: 0.8),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (next != null) ...<Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            next.name,
                            maxLines: 1,
                            style: const TextStyle(
                              color: RedaColors.ink,
                              fontSize: 38,
                              fontWeight: FontWeight.w800,
                              height: 1.05,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          to12Hour(next.time),
                          style: const TextStyle(
                            color: RedaColors.gold,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _CountdownPill(time: next.time, onElapsed: onElapsed),
                ] else if (loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 22),
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: RedaColors.gold,
                          ),
                        ),
                        SizedBox(width: 12),
                        Text(
                          'بجيب المواقيت…',
                          style: TextStyle(color: RedaColors.muted, fontSize: 13),
                        ),
                      ],
                    ),
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        error ?? 'مفيش مواقيت متاحة دلوقتي.',
                        style: const TextStyle(
                          color: RedaColors.ink,
                          fontSize: 13,
                          height: 1.8,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          onPressed: () => onRetry(),
                          style: TextButton.styleFrom(foregroundColor: RedaColors.gold),
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text('جرّب تاني', style: TextStyle(fontSize: 13)),
                        ),
                      ),
                    ],
                  ),
                if (times != null && error != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      const Icon(Icons.cloud_off_rounded, size: 13, color: RedaColors.muted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'دي آخر مواقيت محفوظة على جهازك.',
                          style: TextStyle(
                            color: RedaColors.muted.withValues(alpha: 0.9),
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// العد التنازلي، بيتحدّث لوحده من غير ما يعيد بناء الصفحة كلها.
class _CountdownPill extends StatefulWidget {
  const _CountdownPill({required this.time, required this.onElapsed});

  final String time;
  final Future<void> Function() onElapsed;

  @override
  State<_CountdownPill> createState() => _CountdownPillState();
}

class _CountdownPillState extends State<_CountdownPill> {
  Timer? _timer;
  bool _elapsedFired = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _tick());
  }

  void _tick() {
    if (!mounted) return;
    final int left = _minutesLeft();
    if (left <= 0 && !_elapsedFired) {
      _elapsedFired = true;
      widget.onElapsed();
      return;
    }
    if (left > 0) _elapsedFired = false;
    setState(() {});
  }

  int _minutesLeft() {
    final DateTime now = DateTime.now();
    final int nowMinutes = now.hour * 60 + now.minute;
    final int target = toMinutes(widget.time);
    final int diff = target - nowMinutes;
    return diff > 0 ? diff : diff + 24 * 60;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: RedaColors.gold.withValues(alpha: 0.40)),
        color: RedaColors.bgDeep.withValues(alpha: 0.35),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.schedule_rounded, size: 13, color: RedaColors.gold),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              countdownText(_minutesLeft()),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: RedaColors.ink,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrayerTimesRow extends StatelessWidget {
  const _PrayerTimesRow({required this.times});

  final PrayerTimes? times;

  @override
  Widget build(BuildContext context) {
    final NextPrayer? next = times == null ? null : nextPrayer(times!.timings);
    return SizedBox(
      height: 112,
      child: times == null
          ? const Center(
              child: Text(
                'المواقيت هتظهر هنا أول ما تتوصل بالإنترنت.',
                style: TextStyle(color: RedaColors.muted, fontSize: 12.5),
              ),
            )
          : ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: kPrayers.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (BuildContext context, int index) {
                final ({String key, String name}) prayer = kPrayers[index];
                final bool isNext = next?.key == prayer.key;
                return Container(
                  width: 78,
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                  decoration: BoxDecoration(
                    color: isNext ? RedaColors.greenDeep : RedaColors.card,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isNext
                          ? RedaColors.gold.withValues(alpha: 0.65)
                          : RedaColors.gold.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        prayerIcon(prayer.key),
                        size: 18,
                        color: isNext ? RedaColors.gold : RedaColors.muted,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        prayer.name,
                        style: TextStyle(
                          color: isNext ? RedaColors.gold : RedaColors.ink,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        to12Hour(times!.timings[prayer.key] ?? '--:--'),
                        style: TextStyle(
                          color: isNext ? RedaColors.ink : RedaColors.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class _GuideCard extends StatelessWidget {
  const _GuideCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      onTap: onTap,
      borderColor: RedaColors.gold.withValues(alpha: 0.38),
      gradient: const LinearGradient(
        begin: Alignment.centerRight,
        end: Alignment.centerLeft,
        colors: <Color>[Color(0xFF11402F), RedaColors.card],
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: RedaColors.bgDeep.withValues(alpha: 0.5),
              border: Border.all(color: RedaColors.gold.withValues(alpha: 0.35)),
            ),
            child: const Icon(Icons.view_in_ar_rounded, color: RedaColors.gold, size: 26),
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
                    fontSize: 16,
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
    );
  }
}

class _QuickLinks extends StatelessWidget {
  const _QuickLinks({required this.onOpenTab});

  final ValueChanged<RedaTab> onOpenTab;

  @override
  Widget build(BuildContext context) {
    final List<({IconData icon, String label, RedaTab tab})> links =
        <({IconData icon, String label, RedaTab tab})>[
      (icon: Icons.menu_book_rounded, label: 'القرآن', tab: RedaTab.quran),
      (icon: Icons.auto_stories_rounded, label: 'الأذكار', tab: RedaTab.adhkar),
      (icon: Icons.groups_rounded, label: 'حلقات رضا', tab: RedaTab.circles),
    ];
    return Row(
      children: <Widget>[
        for (int i = 0; i < links.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: RedaCard(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              radius: 18,
              onTap: () => onOpenTab(links[i].tab),
              child: Column(
                children: <Widget>[
                  Icon(links[i].icon, color: RedaColors.gold, size: 24),
                  const SizedBox(height: 8),
                  Text(
                    links[i].label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: RedaColors.ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
