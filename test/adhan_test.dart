import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/app/theme/reda_theme.dart';
import 'package:reda/features/adhan/adhan_calculator.dart';
import 'package:reda/features/adhan/adhan_controller.dart';
import 'package:reda/features/adhan/adhan_models.dart';
import 'package:reda/features/adhan/adhan_platform.dart';
import 'package:reda/features/adhan/adhan_schedule.dart';
import 'package:reda/features/adhan/adhan_screen.dart';
import 'package:reda/features/adhan/adhan_voices.dart';
import 'package:reda/features/prayer/prayer_controller.dart';
import 'package:reda/features/prayer/prayer_location.dart';
import 'package:reda/features/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

/// منصة وهمية: بتسجّل اللي اتطلب منها وبترجّع حالة نتحكم فيها.
class FakeAdhanPlatform implements AdhanPlatform {
  FakeAdhanPlatform({
    this.notificationsGranted = true,
    this.exactAlarmAllowed = true,
    this.dndAccess = false,
    this.grantOnRequest = true,
  });

  bool notificationsGranted;
  bool exactAlarmAllowed;
  bool dndAccess;
  bool grantOnRequest;

  int scheduleCalls = 0;
  int cancelCalls = 0;
  int playCalls = 0;
  String? lastPlayedVoice;
  bool dndOpened = false;
  List<AdhanSlot> lastSlots = const <AdhanSlot>[];
  bool lastRingThrough = false;
  bool scheduled = false;
  bool enabled = false;
  bool playing = false;

  AdhanStatus get _status => AdhanStatus(
        enabled: enabled,
        exactAlarmAllowed: exactAlarmAllowed,
        exactAlarmSupported: true,
        notificationsGranted: notificationsGranted,
        dndAccess: dndAccess,
        ringThroughSilent: lastRingThrough,
        scheduledCount: scheduled ? lastSlots.length : 0,
        nextAt: scheduled && lastSlots.isNotEmpty ? lastSlots.first.at : null,
        nextPrayer: scheduled && lastSlots.isNotEmpty ? lastSlots.first.name : null,
        playing: playing,
        playingVoice: playing ? lastPlayedVoice : null,
      );

  @override
  Future<AdhanStatus> status() async => _status;

  @override
  Future<AdhanStatus> schedule(
    List<AdhanSlot> slots, {
    required bool ringThroughSilent,
  }) async {
    scheduleCalls++;
    lastSlots = slots;
    lastRingThrough = ringThroughSilent;
    scheduled = slots.isNotEmpty;
    enabled = true;
    return _status;
  }

  @override
  Future<AdhanStatus> cancel() async {
    cancelCalls++;
    scheduled = false;
    enabled = false;
    lastSlots = const <AdhanSlot>[];
    return _status;
  }

  @override
  Future<AdhanStatus> playNow(String voiceAsset) async {
    playCalls++;
    lastPlayedVoice = voiceAsset;
    playing = true;
    return _status;
  }

  @override
  Future<AdhanStatus> stop() async {
    playing = false;
    return _status;
  }

  @override
  Future<bool> requestNotifications() async {
    notificationsGranted = grantOnRequest;
    return notificationsGranted;
  }

  @override
  Future<void> openExactAlarmSettings() async {}

  @override
  Future<void> openNotificationSettings() async {}

  @override
  Future<void> openDndSettings() async {
    dndOpened = true;
  }

  @override
  Future<void> openBatterySettings() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('حساب المواقيت على الموبايل', () {
    test('مواقيت القاهرة بتطابق اللي الخادم بيرجّعه بالدقيقة', () {
      final Map<String, DateTime>? times = calculatePrayerTimes(
        location: PrayerLocation.cairo,
        day: DateTime(2026, 12, 22),
      );
      expect(times, isNotNull);
      // القاهرة في ديسمبر UTC+2: ٠٥:١٤ ص = ٠٣:١٤ UTC، وهكذا.
      expect(times!['Fajr']!.toUtc(), DateTime.utc(2026, 12, 22, 3, 14));
      expect(times['Dhuhr']!.toUtc(), DateTime.utc(2026, 12, 22, 9, 54));
      expect(times['Asr']!.toUtc(), DateTime.utc(2026, 12, 22, 12, 41));
      expect(times['Maghrib']!.toUtc(), DateTime.utc(2026, 12, 22, 15, 0));
      expect(times['Isha']!.toUtc(), DateTime.utc(2026, 12, 22, 16, 23));
    });

    test('المواقيت الخمسة بتيجي بترتيبها الطبيعي', () {
      final Map<String, DateTime>? times = calculatePrayerTimes(
        location: PrayerLocation.cairo,
        day: DateTime(2026, 7, 1),
      );
      expect(times, isNotNull);
      expect(times!['Fajr']!.isBefore(times['Dhuhr']!), isTrue);
      expect(times['Dhuhr']!.isBefore(times['Asr']!), isTrue);
      expect(times['Asr']!.isBefore(times['Maghrib']!), isTrue);
      expect(times['Maghrib']!.isBefore(times['Isha']!), isTrue);
    });

    test('الطرق اللي التطبيق مش بيستخدمها بترجّع null مش وقت مخترع', () {
      expect(adhanParametersForMethod(0), isNull);
      expect(adhanParametersForMethod(6), isNull);
      expect(adhanParametersForMethod(15), isNull);
      expect(adhanParametersForMethod(5), isNotNull);
    });
  });

  group('قائمة الأذانات الجاية', () {
    test('بيسيب اللي فات ويرتّب اللي جاي', () {
      final DateTime now = DateTime(2026, 12, 22, 12, 0);
      final List<AdhanSlot> slots = buildAdhanSlots(
        now: now,
        days: 2,
        dayTimes: (DateTime day) => <String, DateTime>{
          'Fajr': DateTime(day.year, day.month, day.day, 5, 14),
          'Dhuhr': DateTime(day.year, day.month, day.day, 11, 54),
          'Asr': DateTime(day.year, day.month, day.day, 14, 41),
          'Maghrib': DateTime(day.year, day.month, day.day, 17, 0),
          'Isha': DateTime(day.year, day.month, day.day, 18, 23),
        },
      );
      // النهاردة: العصر والمغرب والعشاء (الفجر والظهر فاتوا). بكرة: الخمسة.
      expect(slots.length, 8);
      expect(slots.first.prayer, 'Asr');
      for (int i = 1; i < slots.length; i++) {
        expect(slots[i].at.isAfter(slots[i - 1].at), isTrue);
      }
    });

    test('اليوم اللي مش عارفين نحسبه بيتشال بدل ما يتخمّن', () {
      final DateTime now = DateTime(2026, 12, 22, 0, 1);
      final List<AdhanSlot> slots = buildAdhanSlots(
        now: now,
        days: 2,
        dayTimes: (DateTime day) => day.day == 22
            ? <String, DateTime>{
                'Fajr': DateTime(day.year, day.month, day.day, 5, 14),
              }
            : null,
      );
      expect(slots.length, 1);
      expect(slots.single.prayer, 'Fajr');
    });

    test('الاحتياطي بيستخدم مواقيت الخادم في نفس اليوم بس', () {
      final PrayerLocation cairo = PrayerLocation.cairo;
      final DateTime day = DateTime(2026, 12, 22);
      const Map<String, String> timings = <String, String>{
        'Fajr': '05:14',
        'Dhuhr': '11:54',
        'Asr': '14:41',
        'Maghrib': '17:00',
        'Isha': '18:23',
      };
      final AdhanScheduleSource sameDay = AdhanScheduleSource(
        location: cairo,
        cachedTimings: timings,
        cachedDay: day,
      );
      expect(sameDay.timesFor(day), isNotNull);
      expect(hhmmToDateTimes(timings, day)!['Maghrib'],
          DateTime(2026, 12, 22, 17, 0));
      final AdhanScheduleSource otherDay = AdhanScheduleSource(
        location: cairo,
        cachedTimings: timings,
        cachedDay: DateTime(2026, 12, 21),
      );
      // الحساب على الجهاز بيكسب، فاليوم ده لسه بيرجّع مواقيت محسوبة.
      expect(otherDay.timesFor(day), isNotNull);
    });
  });

  group('عقل شاشة الأذان', () {
    Future<SettingsStore> store() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      return SettingsStore.instance();
    }

    PrayerController prayers() => PrayerController(service: okService());

    test('التشغيل بيسجّل أذان لكل صلاة لأسابيع قدام', () async {
      final SettingsStore settings = await store();
      final FakeAdhanPlatform platform = FakeAdhanPlatform();
      final DateTime now = DateTime(2026, 12, 22, 12, 0);
      final AdhanController controller = AdhanController(
        settings: settings,
        prayers: prayers(),
        platform: platform,
        clock: () => now,
      );

      await controller.setEnabled(true);

      expect(settings.adhanEnabled, isTrue);
      expect(platform.scheduleCalls, 1);
      expect(platform.lastSlots.length, 14 * 5 - 2);
      expect(platform.lastSlots.every((AdhanSlot slot) => slot.at.isAfter(now)), isTrue);
      expect(
        platform.lastSlots.map((AdhanSlot slot) => slot.prayer).toSet(),
        <String>{'Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'},
      );
      expect(controller.armed, isTrue);
    });

    test('الإشعارات المرفوضة معناها إن الأذان مش بيتسجّل ومفيش وعد كاذب', () async {
      final SettingsStore settings = await store();
      final FakeAdhanPlatform platform = FakeAdhanPlatform(
        notificationsGranted: false,
        grantOnRequest: false,
      );
      final AdhanController controller = AdhanController(
        settings: settings,
        prayers: prayers(),
        platform: platform,
        clock: () => DateTime(2026, 12, 22, 12, 0),
      );

      await controller.setEnabled(true);

      expect(settings.adhanEnabled, isFalse);
      expect(platform.scheduleCalls, 0);
      expect(controller.problem, isNotNull);
      expect(controller.needsNotifications, isTrue);
    });

    test('خيار «يرن حتى لو صامت» بيطلب صلاحية عدم الإزعاج', () async {
      final SettingsStore settings = await store();
      final FakeAdhanPlatform platform = FakeAdhanPlatform();
      final AdhanController controller = AdhanController(
        settings: settings,
        prayers: prayers(),
        platform: platform,
        clock: () => DateTime(2026, 12, 22, 12, 0),
      );

      await controller.setRingThroughSilent(true);

      expect(settings.adhanRingThroughSilent, isTrue);
      expect(platform.dndOpened, isTrue);
      expect(controller.needsDndAccess, isTrue);
    });

    test('القفل بيلغي كل الأذانات المسجّلة', () async {
      final SettingsStore settings = await store();
      final FakeAdhanPlatform platform = FakeAdhanPlatform();
      final AdhanController controller = AdhanController(
        settings: settings,
        prayers: prayers(),
        platform: platform,
        clock: () => DateTime(2026, 12, 22, 12, 0),
      );

      await controller.setEnabled(true);
      await controller.setEnabled(false);

      expect(settings.adhanEnabled, isFalse);
      expect(platform.cancelCalls, 1);
      expect(controller.armed, isFalse);
    });

    test('الصوت المختار بيتسجل مع كل صلاة، والفجر بياخد أذان الفجر', () async {
      final SettingsStore settings = await store();
      final FakeAdhanPlatform platform = FakeAdhanPlatform();
      final AdhanController controller = AdhanController(
        settings: settings,
        prayers: prayers(),
        platform: platform,
        clock: () => DateTime(2026, 12, 22, 12, 0),
      );

      await controller.setEnabled(true);
      // الفجر لوحده من أول مرة، والباقي على الصوت الافتراضي.
      expect(
        platform.lastSlots
            .where((AdhanSlot slot) => slot.prayer != 'Fajr')
            .every((AdhanSlot slot) => slot.voice == kAdhanVoiceAaqib.bundledAsset),
        isTrue,
      );
      expect(
        platform.lastSlots
            .where((AdhanSlot slot) => slot.prayer == 'Fajr')
            .every((AdhanSlot slot) => slot.voice == kAdhanVoiceFajr.bundledAsset),
        isTrue,
      );

      await controller.selectVoice('isaac');

      expect(settings.adhanVoiceId, 'isaac');
      expect(controller.voice.id, 'isaac');
      expect(platform.scheduleCalls, 2);
      expect(
        platform.lastSlots
            .where((AdhanSlot slot) => slot.prayer != 'Fajr')
            .every((AdhanSlot slot) => slot.voice == kAdhanVoiceIsaac.bundledAsset),
        isTrue,
      );
      expect(
        platform.lastSlots
            .where((AdhanSlot slot) => slot.prayer == 'Fajr')
            .every((AdhanSlot slot) => slot.voice == kAdhanVoiceFajr.bundledAsset),
        isTrue,
      );
    });

    test('قفل أذان الفجر بيرجّع الفجر للصوت المختار', () async {
      final SettingsStore settings = await store();
      final FakeAdhanPlatform platform = FakeAdhanPlatform();
      final AdhanController controller = AdhanController(
        settings: settings,
        prayers: prayers(),
        platform: platform,
        clock: () => DateTime(2026, 12, 22, 12, 0),
      );

      await controller.setEnabled(true);
      await controller.setFajrVoice(false);

      expect(settings.adhanFajrVoice, isFalse);
      expect(
        platform.lastSlots.every(
          (AdhanSlot slot) => slot.voice == kAdhanVoiceAaqib.bundledAsset,
        ),
        isTrue,
      );
    });

    test('السماع بيشغّل الصوت المطلوب نفسه وبيفصله تاني', () async {
      final SettingsStore settings = await store();
      final FakeAdhanPlatform platform = FakeAdhanPlatform();
      final AdhanController controller = AdhanController(
        settings: settings,
        prayers: prayers(),
        platform: platform,
        clock: () => DateTime(2026, 12, 22, 12, 0),
      );

      await controller.previewVoice(kAdhanVoiceAsim);
      expect(platform.lastPlayedVoice, kAdhanVoiceAsim.bundledAsset);
      expect(controller.isVoicePlaying(kAdhanVoiceAsim), isTrue);
      expect(controller.isVoicePlaying(kAdhanVoiceIsaac), isFalse);

      await controller.previewVoice(kAdhanVoiceAsim);
      expect(controller.playing, isFalse);
      // السماع مش بيغيّر الصوت المختار.
      expect(settings.adhanVoiceId, 'aaqib');
    });
  });

  group('شاشة الأذان', () {
    testWidgets('بتعرض الخيار وشرحه وقفل الصوت', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SettingsStore settings = await SettingsStore.instance();
      final FakeAdhanPlatform platform = FakeAdhanPlatform();
      final AdhanController controller = AdhanController(
        settings: settings,
        prayers: PrayerController(service: okService()),
        platform: platform,
        clock: () => DateTime(2026, 12, 22, 12, 0),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildRedaTheme(),
          locale: const Locale('ar'),
          supportedLocales: const <Locale>[Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (BuildContext context, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: AdhanScreen(
            prayers: PrayerController(service: okService()),
            settings: settings,
            controller: controller,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));

      expect(find.text('يرن حتى لو الموبايل صامت'), findsOneWidget);
      expect(find.textContaining('الصامت التام'), findsWidgets);

      await tester.tap(find.byKey(const ValueKey<String>('adhan-ring-through')));
      await tester.pump(const Duration(milliseconds: 60));

      expect(settings.adhanRingThroughSilent, isTrue);
      expect(platform.dndOpened, isTrue);
      expect(find.textContaining('صلاحية عدم الإزعاج'), findsWidgets);

      controller.dispose();
    });

    testWidgets('قايمة الأصوات بتعرض الاسم والرخصة، والاختيار بيتحفظ', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SettingsStore settings = await SettingsStore.instance();
      final FakeAdhanPlatform platform = FakeAdhanPlatform();
      final AdhanController controller = AdhanController(
        settings: settings,
        prayers: PrayerController(service: okService()),
        platform: platform,
        clock: () => DateTime(2026, 12, 22, 12, 0),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildRedaTheme(),
          locale: const Locale('ar'),
          supportedLocales: const <Locale>[Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (BuildContext context, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: AdhanScreen(
            prayers: PrayerController(service: okService()),
            settings: settings,
            controller: controller,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));

      // الشاشة طويلة، فبنتأكد إن القايمة كلها اتبنت قبل ما ندور عليها.
      await tester.scrollUntilVisible(
        find.text('أذان الفجر لوحده'),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 60));

      // كل صوت باسمه ورخصته.
      expect(find.text('عاصم جاويد'), findsOneWidget);
      expect(find.text('إسحاق أيوديلي'), findsOneWidget);
      expect(find.text('أذان الفجر لوحده'), findsOneWidget);
      expect(find.textContaining('CC BY-SA 4.0'), findsOneWidget);
      expect(find.textContaining('Public Domain Mark 1.0'), findsOneWidget);

      await tester.tap(find.text('عاصم جاويد'));
      await tester.pump(const Duration(milliseconds: 60));

      expect(settings.adhanVoiceId, 'asim');
      expect(controller.voice.id, 'asim');

      controller.dispose();
    });
  });
}
