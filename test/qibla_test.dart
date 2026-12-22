import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/app/theme/reda_theme.dart';
import 'package:reda/features/qibla/qibla_controller.dart';
import 'package:reda/features/qibla/qibla_math.dart';
import 'package:reda/features/qibla/qibla_platform.dart';
import 'package:reda/features/qibla/qibla_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// طبقة جهاز وهمية: بتتحكم في الصلاحية والموقع والبوصلة من غير موبايل.
class FakeQiblaPlatform implements QiblaPlatform {
  FakeQiblaPlatform({
    this.checkResult = LocationPermission.denied,
    this.requestResult = LocationPermission.granted,
    this.lastKnown,
    this.fresh,
    this.hasCompassSensor = true,
  });

  LocationPermission checkResult;
  LocationPermission requestResult;
  LocationFix? lastKnown;
  LocationFix? fresh;
  bool hasCompassSensor;

  int checkCalls = 0;
  int requestCalls = 0;

  /// طلبات قراءة الموقع نفسها (مش طلبات الصلاحية).
  int locationRequests = 0;
  int appSettingsCalls = 0;
  int locationSettingsCalls = 0;
  final StreamController<CompassReading> compassController =
      StreamController<CompassReading>.broadcast();

  @override
  Future<LocationPermission> checkLocationPermission() async {
    checkCalls++;
    return checkResult;
  }

  @override
  Future<LocationPermission> requestLocationPermission() async {
    requestCalls++;
    checkResult = requestResult;
    return requestResult;
  }

  @override
  Future<LocationFix?> lastKnownLocation() async => lastKnown;

  @override
  Future<LocationFix> requestLocation({Duration timeout = const Duration(seconds: 20)}) async {
    locationRequests++;
    final LocationFix? fix = fresh;
    if (fix == null) {
      throw const QiblaException('location_unavailable', 'مقدرناش نحدد موقعك دلوقتي.');
    }
    return fix;
  }

  @override
  Future<bool> hasCompass() async => hasCompassSensor;

  @override
  Stream<CompassReading> compassReadings() => compassController.stream;

  @override
  Future<void> openAppSettings() async => appSettingsCalls++;

  @override
  Future<void> openLocationSettings() async => locationSettingsCalls++;

  void emitHeading(double heading, {CompassAccuracy accuracy = CompassAccuracy.high}) {
    compassController.add(CompassReading(headingDegrees: heading, accuracy: accuracy));
  }
}

LocationFix fixAt(double lat, double lon, {Duration age = Duration.zero, DateTime? at}) =>
    LocationFix(
      latitude: lat,
      longitude: lon,
      accuracyMeters: 8,
      timestamp: at ?? DateTime.now().subtract(age),
    );

/// القيم المرجعية من خدمة Aladhan (api.aladhan.com/v1/qibla/{lat}/{lon})،
/// اتقرأت في ٢٢ ديسمبر ٢٠٢٦ لكل مدينة بنفس إحداثياتها اللي تحت.
const List<({String city, double lat, double lon, double expected})> kQiblaReferences =
    <({String city, double lat, double lon, double expected})>[
  (city: 'القاهرة', lat: 30.0444, lon: 31.2357, expected: 136.13734265497988),
  (city: 'الإسكندرية', lat: 31.2001, lon: 29.9187, expected: 135.436957441117),
  (city: 'لندن', lat: 51.5074, lon: -0.1278, expected: 118.98724251452296),
  (city: 'نيويورك', lat: 40.7128, lon: -74.0060, expected: 58.481712034206865),
  (city: 'جاكرتا', lat: -6.2088, lon: 106.8456, expected: 295.15174505875416),
  (city: 'إسطنبول', lat: 41.0082, lon: 28.9784, expected: 151.6206517614259),
  (city: 'كوالالمبور', lat: 3.1390, lon: 101.6869, expected: 292.5377222881698),
  (city: 'كراتشي', lat: 24.8607, lon: 67.0011, expected: 267.7410512940412),
  (city: 'سيدني', lat: -33.8688, lon: 151.2093, expected: 277.499589412883),
  (city: 'كيب تاون', lat: -33.9249, lon: 18.4241, expected: 23.35250070951438),
];

Future<void> pumpScreen(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildRedaTheme(),
      builder: (BuildContext context, Widget? widget) => Directionality(
        textDirection: TextDirection.rtl,
        child: widget ?? const SizedBox.shrink(),
      ),
      home: child,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// بتعمل emit لنفس القراءة كام مرة لحد ما التنعيم يستقر على الرقم ده.
Future<void> settleHeading(
  FakeQiblaPlatform platform,
  double heading, {
  CompassAccuracy accuracy = CompassAccuracy.high,
  int times = 14,
}) async {
  for (int i = 0; i < times; i++) {
    platform.emitHeading(heading, accuracy: accuracy);
    await Future<void>.delayed(Duration.zero);
  }
}

/// نفس [settleHeading] بس للاختبارات اللي بترسم واجهة: البمب هو اللي
/// بيخلّي القراءة توصل للشاشة.
Future<void> settleHeadingOnScreen(
  WidgetTester tester,
  FakeQiblaPlatform platform,
  double heading, {
  CompassAccuracy accuracy = CompassAccuracy.high,
  int times = 14,
}) async {
  for (int i = 0; i < times; i++) {
    platform.emitHeading(heading, accuracy: accuracy);
    await tester.pump();
  }
}

/// اتجاه القبلة من القاهرة، نفس الرقم المرجعي اللي فوق.
const double kCairoBearing = 136.13734265497988;

void main() {
  group('حساب اتجاه القبلة', () {
    test('كل مدينة بتطلع زي القيمة المرجعية بفرق أقل من ٠٫٠١ درجة', () {
      for (final ({String city, double lat, double lon, double expected}) ref
          in kQiblaReferences) {
        final double actual = qiblaBearing(latitude: ref.lat, longitude: ref.lon);
        final double diff = shortestTurn(from: ref.expected, to: actual).abs();
        expect(
          diff,
          lessThan(0.01),
          reason: '${ref.city}: متوقع ${ref.expected} وطلع $actual',
        );
      }
    });

    test('الزاوية دايمًا بين ٠ و٣٦٠', () {
      for (final ({String city, double lat, double lon, double expected}) ref
          in kQiblaReferences) {
        final double bearing = qiblaBearing(latitude: ref.lat, longitude: ref.lon);
        expect(bearing, greaterThanOrEqualTo(0));
        expect(bearing, lessThan(360));
      }
    });

    test('القاهرة جنوب شرق الكعبة، ولندن شمال غربها', () {
      expect(compassLabel(qiblaBearing(latitude: 30.0444, longitude: 31.2357)), 'جنوب شرق');
      expect(compassLabel(qiblaBearing(latitude: 51.5074, longitude: -0.1278)), 'جنوب شرق');
      expect(qiblaBearing(latitude: 51.5074, longitude: -0.1278), lessThan(180));
      expect(qiblaBearing(latitude: 40.7128, longitude: -74.0060), lessThan(90));
    });

    test('عند الكعبة نفسها المسافة صفر', () {
      expect(distanceToKaabaKm(latitude: kKaabaLatitude, longitude: kKaabaLongitude), lessThan(0.001));
    });

    test('المسافة من القاهرة للكعبة في حدود المعقول', () {
      final double km = distanceToKaabaKm(latitude: 30.0444, longitude: 31.2357);
      expect(km, greaterThan(1150));
      expect(km, lessThan(1350));
    });

    test('تطبيع الزوايا', () {
      expect(normalizeDegrees(-10), 350);
      expect(normalizeDegrees(370), 10);
      expect(normalizeDegrees(360), 0);
      expect(normalizeDegrees(-370), 350);
    });

    test('السهم بيلف مع الموبايل', () {
      expect(needleDegrees(bearing: 136, heading: 0), 136);
      expect(needleDegrees(bearing: 136, heading: 90), 46);
      expect(needleDegrees(bearing: 136, heading: 200), 296);
      expect(dialDegrees(90), 270);
      expect(shortestTurn(from: 350, to: 10), 20);
      expect(shortestTurn(from: 10, to: 350), -20);
    });

    test('النصوص العربية', () {
      expect(bearingLabel(136.4), '١٣٦°');
      expect(bearingLabel(0), '٠°');
      expect(distanceLabel(1234.6), '١٢٣٥ كم');
      expect(compassLabel(0), 'شمال');
      expect(compassLabel(45), 'شمال شرق');
      expect(compassLabel(136), 'جنوب شرق');
      expect(compassLabel(315), 'شمال غرب');
    });

    test('العلامة العشرية عربية مش لاتينية', () {
      expect(arabicDecimalPoint('30.0444'), '30\u066B0444');
      expect(arabicDecimalPoint('30.0444').contains('.'), isFalse);
      expect(arabicDecimalPoint('31.2357'), contains('\u066B'));
    });
  });

  group('القبلة بالظبط: تنعيم ومحاذاة', () {
    test('التنعيم بيمشي على أقصر قوس ومابيقفزش عند ٠/٣٦٠', () {
      expect(smoothHeading(previous: null, next: 90), 90);
      // من ٣٥٩ لـ ١: الفرق درجتين، مش ٣٥٨.
      expect(smoothHeading(previous: 359, next: 1, factor: 0.5), closeTo(0, 0.001));
      expect(smoothHeading(previous: 10, next: 50, factor: 0.25), closeTo(20, 0.001));
      // معامل غير معقول مابيكسرش الحساب.
      expect(smoothHeading(previous: 10, next: 50, factor: 4), closeTo(50, 0.001));
      expect(smoothHeading(previous: 10, next: 50, factor: -1), closeTo(10, 0.001));
    });

    test('المحاذاة بهامش ٣ درجات', () {
      expect(isQiblaAligned(0), isTrue);
      expect(isQiblaAligned(2.9), isTrue);
      expect(isQiblaAligned(-2.9), isTrue);
      expect(isQiblaAligned(3.1), isFalse);
      expect(isQiblaAligned(-3.1), isFalse);
      // ٣٥٧ يعني ٣ درجات شمال، فبتتحسب محاذاة.
      expect(isQiblaAligned(357), isTrue);
      expect(isQiblaAligned(180), isFalse);
    });

    test('زاوية اللف بتتقرب لأقرب ٥ درجات وبتقول الناحية', () {
      expect(turnDegrees(47), 45);
      expect(turnDegrees(-47), -45);
      expect(turnDegrees(2), 0);
      expect(turnDegrees(178), 180);
      expect(turnDegrees(-178), -180);
      expect(turnDegrees(358), 0);
    });
  });

  group('عقل شاشة القبلة', () {
    setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

    test('منبه الموقع للصلاة يستخدم مسار Qibla نفسه ويحفظ آخر الإحداثيات', () async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        fresh: fixAt(51.5074, -0.1278),
      );
      final QiblaController controller = QiblaController(platform: platform);
      final LocationFix fix = await controller.requestCurrentLocation();

      expect(platform.checkCalls, 1);
      expect(platform.requestCalls, 1);
      expect(fix.latitude, closeTo(51.5074, 0.0001));
      expect(fix.longitude, closeTo(-0.1278, 0.0001));
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getDouble('qibla.latitude'), closeTo(51.5074, 0.0001));
      expect(prefs.getDouble('qibla.longitude'), closeTo(-0.1278, 0.0001));
      controller.dispose();
    });

    test('الموقع بيتطلب وقت فتح الشاشة، مش قبل كده', () async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        lastKnown: fixAt(30.0444, 31.2357),
      );
      final QiblaController controller = QiblaController(platform: platform);
      expect(platform.requestCalls, 0);

      await controller.start();

      expect(platform.requestCalls, 1);
      expect(controller.phase, QiblaPhase.ready);
      expect(controller.bearing, closeTo(136.1373, 0.01));
      controller.dispose();
    });

    test('الرفض من غير موقع محفوظ: رسالة واضحة من غير قبلة', () async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        requestResult: LocationPermission.denied,
      );
      final QiblaController controller = QiblaController(platform: platform);
      await controller.start();

      expect(controller.phase, QiblaPhase.permissionDenied);
      expect(controller.bearing, isNull);
      expect(controller.message, isNotNull);
      controller.dispose();
    });

    test('الرفض النهائي بيقول للمستخدم يفتح الإعدادات', () async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        requestResult: LocationPermission.deniedForever,
      );
      final QiblaController controller = QiblaController(platform: platform);
      await controller.start();

      expect(controller.phase, QiblaPhase.permissionDeniedForever);
      await controller.openAppSettings();
      expect(platform.appSettingsCalls, 1);
      controller.dispose();
    });

    test('بعد الرفض، القبلة بتفضل شغالة من موقع محفوظ', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'qibla.latitude': 30.0444,
        'qibla.longitude': 31.2357,
      });
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        requestResult: LocationPermission.denied,
      );
      final QiblaController controller = QiblaController(platform: platform);
      await controller.start();

      expect(controller.phase, QiblaPhase.ready);
      expect(controller.notice, QiblaNotice.permissionDenied);
      expect(controller.bearing, closeTo(136.1373, 0.01));
      controller.dispose();
    });

    test('الموقع المحفوظ بيتكتب بعد أول قراءة ناجحة', () async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        lastKnown: fixAt(30.0444, 31.2357),
      );
      final QiblaController controller = QiblaController(platform: platform);
      await controller.start();
      final SharedPreferences prefs = await SharedPreferences.getInstance();

      expect(prefs.getDouble('qibla.latitude'), closeTo(30.0444, 0.0001));
      expect(prefs.getDouble('qibla.longitude'), closeTo(31.2357, 0.0001));
      controller.dispose();
    });

    test('مفيش بوصلة: مفيش سهم، والقبلة لسه محسوبة', () async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        lastKnown: fixAt(30.0444, 31.2357),
        hasCompassSensor: false,
      );
      final QiblaController controller = QiblaController(platform: platform);
      await controller.start();

      expect(controller.compassAvailable, isFalse);
      expect(controller.showsNeedle, isFalse);
      expect(controller.compassProblem, isNotNull);
      expect(controller.bearing, closeTo(136.1373, 0.01));
      controller.dispose();
    });

    test('البوصلة بتحدّث السهم مع حركة الموبايل', () async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        lastKnown: fixAt(30.0444, 31.2357),
      );
      final QiblaController controller = QiblaController(platform: platform);
      await controller.start();

      platform.emitHeading(90);
      await Future<void>.delayed(Duration.zero);

      expect(controller.hasHeading, isTrue);
      expect(controller.showsNeedle, isTrue);
      expect(controller.needleAngle, closeTo(46.1373, 0.01));
      controller.dispose();
    });

    test('قراءة ضعيفة معناها إن البوصلة محتاجة معايرة', () async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        lastKnown: fixAt(30.0444, 31.2357),
      );
      final QiblaController controller = QiblaController(platform: platform);
      await controller.start();
      platform.emitHeading(10, accuracy: CompassAccuracy.unreliable);
      await Future<void>.delayed(Duration.zero);

      expect(controller.needsCalibration, isTrue);
      controller.dispose();
    });

    test('الصلاحية موجودة بس مفيش قراءة موقع: حالة واضحة', () async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform();
      final QiblaController controller = QiblaController(platform: platform);
      await controller.start();

      expect(controller.phase, QiblaPhase.locationUnavailable);
      expect(controller.bearing, isNull);
      controller.dispose();
    });

    test('اتجاه الموبايل بيتنعّم، فالسهم مابيترعشش مع كل قراءة', () async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        lastKnown: fixAt(30.0444, 31.2357),
      );
      final QiblaController controller = QiblaController(platform: platform);
      await controller.start();

      platform.emitHeading(90);
      await Future<void>.delayed(Duration.zero);
      expect(controller.needleAngle, closeTo(kCairoBearing - 90, 0.01));

      // قراءة جديدة بفرق ٤٠ درجة: السهم بيمشي ربع المسافة بس، مش كلها.
      platform.emitHeading(130);
      await Future<void>.delayed(Duration.zero);
      expect(controller.smoothedHeading, closeTo(100, 0.001));
      expect(controller.needleAngle, closeTo(kCairoBearing - 100, 0.01));
      controller.dispose();
    });

    test('لما الموبايل يتجه على القبلة، الكنترولر بيقول كده', () async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        lastKnown: fixAt(30.0444, 31.2357),
      );
      final QiblaController controller = QiblaController(platform: platform);
      await controller.start();

      await settleHeading(platform, kCairoBearing);
      expect(controller.directionTrusted, isTrue);
      expect(controller.isAligned, isTrue);

      // ٤ درجات بعيد: لسه جوه هامش الخروج (٦ درجات)، فالحالة مابتترفرفش.
      await settleHeading(platform, kCairoBearing - 4);
      expect(controller.isAligned, isTrue);

      // ٨ درجات بعيد: خرجنا من الهامش.
      await settleHeading(platform, kCairoBearing - 8);
      expect(controller.isAligned, isFalse);

      // ورجوع لجوه هامش الدخول (٣ درجات).
      await settleHeading(platform, kCairoBearing - 2);
      expect(controller.isAligned, isTrue);
      controller.dispose();
    });

    test('قراءة ضعيفة أو مش موثوقة: مفيش ادّعاء إننا متجهين على القبلة', () async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        lastKnown: fixAt(30.0444, 31.2357),
      );
      final QiblaController controller = QiblaController(platform: platform);
      await controller.start();

      await settleHeading(platform, kCairoBearing, accuracy: CompassAccuracy.unreliable);
      expect(controller.directionTrusted, isFalse);
      expect(controller.isAligned, isFalse);
      // الزاوية نفسها لسه محسوبة: دي مش متوقفة على البوصلة.
      expect(controller.bearing, closeTo(kCairoBearing, 0.01));

      await settleHeading(platform, kCairoBearing, accuracy: CompassAccuracy.low);
      expect(controller.directionTrusted, isFalse);
      expect(controller.isAligned, isFalse);
      controller.dispose();
    });

    test('«حدّث موقعي» بيجيب قراءة جديدة ويغيّر القبلة مع المكان الجديد', () async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        lastKnown: fixAt(30.0444, 31.2357),
      );
      final QiblaController controller = QiblaController(platform: platform);
      await controller.start();
      expect(controller.bearing, closeTo(kCairoBearing, 0.01));
      expect(platform.locationRequests, 0);

      // المستخدم سافر: آخر قراءة معروفة بقت لندن.
      platform.lastKnown = fixAt(51.5074, -0.1278);
      platform.fresh = fixAt(51.5074, -0.1278);
      await controller.refreshLocation();

      expect(platform.locationRequests, 1);
      expect(controller.bearing, closeTo(118.98724251452296, 0.01));
      expect(controller.distanceKm, greaterThan(3000));
      controller.dispose();
    });

    test('لما الموقع يبقى قديم، الرجوع للشاشة بيحدّثه لوحده', () async {
      final DateTime start = DateTime(2026, 12, 23, 0, 0);
      DateTime now = start;
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        lastKnown: fixAt(30.0444, 31.2357, at: start),
      );
      final QiblaController controller = QiblaController(
        platform: platform,
        clock: () => now,
      );
      await controller.start();
      expect(controller.locationIsStale, isFalse);
      expect(platform.locationRequests, 0);

      now = start.add(const Duration(minutes: 11));
      expect(controller.locationIsStale, isTrue);

      platform.fresh = fixAt(30.05, 31.24);
      await controller.refreshIfStale();
      expect(platform.locationRequests, 1);
      controller.dispose();
    });

    test('طلب قراءة جديد فشل: بيفضل على آخر قراءة معروفة مع تنبيه', () async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        lastKnown: fixAt(30.0444, 31.2357),
      );
      final QiblaController controller = QiblaController(platform: platform);
      await controller.start();

      await controller.refreshLocation();

      expect(platform.locationRequests, 1);
      expect(controller.phase, QiblaPhase.ready);
      expect(controller.notice, QiblaNotice.locationUnavailable);
      expect(controller.bearing, closeTo(kCairoBearing, 0.01));
      controller.dispose();
    });
  });

  group('شاشة القبلة', () {
    setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

    testWidgets('بتعرض القبلة الحقيقية والسهم لما كل حاجة متاحة', (WidgetTester tester) async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        lastKnown: fixAt(30.0444, 31.2357),
      );
      await pumpScreen(tester, QiblaScreen(platform: platform));
      platform.emitHeading(0);
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.textContaining('القبلة ١٣٦°'), findsWidgets);
      expect(find.textContaining('المسافة للكعبة'), findsOneWidget);
      expect(find.textContaining('البوصلة شغالة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('لما الصلاحية مرفوضة، بتقول كده من غير ما تدّعي قبلة', (
      WidgetTester tester,
    ) async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        requestResult: LocationPermission.denied,
      );
      await pumpScreen(tester, QiblaScreen(platform: platform));

      expect(find.text('صلاحية الموقع مرفوضة'), findsOneWidget);
      expect(find.text('مفيش قبلة'), findsOneWidget);
      expect(find.textContaining('القبلة ١٣٦°'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('لما مفيش بوصلة، بتشرح كده وبتعرض الزاوية بس', (WidgetTester tester) async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        lastKnown: fixAt(30.0444, 31.2357),
        hasCompassSensor: false,
      );
      await pumpScreen(tester, QiblaScreen(platform: platform));

      expect(find.text('مفيش بوصلة في الموبايل ده'), findsOneWidget);
      expect(find.textContaining('القبلة ١٣٦°'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('لما الموبايل يتجه على القبلة، الشاشة بتقول كده بوضوح', (
      WidgetTester tester,
    ) async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        lastKnown: fixAt(30.0444, 31.2357),
      );
      await pumpScreen(tester, QiblaScreen(platform: platform));
      await settleHeadingOnScreen(tester, platform, kCairoBearing);

      expect(find.text('أنت متجه على القبلة'), findsOneWidget);
      expect(find.text('الاتجاه تقديري دلوقتي'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('لما الموبايل بعيد عن القبلة، بتقول يلف كام درجة وناحية إيه', (
      WidgetTester tester,
    ) async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        lastKnown: fixAt(30.0444, 31.2357),
      );
      await pumpScreen(tester, QiblaScreen(platform: platform));

      platform.emitHeading(90);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('لف الموبايل ٤٥° ناحية اليمين'), findsOneWidget);

      // الموبايل لف الناحية التانية: القبلة على الشمال منه.
      await settleHeadingOnScreen(tester, platform, kCairoBearing + 50);
      expect(find.text('لف الموبايل ٥٠° ناحية اليسار'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('قراءة مش موثوقة: الشاشة بتقول إن الاتجاه تقديري ومابتأكدش حاجة', (
      WidgetTester tester,
    ) async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        lastKnown: fixAt(30.0444, 31.2357),
      );
      await pumpScreen(tester, QiblaScreen(platform: platform));
      await settleHeadingOnScreen(tester, platform, kCairoBearing,
          accuracy: CompassAccuracy.unreliable);

      expect(find.text('الاتجاه تقديري دلوقتي'), findsOneWidget);
      expect(find.text('قراءة البوصلة مش موثوقة'), findsOneWidget);
      expect(find.text('أنت متجه على القبلة'), findsNothing);
      // الرقم نفسه لسه معروض: هو محسوب من الموقع ومش متأثر بالحساس.
      expect(find.textContaining('القبلة ١٣٦°'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('زرار «حدّث موقعي» بيجيب قراءة جديدة ويحدّث القبلة', (WidgetTester tester) async {
      final FakeQiblaPlatform platform = FakeQiblaPlatform(
        lastKnown: fixAt(30.0444, 31.2357),
      );
      await pumpScreen(tester, QiblaScreen(platform: platform));
      platform.emitHeading(0);
      await tester.pump(const Duration(milliseconds: 50));

      final Finder button = find.text('حدّث موقعي');
      await tester.scrollUntilVisible(button, 200, scrollable: find.byType(Scrollable).first);
      expect(button, findsOneWidget);

      platform.lastKnown = fixAt(51.5074, -0.1278);
      platform.fresh = fixAt(51.5074, -0.1278);
      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(platform.locationRequests, 1);
      expect(find.textContaining('القبلة ١١٩°'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
