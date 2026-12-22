import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/app/theme/reda_theme.dart';
import 'package:reda/features/fajr/fajr_alarm.dart';
import 'package:reda/features/fajr/fajr_controller.dart';
import 'package:reda/features/fajr/fajr_platform.dart';
import 'package:reda/features/fajr/fajr_screen.dart';
import 'package:reda/features/prayer/prayer_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

/// طبقة منبه وهمية: بتتحكم في الأذون والضبط من غير أندرويد.
class FakeFajrPlatform implements FajrPlatform {
  FakeFajrPlatform({
    this.notificationsGranted = true,
    this.exactAlarmAllowed = true,
    this.exactAlarmSupported = true,
    this.fullScreenAllowed = false,
    this.batteryUnrestricted = false,
    this.notificationRequestResult = true,
  });

  bool notificationsGranted;
  bool exactAlarmAllowed;
  bool exactAlarmSupported;
  bool fullScreenAllowed;
  bool batteryUnrestricted;
  bool notificationRequestResult;

  bool enabled = false;
  bool scheduled = false;
  int? hour;
  int? minute;
  DateTime? nextTriggerAt;

  int scheduleCalls = 0;
  int cancelCalls = 0;
  int exactSettingsCalls = 0;
  int notificationSettingsCalls = 0;
  int batterySettingsCalls = 0;

  FajrStatus get _status => FajrStatus(
        notificationsGranted: notificationsGranted,
        exactAlarmAllowed: exactAlarmAllowed,
        exactAlarmSupported: exactAlarmSupported,
        fullScreenAllowed: fullScreenAllowed,
        batteryUnrestricted: batteryUnrestricted,
        enabled: enabled,
        scheduled: scheduled,
        hour: hour,
        minute: minute,
        nextTriggerAt: nextTriggerAt,
      );

  @override
  Future<FajrStatus> status() async => _status;

  @override
  Future<FajrStatus> schedule({required int hour, required int minute}) async {
    scheduleCalls++;
    if (!notificationsGranted) {
      throw const FajrException('notifications_denied', 'صلاحية الإشعارات مرفوضة.');
    }
    if (exactAlarmSupported && !exactAlarmAllowed) {
      throw const FajrException(
        'exact_alarm_denied',
        'إذن «المنبهات والتنبيهات» مش مفعّل، فالنظام رفض المنبه.',
      );
    }
    this.hour = hour;
    this.minute = minute;
    enabled = true;
    scheduled = true;
    nextTriggerAt = nextFajrAt(
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
      DateTime.now(),
    );
    return _status;
  }

  @override
  Future<FajrStatus> cancel() async {
    cancelCalls++;
    enabled = false;
    scheduled = false;
    nextTriggerAt = null;
    return _status;
  }

  @override
  Future<bool> requestNotifications() async {
    notificationsGranted = notificationRequestResult;
    return notificationRequestResult;
  }

  @override
  Future<void> openExactAlarmSettings() async => exactSettingsCalls++;

  @override
  Future<void> openNotificationSettings() async => notificationSettingsCalls++;

  @override
  Future<void> openBatterySettings() async => batterySettingsCalls++;
}

Future<PrayerController> loadedPrayers() async {
  final PrayerController controller = PrayerController(service: okService());
  await controller.load();
  return controller;
}

Future<void> pumpFajr(WidgetTester tester, FakeFajrPlatform platform) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final PrayerController prayers = await loadedPrayers();
  await tester.pumpWidget(
    MaterialApp(
      theme: buildRedaTheme(),
      builder: (BuildContext context, Widget? widget) => Directionality(
        textDirection: TextDirection.rtl,
        child: widget ?? const SizedBox.shrink(),
      ),
      home: FajrScreen(prayers: prayers, platform: platform),
    ),
  );
  for (int i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('حساب وقت المنبه', () {
    test('قبل الفجر، المنبه النهاردة', () {
      final DateTime? at = nextFajrAt('05:14', DateTime(2026, 12, 22, 4, 0));
      expect(at, DateTime(2026, 12, 22, 5, 14));
    });

    test('بعد الفجر، المنبه بكرة', () {
      final DateTime? at = nextFajrAt('05:14', DateTime(2026, 12, 22, 6, 0));
      expect(at, DateTime(2026, 12, 23, 5, 14));
    });

    test('بالظبط وقت الفجر، بنروح لبكرة مش للنهاردة', () {
      final DateTime? at = nextFajrAt('05:14', DateTime(2026, 12, 22, 5, 14));
      expect(at, DateTime(2026, 12, 23, 5, 14));
    });

    test('آخر يوم في الشهر بيتحول صح', () {
      final DateTime? at = nextFajrAt('05:14', DateTime(2026, 12, 31, 23, 30));
      expect(at, DateTime(2027, 1, 1, 5, 14));
    });

    test('وقت غير صالح بيرجّع null بدل ما يخترع وقت', () {
      expect(parseHhmm(''), isNull);
      expect(parseHhmm('25:00'), isNull);
      expect(parseHhmm('05:70'), isNull);
      expect(parseHhmm('نص'), isNull);
      expect(nextFajrAt(null, DateTime(2026, 12, 22)), isNull);
    });

    test('النصوص العربية', () {
      final DateTime now = DateTime(2026, 12, 22, 4, 0);
      expect(fajrTimeLabel('05:14'), '٥:١٤ ص');
      expect(alarmMomentLabel(DateTime(2026, 12, 22, 5, 14), now), 'النهاردة ٥:١٤ ص');
      expect(alarmMomentLabel(DateTime(2026, 12, 23, 5, 14), now), 'بكرة ٥:١٤ ص');
      expect(untilAlarmLabel(DateTime(2026, 12, 22, 5, 14), now), 'باقي ١ ساعة و١٤ دقيقة');
    });
  });

  group('عقل منبه الفجر', () {
    test('لما الأذون كلها موجودة، المنبه بيتضبط على وقت الفجر', () async {
      final FakeFajrPlatform platform = FakeFajrPlatform();
      final FajrController controller = FajrController(platform: platform);
      await controller.setFajrTime('05:14');
      await controller.enable();

      expect(platform.scheduleCalls, 1);
      expect(platform.hour, 5);
      expect(platform.minute, 14);
      expect(controller.armed, isTrue);
      expect(controller.problem, isNull);
      controller.dispose();
    });

    test('الإشعارات مرفوضة: المنبه مش متضبط وبنقولها صريحة', () async {
      final FakeFajrPlatform platform = FakeFajrPlatform(
        notificationsGranted: false,
        notificationRequestResult: false,
      );
      final FajrController controller = FajrController(platform: platform);
      await controller.setFajrTime('05:14');
      await controller.enable();

      expect(platform.scheduleCalls, 0);
      expect(controller.armed, isFalse);
      expect(controller.needsNotifications, isTrue);
      expect(controller.problem, contains('الإشعارات'));
      controller.dispose();
    });

    test('إذن المنبهات الدقيق مش مفعّل: بنطلب من المستخدم يفتح الإعدادات', () async {
      final FakeFajrPlatform platform = FakeFajrPlatform(exactAlarmAllowed: false);
      final FajrController controller = FajrController(platform: platform);
      await controller.setFajrTime('05:14');
      await controller.enable();

      expect(platform.scheduleCalls, 0);
      expect(controller.armed, isFalse);
      expect(controller.needsExactAlarm, isTrue);

      await controller.openExactAlarmSettings();
      expect(platform.exactSettingsCalls, 1);

      // المستخدم فعّل الإذن ورجع للتطبيق: بنكمل الضبط أوتوماتيك.
      platform.exactAlarmAllowed = true;
      await controller.refresh();

      expect(platform.scheduleCalls, 1);
      expect(controller.armed, isTrue);
      expect(controller.needsExactAlarm, isFalse);
      controller.dispose();
    });

    test('من غير مواقيت فجر، مفيش ضبط ومفيش ادعاء', () async {
      final FakeFajrPlatform platform = FakeFajrPlatform();
      final FajrController controller = FajrController(platform: platform);
      await controller.setFajrTime(null);
      await controller.enable();

      expect(platform.scheduleCalls, 0);
      expect(controller.armed, isFalse);
      expect(controller.problem, isNotNull);
      controller.dispose();
    });

    test('إقفال المنبه بيلغي المنبه من النظام', () async {
      final FakeFajrPlatform platform = FakeFajrPlatform();
      final FajrController controller = FajrController(platform: platform);
      await controller.setFajrTime('05:14');
      await controller.enable();
      expect(controller.armed, isTrue);

      await controller.disable();
      expect(platform.cancelCalls, 1);
      expect(controller.armed, isFalse);
      controller.dispose();
    });

    test('لو وقت الفجر اتغيّر، المنبه بيتضبط من جديد', () async {
      final FakeFajrPlatform platform = FakeFajrPlatform();
      final FajrController controller = FajrController(platform: platform);
      await controller.setFajrTime('05:14');
      await controller.enable();
      expect(platform.hour, 5);

      await controller.setFajrTime('05:11');
      expect(platform.scheduleCalls, 2);
      expect(platform.hour, 5);
      expect(platform.minute, 11);
      controller.dispose();
    });
  });

  group('شاشة منبه الفجر', () {
    testWidgets('بتعرض وقت الفجر والحالة، والتبديل بيضبط المنبه فعلاً', (
      WidgetTester tester,
    ) async {
      final FakeFajrPlatform platform = FakeFajrPlatform();
      await pumpFajr(tester, platform);

      expect(find.text('٥:١٤ ص'), findsOneWidget);
      expect(find.text('مقفول'), findsOneWidget);

      await tester.tap(find.byType(Switch));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(platform.scheduleCalls, 1);
      expect(find.textContaining('متضبط على'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('لما الإشعارات مرفوضة، بتقول إن المنبه مش هينفع يشتغل', (
      WidgetTester tester,
    ) async {
      final FakeFajrPlatform platform = FakeFajrPlatform(
        notificationsGranted: false,
        notificationRequestResult: false,
      );
      await pumpFajr(tester, platform);

      expect(find.text('الإشعارات مرفوضة'), findsOneWidget);
      expect(find.text('مقفول'), findsOneWidget);
      expect(platform.scheduleCalls, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('لما إذن المنبهات ناقص، بتعرض زرار إعدادات المنبهات', (
      WidgetTester tester,
    ) async {
      final FakeFajrPlatform platform = FakeFajrPlatform(exactAlarmAllowed: false);
      await pumpFajr(tester, platform);

      expect(find.text('محتاج إذن «المنبهات والتنبيهات»'), findsOneWidget);

      await tester.tap(find.text('افتح إعدادات المنبهات والتنبيهات'));
      await tester.pump();
      expect(platform.exactSettingsCalls, 1);
      expect(tester.takeException(), isNull);
    });
  });
}
