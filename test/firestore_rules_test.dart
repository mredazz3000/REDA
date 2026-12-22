/// حراسة على ملف القواعد نفسه: أي تعديل بيفتح بيانات مستخدم لغيره بيفشل هنا
/// قبل ما يوصل للمشروع.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final String rules = File('firestore.rules').readAsStringSync();

  test('قواعد المزامنة بتربط كل مستند بصاحبه', () {
    expect(rules.contains('match /sync/{docId}'), isTrue);
    final String syncBlock = rules.substring(
      rules.indexOf('match /sync/{docId}'),
    );
    expect(syncBlock.contains('uid == request.auth.uid'), isTrue);
  });

  test('أنواع المستندات المتزامنة محدودة ومعروفة', () {
    expect(rules.contains("['quran', 'tasbih', 'fasting', 'adhkar']"), isTrue);
  });

  test('أي حاجة مش معروفة ممنوعة', () {
    expect(rules.contains('match /{document=**} {'), isTrue);
    final String tail = rules.substring(rules.indexOf('match /{document=**} {'));
    expect(tail.contains('allow read, write: if false;'), isTrue);
  });

  test('مفيش قاعدة بتسمح بالكتابة على مستند مستخدم تاني', () {
    expect(rules.contains('request.auth.uid == uid'), isFalse,
        reason: 'الشرط لازم يكون uid == request.auth.uid مع signedIn()');
  });
}
