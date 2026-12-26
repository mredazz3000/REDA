import 'package:material_ui/material_ui.dart';

import '../../quran/quran_models.dart' show arabicNumber;
import '../../quran/quran_reader_screen.dart';
import '../../quran/quran_repository.dart';
import '../../quran/quran_store.dart';
import '../../quran/quran_theme.dart';
import 'circle_models.dart';
import 'circles_controller.dart';

/// قراءة جزء من ختمة: نص الجزء كامل من الملفات المدمجة، وفي آخره زر «تم»
/// اللي بيسجّل الجزء كمكتمل على نفس عدّاد الختمة اللي الشاشة بتعرضه.
class CircleJuzScreen extends StatefulWidget {
  const CircleJuzScreen({
    super.key,
    required this.controller,
    required this.slot,
    this.repository,
    this.store,
  });

  final CirclesController controller;
  final JuzSlot slot;

  /// الاختبارات بتبعت نسخة محمّلة، والتطبيق بيحمّل الملفات المدمجة بنفسه.
  final QuranRepository? repository;
  final QuranStore? store;

  @override
  State<CircleJuzScreen> createState() => _CircleJuzScreenState();
}

class _CircleJuzScreenState extends State<CircleJuzScreen> {
  QuranRepository? _repository;
  QuranStore? _store;
  String? _loadError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.repository != null && widget.store != null) {
      _repository = widget.repository;
      _store = widget.store;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final QuranRepository repository = widget.repository ?? await QuranRepository.load();
      final QuranStore store = widget.store ?? await QuranStore.instance();
      if (!mounted) return;
      setState(() {
        _repository = repository;
        _store = store;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadError = '$error');
    }
  }

  Future<void> _finish() async {
    if (_saving) return;
    setState(() => _saving = true);
    final bool ok = await widget.controller.markDone(widget.slot);
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.controller.errorMessage.isEmpty
                ? 'مش قادر أسجّل إن الجزء خلص. جرّب تاني.'
                : widget.controller.errorMessage,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final QuranRepository? repository = _repository;
    final QuranStore? store = _store;
    if (_loadError != null) {
      return _Shell(
        title: 'الجزء ${arabicNumber(widget.slot.number)}',
        child: _MessageCard(
          icon: Icons.error_outline_rounded,
          title: 'مش قادر أفتح نص الجزء',
          body: 'الملفات المدمجة ما اتقراتش. اقفل الشاشة وجرّب تاني.\n$_loadError',
        ),
      );
    }
    if (repository == null || store == null) {
      return _Shell(
        title: 'الجزء ${arabicNumber(widget.slot.number)}',
        child: const Padding(
          padding: EdgeInsets.all(40),
          child: Center(child: CircularProgressIndicator(color: kQuranGold)),
        ),
      );
    }
    return QuranReaderScreen(
      repository: repository,
      store: store,
      ayahs: repository.ayahsOfJuz(widget.slot.number),
      title: 'الجزء ${arabicNumber(widget.slot.number)}',
      footer: _DoneCard(
        number: widget.slot.number,
        done: widget.slot.state == JuzState.done,
        saving: _saving,
        onFinish: _finish,
      ),
    );
  }
}

/// إطار بسيط لحالات التحميل والخطأ، بنفس شكل شاشة القراءة.
class _Shell extends StatelessWidget {
  const _Shell({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: kQuranBg,
        appBar: AppBar(
          backgroundColor: kQuranGreenDeep,
          foregroundColor: kQuranInk,
          title: Text(title, style: const TextStyle(fontSize: 17)),
        ),
        body: child,
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: kQuranCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: kQuranGold.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, color: kQuranGold, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(color: kQuranInk, fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(body, style: const TextStyle(color: kQuranMuted, fontSize: 13, height: 1.6)),
          ],
        ),
      ),
    );
  }
}

/// آخر صفحة الجزء: زر «تم» اللي بيسجّل الإنهاء، أو تأكيد إنه خلص خلاص.
class _DoneCard extends StatelessWidget {
  const _DoneCard({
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
