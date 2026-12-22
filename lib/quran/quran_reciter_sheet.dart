import 'package:material_ui/material_ui.dart';

import 'quran_audio_catalogue.dart';
import 'quran_theme.dart';

/// شاشة اختيار القارئ: مجموعتين زي ما رضا عملها في تطبيقه القديم،
/// «تلاوات مرتلة» و«تلاوات مجودة»، وكل صف فيه الرواية والأسلوب وزر اختيار.
///
/// التلاوة اللي مفيهاش توقيت آيات مكتوب جنبها «بدون تتبع آية» بصراحة، مش
/// بتتشال من القائمة.
Future<QuranReciter?> showReciterSheet(
  BuildContext context, {
  required QuranReciter selected,
}) {
  return showModalBottomSheet<QuranReciter>(
    context: context,
    backgroundColor: kQuranBg,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (BuildContext context) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          maxChildSize: 0.95,
          minChildSize: 0.4,
          builder: (BuildContext context, ScrollController controller) {
            return Column(
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.record_voice_over, color: kQuranGold, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'اختار القارئ',
                        style: TextStyle(
                          color: kQuranInk,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: controller,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                    children: <Widget>[
                      for (final ({ReciterStyle style, List<QuranReciter> reciters}) group
                          in kReciterGroups) ...<Widget>[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                          child: Text(
                            group.style == ReciterStyle.murattal
                                ? 'تلاوات مرتلة'
                                : 'تلاوات مجودة',
                            style: const TextStyle(
                              color: kQuranGold,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        for (final QuranReciter reciter in group.reciters)
                          _ReciterRow(
                            reciter: reciter,
                            isSelected: reciter.code == selected.code,
                            onTap: () => Navigator.of(context).pop(reciter),
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      );
    },
  );
}

class _ReciterRow extends StatelessWidget {
  const _ReciterRow({
    required this.reciter,
    required this.isSelected,
    required this.onTap,
  });

  final QuranReciter reciter;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? kQuranGreenDeep : kQuranCard,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? kQuranGold.withValues(alpha: 0.5) : Colors.transparent,
            ),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                color: isSelected ? kQuranGold : kQuranMuted,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      reciter.name,
                      style: const TextStyle(
                        color: kQuranInk,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'حفص عن عاصم · ${reciter.style.label}',
                      style: const TextStyle(color: kQuranMuted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              if (!reciter.hasTimings)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: kQuranMuted.withValues(alpha: 0.5)),
                  ),
                  child: const Text(
                    kNoAyahTrackingLabel,
                    style: TextStyle(color: kQuranMuted, fontSize: 10),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
