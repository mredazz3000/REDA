import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../../quran/quran_models.dart' show arabicNumber;
import 'circle_models.dart';
import 'circle_screen.dart';
import 'circles_controller.dart';

/// خاتمة قرآن: ختمة جماعية، جزء لكل واحد، ومحجوز على السيرفر.
class CirclesScreen extends StatefulWidget {
  const CirclesScreen({super.key, this.controller});

  /// الاختبارات بتبعت كنترولر بمستودع وهمي، والتطبيق بيعمل واحد بنفسه.
  final CirclesController? controller;

  @override
  State<CirclesScreen> createState() => _CirclesScreenState();
}

class _CirclesScreenState extends State<CirclesScreen> {
  late final CirclesController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? CirclesController();
    _controller.addListener(_onChange);
    // التهيئة بعد أول إطار: الكنترولر بيبلّغ عن حالة «تحميل» فورًا، والإبلاغ
    // ده جوه initState معناه setState أثناء البناء.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _controller.init();
      }
    });
  }

  void _onChange() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onChange);
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RedaPage(
      title: 'خاتمة قرآن',
      subtitle: 'ختمة جماعية، جزء لكل واحد',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: <Widget>[
          if (_controller.status == CirclesStatus.loading) const _LoadingCard(),
          if (_controller.status == CirclesStatus.cached)
            _CachedCard(stuck: _controller.cacheStuck),
          if (_controller.status == CirclesStatus.offline) const _OfflineCard(),
          if (_controller.status == CirclesStatus.error) _ErrorCard(message: _controller.errorMessage),
          if (!_controller.hasDisplayName) _NameCard(controller: _controller),
          const SizedBox(height: 16),
          _MyCirclesCard(controller: _controller, onOpen: _openCircle),
          const SizedBox(height: 18),
          GoldButton(
            label: 'إنشاء ختمة',
            icon: Icons.add_rounded,
            onTap: _controller.busy ? null : _createCircle,
          ),
          const SizedBox(height: 10),
          Center(
            child: SoftButton(
              label: 'انضم بكود',
              icon: Icons.qr_code_scanner_rounded,
              onTap: _controller.busy ? null : _joinByCode,
            ),
          ),
          const SizedBox(height: 22),
          _OpenCirclesCard(
            controller: _controller,
            onJoin: _joinOpenCircle,
            onOpen: _openCircle,
          ),
          const SizedBox(height: 22),
          const _HowItWorksCard(),
        ],
      ),
    );
  }

  Future<void> _openCircle(String circleId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CircleScreen(controller: _controller, circleId: circleId),
      ),
    );
    _controller.closeCircle();
  }

  Future<void> _createCircle() async {
    if (!_controller.hasDisplayName) {
      _snack('اكتب اسمك الأول في الكارت اللي فوق، عشان الناس تعرف مين بيقرأ.');
      return;
    }
    final ({String name, bool isPublic})? answer = await _askNewCircle();
    if (answer == null) {
      return;
    }
    final Circle? created =
        await _controller.createCircle(answer.name, isPublic: answer.isPublic);
    if (!mounted) {
      return;
    }
    if (created == null) {
      _snack(_controller.errorMessage.isEmpty ? 'الختمة ما اتعملتش.' : _controller.errorMessage);
      return;
    }
    await _openCircle(created.id);
  }

  Future<void> _joinByCode() async {
    if (!_controller.hasDisplayName) {
      _snack('اكتب اسمك الأول في الكارت اللي فوق، عشان الناس تعرف مين بيقرأ.');
      return;
    }
    final String? code = await _askText(
      title: 'كود الدعوة',
      hint: '٦ حروف أو أرقام',
      confirm: 'انضم',
    );
    if (code == null) {
      return;
    }
    final Circle? joined = await _controller.joinByCode(code);
    if (!mounted) {
      return;
    }
    if (joined == null) {
      _snack(_controller.errorMessage.isEmpty ? 'الانضمام ما تمش.' : _controller.errorMessage);
      return;
    }
    await _openCircle(joined.id);
  }

  Future<void> _joinOpenCircle(CircleSummary summary) async {
    if (!_controller.hasDisplayName) {
      _snack('اكتب اسمك الأول في الكارت اللي فوق، عشان الناس تعرف مين بيقرأ.');
      return;
    }
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text('تنضم لـ«${summary.name}»؟'),
        content: const Text(
          'الختمة دي عامة، فأي حد في التطبيق يقدر يشوفها. لو انضميت، هتبقى عضو فيها '
          'وتقدر تحجز جزء وتختم معاهم.',
          style: TextStyle(fontSize: 13, height: 1.8),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('انضم'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    final Circle? joined = await _controller.joinPublic(summary.id);
    if (!mounted) {
      return;
    }
    if (joined == null) {
      _snack(_controller.errorMessage.isEmpty ? 'الانضمام ما تمش.' : _controller.errorMessage);
      return;
    }
    await _openCircle(joined.id);
  }

  /// اسم الختمة ورؤيتها في نفس الشاشة، والكلام عن العامة مكتوب صريح.
  Future<({String name, bool isPublic})?> _askNewCircle() {
    final TextEditingController field = TextEditingController();
    bool isPublic = false;
    return showDialog<({String name, bool isPublic})>(
      context: context,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) => AlertDialog(
          title: const Text('اسم الختمة'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              TextField(
                controller: field,
                autofocus: true,
                textAlign: TextAlign.right,
                decoration: const InputDecoration(hintText: 'مثال: ختمة رمضان'),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: isPublic,
                onChanged: (bool value) => setState(() => isPublic = value),
                title: const Text('ختمة عامة', style: TextStyle(fontSize: 13.5)),
                subtitle: const Text(
                  'أي حد بيستخدم التطبيق هيشوف الختمة دي في «الختمات المفتوحة»، ويقدر يخش '
                  'يختم معاكم من غير كود. سيبها مقفولة لو عايز الناس يخشوا بالكود بس.',
                  style: TextStyle(fontSize: 11.5, height: 1.7),
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop((name: field.text, isPublic: isPublic)),
              child: const Text('أنشئ'),
            ),
          ],
        ),
      ),
    );
  }

  Future<String?> _askText({
    required String title,
    required String hint,
    required String confirm,
  }) {
    final TextEditingController field = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: field,
          autofocus: true,
          textAlign: TextAlign.right,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(field.text),
            child: Text(confirm),
          ),
        ],
      ),
    );
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    return const RedaCard(
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: RedaColors.gold),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'بيجهّز الختمات…',
              style: TextStyle(color: RedaColors.muted, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _CachedCard extends StatelessWidget {
  const _CachedCard({required this.stuck});

  /// السيرفر عدّى وقت الانتظار من غير ما يبعت نسخته.
  final bool stuck;

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(Icons.sync_rounded, size: 16, color: RedaColors.muted),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'بنحدّث الختمات',
                  style: TextStyle(color: RedaColors.ink, fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            stuck
                ? 'اللي بتشوفه هنا محفوظ على الجهاز، ومقدرناش نوصل بسيرفر الختمات لحد دلوقتي. '
                    'الحجز والفك محتاجين السيرفر، فهما واقفين لحد ما يرجع.'
                : 'اللي بتشوفه هنا محفوظ على الجهاز من آخر مرة، وبنحدّثه دلوقتي من السيرفر.',
            style: const TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
          ),
        ],
      ),
    );
  }
}

class _OfflineCard extends StatelessWidget {
  const _OfflineCard();

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      borderColor: RedaColors.gold.withValues(alpha: 0.4),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.wifi_off_rounded, size: 16, color: RedaColors.goldDeep),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'مفيش اتصال بالإنترنت',
                  style: TextStyle(color: RedaColors.ink, fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          Text(
            'الختمات محتاجة نت عشان الأجزاء تتحجز في مكان واحد. باقي التطبيق — القرآن والأذكار '
            'ومواقيت الصلاة — شغال عادي من غير نت. اللي بتشوفه هنا آخر نسخة محفوظة.',
            style: TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      borderColor: RedaColors.danger.withValues(alpha: 0.4),
      child: Text(
        message.isEmpty ? 'حصلت مشكلة.' : message,
        style: const TextStyle(color: RedaColors.danger, fontSize: 12.5, height: 1.7),
      ),
    );
  }
}

class _NameCard extends StatefulWidget {
  const _NameCard({required this.controller});

  final CirclesController controller;

  @override
  State<_NameCard> createState() => _NameCardState();
}

class _NameCardState extends State<_NameCard> {
  final TextEditingController _field = TextEditingController();

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'اسمك في الختمة',
            style: TextStyle(color: RedaColors.ink, fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'من غير حساب ولا تسجيل دخول. الاسم ده هو اللي هيظهر جنب الجزء اللي بتقراه.',
            style: TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.7),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _field,
            textAlign: TextAlign.right,
            decoration: const InputDecoration(hintText: 'اكتب اسمك'),
          ),
          const SizedBox(height: 10),
          GoldButton(
            label: 'احفظ الاسم',
            onTap: () async {
              final bool ok = await widget.controller.saveDisplayName(_field.text);
              if (!ok && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(widget.controller.errorMessage)),
                );
              }
            },
          ),
        ],
      ),
    );
  }
}

/// سطر واحد في أي قايمة ختمات: الاسم، عدد الختمات الكاملة، وتقدّم الجولة.
class _CircleRow extends StatelessWidget {
  const _CircleRow({
    required this.summary,
    required this.onTap,
    this.trailing,
  });

  final CircleSummary summary;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    summary.name,
                    style: const TextStyle(color: RedaColors.ink, fontSize: 13),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    summary.khatmaCount > 0
                        ? 'اتختمت ${arabicNumber(summary.khatmaCount)} مرة · '
                            '${arabicNumber(summary.completed)} من ${arabicNumber(kTotalJuz)}'
                        : '${arabicNumber(summary.completed)} من ${arabicNumber(kTotalJuz)}',
                    style: TextStyle(
                      color: summary.khatmaCount > 0 ? RedaColors.success : RedaColors.muted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            trailing ?? const Icon(Icons.chevron_left_rounded, size: 18, color: RedaColors.muted),
          ],
        ),
      ),
    );
  }
}

class _MyCirclesCard extends StatelessWidget {
  const _MyCirclesCard({required this.controller, required this.onOpen});

  final CirclesController controller;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final List<CircleSummary> circles = controller.myCircles;
    return RedaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'ختماتي',
            style: TextStyle(color: RedaColors.ink, fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          if (circles.isEmpty)
            const Text(
              'مفيش ختمات لسه. اعمل ختمة جديدة أو انضم بكود من حد.',
              style: TextStyle(color: RedaColors.muted, fontSize: 12.5, height: 1.8),
            )
          else
            for (final CircleSummary circle in circles)
              _CircleRow(summary: circle, onTap: () => onOpen(circle.id)),
        ],
      ),
    );
  }
}

/// كل الختمات العامة: أي حد يقدر يلاقي ختمة ويخش يختم معاهم من غير كود.
class _OpenCirclesCard extends StatelessWidget {
  const _OpenCirclesCard({
    required this.controller,
    required this.onJoin,
    required this.onOpen,
  });

  final CirclesController controller;
  final ValueChanged<CircleSummary> onJoin;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final List<CircleSummary> open = controller.openCircles;
    final Set<String> mine = controller.myCircles.map((CircleSummary c) => c.id).toSet();
    return RedaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'الختمات المفتوحة',
                  style: TextStyle(color: RedaColors.ink, fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                arabicNumber(open.length),
                style: const TextStyle(color: RedaColors.muted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'ختمات أصحابها خلّوها عامة. تقدر تنضم لأي واحدة وتختم معاهم من غير كود.',
            style: TextStyle(color: RedaColors.muted, fontSize: 11.5, height: 1.7),
          ),
          const SizedBox(height: 10),
          if (controller.openFailed)
            Text(
              controller.openOffline
                  ? 'قايمة الختمات المفتوحة محتاجة نت. جرّب تاني لما الاتصال يرجع.'
                  : (controller.openError.isEmpty
                      ? 'قايمة الختمات المفتوحة ما جاتش.'
                      : controller.openError),
              style: const TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.8),
            )
          else if (open.isEmpty)
            const Text(
              'مفيش ختمات مفتوحة دلوقتي. الختمة اللي صاحبها يخليها عامة هتظهر هنا.',
              style: TextStyle(color: RedaColors.muted, fontSize: 12.5, height: 1.8),
            )
          else
            for (final CircleSummary circle in open)
              if (mine.contains(circle.id))
                _CircleRow(summary: circle, onTap: () => onOpen(circle.id))
              else
                _CircleRow(
                  summary: circle,
                  onTap: () => onJoin(circle),
                  trailing: TextButton(
                    onPressed: controller.busy ? null : () => onJoin(circle),
                    child: const Text('انضم', style: TextStyle(color: RedaColors.gold, fontSize: 12)),
                  ),
                ),
        ],
      ),
    );
  }
}

class _HowItWorksCard extends StatelessWidget {
  const _HowItWorksCard();

  @override
  Widget build(BuildContext context) {
    return const RedaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'إزاي الختمة بتشتغل',
            style: TextStyle(color: RedaColors.ink, fontSize: 14, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 12),
          _HowItem(number: '١', text: 'بتعمل ختمة، وبتاخد كود دعوة تبعته لأصحابك.'),
          _HowItem(number: '٢', text: 'لو خليتها عامة، أي حد في التطبيق يلاقيها في «الختمات المفتوحة» ويخش من غير كود.'),
          _HowItem(number: '٣', text: 'الختمة ٣٠ جزء، وكل جزء بيتحجز لشخص واحد بس.'),
          _HowItem(number: '٤', text: 'الحجز بيتم على السيرفر، فمستحيل جزء واحد يتحجز مرتين.'),
          _HowItem(number: '٥', text: 'لما الـ٣٠ جزء يخلصوا، الختمة بتتحسب مرة، وجولة جديدة تبدأ من الأول بنفس الناس.'),
          _HowItem(number: '٦', text: 'الختمات بس هي اللي محتاجة نت. باقي التطبيق شغال أوفلاين.'),
        ],
      ),
    );
  }
}

class _HowItem extends StatelessWidget {
  const _HowItem({required this.number, required this.text});

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: RedaColors.gold.withValues(alpha: 0.14),
              border: Border.all(color: RedaColors.gold.withValues(alpha: 0.35)),
            ),
            child: Text(number, style: const TextStyle(color: RedaColors.gold, fontSize: 10.5)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: RedaColors.muted, fontSize: 12.5, height: 1.8),
            ),
          ),
        ],
      ),
    );
  }
}
