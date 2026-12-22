import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../app/widgets/reda_card.dart';
import '../../app/widgets/reda_page.dart';
import 'duas_data.dart';

/// قسم الأدعية: نصوص مأثورة مرتبة حسب الحاجة، كل واحدة بمرجعها.
class DuasScreen extends StatefulWidget {
  const DuasScreen({super.key});

  @override
  State<DuasScreen> createState() => _DuasScreenState();
}

class _DuasScreenState extends State<DuasScreen> {
  int _category = 0;

  Future<void> _copy(Dua dua) async {
    String message = 'اتنسخ الدعاء.';
    try {
      await Clipboard.setData(ClipboardData(text: dua.text));
    } catch (_) {
      message = 'مش قادرين ننسخ دلوقتي. حدّد النص وانسخه بنفسك.';
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final DuaCategory category = kDuaCategories[_category];
    return RedaPage(
      title: 'الأدعية',
      subtitle: 'من القرآن والسنة',
      child: Column(
        children: <Widget>[
          SizedBox(
            height: 54,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: kDuaCategories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (BuildContext context, int index) {
                final bool selected = index == _category;
                final DuaCategory item = kDuaCategories[index];
                return GestureDetector(
                  key: ValueKey<String>('duaCategory-${item.id}'),
                  onTap: () => setState(() => _category = index),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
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
                        Icon(
                          item.icon,
                          size: 15,
                          color: selected ? RedaColors.gold : RedaColors.muted,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          item.title,
                          style: TextStyle(
                            color: selected ? RedaColors.gold : RedaColors.muted,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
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
                  (Dua dua) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _DuaCard(dua: dua, onCopy: () => _copy(dua)),
                  ),
                ),
                const SizedBox(height: 6),
                const _SourceNote(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DuaCard extends StatelessWidget {
  const _DuaCard({required this.dua, required this.onCopy});

  final Dua dua;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return RedaCard(
      key: ValueKey<String>('dua-${dua.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  dua.title,
                  style: const TextStyle(
                    color: RedaColors.gold,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'نسخ الدعاء',
                onPressed: onCopy,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.copy_rounded, size: 17, color: RedaColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            dua.text,
            style: const TextStyle(
              color: RedaColors.ink,
              fontSize: 16,
              height: 2.1,
            ),
          ),
          if (dua.note != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              dua.note!,
              style: TextStyle(
                color: RedaColors.muted.withValues(alpha: 0.95),
                fontSize: 12,
                height: 1.8,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: RedaColors.bgDeep.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: RedaColors.gold.withValues(alpha: 0.16)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(Icons.menu_book_rounded, size: 13, color: RedaColors.goldDeep),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    dua.reference,
                    style: const TextStyle(
                      color: RedaColors.muted,
                      fontSize: 11.5,
                      height: 1.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceNote extends StatelessWidget {
  const _SourceNote();

  @override
  Widget build(BuildContext context) {
    return Text(
      'النصوص منقولة حرفيًا من مصادرها: أحاديث من الصحيحين بمرجعها ورقم الحديث '
      '(النص والترقيم من sunnah.com)، وآيات من نص تنزيل العثماني (tanzil.net، رخصة CC-BY 3.0). '
      'مفيش نص مكتوب من عندنا ولا معاد صياغته.',
      textAlign: TextAlign.center,
      style: TextStyle(
        color: RedaColors.muted.withValues(alpha: 0.85),
        fontSize: 11,
        height: 1.9,
      ),
    );
  }
}
