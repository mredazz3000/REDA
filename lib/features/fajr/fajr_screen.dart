import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../prayer/prayer_controller.dart';
import 'fajr_alarm.dart';
import 'fajr_controller.dart';
import 'fajr_platform.dart';

/// شاشة منبه الفجر: بتقول الحقيقة عن حالة المنبه على الجهاز، وبتودّي
/// المستخدم للإعدادات اللي لازم يفتحها بنفسه.
class FajrScreen extends StatefulWidget {
  const FajrScreen({
    super.key,
    required this.prayers,
    this.platform,
    this.controller,
  });

  final PrayerController prayers;
  final FajrPlatform? platform;
  final FajrController? controller;

  @override
  State<FajrScreen> createState() => _FajrScreenState();
}

class _FajrScreenState extends State<FajrScreen> with WidgetsBindingObserver {
  late final FajrController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? FajrController(platform: widget.platform);
    _controller.addListener(_onChanged);
    widget.prayers.addListener(_syncPrayerTimes);
    _syncPrayerTimes();
    _controller.load();
  }

  void _syncPrayerTimes() {
    _controller.setFajrTime(widget.prayers.times?.timings['Fajr']);
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // المستخدم ممكن يكون رجع من إعدادات أندرويد، فبنعيد الفحص.
    if (state == AppLifecycleState.resumed) _controller.refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.prayers.removeListener(_syncPrayerTimes);
    _controller.removeListener(_onChanged);
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final FajrController c = _controller;
    final FajrStatus? status = c.status;
    return RedaPage(
      title: 'منبه الفجر',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: <Widget>[
          _headerCard(c),
          if (!c.hasTime) ...<Widget>[
            const SizedBox(height: 12),
            _NoticeCard(
              icon: Icons.schedule_rounded,
              title: 'محتاجين مواقيت الفجر',
              text: 'المنبه بيتضبط على وقت الفجر بتاع النهاردة. المواقيت مش موجودة '
                  'دلوقتي، فمفيش منبه هيتضبط.',
              actions: <Widget>[
                GoldButton(label: 'حدّث المواقيت', onTap: () => widget.prayers.refresh()),
              ],
            ),
          ],
          if (c.problem != null) ...<Widget>[
            const SizedBox(height: 12),
            _NoticeCard(
              icon: Icons.error_outline_rounded,
              title: c.armed ? 'في ملاحظة' : 'المنبه مش متضبط',
              text: c.problem!,
            ),
          ],
          if (status != null && status.exactAlarmSupported && !status.exactAlarmAllowed) ...<Widget>[
            const SizedBox(height: 12),
            _NoticeCard(
              icon: Icons.alarm_on_rounded,
              title: 'محتاج إذن «المنبهات والتنبيهات»',
              text: 'من أندرويد ١٢، المنبه الدقيق مش إذن بيظهر جوه التطبيق. هو سويتش '
                  'في إعدادات النظام اسمه «المنبهات والتنبيهات» (Alarms & reminders). '
                  'من غيره النظام بيأجل المنبه أو بيرفضه.',
              actions: <Widget>[
                GoldButton(
                  label: 'افتح إعدادات المنبهات والتنبيهات',
                  onTap: c.openExactAlarmSettings,
                ),
              ],
            ),
          ],
          if (status != null && !status.notificationsGranted) ...<Widget>[
            const SizedBox(height: 12),
            _NoticeCard(
              icon: Icons.notifications_off_rounded,
              title: 'الإشعارات مرفوضة',
              text: 'من غير صلاحية الإشعارات، المنبه مالوش إزاي يظهرلك، حتى لو '
                  'النظام ضبطه. المنبه مش هينفع يشتغل.',
              actions: <Widget>[
                GoldButton(label: 'اسمح بالإشعارات', onTap: c.requestNotificationsAgain),
                SoftButton(label: 'إعدادات الإشعارات', onTap: c.openNotificationSettings),
              ],
            ),
          ],
          if (status != null && status.exactAlarmSupported && !status.fullScreenAllowed) ...<Widget>[
            const SizedBox(height: 12),
            const _InfoCard(
              icon: Icons.fullscreen_rounded,
              text: 'إشعارات ملء الشاشة (أندرويد ١٤ وأعلى) مش مسموحة للتطبيق. '
                  'المنبه هيشتغل بصوت وإشعار عادي، ومش هيظهر على الشاشة لوحدها.',
            ),
          ],
          const SizedBox(height: 12),
          _NoticeCard(
            icon: Icons.battery_alert_rounded,
            title: 'البطارية والشركات',
            text: 'شاومي وأوبو وسامسونج وأمثالهم بيقفلوا التطبيقات في الخلفية بقوة. '
                'لو المنبه ماضربش عندك، الحل إنك تستثني REDA من تحسين البطارية وتسمح '
                'له يشتغل في الخلفية. ده الجزء اللي بيعتمد على الموبايل نفسه، '
                'ومش حاجة التطبيق يقدر يضمنها.',
            actions: <Widget>[
              SoftButton(label: 'إعدادات البطارية', onTap: c.openBatterySettings),
            ],
          ),
          const SizedBox(height: 12),
          const _InfoCard(
            icon: Icons.info_outline_rounded,
            text: 'وقت المنبه بيتحدّث كل مرة تفتح التطبيق وتجيب المواقيت. لو التطبيق '
                'مقفول أيام، المنبه بيفضل على آخر وقت اتضبط عليه (الفجر بيتغيّر '
                'بدقايق بسيطة على مدار السنة).',
          ),
        ],
      ),
    );
  }

  Widget _headerCard(FajrController c) {
    final FajrStatus? status = c.status;
    final DateTime? next = c.nextTrigger;
    final String stateLine;
    if (c.busy) {
      stateLine = 'بنجهّز المنبه…';
    } else if (c.armed && next != null) {
      stateLine = 'متضبط على ${alarmMomentLabel(next, DateTime.now())}';
    } else if (c.armed) {
      stateLine = 'متضبط';
    } else if (status?.enabled == true) {
      stateLine = 'مفعّل بس مش متضبط في النظام';
    } else {
      stateLine = 'مقفول';
    }

    return RedaCard(
      padding: const EdgeInsets.all(18),
      borderColor: RedaColors.gold.withValues(alpha: c.armed ? 0.5 : 0.18),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: RedaColors.bgDeep.withValues(alpha: 0.5),
                  border: Border.all(color: RedaColors.gold.withValues(alpha: 0.3)),
                ),
                child: const Icon(Icons.alarm_rounded, color: RedaColors.gold, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      fajrTimeLabel(c.fajrHHmm),
                      style: const TextStyle(
                        color: RedaColors.ink,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      stateLine,
                      style: TextStyle(
                        color: c.armed ? RedaColors.success : RedaColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: c.armed,
                onChanged: c.busy
                    ? null
                    : (bool value) {
                        if (value) {
                          c.enable();
                        } else {
                          c.disable();
                        }
                      },
                activeThumbColor: kOnGold,
                activeTrackColor: RedaColors.gold,
                inactiveThumbColor: RedaColors.muted,
                inactiveTrackColor: RedaColors.greenDeep,
              ),
            ],
          ),
          if (c.armed && next != null) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              untilAlarmLabel(next, DateTime.now()),
              style: const TextStyle(color: RedaColors.goldBright, fontSize: 12.5),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: RedaColors.muted, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    required this.icon,
    required this.title,
    required this.text,
    this.actions = const <Widget>[],
  });

  final IconData icon;
  final String title;
  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      padding: const EdgeInsets.all(16),
      borderColor: RedaColors.gold.withValues(alpha: 0.32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, color: RedaColors.gold, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: RedaColors.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            text,
            style: const TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
          ),
          if (actions.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            for (final Widget action in actions)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: action),
          ],
        ],
      ),
    );
  }
}
