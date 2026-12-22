/// نماذج خاتمة قرآن: الختمة، الأجزاء الـ٣٠، والتقدّم.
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

/// رؤية الختمة: عامة أي حد في التطبيق يلاقيها وينضم، أو خاصة بالكود بس.
enum CircleVisibility {
  public('عامة'),
  private('خاصة');

  const CircleVisibility(this.label);

  final String label;

  /// القيمة اللي بتتخزن في Firestore.
  String get stored => this == CircleVisibility.public ? 'public' : 'private';

  static CircleVisibility fromStored(Object? value) =>
      value == 'public' ? CircleVisibility.public : CircleVisibility.private;
}

/// جزء واحد في ختمة: رقمه، حالته، وصاحبه لو محجوز.
class JuzSlot {
  const JuzSlot({
    required this.number,
    required this.state,
    this.ownerUid,
    this.ownerName,
    this.docId,
    this.round = 1,
  });

  final int number;
  final JuzState state;
  final String? ownerUid;
  final String? ownerName;

  /// معرّف المستند في Firestore: «الجولة-الرقم» (مثال ٢-٥).
  /// الأجزاء اللي اتحجزت قبل الجولات مستندها بالرقم بس (مثال ٥).
  final String? docId;

  /// رقم الجولة اللي الجزء ده منها.
  final int round;

  bool get isAvailable => state == JuzState.available;

  /// هل الجزء ده محجوز للشخص ده؟
  bool isMine(String? uid) => uid != null && ownerUid == uid;

  /// معرّف المستند اللي بيتكتب عليه.
  String get id => docId ?? '$number';
}

/// عضو في الحلقة: مين هو، واسمه، وهل هو صاحب الحلقة.
class CircleMember {
  const CircleMember({required this.uid, required this.name, this.isOwner = false});

  final String uid;
  final String name;
  final bool isOwner;
}

/// ختمة واحدة: اسمها، والأجزاء الـ٣٠ بحالتها وأصحابها، وعدد الختمات اللي اكتملت.
class Circle {
  const Circle({
    required this.id,
    required this.name,
    required this.createdBy,
    required this.slots,
    this.memberCount = 1,
    this.members = const <CircleMember>[],
    this.khatmaCount = 0,
    this.round = 1,
    this.visibility = CircleVisibility.private,
  });

  final String id;
  final String name;
  final String createdBy;

  /// أجزاء الجولة الحالية بالترتيب، من ١ لـ٣٠.
  final List<JuzSlot> slots;

  final int memberCount;

  /// الأعضاء بأسمائهم. فاضية لو لسه ما وصلتش من السيرفر.
  final List<CircleMember> members;

  /// عدد الختمات الكاملة اللي اتختمت في الحلقة دي.
  final int khatmaCount;

  /// رقم الجولة الحالية: كل ختمة كاملة بتفتح جولة جديدة.
  final int round;

  /// هل الختمة ظاهرة للناس كلها، ولا بالكود بس؟
  final CircleVisibility visibility;

  bool get isPublic => visibility == CircleVisibility.public;

  /// هل الشخص ده صاحب الحلقة؟
  bool isOwner(String? uid) => uid != null && createdBy == uid;

  /// الجزء ده محجوز لشخص مش عضو في الحلقة دلوقتي (خرج أو اتشال)،
  /// والقراءة بتاعته كانت خلصت.
  bool juzOwnerLeft(JuzSlot slot) {
    if (slot.ownerUid == null || members.isEmpty) {
      return false;
    }
    return !members.any((CircleMember member) => member.uid == slot.ownerUid);
  }

  int get completed => slots.where((JuzSlot s) => s.state == JuzState.done).length;

  int get reading => slots.where((JuzSlot s) => s.state == JuzState.reading).length;

  int get available => slots.where((JuzSlot s) => s.state == JuzState.available).length;

  /// التقدّم من ٠ لـ١، محسوب من أجزاء الجولة الحالية.
  double get progress => slots.isEmpty ? 0 : completed / slots.length;

  /// النسبة المئوية للعرض.
  int get progressPercent => (progress * 100).round();

  bool get isComplete => slots.length == kTotalJuz && completed == kTotalJuz;

  /// الجزء رقم [number]، من ١ لـ٣٠.
  JuzSlot juz(int number) => slots[number - 1];

  /// نفس الحلقة بأعضاء محدّثين، من غير ما نلمس الأجزاء.
  Circle withMembers(List<CircleMember> updated) => Circle(
        id: id,
        name: name,
        createdBy: createdBy,
        slots: slots,
        memberCount: updated.isEmpty ? memberCount : updated.length,
        members: updated,
        khatmaCount: khatmaCount,
        round: round,
        visibility: visibility,
      );

  /// ٣٠ جزء كلهم «متاح».
  static List<JuzSlot> emptySlots() => List<JuzSlot>.generate(
        kTotalJuz,
        (int index) => JuzSlot(number: index + 1, state: JuzState.available),
        growable: false,
      );
}

/// سطر في قايمة «ختماتي» أو في قايمة الختمات المفتوحة.
class CircleSummary {
  const CircleSummary({
    required this.id,
    required this.name,
    required this.completed,
    this.khatmaCount = 0,
  });

  final String id;
  final String name;

  /// أجزاء الجولة الحالية اللي خلصت.
  final int completed;

  /// عدد الختمات الكاملة.
  final int khatmaCount;

  bool get isComplete => completed >= kTotalJuz;

  int get progressPercent => ((completed / kTotalJuz) * 100).round();
}
