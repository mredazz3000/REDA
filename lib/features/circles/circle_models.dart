/// نماذج حلقات رضا: الختمة، الأجزاء الـ٣٠، والتقدّم.
library;

/// عدد أجزاء الختمة.
const int kTotalJuz = 30;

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

/// جزء واحد في ختمة: رقمه، حالته، وصاحبه لو محجوز.
class JuzSlot {
  const JuzSlot({
    required this.number,
    required this.state,
    this.ownerUid,
    this.ownerName,
  });

  final int number;
  final JuzState state;
  final String? ownerUid;
  final String? ownerName;

  bool get isAvailable => state == JuzState.available;

  /// هل الجزء ده محجوز للشخص ده؟
  bool isMine(String? uid) => uid != null && ownerUid == uid;
}

/// ختمة واحدة: اسمها، والأجزاء الـ٣٠ بحالتها وأصحابها.
class Circle {
  const Circle({
    required this.id,
    required this.name,
    required this.createdBy,
    required this.slots,
    this.memberCount = 1,
  });

  final String id;
  final String name;
  final String createdBy;

  /// الأجزاء الـ٣٠ بالترتيب، من ١ لـ٣٠.
  final List<JuzSlot> slots;

  final int memberCount;

  int get completed => slots.where((JuzSlot s) => s.state == JuzState.done).length;

  int get reading => slots.where((JuzSlot s) => s.state == JuzState.reading).length;

  int get available => slots.where((JuzSlot s) => s.state == JuzState.available).length;

  /// التقدّم من ٠ لـ١، محسوب من الأجزاء المكتملة.
  double get progress => slots.isEmpty ? 0 : completed / slots.length;

  /// النسبة المئوية للعرض.
  int get progressPercent => (progress * 100).round();

  bool get isComplete => slots.length == kTotalJuz && completed == kTotalJuz;

  /// الجزء رقم [number]، من ١ لـ٣٠.
  JuzSlot juz(int number) => slots[number - 1];

  /// ختمة جديدة بنفس الاسم: كل الأجزاء متاحة من الأول.
  Circle restart(String newId) => Circle(
        id: newId,
        name: name,
        createdBy: createdBy,
        slots: emptySlots(),
      );

  /// ٣٠ جزء كلهم «متاح».
  static List<JuzSlot> emptySlots() => List<JuzSlot>.generate(
        kTotalJuz,
        (int index) => JuzSlot(number: index + 1, state: JuzState.available),
        growable: false,
      );
}

/// سطر في قائمة «حلقاتي».
class CircleSummary {
  const CircleSummary({
    required this.id,
    required this.name,
    required this.completed,
    this.isComplete = false,
  });

  final String id;
  final String name;
  final int completed;
  final bool isComplete;

  int get progressPercent => ((completed / kTotalJuz) * 100).round();
}
