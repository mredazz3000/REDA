/// حساب المستخدم: مجهول (زي دلوقتي)، أو داخل بحساب Google.
///
/// التطبيق شغال من غير أي حساب. الحساب إضافة: بيمنع إن الحلقات والبيانات
/// تضيع لما يغيّر الموبايل.
library;

/// نوع الحساب الحالي.
enum AccountKind {
  /// مستخدم مجهول: الحلقات بتشتغل، والبيانات على الجهاز.
  anonymous,

  /// داخل بحساب Google.
  google,
}

/// المستخدم الحالي.
class AccountUser {
  const AccountUser({
    required this.uid,
    required this.kind,
    this.email,
    this.displayName,
  });

  final String uid;
  final AccountKind kind;
  final String? email;
  final String? displayName;

  bool get isAnonymous => kind == AccountKind.anonymous;

  String get label => displayName ?? email ?? 'مستخدم رضا';
}

/// نتيجة محاولة الدخول.
enum AccountLinkOutcome {
  /// اتسجل دخول بحساب جديد.
  signedIn,

  /// الحساب المجهول اتربط بالحساب: نفس الـuid، فالحلقات كلها فضلت زي ما هي.
  linked,

  /// الحساب ده كان موجود قبل كده (جهاز تاني)، فدخلنا عليه بدل ما نعمل واحد جديد.
  existingAccount,
}

/// خدمة الحساب.
abstract class AccountService {
  /// المستخدم الحالي، أو null لو لسه مفيش أي هوية.
  AccountUser? get current;

  /// بيتغير لما المستخدم يدخل أو يخرج.
  Stream<AccountUser?> get changes;

  /// بيتأكد إن فيه هوية (مجهولة) عشان الحلقات تشتغل.
  Future<AccountUser> ensureAnonymous();

  /// هل الدخول بحساب Google متاح على البنية دي؟
  bool get googleSignInAvailable;

  /// الدخول بحساب Google، مع ربط الحساب المجهول بدل إنشاء هوية جديدة.
  Future<AccountLinkOutcome> signInWithGoogle();

  /// الخروج. البيانات المحلية بتفضل زي ما هي.
  Future<void> signOut();
}
