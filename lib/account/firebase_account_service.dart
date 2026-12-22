/// تنفيذ [AccountService] على Firebase Auth.
///
/// أهم حاجة هنا: مفيش هوية جديدة لما حد يدخل بحساب Google. لو المستخدم
/// مجهول، بنعمل link للحساب المجهول بالحساب الجديد، فالـuid بيفضل هو هو
/// وكل حلقاته وأجزاءه بتفضل معاه.
library;

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'account_service.dart';
import 'google_config.dart';

/// أخطاء الدخول اللي المستخدم ممكن يشوفها.
enum AccountError {
  /// مفيش نت أو الخدمة مش متاحة.
  unavailable,

  /// المستخدم قفل نافذة اختيار الحساب.
  cancelled,

  /// الإعداد ناقص (معرّف عميل مش مضبوط).
  notConfigured,

  /// أي حاجة تانية.
  unknown,
}

class AccountException implements Exception {
  const AccountException(this.error, {this.detail});

  final AccountError error;
  final String? detail;

  String get message => switch (error) {
        AccountError.unavailable => 'مفيش اتصال بالإنترنت. جرّب تاني لما النت يرجع.',
        AccountError.cancelled => 'الدخول اتلغى.',
        AccountError.notConfigured => 'الدخول بحساب Google مش متظبط على النسخة دي.',
        AccountError.unknown => 'تعذر تسجيل الدخول. جرّب تاني.',
      };

  @override
  String toString() => 'AccountException(${error.name}${detail == null ? '' : ': $detail'})';
}

class FirebaseAccountService implements AccountService {
  FirebaseAccountService({FirebaseAuth? auth, GoogleSignIn? googleSignIn})
      : _auth = auth ?? FirebaseAuth.instance,
        _google = googleSignIn ?? GoogleSignIn.instance;

  final FirebaseAuth _auth;
  final GoogleSignIn _google;
  bool _googleInitialized = false;

  AccountUser? _fromUser(User? user) {
    if (user == null) return null;
    final bool isGoogle =
        user.providerData.any((UserInfo info) => info.providerId == 'google.com');
    return AccountUser(
      uid: user.uid,
      kind: isGoogle ? AccountKind.google : AccountKind.anonymous,
      email: user.email,
      displayName: user.displayName,
    );
  }

  @override
  AccountUser? get current => _fromUser(_auth.currentUser);

  @override
  Stream<AccountUser?> get changes =>
      _auth.authStateChanges().map((User? user) => _fromUser(user));

  @override
  bool get googleSignInAvailable => kGoogleServerClientId.isNotEmpty;

  @override
  Future<AccountUser> ensureAnonymous() async {
    final User? existing = _auth.currentUser;
    if (existing != null) return _fromUser(existing)!;
    try {
      final UserCredential credential = await _auth.signInAnonymously();
      final User? user = credential.user;
      if (user == null) throw const AccountException(AccountError.unknown, detail: 'no uid');
      return _fromUser(user)!;
    } on FirebaseAuthException catch (error) {
      throw AccountException(AccountError.unavailable, detail: error.code);
    }
  }

  Future<GoogleSignInAccount> _googleAccount() async {
    if (!googleSignInAvailable) {
      throw const AccountException(AccountError.notConfigured);
    }
    try {
      if (!_googleInitialized) {
        await _google.initialize(serverClientId: kGoogleServerClientId);
        _googleInitialized = true;
      }
      return await _google.authenticate();
    } on GoogleSignInException catch (error) {
      throw AccountException(
        error.code == GoogleSignInExceptionCode.canceled
            ? AccountError.cancelled
            : AccountError.unavailable,
        detail: error.code.name,
      );
    }
  }

  @override
  Future<AccountLinkOutcome> signInWithGoogle() async {
    final GoogleSignInAccount googleAccount = await _googleAccount();
    final String? idToken = googleAccount.authentication.idToken;
    if (idToken == null) {
      throw const AccountException(AccountError.unknown, detail: 'no idToken');
    }
    final AuthCredential credential = GoogleAuthProvider.credential(idToken: idToken);
    final User? existing = _auth.currentUser;
    try {
      if (existing == null) {
        await _auth.signInWithCredential(credential);
        return AccountLinkOutcome.signedIn;
      }
      if (!existing.isAnonymous) {
        await _auth.signInWithCredential(credential);
        return AccountLinkOutcome.existingAccount;
      }
      // الحالة المهمة: مجهول بيدخل بحساب. الربط بيحافظ على نفس الـuid،
      // فالحلقات والأجزاء اللي اتحجزت باسمه بتفضل معاه.
      await existing.linkWithCredential(credential);
      return AccountLinkOutcome.linked;
    } on FirebaseAuthException catch (error) {
      if (error.code == 'credential-already-in-use' ||
          error.code == 'email-already-in-use' ||
          error.code == 'account-exists-with-different-credential') {
        // الحساب ده عنده هوية Firebase قديمة (جهاز تاني). بندخل عليها —
        // هي اللي فيها حلقاته — بدل ما نعمل هوية تالتة فاضية.
        await _auth.signInWithCredential(credential);
        return AccountLinkOutcome.existingAccount;
      }
      throw AccountException(AccountError.unknown, detail: error.code);
    }
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
  }
}
