/// الواجهة اللي المزامنة بتتكلم بيها مع السيرفر، والفصل ده هو اللي بيخلي
/// قواعد الدمج والدمج نفسه قابلين للاختبار من غير شبكة.
library;

/// مستند مزامنة واحد لمستخدم واحد.
abstract class SyncRepository {
  /// بيقرأ مستند المستخدم. بيرجع null لو لسه مفيش حاجة متزامنة.
  Future<Map<String, dynamic>?> pull({required String uid, required String docId});

  /// بيكتب حالة الدمج كاملة، فاللي على السيرفر بيبقى نفس اللي على الجهاز.
  Future<void> push({
    required String uid,
    required String docId,
    required Map<String, dynamic> data,
  });
}

/// المزامنة مش متاحة دلوقتي (مفيش نت، أو مفيش حساب).
class SyncUnavailable implements Exception {
  const SyncUnavailable(this.reason);

  final String reason;

  @override
  String toString() => 'SyncUnavailable($reason)';
}
