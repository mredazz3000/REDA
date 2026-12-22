/// الواجهة اللي الشاشات بتتعامل معاها، والفصل ده هو اللي بيخلي الحلقات
/// قابلة للاختبار من غير أي شبكة.
library;

import 'circle_models.dart';

/// أخطاء الحلقات اللي المستخدم ممكن يشوفها.
enum CirclesError {
  /// مفيش اتصال بالإنترنت.
  offline,

  /// الجزء اتحجز من حد تاني في نفس اللحظة.
  alreadyClaimed,

  /// الجزء مش بتاعك، فمش من حقك تسيبه أو تخلّصه.
  notOwner,

  /// الحلقة أو الجزء مش موجود.
  notFound,

  /// كود الدعوة غلط أو مش موجود.
  invalidCode,

  /// القواعد رفضت العملية.
  permissionDenied,

  /// أي حاجة تانية.
  unknown,
}

/// استثناء الحلقات: بيحمل نوع الخطأ ورسالة عربية واضحة.
class CirclesException implements Exception {
  CirclesException(this.error, {this.detail});

  final CirclesError error;
  final String? detail;

  /// الرسالة اللي بتتعرض للمستخدم. صريحة، ومن غير أي تجميل.
  String get message => switch (error) {
        CirclesError.offline =>
          'مفيش اتصال بالإنترنت. الحلقات محتاجة نت، وباقي التطبيق شغال عادي من غير نت.',
        CirclesError.alreadyClaimed => 'الجزء ده اتحجز من حد تاني قبل ما تحجزه.',
        CirclesError.notOwner => 'الجزء ده مش بتاعك، فمش من حقك تغيّره.',
        CirclesError.notFound => 'الحلقة أو الجزء مش موجود.',
        CirclesError.invalidCode => 'الكود غلط. اتأكد منه وجرّب تاني.',
        CirclesError.permissionDenied => 'مش مسموح لك تعمل العملية دي.',
        CirclesError.unknown => 'حصلت مشكلة، والعملية ما تمتش.',
      };

  @override
  String toString() => 'CirclesException(${error.name}${detail == null ? '' : ': $detail'})';
}

/// لقطة من الحلقة، ومعاها هل البيانات دي من الكاش (يعني مفيش اتصال).
class CircleSnapshot {
  const CircleSnapshot(this.circle, {this.fromCache = false});

  final Circle circle;
  final bool fromCache;
}

/// كل عمليات الحلقات.
abstract class CirclesRepository {
  /// بيتأكد إن فيه مستخدم مجهول مسجل، وبيرجع الـuid بتاعه.
  Future<String> ensureSignedIn();

  /// اسم العرض المحفوظ على الجهاز.
  Future<String> displayName();

  /// بيحفظ اسم العرض على الجهاز (ومعاه في الحلقة).
  Future<void> setDisplayName(String name);

  /// بينشئ حلقة جديدة، وصاحبها بيبقى عضو فيها.
  Future<Circle> createCircle({required String name, required String displayName});

  /// بينضم لحلقة بكود الدعوة.
  Future<Circle> joinByCode({required String code, required String displayName});

  /// بيفضل يبعت الحلقة كل ما يحصل تغيير.
  Stream<CircleSnapshot> watchCircle(String circleId);

  /// قائمة حلقاتي.
  Stream<List<CircleSummary>> watchMyCircles();

  /// حجز جزء: عملية ذرّية على السيرفر، فجزء واحد مستحيل يتحجز مرتين.
  Future<void> claimJuz({
    required String circleId,
    required int number,
    required String displayName,
  });

  /// فك الحجز: صاحب الجزء بس.
  Future<void> releaseJuz({required String circleId, required int number});

  /// إنهاء القراءة: صاحب الجزء بس.
  Future<void> markJuzDone({required String circleId, required int number});

  /// كود دعوة الحلقة، عشان صاحبها يبعته لغيره.
  Future<String?> inviteCode(String circleId);

  /// ختمة جديدة بعد ما الـ٣٠ يخلصوا.
  Future<Circle> startNewCircle({
    required String previousCircleId,
    required String displayName,
  });
}
