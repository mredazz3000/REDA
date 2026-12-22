import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../fajr/fajr_alarm.dart' show alarmMomentLabel, untilAlarmLabel;
import '../prayer/prayer_controller.dart';
import '../prayer/prayer_time.dart' show to12Hour;
import '../settings/settings_store.dart';
import 'adhan_controller.dart';
import 'adhan_models.dart';
import 'adhan_voices.dart';

/// شاشة الأذان: بتشغّله وتقفله، وبتقول الحقيقة عن الصامت وعدم الإزعاج.
class AdhanScreen extends StatefulWidget {
  const AdhanScreen({
    super.key,
    required this.prayers,
    required this.settings,
    this.controller,
  });

  final PrayerController prayers;
  final SettingsStore settings;
  final AdhanController? controller;

  @override
  State<AdhanScreen> createState() => _AdhanScreenState();
}

class _AdhanScreenState extends State<AdhanScreen> with WidgetsBindingObserver {
  late final AdhanController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsController = widget.controller == null;
    _controller = widget.controller ??
        AdhanController(settings: widget.settings, prayers: widget.prayers);
    _controller.addListener(_onChanged);
    _controller.load();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // المستخدم ممكن يكون رجع من إعدادات أندرويد (منبهات، إشعارات، عدم إزعاج).
    if (state == AppLifecycleState.resumed) _controller.refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onChanged);
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AdhanController c = _controller;
    final AdhanStatus? status = c.status;
    return RedaPage(
      title: 'الأذان',
      subtitle: 'أذان الصلوات الخمس',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: <Widget>[
          _headerCard(c),
          if (c.problem != null) ...<Widget>[
            const SizedBox(height: 12),
            _NoticeCard(
              icon: Icons.error_outline_rounded,
              title: c.armed ? 'في ملاحظة' : 'الأذان مش متضبط',
              text: c.problem!,
            ),
          ],
          if (status != null && status.exactAlarmSupported && !status.exactAlarmAllowed) ...<Widget>[
            const SizedBox(height: 12),
            _NoticeCard(
              icon: Icons.alarm_on_rounded,
              title: 'محتاج إذن «المنبهات والتنبيهات»',
              text: 'من أندرويد ١٢، المواعيد الدقيقة مش إذن بيظهر جوه التطبيق. '
                  'هو سويتش في إعدادات النظام اسمه «المنبهات والتنبيهات» '
                  '(Alarms & reminders). من غيره النظام بيأجل الأذان أو بيرفضه.',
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
              text: 'الأذان بيطلع معاه إشعار فيه زرار «إيقاف الأذان». من غير '
                  'صلاحية الإشعارات مفيش إشعار ومفيش زرار، والأذان مش هيتسجّل.',
              actions: <Widget>[
                GoldButton(label: 'اسمح بالإشعارات', onTap: c.requestNotifications),
                SoftButton(label: 'إعدادات الإشعارات', onTap: c.openNotificationSettings),
              ],
            ),
          ],
          const SizedBox(height: 12),
          _SilentCard(controller: c),
          const SizedBox(height: 12),
          _VoicesCard(controller: c),
          const SizedBox(height: 12),
          const _InfoCard(
            icon: Icons.calculate_rounded,
            text: 'المواقيت بتتحسب على الموبايل نفسه بنفس طريقة الحساب اللي '
                'شايفها في شاشة المواقيت، فالأذان بيضرب في نفس الدقيقة اللي '
                'مكتوبة قدامك، ومش محتاج نت.',
          ),
          const SizedBox(height: 12),
          const _InfoCard(
            icon: Icons.battery_alert_rounded,
            text: 'شاومي وأوبو وسامسونج وأمثالهم بيقفلوا التطبيقات في الخلفية '
                'بقوة. لو الأذان ماضربش عندك، استثني REDA من تحسين البطارية '
                'وسماح له يشتغل في الخلفية. ده الجزء اللي بيعتمد على الموبايل '
                'نفسه، ومش حاجة التطبيق يقدر يضمنها.',
          ),
          const SizedBox(height: 12),
          const _InfoCard(
            icon: Icons.music_note_rounded,
            text: 'كل تسجيل هنا رخصته مكتوبة جنبه، ومفيش تسجيل دخل التطبيق من '
                'غير رخصة نعرف مصدرها. نص الرخصة كامل موجود مع ملفات الصوت جوه '
                'التطبيق.',
          ),
        ],
      ),
    );
  }

  Widget _headerCard(AdhanController c) {
    final DateTime? next = c.nextAt;
    final String stateLine;
    if (c.busy) {
      stateLine = 'بنجهّز الأذان…';
    } else if (c.armed && next != null) {
      stateLine = 'متضبط على ${alarmMomentLabel(next, DateTime.now())}';
    } else if (c.armed) {
      stateLine = 'متضبط';
    } else if (c.enabled) {
      stateLine = 'مفعّل بس مش متضبط في النظام';
    } else {
      stateLine = 'مقفول';
    }

    final String title;
    if (c.nextPrayer != null && next != null) {
      final String hhmm =
          '${next.hour.toString().padLeft(2, '0')}:${next.minute.toString().padLeft(2, '0')}';
      title = '${c.nextPrayer} ${to12Hour(hhmm)}';
    } else {
      title = 'أذان الصلوات الخمس';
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
                child: const Icon(Icons.campaign_rounded, color: RedaColors.gold, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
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
                key: const ValueKey<String>('adhan-enabled'),
                value: c.enabled,
                onChanged: c.busy
                    ? null
                    : (bool value) {
                        c.setEnabled(value);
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

/// «يرن حتى لو الموبايل صامت»: الخيار وشرحه وصلاحية عدم الإزعاج.
class _SilentCard extends StatelessWidget {
  const _SilentCard({required this.controller});

  final AdhanController controller;

  @override
  Widget build(BuildContext context) {
    final AdhanStatus? status = controller.status;
    final bool dndAccess = status?.dndAccess ?? false;
    return RedaCard(
      padding: const EdgeInsets.all(16),
      borderColor: RedaColors.gold.withValues(alpha: 0.24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.volume_off_rounded, color: RedaColors.gold, size: 18),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'يرن حتى لو الموبايل صامت',
                  style: TextStyle(
                    color: RedaColors.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Switch(
                key: const ValueKey<String>('adhan-ring-through'),
                value: controller.ringThroughSilent,
                onChanged: controller.busy
                    ? null
                    : (bool value) {
                        controller.setRingThroughSilent(value);
                      },
                activeThumbColor: kOnGold,
                activeTrackColor: RedaColors.gold,
                inactiveThumbColor: RedaColors.muted,
                inactiveTrackColor: RedaColors.greenDeep,
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'لو الخيار ده مقفول، الأذان بيحترم الموبايل: لو على الصامت أو على '
            'وضع عدم الإزعاج، مش بيرن.',
            style: TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
          ),
          const SizedBox(height: 8),
          const Text(
            'لو فعّلته، الأذان بيرن بصوت المنبه حتى لو الموبايل صامت أو على '
            '«عدم الإزعاج» اللي بيسمح بالمنبهات.',
            style: TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
          ),
          const SizedBox(height: 8),
          const Text(
            'الحاجة الوحيدة اللي محتاجة صلاحية: «الصامت التام» في عدم الإزعاج '
            'بيكتم كل الأصوات، حتى صوت المنبه. عشان الأذان يرن فيه كمان، '
            'التطبيق محتاج صلاحية «الوصول إلى وضع عدم الإزعاج». لو رفضتها، '
            'الأذان هيرن مع الصامت العادي و«عدم الإزعاج» العادي، لكن الصامت '
            'التام هيكتمه.',
            style: TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
          ),
          if (controller.ringThroughSilent) ...<Widget>[
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Icon(
                  dndAccess ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                  color: dndAccess ? RedaColors.success : RedaColors.gold,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    dndAccess
                        ? 'صلاحية عدم الإزعاج: مسموحة. الأذان بيرن حتى في الصامت التام.'
                        : 'صلاحية عدم الإزعاج: مرفوضة. الصامت التام هيكتم الأذان.',
                    style: TextStyle(
                      color: dndAccess ? RedaColors.success : RedaColors.muted,
                      fontSize: 12,
                      height: 1.8,
                    ),
                  ),
                ),
              ],
            ),
            if (!dndAccess) ...<Widget>[
              const SizedBox(height: 10),
              SoftButton(
                label: 'افتح إعدادات عدم الإزعاج',
                onTap: controller.openDndSettings,
                expand: true,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// أصوات الأذان: كل صوت باسمه ورخصته، وتقدر تسمع أي واحد قبل ما تختاره.
class _VoicesCard extends StatelessWidget {
  const _VoicesCard({required this.controller});

  final AdhanController controller;

  @override
  Widget build(BuildContext context) {
    final AdhanVoice selected = controller.voice;
    return RedaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(Icons.record_voice_over_rounded, color: RedaColors.gold, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'صوت الأذان',
                  style: TextStyle(
                    color: RedaColors.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'ده الصوت اللي هيرن في الصلوات الخمس. كل الأصوات متحمّلة مع التطبيق، '
            'فمفيش تنزيل ولا نت. اسمع أي واحد قبل ما تختاره.',
            style: TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
          ),
          const SizedBox(height: 12),
          if (controller.isVoicePlaying(selected))
            GoldButton(
              label: 'إيقاف الأذان',
              icon: Icons.stop_rounded,
              onTap: controller.stopPlayback,
            )
          else
            SoftButton(
              label: 'شغّل الأذان',
              icon: Icons.play_arrow_rounded,
              onTap: controller.playTest,
              expand: true,
            ),
          const SizedBox(height: 6),
          Text(
            'اللي شغّال دلوقتي: ${selected.name}',
            style: const TextStyle(color: RedaColors.muted, fontSize: 11.5),
          ),
          const SizedBox(height: 10),
          for (int i = 0; i < kAdhanVoices.length; i++) ...<Widget>[
            if (i > 0) const Divider(height: 18, color: RedaColors.greenDeep),
            _VoiceRow(
              voice: kAdhanVoices[i],
              selected: kAdhanVoices[i].id == selected.id,
              playing: controller.isVoicePlaying(kAdhanVoices[i]),
              onSelect: controller.busy
                  ? null
                  : () => controller.selectVoice(kAdhanVoices[i].id),
              onPlay: controller.busy
                  ? null
                  : () => controller.previewVoice(kAdhanVoices[i]),
            ),
          ],
          const SizedBox(height: 14),
          _FajrVoiceBlock(controller: controller),
        ],
      ),
    );
  }
}

/// صوت واحد في القايمة: الاسم، الرخصة، وزرار يسمعه.
class _VoiceRow extends StatelessWidget {
  const _VoiceRow({
    required this.voice,
    required this.selected,
    required this.playing,
    required this.onSelect,
    required this.onPlay,
  });

  final AdhanVoice voice;
  final bool selected;
  final bool playing;
  final VoidCallback? onSelect;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onSelect,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: <Widget>[
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected ? RedaColors.gold : RedaColors.muted,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    voice.name,
                    style: TextStyle(
                      color: RedaColors.ink,
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${voice.length} · ${voice.licence}',
                    style: const TextStyle(
                      color: RedaColors.muted,
                      fontSize: 11,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onPlay,
              tooltip: playing ? 'إيقاف' : 'اسمع',
              icon: Icon(
                playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
                color: playing ? RedaColors.goldBright : RedaColors.gold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// أذان الفجر: تسجيل فيه «الصلاة خير من النوم»، أو نفس الصوت المختار.
class _FajrVoiceBlock extends StatelessWidget {
  const _FajrVoiceBlock({required this.controller});

  final AdhanController controller;

  @override
  Widget build(BuildContext context) {
    final bool on = controller.fajrVoiceEnabled;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: RedaColors.bgDeep.withValues(alpha: 0.45),
        border: Border.all(color: RedaColors.gold.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.wb_twilight_rounded, color: RedaColors.gold, size: 18),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'أذان الفجر لوحده',
                  style: TextStyle(
                    color: RedaColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Switch(
                key: const ValueKey<String>('adhan-fajr-voice'),
                value: on,
                onChanged: controller.busy
                    ? null
                    : (bool value) {
                        controller.setFajrVoice(value);
                      },
                activeThumbColor: kOnGold,
                activeTrackColor: RedaColors.gold,
                inactiveThumbColor: RedaColors.muted,
                inactiveTrackColor: RedaColors.greenDeep,
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'الفجر له أذان مختلف: فيه «الصلاة خير من النوم» بعد «حي على الفلاح»، '
            'وده اللي بيتقال في الفجر. لو قفلت الخيار ده، الفجر هيرن بنفس الصوت '
            'المختار فوق.',
            style: TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${kAdhanVoiceFajr.name} · ${kAdhanVoiceFajr.length}\n'
                  '${kAdhanVoiceFajr.licence}',
                  style: const TextStyle(
                    color: RedaColors.muted,
                    fontSize: 11,
                    height: 1.7,
                  ),
                ),
              ),
              IconButton(
                onPressed: controller.busy
                    ? null
                    : () => controller.previewVoice(kAdhanVoiceFajr),
                tooltip: controller.isVoicePlaying(kAdhanVoiceFajr) ? 'إيقاف' : 'اسمع',
                icon: Icon(
                  controller.isVoicePlaying(kAdhanVoiceFajr)
                      ? Icons.stop_rounded
                      : Icons.play_arrow_rounded,
                  color: controller.isVoicePlaying(kAdhanVoiceFajr)
                      ? RedaColors.goldBright
                      : RedaColors.gold,
                ),
              ),
            ],
          ),
          if (!on) ...<Widget>[
            const SizedBox(height: 4),
            const Text(
              'دلوقتي: الفجر هياخد نفس الصوت المختار، ومش هيبقى فيه «الصلاة خير من النوم».',
              style: TextStyle(color: RedaColors.muted, fontSize: 11.5, height: 1.7),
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
