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

  /// مفيش تسجيل دخول صالح على السيرفر (المستخدم نفسه مش مسجل أو جلسته باظت).
  auth,

  /// العملية دي مش من حق الشخص ده في الحلقة دي.
  notAllowed,

  /// صاحب الحلقة مش بينفع يخرج منها، لازم يحذفها.
  ownerMustDelete,

  /// الختمة مقفولة، فمش بتظهر في القايمة العامة.
  notPublic,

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
        CirclesError.notOwner => 'الحاجة دي مش بتاعتك، فمش من حقك تغيّرها.',
        CirclesError.notFound => 'الحلقة أو الجزء مش موجود.',
        CirclesError.invalidCode => 'الكود غلط. اتأكد منه وجرّب تاني.',
        CirclesError.permissionDenied => 'مش مسموح لك تعمل العملية دي.',
        CirclesError.auth => 'مش قادرين نسجّل دخول للسيرفر. اقفل التطبيق وافتحه تاني.',
        CirclesError.notAllowed => 'العملية دي مش من حقك في الحلقة دي.',
        CirclesError.ownerMustDelete =>
          'انت صاحب الحلقة، ومش ينفع تخرج منها. لو مش عايز تكمّل، احذف الحلقة.',
        CirclesError.notPublic => 'الختمة دي مقفولة، ومش بتظهر في القايمة العامة.',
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
  /// [isPublic] بيحدد هل تظهر في قايمة الختمات المفتوحة ولا لأ.
  Future<Circle> createCircle({
    required String name,
    required String displayName,
    bool isPublic = false,
  });

  /// بينضم لحلقة بكود الدعوة.
  Future<Circle> joinByCode({required String code, required String displayName});

  /// بينضم لختمة عامة من غير كود.
  Future<Circle> joinPublic({required String circleId, required String displayName});

  /// بيفضل يبعت الحلقة كل ما يحصل تغيير.
  Stream<CircleSnapshot> watchCircle(String circleId);

  /// قائمة ختماتي.
  Stream<List<CircleSummary>> watchMyCircles();

  /// قائمة الختمات المفتوحة للكل.
  Stream<List<CircleSummary>> watchOpenCircles();

  /// حجز جزء: عملية ذرّية على السيرفر، فجزء واحد مستحيل يتحجز مرتين.
  Future<void> claimJuz({
    required String circleId,
    required int number,
    required String displayName,
  });

  /// فك الحجز: صاحب الجزء بس.
  Future<void> releaseJuz({required String circleId, required JuzSlot slot});

  /// إنهاء القراءة: صاحب الجزء بس. لو ده الجزء الـ٣٠، الختمة بتتحسب
  /// وتفتح جولة جديدة في نفس العملية.
  Future<void> markJuzDone({required String circleId, required JuzSlot slot});

  /// كود دعوة الحلقة، عشان صاحبها يبعته لغيره.
  Future<String?> inviteCode(String circleId);

  /// صاحب الحلقة بيحوّلها عامة أو خاصة.
  Future<void> setVisibility({required String circleId, required bool isPublic});

  /// خروج عضو من حلقة. الأجزاء اللي حجزها ولسه مقراهاش بترجع متاحة،
  /// واللي خلّصها بتفضل محسوبة في الختمة.
  Future<void> leaveCircle(String circleId);

  /// حذف حلقة بالكامل: صاحبها بس. بتتشال من قوائم كل الأعضاء.
  Future<void> deleteCircle(String circleId);

  /// شيل عضو من حلقة: صاحبها بس. نفس اللي بيحصل في الخروج، بس من غير رضاه.
  Future<void> removeMember({required String circleId, required String memberUid});
}
