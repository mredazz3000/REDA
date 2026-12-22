import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../../quran/quran_models.dart' show arabicNumber;
import 'circle_models.dart';
import 'circle_screen.dart';
import 'circles_controller.dart';

/// حلقات رضا: ختمة جماعية، جزء لكل واحد، ومحجوز على السيرفر.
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
      title: 'حلقات رضا',
      subtitle: 'ختمة جماعية، جزء لكل واحد',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: <Widget>[
          if (_controller.status == CirclesStatus.loading) const _LoadingCard(),
          if (_controller.status == CirclesStatus.offline) const _OfflineCard(),
          if (_controller.status == CirclesStatus.error) _ErrorCard(message: _controller.errorMessage),
          if (!_controller.hasDisplayName) _NameCard(controller: _controller),
          const SizedBox(height: 16),
          _MyCirclesCard(controller: _controller, onOpen: _openCircle),
          const SizedBox(height: 18),
          GoldButton(
            label: 'إنشاء حلقة',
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
    final String? name = await _askText(
      title: 'اسم الحلقة',
      hint: 'مثال: ختمة رمضان',
      confirm: 'أنشئ',
    );
    if (name == null) {
      return;
    }
    final Circle? created = await _controller.createCircle(name);
    if (!mounted) {
      return;
    }
    if (created == null) {
      _snack(_controller.errorMessage.isEmpty ? 'الحلقة ما اتعملتش.' : _controller.errorMessage);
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
              'بيجهّز الحلقات…',
              style: TextStyle(color: RedaColors.muted, fontSize: 12.5),
            ),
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
            'الحلقات محتاجة نت عشان الأجزاء تتحجز في مكان واحد. باقي التطبيق — القرآن والأذكار '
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
            'اسمك في الحلقة',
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
            'حلقاتي',
            style: TextStyle(color: RedaColors.ink, fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          if (circles.isEmpty)
            const Text(
              'مفيش حلقات لسه. اعمل حلقة جديدة أو انضم بكود من حد.',
              style: TextStyle(color: RedaColors.muted, fontSize: 12.5, height: 1.8),
            )
          else
            for (final CircleSummary circle in circles)
              InkWell(
                onTap: () => onOpen(circle.id),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          circle.name,
                          style: const TextStyle(color: RedaColors.ink, fontSize: 13),
                        ),
                      ),
                      Text(
                        circle.isComplete
                            ? 'خلصت'
                            : '${arabicNumber(circle.completed)} / ${arabicNumber(kTotalJuz)}',
                        style: TextStyle(
                          color: circle.isComplete ? RedaColors.success : RedaColors.muted,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.chevron_left_rounded, size: 18, color: RedaColors.muted),
                    ],
                  ),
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
            'إزاي الحلقة بتشتغل',
            style: TextStyle(color: RedaColors.ink, fontSize: 14, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 12),
          _HowItem(number: '١', text: 'بتعمل حلقة، وبتاخد كود دعوة تبعته لأصحابك.'),
          _HowItem(number: '٢', text: 'الختمة ٣٠ جزء، وكل جزء بيتحجز لشخص واحد بس.'),
          _HowItem(number: '٣', text: 'الحجز بيتم على السيرفر، فمستحيل جزء واحد يتحجز مرتين.'),
          _HowItem(number: '٤', text: 'كل جزء ليه حالة: متاح، قيد القراءة، مكتمل.'),
          _HowItem(number: '٥', text: 'لما الـ٣٠ جزء يخلصوا، بتنشئ ختمة جديدة والحلقات القديمة بتفضل في حلقاتي.'),
          _HowItem(number: '٦', text: 'الحلقات بس هي اللي محتاجة نت. باقي التطبيق شغال أوفلاين.'),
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
