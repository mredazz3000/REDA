import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/app/connection_guard.dart';
import 'package:reda/features/settings/settings_store.dart';
import 'package:reda/features/shell/root_shell.dart';
import 'package:reda/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مواقيت ثابتة للاختبارات.
const Map<String, String> kTestTimings = <String, String>{
  'Fajr': '05:14',
  'Sunrise': '06:47',
  'Dhuhr': '11:54',
  'Asr': '14:41',
  'Maghrib': '17:00',
  'Isha': '18:23',
};

/// رد ناجح من الخادم بنفس شكل Aladhan.
String testResponseBody({Map<String, String> timings = kTestTimings}) {
  return jsonEncode(<String, dynamic>{
    'data': <String, dynamic>{
      'timings': timings,
      'date': <String, dynamic>{
        'hijri': <String, dynamic>{'date': '13-07-1448'},
      },
    },
  });
}

/// خدمة مواقيت بترد بنجاح، بدون أي شبكة حقيقية.
PrayerService okService({Map<String, String> timings = kTestTimings}) {
  return PrayerService(
    client: MockClient((http.Request request) async =>
        http.Response(testResponseBody(timings: timings), 200)),
  );
}

/// خدمة مواقيت بترد بخطأ ٥٠٠.
PrayerService failingService() {
  return PrayerService(
    client: MockClient((http.Request request) async => http.Response('', 500)),
  );
}

/// بيبني التطبيق كامل جاهز للاختبار.
Future<void> pumpReda(WidgetTester tester, {PrayerService? service}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final SettingsStore settings = await SettingsStore.instance();
  await tester.pumpWidget(RedaApp(settings: settings, prayerService: service ?? okService()));
  for (int i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

/// بيقفل الشجرة في آخر الاختبار عشان مؤقتات العد التنازلي تتلغي.
Future<void> disposeReda(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

/// بيدوس على قسم في شريط التنقل السفلي.
Future<void> tapTab(WidgetTester tester, String label) async {
  final Finder finder = find.descendant(
    of: find.byType(RedaNavBar),
    matching: find.text(label),
  );
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
}

/// اتصال وهمي: بيرد بالحالة اللي الاختبار عايزها، وبيسجّل كل سؤال.
class FakeConnectionProbe implements ConnectionProbe {
  FakeConnectionProbe(this.kind);

  /// الحالة اللي بيرد بيها دلوقتي. الاختبار يقدر يغيّرها في النص.
  ConnectionKind kind;

  /// عدد المرات اللي المكتبة سألت فيها عن الاتصال.
  int checks = 0;

  @override
  Future<ConnectionKind> check() async {
    checks++;
    return kind;
  }
}
