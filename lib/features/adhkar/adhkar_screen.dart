import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../../quran/quran_models.dart' show arabicNumber;
import '../../quran/quran_repository.dart';
import 'adhkar_data.dart';
import 'adhkar_quran.dart';
import 'adhkar_store.dart';

/// قسم الأذكار: صباح، مساء، نوم، وبعد الصلاة، بعدّاد بيتحفظ على الجهاز.
class AdhkarScreen extends StatefulWidget {
  const AdhkarScreen({super.key, this.store, this.quran});

  final AdhkarStore? store;

  /// نص القرآن. الاختبارات بتبعت واحد محمّل، والتطبيق بيحمّله بنفسه.
  final QuranRepository? quran;

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  AdhkarStore? _store;
  QuranRepository? _quran;
  int _category = 0;

  @override
  void initState() {
    super.initState();
    _store = widget.store;
    if (_store == null) {
      AdhkarStore.instance().then((AdhkarStore store) {
        if (mounted) setState(() => _store = store);
      });
    }
    _quran = widget.quran;
    if (_quran == null) _loadQuran();
  }

  /// بيحمّل نص القرآن المدمج عشان يبني منه الأذكار القرآنية.
  ///
  /// لو الملف مش اتقرأ لأي سبب، الشاشة بتكمل بالأذكار العادية بدل ما تفضل
  /// فاضية أو تعرض آيات من غير مصدر.
  Future<void> _loadQuran() async {
    try {
      final QuranRepository repository = await QuranRepository.load();
      if (mounted) setState(() => _quran = repository);
    } catch (_) {
      // النص مش متاح: الأذكار العادية كفاية لحد ما المشكلة تتصلح.
    }
  }

  @override
  Widget build(BuildContext context) {
    final AdhkarStore? store = _store;
    return RedaPage(
      title: 'الأذكار',
      subtitle: 'من حصن المسلم',
      actions: <Widget>[
        IconButton(
          tooltip: 'تصفير العدّاد',
          onPressed: store == null
              ? null
              : () async {
                  await store.resetAll();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('اتصفّر عدّاد الأذكار.')),
                  );
                },
          icon: const Icon(Icons.refresh_rounded, color: RedaColors.gold),
        ),
      ],
      child: store == null
          ? const Center(child: CircularProgressIndicator(color: RedaColors.gold))
          : AnimatedBuilder(
              animation: store,
              builder: (BuildContext context, _) {
                final List<AdhkarCategory> categories = _quran == null
                    ? kAdhkar
                    : adhkarWithQuran(_quran!);
                final AdhkarCategory category = categories[_category];
                return Column(
                  children: <Widget>[
                    SizedBox(
                      height: 52,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        itemCount: categories.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (BuildContext context, int index) {
                          final bool selected = index == _category;
                          return GestureDetector(
                            onTap: () => setState(() => _category = index),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(
                                color: selected ? RedaColors.greenDeep : RedaColors.card,
                                borderRadius: BorderRadius.circular(30),
                                border: Border.all(
                                  color: selected
                                      ? RedaColors.gold.withValues(alpha: 0.65)
                                      : RedaColors.gold.withValues(alpha: 0.14),
                                ),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Text(
                                    categories[index].title,
                                    style: TextStyle(
                                      color: selected ? RedaColors.gold : RedaColors.muted,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${arabicNumber(store.doneCount(categories[index]))}/${arabicNumber(categories[index].items.length)}',
                                    style: TextStyle(
                                      color: selected
                                          ? RedaColors.ink.withValues(alpha: 0.8)
                                          : RedaColors.muted.withValues(alpha: 0.7),
                                      fontSize: 10.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ListView(
                        key: const ValueKey<String>('adhkar_list'),
                        padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
                        children: <Widget>[
                          Text(
                            category.subtitle,
                            style: const TextStyle(color: RedaColors.muted, fontSize: 12),
                          ),
                          const SizedBox(height: 12),
                          ...category.items.map(
                            (Dhikr dhikr) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _DhikrCard(
                                key: ValueKey<String>(dhikr.id),
                                dhikr: dhikr,
                                count: store.countOf(dhikr.id),
                                onTap: () => store.increment(dhikr),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'الأذكار من حصن المسلم، والآيات من نص تنزيل العثماني '
                            'المدمج في التطبيق (tanzil.net). لو حابب تتأكد من '
                            'التشكيل الكامل، راجع النسخة المطبوعة.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: RedaColors.muted.withValues(alpha: 0.8),
                              fontSize: 11,
                              height: 1.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

class _DhikrCard extends StatelessWidget {
  const _DhikrCard({
    super.key,
    required this.dhikr,
    required this.count,
    required this.onTap,
  });

  final Dhikr dhikr;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool done = count >= dhikr.target;
    final double progress = dhikr.target == 0 ? 0 : count / dhikr.target;
    return RedaCard(
      onTap: onTap,
      borderColor: done
          ? RedaColors.success.withValues(alpha: 0.55)
          : RedaColors.gold.withValues(alpha: 0.14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (dhikr.isQuran || dhikr.note != null) ...<Widget>[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                if (dhikr.isQuran) const _Badge(text: 'قرآن', strong: true),
                if (dhikr.reference != null) _Badge(text: dhikr.reference!),
                if (dhikr.note != null) _Badge(text: dhikr.note!),
              ],
            ),
            const SizedBox(height: 10),
          ],
          Text(
            dhikr.text,
            // الآيات بتيجي أطول من الأذكار العادية (آية الكرسي مثلًا)، والنص
            // بيلف على كام سطر عادي من غير أي تحديد لعدد السطور.
            style: TextStyle(
              color: RedaColors.ink,
              fontSize: dhikr.isQuran ? 16 : 15.5,
              height: dhikr.isQuran ? 2.25 : 2.1,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Icon(
                done ? Icons.check_circle_rounded : Icons.touch_app_rounded,
                size: 15,
                color: done ? RedaColors.success : RedaColors.gold,
              ),
              const SizedBox(width: 6),
              Text(
                done ? 'خلصت' : 'اضغط للعد',
                style: TextStyle(
                  color: done ? RedaColors.success : RedaColors.gold,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress.clamp(0, 1),
                    minHeight: 4,
                    backgroundColor: RedaColors.bgDeep,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      done ? RedaColors.success : RedaColors.gold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // من غير مسافة حوالين الشرطة، الرقمين بيكوّنوا مقطع واحد بيتقري
              // «٠/٣». لو في مسافة، الأرقام العربية في سطر عربي بتتقلب والعدّاد
              // بيبان «٣/٠»، وده بيخلي الواحد يفتكر إنه خلّص.
              Text(
                '${arabicNumber(count)}/${arabicNumber(dhikr.target)}',
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  color: RedaColors.muted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// شارة صغيرة فوق نص الذكر: «قرآن»، أو المرجع، أو ملاحظة المصدر.
class _Badge extends StatelessWidget {
  const _Badge({required this.text, this.strong = false});

  final String text;

  /// الشارة الأساسية (زي «قرآن») بحد ذهبي أوضح.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: RedaColors.gold.withValues(alpha: strong ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(20),
        border: strong
            ? Border.all(color: RedaColors.gold.withValues(alpha: 0.45))
            : null,
      ),
      child: Text(
        text,
        style: TextStyle(
          color: RedaColors.gold,
          fontSize: 10.5,
          fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
    );
  }
}
