import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../../app/widgets/section_header.dart';
import 'card_export.dart';
import 'card_models.dart';
import 'card_painter.dart';

/// كروت التهنئة: تختار مناسبة، تشوف الكارت بيتصمّم على طول بهوية REDA،
/// تكتب رسالتك واسمك، وبعدين تشاركه كصورة من شاشة المشاركة بتاعة أندرويد.
///
/// كل حاجة بتترسم على الجهاز: مفيش أي صورة جاهزة، ولا خط خارجي، ولا اتصال
/// بالإنترنت، والكارت بيتصدّر كصورة PNG من نفس الرسّام اللي في المعاينة.
class CardsScreen extends StatefulWidget {
  const CardsScreen({super.key, this.sharer});

  /// طريقة المشاركة. الاختبارات بتبعت نسخة وهمية عشان ما تفتحش شيت حقيقي.
  final CardSharer? sharer;

  @override
  State<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends State<CardsScreen> {
  final TextEditingController _message = TextEditingController();
  final TextEditingController _sender = TextEditingController();
  CardOccasion _occasion = kCardOccasions.first;
  CardTemplate _template = CardTemplate.medallion;
  bool _busy = false;
  String? _problem;

  CardContent get _content => CardContent(
        occasion: _occasion,
        template: _template,
        message: _message.text,
        sender: _sender.text,
      );

  @override
  void dispose() {
    _message.dispose();
    _sender.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final CardContent content = _content;
      final Uint8List bytes = await renderCardPng(content);
      await (widget.sharer ?? const SystemCardSharer()).shareImage(
        bytes,
        fileName: cardFileName(content),
      );
    } on CardExportException catch (error) {
      if (mounted) setState(() => _problem = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _problem = 'مش قادرين نفتح شاشة المشاركة دلوقتي. جرّب تاني.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RedaPage(
      title: 'كروت التهنئة',
      subtitle: 'بتتصمّم على جهازك',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
        children: <Widget>[
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: AspectRatio(
                aspectRatio: kCardAspectRatio,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: CustomPaint(
                    key: const ValueKey<String>('card-preview'),
                    painter: GreetingCardPainter(content: _content),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Center(
            child: Text(
              'معاينة — الصورة بتطلع بنفس الشكل ده',
              style: TextStyle(color: RedaColors.muted, fontSize: 10.5),
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader(title: 'المناسبة'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: kCardOccasions
                .map(
                  (CardOccasion occasion) => ChoiceChip(
                    key: ValueKey<String>('card-occasion-${occasion.key}'),
                    label: Text(occasion.title),
                    selected: _occasion.key == occasion.key,
                    onSelected: (_) => setState(() => _occasion = occasion),
                    labelStyle: TextStyle(
                      color: _occasion.key == occasion.key ? kOnGold : RedaColors.ink,
                      fontSize: 12,
                    ),
                    selectedColor: RedaColors.gold,
                    backgroundColor: RedaColors.bgDeep,
                    side: BorderSide(color: RedaColors.gold.withValues(alpha: 0.3)),
                    showCheckmark: false,
                  ),
                )
                .toList(growable: false),
          ),
          const SizedBox(height: 18),
          const SectionHeader(title: 'التصميم'),
          Row(
            children: CardTemplate.values
                .map(
                  (CardTemplate template) => Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: _TemplateChoice(
                        key: ValueKey<String>('card-template-${template.storageKey}'),
                        template: template,
                        selected: _template == template,
                        onTap: () => setState(() => _template = template),
                      ),
                    ),
                  ),
                )
                .toList(growable: false),
          ),
          const SizedBox(height: 18),
          const SectionHeader(title: 'الرسالة'),
          TextField(
            key: const ValueKey<String>('card-message'),
            controller: _message,
            maxLength: 160,
            maxLines: 4,
            minLines: 2,
            textDirection: TextDirection.rtl,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(color: RedaColors.ink, fontSize: 13, height: 1.7),
            decoration: InputDecoration(
              hintText: 'اكتب رسالتك بكلامك انت',
              hintStyle: const TextStyle(color: RedaColors.muted, fontSize: 12),
              filled: true,
              fillColor: RedaColors.bgDeep,
              counterStyle: const TextStyle(color: RedaColors.muted, fontSize: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: RedaColors.gold.withValues(alpha: 0.25)),
              ),
            ),
          ),
          TextField(
            key: const ValueKey<String>('card-sender'),
            controller: _sender,
            maxLength: 40,
            textDirection: TextDirection.rtl,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(color: RedaColors.ink, fontSize: 13),
            decoration: InputDecoration(
              labelText: 'اسمك (اختياري)',
              labelStyle: const TextStyle(color: RedaColors.muted, fontSize: 12),
              filled: true,
              fillColor: RedaColors.bgDeep,
              counterText: '',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: RedaColors.gold.withValues(alpha: 0.25)),
              ),
            ),
          ),
          const SizedBox(height: 8),
          GoldButton(
            key: const ValueKey<String>('card-share'),
            label: _busy ? 'بيتجهّز...' : 'مشاركة الكارت كصورة',
            icon: Icons.ios_share_rounded,
            onTap: _busy ? null : _share,
          ),
          if (_problem != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                _problem!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: RedaColors.danger, fontSize: 12, height: 1.7),
              ),
            ),
          const SizedBox(height: 16),
          const _SourceCard(),
        ],
      ),
    );
  }
}

class _TemplateChoice extends StatelessWidget {
  const _TemplateChoice({
    super.key,
    required this.template,
    required this.selected,
    required this.onTap,
  });

  final CardTemplate template;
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
          decoration: BoxDecoration(
            color: selected
                ? RedaColors.gold.withValues(alpha: 0.9)
                : RedaColors.bgDeep.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? RedaColors.goldBright : RedaColors.gold.withValues(alpha: 0.3),
            ),
          ),
          child: Text(
            template.label,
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

/// بيقول منين جت النصوص، وإن التصميم أصلي ومحلي.
class _SourceCard extends StatelessWidget {
  const _SourceCard();

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      borderColor: RedaColors.gold.withValues(alpha: 0.2),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SectionHeader(title: 'عن التصميم والنصوص'),
          Text(
            'التصميم مرسوم بالكود: أشكال هندسية بهوية REDA الزمردية والذهبية، '
            'من غير أي صور جاهزة أو خطوط أو رسومات من أي مصدر خارجي.',
            style: TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.9),
          ),
          SizedBox(height: 10),
          Text(
            'أسماء المناسبات الإسلامية هنا هي نفس الأسماء اللي في تقويم التطبيق '
            '(ملف بيانات التقويم الهجري)، والرسالة واسمك انت اللي بتكتبهم. '
            'الكارت مش بيحتوي على أي آية أو حديث.',
            style: TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.9),
          ),
          SizedBox(height: 10),
          Text(
            'الكارت بيتّرسم على جهازك وبيتشارك كصورة PNG، والتطبيق مش بيرفع '
            'أي حاجة على أي سيرفر.',
            style: TextStyle(color: RedaColors.muted, fontSize: 12, height: 1.9),
          ),
        ],
      ),
    );
  }
}
