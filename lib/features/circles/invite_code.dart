/// كود الدعوة: ٦ حروف/أرقام، من غير الحروف اللي بتتلخبط مع بعضها.
///
/// الحروف المستبعدة: I و O، والرقمين 0 و1، عشان اللي بيقرأ الكود من شاشة
/// حد تاني ميتلخبطش بينهم.
library;

import 'dart:math';

/// الحروف والأرقام المسموحة في كود الدعوة.
const String kInviteAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

/// طول كود الدعوة.
const int kInviteLength = 6;

/// تعبير التحقق: كود دعوة صحيح بعد التطبيع.
final RegExp _invitePattern = RegExp('^[A-HJ-NP-Z2-9]{$kInviteLength}\$');

/// بيولّد كود دعوة عشوائي من [kInviteAlphabet].
///
/// [random] بيتحدد في الاختبارات عشان النتيجة تبقى ثابتة.
String generateInviteCode([Random? random]) {
  final Random rng = random ?? Random.secure();
  final StringBuffer buffer = StringBuffer();
  for (int i = 0; i < kInviteLength; i++) {
    buffer.write(kInviteAlphabet[rng.nextInt(kInviteAlphabet.length)]);
  }
  return buffer.toString();
}

/// بيظبّط اللي المستخدم كتبه: بيشيل المسافات والشرطات ويحوّل لحروف كبيرة.
///
/// بيتعامل مع العربي: الأرقام العربية-الهندية (٢-٩) بتتحول لأرقام لاتينية،
/// لأن ناس كتير هتكتب الكود بخط عربي.
String normalizeInviteCode(String input) {
  final StringBuffer out = StringBuffer();
  for (final int rune in input.toUpperCase().runes) {
    final String char = String.fromCharCode(rune);
    if (char == ' ' || char == '-' || char == '_') {
      continue;
    }
    out.write(_normalizeDigit(char));
  }
  return out.toString();
}

String _normalizeDigit(String char) {
  const Map<String, String> arabicDigits = <String, String>{
    '٠': '0',
    '١': '1',
    '٢': '2',
    '٣': '3',
    '٤': '4',
    '٥': '5',
    '٦': '6',
    '٧': '7',
    '٨': '8',
    '٩': '9',
  };
  return arabicDigits[char] ?? char;
}

/// هل النص كود دعوة صحيح؟ بيتطبق عليه التطبيع الأول.
bool isValidInviteCode(String input) => _invitePattern.hasMatch(normalizeInviteCode(input));
