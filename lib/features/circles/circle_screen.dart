import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/reda_card.dart';
import '../../quran/quran_models.dart' show arabicNumber;
import 'circle_juz_screen.dart';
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
                if (widget.controller.status == CirclesStatus.cached) ...<Widget>[
                  const SizedBox(height: 12),
                  _CachedNote(stuck: widget.controller.cacheStuck),
                ],
                if (widget.controller.status == CirclesStatus.offline) ...<Widget>[
                  const SizedBox(height: 12),
                  const _OfflineNote(),
                ],
                if (widget.controller.status == CirclesStatus.error) ...<Widget>[
                  const SizedBox(height: 12),
                  _FailureNote(message: widget.controller.errorMessage),
                ],
                if (circle.khatmaCount > 0) ...<Widget>[
                  const SizedBox(height: 12),
                  _KhatmaCard(circle: circle),
                ],
                const SizedBox(height: 16),
                _JuzGrid(
                  circle: circle,
                  uid: widget.controller.uid,
                  busyJuz: widget.controller.busyJuz,
                  onTap: _onJuzTap,
                  onLongPress: _onJuzLongPress,
                ),
                const SizedBox(height: 18),
                _MembersCard(
                  circle: circle,
                  uid: widget.controller.uid,
                  busy: widget.controller.busy,
                  onRemove: _removeMember,
                ),
                const SizedBox(height: 18),
                _VisibilityCard(
                  circle: circle,
                  isOwner: widget.controller.isOwner,
                  busy: widget.controller.busy,
                  onChanged: _setVisibility,
                ),
                const SizedBox(height: 18),
                _InviteCard(code: _inviteCode, failed: _codeFailed),
                const SizedBox(height: 18),
                _MembershipCard(
                  circle: circle,
                  isOwner: widget.controller.isOwner,
                  busy: widget.controller.busy,
                  onLeave: _leaveCircle,
                  onDelete: _deleteCircle,
                ),
              ],
            ),
    );
  }

  Future<void> _onJuzTap(JuzSlot slot) async {
    final bool mine = slot.isMine(widget.controller.uid);
    if (!mine) {
      if (!slot.isAvailable) {
        _snack('الجزء ${arabicNumber(slot.number)} مع ${slot.ownerName ?? 'حد تاني'}.');
        return;
      }
      await _claim(slot.number);
      return;
    }
    // الجزء بتاعي: الدوسة التانية بتفتح الجزء نفسه، وفي آخره زر «تم».
    await _openJuz(slot);
  }

  /// بيفتح الجزء للقراءة. اللي بيرجع true معناه إنه اتسجّل كمكتمل من جوّه.
  Future<void> _openJuz(JuzSlot slot) async {
    final bool? finished = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) => CircleJuzScreen(
          controller: widget.controller,
          slot: slot,
        ),
      ),
    );
    if (!mounted) return;
    if (finished == true) {
      _snack('تم إنهاء الجزء ${arabicNumber(slot.number)}. جزاك الله خير.');
    }
  }

  /// ضغطة طويلة على جزء بتاعك: تسيبه لحد تاني، أو تسجّله مكتمل من غير قراءة.
  Future<void> _onJuzLongPress(JuzSlot slot) async {
    if (!slot.isMine(widget.controller.uid)) return;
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
      await _act(slot.number, () => widget.controller.markDone(slot), 'تم إنهاء الجزء.');
    } else if (action == 'release') {
      await _act(slot.number, () => widget.controller.release(slot), 'تم فك الحجز.');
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

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  /// تأكيد قبل أي حاجة مش بترجع. بيرجع true لو المستخدم وافق.
  Future<bool> _confirm({
    required String title,
    required String body,
    required String confirmLabel,
  }) async {
    final bool? answer = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(title),
        content: Text(
          body,
          style: const TextStyle(fontSize: 13, height: 1.8),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirmLabel, style: const TextStyle(color: RedaColors.danger)),
          ),
        ],
      ),
    );
    return answer ?? false;
  }

  Future<void> _leaveCircle() async {
    final Circle? circle = widget.controller.circle;
    if (circle == null) {
      return;
    }
    final bool confirmed = await _confirm(
      title: 'خروج من الحلقة',
      body: 'هتخرج من «${circle.name}».\n\n'
          'الأجزاء اللي حجزتها ولسه ما خلصتهاش هترجع متاحة لحد تاني يقراها. '
          'الأجزاء اللي خلّصتها بتفضل محسوبة في الختمة باسمك.\n\n'
          'الحلقة نفسها بتفضل شغالة لباقي الأعضاء، وهتختفي من «حلقاتي».',
      confirmLabel: 'تأكيد الخروج',
    );
    if (!confirmed || !mounted) {
      return;
    }
    final bool done = await widget.controller.leaveCircle();
    if (!mounted) {
      return;
    }
    if (!done) {
      _snack(widget.controller.errorMessage.isEmpty ? 'الخروج ما تمش.' : widget.controller.errorMessage);
      return;
    }
    _snack('خرجت من «${circle.name}».');
    Navigator.of(context).pop();
  }

  Future<void> _deleteCircle() async {
    final Circle? circle = widget.controller.circle;
    if (circle == null) {
      return;
    }
    final bool confirmed = await _confirm(
      title: 'حذف الحلقة',
      body: '«${circle.name}» هتتحذف لكل الأعضاء.\n\n'
          'اللي هيحصل: الحلقة هتختفي من قايمة كل عضو، كود الدعوة هيبقى ملغي، '
          'وكل الأجزاء اللي اتحجزت هتتشال. التقدّم كله وأسماء اللي قراوا هيتضيعوا.\n\n'
          'الحذف مفيش رجوع فيه.',
      confirmLabel: 'تأكيد الحذف',
    );
    if (!confirmed || !mounted) {
      return;
    }
    final bool done = await widget.controller.deleteCircle();
    if (!mounted) {
      return;
    }
    if (!done) {
      _snack(widget.controller.errorMessage.isEmpty ? 'الحذف ما تمش.' : widget.controller.errorMessage);
      return;
    }
    _snack('اتحذفت «${circle.name}».');
    Navigator.of(context).pop();
  }

  Future<void> _setVisibility(bool isPublic) async {
    final bool done = await widget.controller.setVisibility(isPublic);
    if (!mounted) {
      return;
    }
    if (!done) {
      _snack(widget.controller.errorMessage.isEmpty ? 'التغيير ما تمش.' : widget.controller.errorMessage);
      return;
    }
    _snack(isPublic
        ? 'الختمة بقت عامة، وأي حد في التطبيق يقدر يلاقيها.'
        : 'الختمة بقت خاصة، ومحدش يوصلها غير بالكود.');
  }

  Future<void> _removeMember(CircleMember member) async {
    final Circle? circle = widget.controller.circle;
    if (circle == null) {
      return;
    }
    final bool confirmed = await _confirm(
      title: 'شيل ${member.name}',
      body: 'هتشيل «${member.name}» من «${circle.name}».\n\n'
          'الأجزاء اللي حجزها ولسه ما خلصهاش هترجع متاحة. اللي خلّصها بتفضل '
          'محسوبة في الختمة.\n\n'
          'لو لسه معاه كود الدعوة، يقدر ينضم تاني بيه — الكود مش بيتغيّر.',
      confirmLabel: 'شيله',
    );
    if (!confirmed || !mounted) {
      return;
    }
    final bool done = await widget.controller.removeMember(member.uid);
    if (!mounted) {
      return;
    }
    if (!done) {
      _snack(widget.controller.errorMessage.isEmpty ? 'الشيل ما تمش.' : widget.controller.errorMessage);
      return;
    }
    _snack('اتشال «${member.name}» من الحلقة.');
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
          if (circle.khatmaCount > 0) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              'ختمات مكتملة: ${arabicNumber(circle.khatmaCount)} · الجولة الحالية: ${arabicNumber(circle.round)}',
              style: const TextStyle(color: RedaColors.success, fontSize: 11.5),
            ),
          ],
        ],
      ),
    );
  }
}

class _CachedNote extends StatelessWidget {
  const _CachedNote({required this.stuck});

  /// السيرفر عدّى وقت الانتظار من غير ما يبعت نسخته.
  final bool stuck;

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      child: Text(
        stuck
            ? 'اللي بتشوفه محفوظ على الجهاز، ومقدرناش نوصل بسيرفر الختمات لحد دلوقتي. '
                'الحجز والفك محتاجين السيرفر، فهما واقفين لحد ما يرجع.'
            : 'اللي بتشوفه محفوظ على الجهاز من آخر مرة، وبنحدّثه دلوقتي من السيرفر.',
        style: const TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.7),
      ),
    );
  }
}

class _FailureNote extends StatelessWidget {
  const _FailureNote({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      borderColor: RedaColors.danger.withValues(alpha: 0.4),
      child: Text(
        message.isEmpty ? 'حصلت مشكلة، والعملية ما تمتش.' : message,
        style: const TextStyle(color: RedaColors.danger, fontSize: 12, height: 1.7),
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

class _KhatmaCard extends StatelessWidget {
  const _KhatmaCard({required this.circle});

  final Circle circle;

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      borderColor: RedaColors.success.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.verified_rounded, size: 18, color: RedaColors.success),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'اتختمت ${arabicNumber(circle.khatmaCount)} مرة',
                  style: const TextStyle(
                    color: RedaColors.success,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            circle.completed == 0
                ? 'الختمة اللي فاتت كملت، ودي الختمة رقم ${arabicNumber(circle.round)} بدأت من الأول. '
                    'العدد ده بيتحسب لما الـ٣٠ جزء يكملوا فعلاً.'
                : 'كل ما الـ٣٠ جزء يكملوا، العدد بيزيد واحد وختمة جديدة تبدأ من الأول. '
                    'العدد ده بيتحسب لما الـ٣٠ جزء يكملوا فعلاً.',
            style: const TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
          ),
        ],
      ),
    );
  }
}

/// الرؤية: صاحب الختمة بيختار عامة أو خاصة، والكلام مكتوب صريح قبل الاختيار.
class _VisibilityCard extends StatelessWidget {
  const _VisibilityCard({
    required this.circle,
    required this.isOwner,
    required this.busy,
    required this.onChanged,
  });

  final Circle circle;
  final bool isOwner;
  final bool busy;
  final ValueChanged<bool> onChanged;

  static const String publicCopy =
      'أي حد بيستخدم التطبيق هيشوف الختمة دي في «الختمات المفتوحة»، ويقدر يخش يختم '
      'معاكم من غير كود.';

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'مين يقدر يلاقي الختمة',
            style: TextStyle(color: RedaColors.ink, fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (isOwner)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: circle.isPublic,
              onChanged: busy ? null : onChanged,
              title: const Text(
                'ختمة عامة',
                style: TextStyle(color: RedaColors.ink, fontSize: 13.5),
              ),
              subtitle: const Text(
                '$publicCopy سيبها مقفولة لو عايز الناس يخشوا بالكود بس.',
                style: TextStyle(color: RedaColors.muted, fontSize: 11.5, height: 1.7),
              ),
            )
          else
            Text(
              circle.isPublic
                  ? 'الختمة دي عامة، فأي حد في التطبيق يقدر يلاقيها ويختم معاكم. الأعضاء وأسماؤهم مش ظاهرين لحد بره الختمة.'
                  : 'الختمة دي خاصة، ومحدش يوصلها غير بكود الدعوة.',
              style: const TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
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
    required this.onLongPress,
  });

  final Circle circle;
  final String uid;
  final int? busyJuz;
  final ValueChanged<JuzSlot> onTap;
  final ValueChanged<JuzSlot> onLongPress;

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
          onLongPress: busy ? null : () => onLongPress(slot),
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
                    circle.juzOwnerLeft(slot)
                        ? '${slot.ownerName ?? ''} (خرج)'
                        : (slot.ownerName ?? slot.state.label),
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
            'ابعت الكود ده لأصحابك، وهما ينضموا بيه من «خاتمة قرآن».',
            style: TextStyle(color: RedaColors.muted, fontSize: 11.5, height: 1.7),
          ),
        ],
      ),
    );
  }
}

/// الأعضاء: مين في الحلقة، ومين صاحبها، وشيل عضو لو انت صاحبها.
class _MembersCard extends StatelessWidget {
  const _MembersCard({
    required this.circle,
    required this.uid,
    required this.busy,
    required this.onRemove,
  });

  final Circle circle;
  final String uid;
  final bool busy;
  final ValueChanged<CircleMember> onRemove;

  @override
  Widget build(BuildContext context) {
    final bool iAmOwner = circle.isOwner(uid);
    return RedaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'الأعضاء',
                  style: TextStyle(color: RedaColors.ink, fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                arabicNumber(circle.memberCount),
                style: const TextStyle(color: RedaColors.muted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (circle.members.isEmpty)
            const Text(
              'بيتحمّل…',
              style: TextStyle(color: RedaColors.muted, fontSize: 12),
            )
          else
            for (final CircleMember member in circle.members)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        member.name.trim().isEmpty ? 'عضو' : member.name,
                        style: const TextStyle(color: RedaColors.ink, fontSize: 13),
                      ),
                    ),
                    if (member.isOwner)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: RedaColors.gold.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: RedaColors.gold.withValues(alpha: 0.35)),
                        ),
                        child: const Text(
                          'صاحب الحلقة',
                          style: TextStyle(color: RedaColors.gold, fontSize: 10.5),
                        ),
                      ),
                    if (iAmOwner && !member.isOwner)
                      IconButton(
                        tooltip: 'شيل ${member.name}',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.person_remove_rounded, size: 18, color: RedaColors.danger),
                        onPressed: busy ? null : () => onRemove(member),
                      ),
                  ],
                ),
              ),
          if (iAmOwner) ...<Widget>[
            const SizedBox(height: 6),
            const Text(
              'انت صاحب الحلقة، فتقدر تشيل أي عضو. اللي بيشيل عضو بيشيل حجزه، مش قرايته اللي خلّصها.',
              style: TextStyle(color: RedaColors.muted, fontSize: 11.5, height: 1.7),
            ),
          ],
        ],
      ),
    );
  }
}

/// الخروج من الحلقة أو حذفها، مع توضيح اللي هيضيع قبل التأكيد.
class _MembershipCard extends StatelessWidget {
  const _MembershipCard({
    required this.circle,
    required this.isOwner,
    required this.busy,
    required this.onLeave,
    required this.onDelete,
  });

  final Circle circle;
  final bool isOwner;
  final bool busy;
  final VoidCallback onLeave;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      borderColor: RedaColors.danger.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            isOwner ? 'حذف الحلقة' : 'الخروج من الحلقة',
            style: const TextStyle(
              color: RedaColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isOwner
                ? 'انت صاحب الحلقة، ومفيش خروج لصاحبها — لو مش عايز تكمّل، احذفها. '
                    'الحذف بيشيلها من عند كل الأعضاء، ومفيش رجوع فيه.'
                : 'لو مش عايز تكمّل، تقدر تخرج. الأجزاء اللي خلّصتها بتفضل محسوبة في الختمة، '
                    'واللي حجزتها ولسه ما خلصتهاش بترجع متاحة لحد تاني.',
            style: const TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: busy ? null : (isOwner ? onDelete : onLeave),
              style: TextButton.styleFrom(foregroundColor: RedaColors.danger),
              icon: Icon(
                isOwner ? Icons.delete_forever_rounded : Icons.logout_rounded,
                size: 18,
              ),
              label: Text(isOwner ? 'احذف الحلقة' : 'اخرج من الحلقة'),
            ),
          ),
        ],
      ),
    );
  }
}
