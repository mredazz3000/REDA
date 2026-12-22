import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/buttons.dart';
import '../../app/widgets/feature_info_screen.dart';
import '../../app/widgets/feature_state.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../../quran/quran_models.dart' show arabicNumber;
import 'circle_models.dart';

/// حلقات رضا: الواجهة جاهزة، والتفاعل الحقيقي مستني نظام مزامنة آمن.
class CirclesScreen extends StatefulWidget {
  const CirclesScreen({super.key});

  @override
  State<CirclesScreen> createState() => _CirclesScreenState();
}

class _CirclesScreenState extends State<CirclesScreen> {
  int _filter = 0; // 0 = عامة، 1 = خاصة

  @override
  Widget build(BuildContext context) {
    final List<JuzSlot> slots = previewSlots();
    return RedaPage(
      title: 'حلقات رضا',
      subtitle: 'ختمة جماعية، جزء لكل واحد',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: <Widget>[
          _FilterBar(
            index: _filter,
            onChanged: (int value) => setState(() => _filter = value),
          ),
          const SizedBox(height: 16),
          RedaCard(
            borderColor: RedaColors.gold.withValues(alpha: 0.32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'مفيش حلقات حقيقية لسه',
                        style: TextStyle(
                          color: RedaColors.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const StateChip(state: FeatureState.comingSoon),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'الحلقات محتاجة سيرفر بيمنع إن جزء واحد يتحجز مرتين. لحد ما النظام ده '
                  'يتظبط ويتأمّن، مش هينفع تنشئ حلقة أو تنضم بكود، ومش هتلاقي أسماء '
                  'مشاركين هنا.',
                  style: TextStyle(color: RedaColors.muted, fontSize: 12.5, height: 1.9),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(Icons.visibility_rounded, size: 14, color: RedaColors.goldDeep),
              ),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'معاينة الواجهة: دي شكل الأجزاء لما الحلقة تتفتح. مفيش أسماء ولا تقدّم حقيقي.',
                  style: TextStyle(color: RedaColors.goldDeep, fontSize: 11.5, height: 1.6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _JuzGrid(slots: slots, interactive: false),
          const SizedBox(height: 20),
          GoldButton(
            label: 'إنشاء حلقة',
            icon: Icons.add_rounded,
            onTap: () => _openExplanation(context, isCreate: true),
          ),
          const SizedBox(height: 10),
          Center(
            child: SoftButton(
              label: 'انضم بكود',
              icon: Icons.qr_code_scanner_rounded,
              onTap: () => _openExplanation(context, isCreate: false),
            ),
          ),
          const SizedBox(height: 22),
          const RedaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'إزاي الحلقة هتشتغل',
                  style: TextStyle(
                    color: RedaColors.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 12),
                _HowItem(number: '١', text: 'حلقة عامة لكل المستخدمين، أو خاصة برابط أو كود دعوة.'),
                _HowItem(number: '٢', text: 'الختمة ٣٠ جزء، وكل جزء بيتحجز لشخص واحد بس.'),
                _HowItem(number: '٣', text: 'كل جزء ليه رقم متسلسل واسم صاحبه وحالته: متاح، قيد القراءة، مكتمل.'),
                _HowItem(number: '٤', text: 'شريط تقدّم بيوريك كام جزء خلص من الـ٣٠.'),
                _HowItem(number: '٥', text: 'لما الـ٣٠ جزء يخلصوا، بتنشئ ختمة جديدة والسجل بيحفظ اللي فات.'),
                _HowItem(number: '٦', text: 'التفاعل بين المستخدمين في الحلقات بس.'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openExplanation(BuildContext context, {required bool isCreate}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FeatureInfoScreen(
          title: isCreate ? 'إنشاء حلقة' : 'الانضمام بكود',
          icon: isCreate ? Icons.group_add_rounded : Icons.qr_code_scanner_rounded,
          state: FeatureState.comingSoon,
          summary: isCreate
              ? 'إنشاء الحلقات هيتفتح أول ما نظام المزامنة الآمن يبقى جاهز.'
              : 'الانضمام بكود دعوة هيتفتح مع نفس النظام، عشان محدش يحجز جزء محجوز.',
          pointsTitle: 'اللي لازم يبقى جاهز قبل التفعيل',
          points: const <String>[
            'سيرفر بيسجّل الحجز في مكان واحد، فمفيش جزء يتحجز مرتين.',
            'حساب لكل مستخدم عشان نعرف مين صاحب كل جزء.',
            'حلقة خاصة بكود دعوة من غير ما حد يقدر يخمّنه.',
            'سجل للختمات اللي خلصت، عشان تفضل محفوظة.',
          ],
          footnote: 'لغاية ساعتها، الواجهة اللي فوق معاينة بس، ومفيش أي بيانات حقيقية.',
        ),
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: RedaColors.card,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: RedaColors.gold.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < 2; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: index == i ? RedaColors.gold : Colors.transparent,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Text(
                    i == 0 ? 'عامة' : 'خاصة',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: index == i ? kOnGold : RedaColors.muted,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _JuzGrid extends StatelessWidget {
  const _JuzGrid({required this.slots, required this.interactive});

  final List<JuzSlot> slots;
  final bool interactive;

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
      itemCount: slots.length,
      itemBuilder: (BuildContext context, int index) {
        final JuzSlot slot = slots[index];
        final Color accent = switch (slot.state) {
          JuzState.done => RedaColors.success,
          JuzState.reading => RedaColors.gold,
          JuzState.available => RedaColors.muted,
        };
        return Container(
          decoration: BoxDecoration(
            color: RedaColors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: accent.withValues(alpha: 0.35)),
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
              Text(
                slot.ownerName ?? slot.state.label,
                style: TextStyle(color: accent, fontSize: 10.5),
              ),
            ],
          ),
        );
      },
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
            child: Text(
              number,
              style: const TextStyle(color: RedaColors.gold, fontSize: 10.5),
            ),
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
