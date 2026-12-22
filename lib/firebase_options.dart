// إعدادات Firebase لمشروع REDA (reda-d71a6).
//
// القيم دي معرّفات عامة بيستخدمها التطبيق عشان يعرف يتصل بأنهي مشروع؛
// مش أسرار. الحماية الحقيقية في قواعد Firestore (firestore.rules)، وهي اللي
// بتحدد مين يقدر يقرأ ويكتب إيه.
//
// الملف ده مكتوب بالإيد من قيم الـconsole بدل `flutterfire configure`، عشان
// الإعداد ما يحتاجش تسجيل دخول على جهاز البناء.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// إعدادات Firebase لكل منصة.
class DefaultFirebaseOptions {
  const DefaultFirebaseOptions._();

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'REDA circles are configured for Android and web only.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDwQwOpO_qce_9XP2BWe6MY5yZPB93woJI',
    appId: '1:14794965206:web:669363b11d1c774d40c977',
    messagingSenderId: '14794965206',
    projectId: 'reda-d71a6',
    authDomain: 'reda-d71a6.firebaseapp.com',
    storageBucket: 'reda-d71a6.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDwQwOpO_qce_9XP2BWe6MY5yZPB93woJI',
    appId: '1:14794965206:android:4fea93482824d13f40c977',
    messagingSenderId: '14794965206',
    projectId: 'reda-d71a6',
    storageBucket: 'reda-d71a6.firebasestorage.app',
  );
}
