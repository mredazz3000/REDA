/// نماذج حلقات رضا.
///
/// الواجهة مبنية على النماذج دي من دلوقتي، عشان لما نظام المزامنة الآمن ييجي
/// تتحط البيانات الحقيقية في نفس المكان من غير إعادة تصميم.
library;

/// حالة الجزء في الختمة.
enum JuzState {
  /// متاح: محدش خده.
  available('متاح'),

  /// قيد القراءة: في حد بيقراه.
  reading('قيد القراءة'),

  /// مكتمل: اتقرا.
  done('مكتمل');

  const JuzState(this.label);

  final String label;
}

/// جزء واحد في ختمة: رقمه، حالته، واسم صاحبه لو فيه.
///
/// [ownerName] بيفضل null في المعاينة، ومفيش أي اسم وهمي بيتعرض على إنه حقيقي.
class JuzSlot {
  const JuzSlot({required this.number, required this.state, this.ownerName});

  final int number;
  final JuzState state;
  final String? ownerName;

  bool get isAvailable => state == JuzState.available;
}

/// ختمة: ٣٠ جزء، ونسبة تقدّم محسوبة من الأجزاء المكتملة.
class Khitma {
  const Khitma({
    required this.id,
    required this.title,
    required this.slots,
    this.isPrivate = false,
  });

  final String id;
  final String title;
  final List<JuzSlot> slots;
  final bool isPrivate;

  int get completed => slots.where((JuzSlot s) => s.state == JuzState.done).length;

  int get reading => slots.where((JuzSlot s) => s.state == JuzState.reading).length;

  int get available => slots.where((JuzSlot s) => s.state == JuzState.available).length;

  double get progress => slots.isEmpty ? 0 : completed / slots.length;

  bool get isComplete => slots.length == 30 && completed == 30;

  /// ختمة جديدة بتتعمل لما الـ٣٠ جزء يخلصوا.
  Khitma restart(String newId) => Khitma(
        id: newId,
        title: title,
        isPrivate: isPrivate,
        slots: List<JuzSlot>.generate(
          30,
          (int index) => JuzSlot(number: index + 1, state: JuzState.available),
          growable: false,
        ),
      );
}

/// معاينة الواجهة: ٣٠ جزء كلهم «متاح»، من غير أي أسماء.
///
/// دي مش ختمة حقيقية وبتتعرض في الشاشة تحت عنوان «معاينة» صريح.
List<JuzSlot> previewSlots() => List<JuzSlot>.generate(
      30,
      (int index) => JuzSlot(number: index + 1, state: JuzState.available),
      growable: false,
    );
