import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../../app/widgets/section_header.dart';
import '../../quran/quran_models.dart' show arabicNumber;
import 'fasting_logic.dart';
import 'fasting_models.dart';
import 'fasting_store.dart';

/// سجل الصيام: تسجيل كل يوم (صمت / ما صمتش / ما صمتش لسبب)، وشهر كامل في
/// نظرة، وعداد بيكبر مع كل يوم بتسجّله.
///
/// كل حاجة بتتحفظ على الجهاز، والشاشة بتقول الحقيقة: اليوم اللي مش مسجل
/// بيفضل «مش مسجل»، والأيام الجاية مش بتتسجل.
class FastingScreen extends StatefulWidget {
  const FastingScreen({super.key, this.store, this.today});

  /// السجل. الاختبارات بتبعت واحد جاهز، والتطبيق بيحمّل المحفوظ بنفسه.
  final FastingStore? store;

  /// النهاردة. الاختبارات بتبعت تاريخ ثابت.
  final DateTime? today;

  @override
  State<FastingScreen> createState() => _FastingScreenState();
}

class _FastingScreenState extends State<FastingScreen> {
  FastingStore? _store;
  late DateTime _month = monthStart(_today);

  DateTime get _today => widget.today ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    final FastingStore? injected = widget.store;
    if (injected != null) {
      _store = injected;
      return;
    }
    FastingStore.instance().then((FastingStore store) {
      if (!mounted) return;
      setState(() => _store = store);
    });
  }

  void _shiftMonth(int delta) => setState(() => _month = addMonths(_month, delta));

  Future<void> _openDay(DateTime day) async {
    final FastingStore? store = _store;
    if (store == null || !isRecordableDay(day, _today)) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RedaColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext sheetContext) => _DaySheet(
        store: store,
        day: day,
        entry: store.entryFor(day),
      ),
    );
  }

  Future<void> _confirmClearAll() async {
    final FastingStore? store = _store;
    if (store == null || store.recordedCount == 0) return;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('مسح السجل كله؟'),
        content: const Text(
          'كل الأيام اللي سجلتها هتتمسح من الجهاز، ومش هينفع نرجّعها.',
          style: TextStyle(height: 1.7),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('امسح'),
          ),
        ],
      ),
    );
    if (ok == true) await store.clearAll();
  }

  @override
  Widget build(BuildContext context) {
    final FastingStore? store = _store;
    return RedaPage(
      title: 'سجل الصيام',
      subtitle: 'على جهازك بس',
      child: store == null
          ? const Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2, color: RedaColors.gold),
              ),
            )
          : AnimatedBuilder(
              animation: store,
              builder: (BuildContext context, _) => _body(store),
            ),
    );
  }

  Widget _body(FastingStore store) {
    final FastingTotals totals = summarizeTotals(store.entries);
    final FastingMonthSummary month = summarizeMonth(store.entries, _month);
    final String? hijri = fastingHijriLabel(_month);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: <Widget>[
        _TotalCard(totals: totals, month: month),
        const SizedBox(height: 16),
        RedaCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  _MonthArrow(
                    icon: Icons.chevron_right_rounded,
                    tooltip: 'الشهر اللي فات',
                    onTap: () => _shiftMonth(-1),
                    key: const ValueKey<String>('fasting-prev-month'),
                  ),
                  Expanded(
                    child: Column(
                      children: <Widget>[
                        Text(
                          fastingMonthTitle(_month),
                          key: const ValueKey<String>('fasting-month-title'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: RedaColors.ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (hijri != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              hijri,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: RedaColors.muted,
                                fontSize: 11,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  _MonthArrow(
                    icon: Icons.chevron_left_rounded,
                    tooltip: 'الشهر اللي جاي',
                    onTap: () => _shiftMonth(1),
                    key: const ValueKey<String>('fasting-next-month'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: kFastingWeekdayLetters
                    .map(
                      (String letter) => Expanded(
                        child: Text(
                          letter,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: RedaColors.muted,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
              const SizedBox(height: 6),
              ..._grid(store),
              const SizedBox(height: 12),
              const _Legend(),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const _HonestyCard(),
        const SizedBox(height: 12),
        Center(
          child: TextButton.icon(
            key: const ValueKey<String>('fasting-clear-all'),
            onPressed: store.recordedCount == 0 ? null : _confirmClearAll,
            icon: const Icon(Icons.delete_outline_rounded, size: 16),
            label: const Text('مسح السجل كله'),
            style: TextButton.styleFrom(
              foregroundColor: RedaColors.muted,
              textStyle: const TextStyle(fontSize: 12),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _grid(FastingStore store) {
    final List<DateTime?> cells = fastingMonthGrid(_month);
    final List<Widget> rows = <Widget>[];
    for (int start = 0; start < cells.length; start += 7) {
      final List<Widget> row = <Widget>[];
      for (int column = 0; column < 7; column++) {
        final int index = start + column;
        final DateTime? day = index < cells.length ? cells[index] : null;
        row.add(
          Expanded(
            child: day == null
                ? const SizedBox(height: 44)
                : _DayCell(
                    day: day,
                    entry: store.entryFor(day),
                    today: _today,
                    onTap: () => _openDay(day),
                  ),
          ),
        );
      }
      rows.add(Row(children: row));
    }
    return rows;
  }
}

/// عداد الأيام: الرقم الكبير هو عدد الأيام اللي سجلها المستخدم كصيام.
class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.totals, required this.month});

  final FastingTotals totals;
  final FastingMonthSummary month;

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      borderColor: RedaColors.gold.withValues(alpha: 0.38),
      gradient: const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: <Color>[Color(0xFF11402F), RedaColors.card],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                arabicNumber(totals.fasted),
                key: const ValueKey<String>('fasting-total-fasted'),
                style: const TextStyle(
                  color: RedaColors.goldBright,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(width: 8),
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text(
                  'يوم صمت مسجّل',
                  style: TextStyle(color: RedaColors.ink, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            totals.recorded == 0
                ? 'مفيش أي يوم متسجل لحد دلوقتي. دوس على أي يوم في الشهر وابدأ تسجّل.'
                : 'سجلت ${arabicNumber(totals.recorded)} يوم في السجل، '
                    'منهم ${arabicNumber(month.fasted)} يوم صيام في الشهر اللي معروض.',
            style: const TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
          ),
          if (totals.recorded > 0) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _StatPill(
                  label: 'صمت',
                  value: totals.fasted,
                  color: RedaColors.success,
                ),
                _StatPill(
                  label: 'ما صمتش',
                  value: totals.notFasted,
                  color: RedaColors.muted,
                ),
                _StatPill(
                  label: 'بسبب',
                  value: totals.exempt,
                  color: RedaColors.gold,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label, required this.value, required this.color});

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        '${arabicNumber(value)} $label',
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _MonthArrow extends StatelessWidget {
  const _MonthArrow({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      icon: Icon(icon, color: RedaColors.gold, size: 20),
      visualDensity: VisualDensity.compact,
    );
  }
}

/// خانة يوم واحد في شبكة الشهر.
class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.entry,
    required this.today,
    required this.onTap,
  });

  final DateTime day;
  final FastingEntry? entry;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool future = isFutureDay(day, today);
    final bool isToday = fastingDateOnly(day) == fastingDateOnly(today);
    // اليوم الممسوح بيتعرض «مش مسجل» زي اليوم اللي عمره ما اتسجل.
    final FastingState? state =
        entry == null || entry!.state == FastingState.cleared ? null : entry!.state;

    Color background;
    Color border;
    Color textColor;
    switch (state) {
      case FastingState.fasted:
        background = RedaColors.success.withValues(alpha: 0.22);
        border = RedaColors.success.withValues(alpha: 0.65);
        textColor = RedaColors.ink;
      case FastingState.missed:
        background = RedaColors.bgDeep.withValues(alpha: 0.6);
        border = RedaColors.muted.withValues(alpha: 0.45);
        textColor = RedaColors.muted;
      case FastingState.exempt:
        background = RedaColors.gold.withValues(alpha: 0.18);
        border = RedaColors.gold.withValues(alpha: 0.6);
        textColor = RedaColors.goldBright;
      case FastingState.cleared:
      case null:
        background = Colors.transparent;
        border = RedaColors.ink.withValues(alpha: future ? 0.06 : 0.14);
        textColor = future ? RedaColors.muted.withValues(alpha: 0.5) : RedaColors.ink;
    }

    return Padding(
      padding: const EdgeInsets.all(2),
      child: Semantics(
        button: !future,
        label: future ? 'يوم في المستقبل' : fastingDayLabel(day),
        child: GestureDetector(
          key: ValueKey<String>('fasting-day-${fastingDateKey(day)}'),
          onTap: future ? null : onTap,
          child: Container(
            height: 40,
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: isToday ? RedaColors.gold : border,
                width: isToday ? 1.6 : 1,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              arabicNumber(day.day),
              style: TextStyle(
                color: textColor,
                fontSize: 12,
                fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      children: <Widget>[
        _LegendItem(color: RedaColors.success, label: 'صمت'),
        _LegendItem(color: RedaColors.muted, label: 'ما صمتش'),
        _LegendItem(color: RedaColors.gold, label: 'ما صمتش لسبب'),
        _LegendItem(color: RedaColors.ink.withValues(alpha: 0.2), label: 'مش مسجل'),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: color.withValues(alpha: 0.7)),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(color: RedaColors.muted, fontSize: 10.5)),
      ],
    );
  }
}

/// بيقول بصراحة إيه اللي التطبيق بيعرفه وإيه اللي مش بيعرفه.
class _HonestyCard extends StatelessWidget {
  const _HonestyCard();

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      borderColor: RedaColors.gold.withValues(alpha: 0.2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const <Widget>[
          SectionHeader(title: 'إيه اللي السجل بيعرفه'),
          Text(
            'السجل بيسجّل اللي انت بتختاره بنفسك، وبس. مفيش فتوى هنا: '
            'التطبيق مش بيقولك إيه المطلوب منك، ولا بيحكم على الأعذار، '
            'والأسباب دي مجرد وصف للي اخترته.',
            style: TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.9),
          ),
          SizedBox(height: 10),
          Text(
            'التطبيق مش عارف لو اليوم كان رمضان ولا تطوّع، ومش بيعرف إذا كان '
            'عليك قضاء ولا لأ. الأيام اللي مش مسجلة بتفضل «مش مسجلة»، ومش '
            'بنحسبها صيام ولا فطر.',
            style: TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.9),
          ),
          SizedBox(height: 10),
          Text(
            'كل ده محفوظ على الجهاز بس: مفيش حساب، ومفيش رفع لأي سيرفر، '
            'وبيفضل موجود بعد ما تقفل التطبيق وتفتحه.',
            style: TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.9),
          ),
        ],
      ),
    );
  }
}

/// نافذة تسجيل يوم واحد.
class _DaySheet extends StatefulWidget {
  const _DaySheet({required this.store, required this.day, required this.entry});

  final FastingStore store;
  final DateTime day;
  final FastingEntry? entry;

  @override
  State<_DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends State<_DaySheet> {
  late FastingState? _state = widget.entry?.isRecorded == true ? widget.entry!.state : null;
  late FastingReason? _reason = widget.entry?.reason;
  late final TextEditingController _note =
      TextEditingController(text: widget.entry?.note ?? '');

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final FastingState? state = _state;
    if (state == null) return;
    final NavigatorState navigator = Navigator.of(context);
    await widget.store.setEntry(
      widget.day,
      state: state,
      reason: state == FastingState.exempt ? (_reason ?? FastingReason.other) : null,
      note: _note.text,
    );
    if (!mounted) return;
    navigator.pop();
  }

  Future<void> _clear() async {
    final NavigatorState navigator = Navigator.of(context);
    await widget.store.clearEntry(widget.day);
    if (!mounted) return;
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final bool hasEntry = widget.entry?.isRecorded ?? false;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                fastingDayLabel(widget.day),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: RedaColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: FastingState.values
                    .map(
                      (FastingState state) => Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: _StateChoice(
                            key: ValueKey<String>('fasting-pick-${state.storageKey}'),
                            label: state.shortLabel,
                            selected: _state == state,
                            onTap: () => setState(() {
                              _state = state;
                              if (state == FastingState.exempt && _reason == null) {
                                _reason = FastingReason.other;
                              }
                            }),
                          ),
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
              if (_state == FastingState.exempt) ...<Widget>[
                const SizedBox(height: 16),
                const Text(
                  'السبب (بتختاره انت، والتطبيق مش بيحكم عليه)',
                  style: TextStyle(color: RedaColors.muted, fontSize: 11.5),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: FastingReason.values
                      .map(
                        (FastingReason reason) => ChoiceChip(
                          key: ValueKey<String>('fasting-reason-${reason.storageKey}'),
                          label: Text(reason.label),
                          selected: _reason == reason,
                          onSelected: (_) => setState(() => _reason = reason),
                          labelStyle: TextStyle(
                            color: _reason == reason ? kOnGold : RedaColors.ink,
                            fontSize: 12,
                          ),
                          selectedColor: RedaColors.gold,
                          backgroundColor: RedaColors.bgDeep,
                          side: BorderSide(
                            color: RedaColors.gold.withValues(alpha: 0.3),
                          ),
                          showCheckmark: false,
                        ),
                      )
                      .toList(growable: false),
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                key: const ValueKey<String>('fasting-note'),
                controller: _note,
                maxLength: 120,
                style: const TextStyle(color: RedaColors.ink, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'ملاحظة (اختياري)',
                  labelStyle: const TextStyle(color: RedaColors.muted, fontSize: 12),
                  filled: true,
                  fillColor: RedaColors.bgDeep,
                  counterStyle: const TextStyle(color: RedaColors.muted, fontSize: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: RedaColors.gold.withValues(alpha: 0.25),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              GoldButton(
                key: const ValueKey<String>('fasting-save'),
                label: 'حفظ',
                icon: Icons.check_rounded,
                onTap: _state == null ? null : _save,
              ),
              if (hasEntry) ...<Widget>[
                const SizedBox(height: 8),
                TextButton(
                  key: const ValueKey<String>('fasting-clear'),
                  onPressed: _clear,
                  style: TextButton.styleFrom(foregroundColor: RedaColors.muted),
                  child: const Text('مسح تسجيل اليوم ده'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StateChoice extends StatelessWidget {
  const _StateChoice({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? RedaColors.gold.withValues(alpha: 0.9)
                : RedaColors.bgDeep.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? RedaColors.goldBright
                  : RedaColors.gold.withValues(alpha: 0.3),
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? kOnGold : RedaColors.ink,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
