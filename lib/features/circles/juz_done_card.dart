import 'package:material_ui/material_ui.dart';

import '../../quran/quran_models.dart' show arabicNumber;
import '../../quran/quran_theme.dart';

/// آخر صفحة الجزء: زر «تم» اللي بيسجّل الإنهاء، أو تأكيد إنه خلص خلاص.
class JuzDoneCard extends StatelessWidget {
  const JuzDoneCard({
    super.key,
    required this.number,
    required this.done,
    required this.saving,
    required this.onFinish,
  });

  final int number;
  final bool done;
  final bool saving;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 20, bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kQuranCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: (done ? kQuranGreen : kQuranGold).withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            done ? 'الجزء ${arabicNumber(number)} خلص' : 'وصلت لآخر الجزء ${arabicNumber(number)}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: kQuranInk, fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            done
                ? 'متسجّل إنك خلّصته، وعدّاد الختمة فيه.'
                : 'لو خلّصت القراءة، دوس «تم» عشان الجزء يتسجّل في الختمة.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: kQuranMuted, fontSize: 12.5, height: 1.6),
          ),
          const SizedBox(height: 14),
          if (done)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const Icon(Icons.check_circle_rounded, color: kQuranGreen, size: 20),
                const SizedBox(width: 6),
                Text(
                  'تم',
                  style: const TextStyle(color: kQuranGreen, fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ],
            )
          else
            FilledButton.icon(
              onPressed: saving ? null : onFinish,
              style: FilledButton.styleFrom(
                backgroundColor: kQuranGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(
                saving ? 'بيسجّل…' : 'تم — خلّصت الجزء ده',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
    );
  }
}
