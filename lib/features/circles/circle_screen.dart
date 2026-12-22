import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/reda_card.dart';
import '../../quran/quran_models.dart' show arabicNumber;
import 'circle_models.dart';
import 'circles_controller.dart';

/// شاشة الختمة: الـ٣٠ جزء بحالتهم، والتقدّم، والحجز والفك.
class CircleScreen extends StatefulWidget {
  const CircleScreen({super.key, required this.controller, required this.circleId});

  final CirclesController controller;
  final String circleId;

  @override
  State<CircleScreen> createState() => _CircleScreenState();
}

class _CircleScreenState extends State<CircleScreen> {
  String? _inviteCode;
  bool _codeFailed = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChange);
    widget.controller.openCircle(widget.circleId);
    _loadInviteCode();
  }

  void _onChange() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChange);
    super.dispose();
  }

  Future<void> _loadInviteCode() async {
    try {
      final String? code = await widget.controller.inviteCode(widget.circleId);
      if (mounted) {
        setState(() {
          _inviteCode = code;
          _codeFailed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _codeFailed = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Circle? circle = widget.controller.circle;
    return Scaffold(
      backgroundColor: RedaColors.bg,
      appBar: AppBar(title: Text(circle?.name ?? 'الحلقة')),
      body: circle == null
          ? const Center(
              child: CircularProgressIndicator(strokeWidth: 2, color: RedaColors.gold),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: <Widget>[
                _ProgressCard(circle: circle),
                if (widget.controller.status == CirclesStatus.offline) ...<Widget>[
                  const SizedBox(height: 12),
                  const _OfflineNote(),
                ],
                if (circle.isComplete) ...<Widget>[
                  const SizedBox(height: 12),
                  _CompleteCard(
                    busy: widget.controller.busy,
                    onRestart: _startNewCircle,
                  ),
                ],
                const SizedBox(height: 16),
                _JuzGrid(
                  circle: circle,
                  uid: widget.controller.uid,
                  busyJuz: widget.controller.busyJuz,
                  onTap: _onJuzTap,
                ),
                const SizedBox(height: 18),
                _InviteCard(code: _inviteCode, failed: _codeFailed),
              ],
            ),
    );
  }

  Future<void> _onJuzTap(JuzSlot slot) async {
    final bool mine = slot.isMine(widget.controller.uid);
    if (!mine) {
      if (!slot.isAvailable) {
        _snack('الجزء ${arabicNumber(slot.number)} مع ${slot.ownerName ?? 'حد تاني'}.');
      }
      if (!slot.isAvailable) {
        return;
      }
      await _claim(slot.number);
      return;
    }
    if (slot.state == JuzState.done) {
      _snack('الجزء ${arabicNumber(slot.number)} خلص. جزاك الله خير.');
      return;
    }
    final String? action = await showModalBottomSheet<String>(
      context: context,
      builder: (BuildContext context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.check_circle_outline_rounded, color: RedaColors.success),
              title: const Text('خلّصت قراءة الجزء'),
              onTap: () => Navigator.of(context).pop('done'),
            ),
            ListTile(
              leading: const Icon(Icons.undo_rounded, color: RedaColors.gold),
              title: const Text('سيبه لحد تاني'),
              onTap: () => Navigator.of(context).pop('release'),
            ),
            ListTile(
              leading: const Icon(Icons.close_rounded, color: RedaColors.muted),
              title: const Text('إلغاء'),
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
    if (action == 'done') {
      await _act(slot.number, () => widget.controller.markDone(slot.number), 'تم إنهاء الجزء.');
    } else if (action == 'release') {
      await _act(slot.number, () => widget.controller.release(slot.number), 'تم فك الحجز.');
    }
  }

  Future<void> _claim(int number) async {
    await _act(number, () => widget.controller.claim(number), 'اتحجز لك الجزء ${arabicNumber(number)}.');
  }

  Future<void> _act(int number, Future<bool> Function() action, String success) async {
    final bool ok = await action();
    if (!mounted) {
      return;
    }
    _snack(ok ? success : widget.controller.errorMessage);
  }

  Future<void> _startNewCircle() async {
    final Circle? created = await widget.controller.startNewCircle();
    if (!mounted) {
      return;
    }
    if (created == null) {
      _snack(widget.controller.errorMessage.isEmpty ? 'الختمة الجديدة ما اتعملتش.' : widget.controller.errorMessage);
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => CircleScreen(
          controller: widget.controller,
          circleId: created.id,
        ),
      ),
    );
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.circle});

  final Circle circle;

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'خلصت ${arabicNumber(circle.completed)} من ${arabicNumber(kTotalJuz)} جزء',
                  style: const TextStyle(
                    color: RedaColors.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${arabicNumber(circle.progressPercent)}٪',
                style: const TextStyle(color: RedaColors.gold, fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: circle.progress,
              minHeight: 8,
              backgroundColor: RedaColors.cardAlt,
              valueColor: const AlwaysStoppedAnimation<Color>(RedaColors.gold),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'قيد القراءة: ${arabicNumber(circle.reading)} · متاح: ${arabicNumber(circle.available)} · '
            'مشاركين: ${arabicNumber(circle.memberCount)}',
            style: const TextStyle(color: RedaColors.muted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _OfflineNote extends StatelessWidget {
  const _OfflineNote();

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      borderColor: RedaColors.gold.withValues(alpha: 0.4),
      child: const Text(
        'مفيش اتصال بالإنترنت. اللي بتشوفه آخر نسخة محفوظة، والحجز والفك محتاجين نت.',
        style: TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.7),
      ),
    );
  }
}

class _CompleteCard extends StatelessWidget {
  const _CompleteCard({required this.busy, required this.onRestart});

  final bool busy;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      borderColor: RedaColors.success.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'الختمة كملت',
            style: TextStyle(color: RedaColors.success, fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            'الـ٣٠ جزء خلصوا. تقبّل الله. تقدر تبدأ ختمة جديدة، والحلقة دي هتفضل محفوظة في حلقاتي.',
            style: TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
          ),
          const SizedBox(height: 12),
          GoldButton(
            label: 'ابدأ ختمة جديدة',
            icon: Icons.autorenew_rounded,
            onTap: busy ? null : onRestart,
          ),
        ],
      ),
    );
  }
}

class _JuzGrid extends StatelessWidget {
  const _JuzGrid({
    required this.circle,
    required this.uid,
    required this.busyJuz,
    required this.onTap,
  });

  final Circle circle;
  final String uid;
  final int? busyJuz;
  final ValueChanged<JuzSlot> onTap;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.45,
      ),
      itemCount: circle.slots.length,
      itemBuilder: (BuildContext context, int index) {
        final JuzSlot slot = circle.slots[index];
        final Color accent = switch (slot.state) {
          JuzState.done => RedaColors.success,
          JuzState.reading => RedaColors.gold,
          JuzState.available => RedaColors.muted,
        };
        final bool mine = slot.isMine(uid);
        final bool busy = busyJuz == slot.number;
        return InkWell(
          onTap: busy ? null : () => onTap(slot),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            decoration: BoxDecoration(
              color: RedaColors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: accent.withValues(alpha: mine ? 0.75 : 0.3),
                width: mine ? 1.6 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  'الجزء ${arabicNumber(slot.number)}',
                  style: const TextStyle(
                    color: RedaColors.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                if (busy)
                  const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 2, color: RedaColors.gold),
                  )
                else
                  Text(
                    slot.ownerName ?? slot.state.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: accent, fontSize: 10.5),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _InviteCard extends StatelessWidget {
  const _InviteCard({required this.code, required this.failed});

  final String? code;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'كود الدعوة',
            style: TextStyle(color: RedaColors.ink, fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (failed)
            const Text(
              'مش قادرين نجيب الكود دلوقتي.',
              style: TextStyle(color: RedaColors.muted, fontSize: 12),
            )
          else if (code == null)
            const Text(
              'بيتحمّل…',
              style: TextStyle(color: RedaColors.muted, fontSize: 12),
            )
          else
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    code!,
                    style: const TextStyle(
                      color: RedaColors.gold,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 4,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy_rounded, size: 18, color: RedaColors.muted),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: code!));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('اتنسخ الكود.')),
                      );
                    }
                  },
                ),
              ],
            ),
          const SizedBox(height: 6),
          const Text(
            'ابعت الكود ده لأصحابك، وهما ينضموا بيه من «حلقات رضا».',
            style: TextStyle(color: RedaColors.muted, fontSize: 11.5, height: 1.7),
          ),
        ],
      ),
    );
  }
}
