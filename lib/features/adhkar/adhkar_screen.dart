import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import '../../quran/quran_models.dart' show arabicNumber;
import 'adhkar_data.dart';
import 'adhkar_store.dart';

/// قسم الأذكار: صباح، مساء، نوم، وبعد الصلاة، بعدّاد بيتحفظ على الجهاز.
class AdhkarScreen extends StatefulWidget {
  const AdhkarScreen({super.key, this.store});

  final AdhkarStore? store;

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  AdhkarStore? _store;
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
                final AdhkarCategory category = kAdhkar[_category];
                return Column(
                  children: <Widget>[
                    SizedBox(
                      height: 52,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        itemCount: kAdhkar.length,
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
                                    kAdhkar[index].title,
                                    style: TextStyle(
                                      color: selected ? RedaColors.gold : RedaColors.muted,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${arabicNumber(store.doneCount(kAdhkar[index]))}/${arabicNumber(kAdhkar[index].items.length)}',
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
                                dhikr: dhikr,
                                count: store.countOf(dhikr.id),
                                onTap: () => store.increment(dhikr),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'النصوص مكتوبة من حصن المسلم. لو حابب تتأكد من التشكيل '
                            'الكامل، راجع النسخة المطبوعة.',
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
  const _DhikrCard({required this.dhikr, required this.count, required this.onTap});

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
          if (dhikr.note != null) ...<Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: RedaColors.gold.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                dhikr.note!,
                style: const TextStyle(color: RedaColors.gold, fontSize: 10.5),
              ),
            ),
            const SizedBox(height: 10),
          ],
          Text(
            dhikr.text,
            style: const TextStyle(
              color: RedaColors.ink,
              fontSize: 15.5,
              height: 2.1,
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
              Text(
                '${arabicNumber(count)} / ${arabicNumber(dhikr.target)}',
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
