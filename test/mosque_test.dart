import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reda/app/theme/reda_theme.dart';
import 'package:reda/features/location/location_gate.dart';
import 'package:reda/features/mosques/mosque_controller.dart';
import 'package:reda/features/mosques/mosque_geo.dart';
import 'package:reda/features/mosques/mosque_models.dart';
import 'package:reda/features/mosques/mosque_platform.dart';
import 'package:reda/features/mosques/mosque_screen.dart';
import 'package:reda/features/mosques/mosque_service.dart';
import 'package:reda/features/qibla/qibla_platform.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// طبقة جهاز وهمية للموقع: نفس الواجهة اللي شاشة القبلة بتستخدمها.
class FakeLocationPlatform implements QiblaPlatform {
  FakeLocationPlatform({
    this.checkResult = LocationPermission.denied,
    this.requestResult = LocationPermission.granted,
    this.lastKnown,
  });

  LocationPermission checkResult;
  LocationPermission requestResult;
  LocationFix? lastKnown;

  int requestCalls = 0;
  int checkCalls = 0;
  int appSettingsCalls = 0;
  int locationSettingsCalls = 0;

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
    final LocationFix? fix = lastKnown;
    if (fix == null) {
      throw const QiblaException('location_unavailable', 'مقدرناش نحدد موقعك دلوقتي.');
    }
    return fix;
  }

  @override
  Future<bool> hasCompass() async => false;

  @override
  Stream<CompassReading> compassReadings() => const Stream<CompassReading>.empty();

  @override
  Future<void> openAppSettings() async => appSettingsCalls++;

  @override
  Future<void> openLocationSettings() async => locationSettingsCalls++;
}

class FakeMapsPlatform implements MapsPlatform {
  int calls = 0;
  double? latitude;
  double? longitude;
  String? label;
  bool result = true;

  @override
  Future<bool> openPlace({
    required double latitude,
    required double longitude,
    required String label,
  }) async {
    calls++;
    this.latitude = latitude;
    this.longitude = longitude;
    this.label = label;
    return result;
  }
}

LocationFix fixAt(double lat, double lon, {Duration age = Duration.zero}) => LocationFix(
      latitude: lat,
      longitude: lon,
      accuracyMeters: 8,
      timestamp: DateTime.now().subtract(age),
    );

Map<String, Object?> node(int id, double lat, double lon, [Map<String, String>? tags]) =>
    <String, Object?>{'type': 'node', 'id': id, 'lat': lat, 'lon': lon, 'tags': tags};

Map<String, Object?> way(int id, double lat, double lon, [Map<String, String>? tags]) =>
    <String, Object?>{
      'type': 'way',
      'id': id,
      'center': <String, Object?>{'lat': lat, 'lon': lon},
      'tags': tags,
    };

String overpassBody({
  List<Map<String, Object?>> elements = const <Map<String, Object?>>[],
  String? remark,
}) =>
    jsonEncode(<String, Object?>{
      'version': 0.6,
      'osm3s': <String, Object?>{
        'timestamp_osm_base': '2026-12-21T21:22:51Z',
        'copyright': 'The data included in this document is from www.openstreetmap.org.',
      },
      if (remark != null) 'remark': remark,
      'elements': elements,
    });

const double kCairoLat = 30.0444;
const double kCairoLon = 31.2357;

List<Map<String, Object?>> kCairoElements = <Map<String, Object?>>[
  node(1, 30.0544, 31.2357, <String, String>{'name': 'مسجد النور'}),
  way(2, 30.0344, 31.2357, <String, String>{'name:ar': 'جامع الأزهر'}),
  node(3, 30.0444, 31.2457, null),
  <String, Object?>{'type': 'node', 'id': 4},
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
  await tester.pump(const Duration(milliseconds: 60));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('قراءة رد OpenStreetMap', () {
    test('بيقرا العُقد والمسارات، وبيسيب المسجد من غير اسم من غير اسم', () {
      final OverpassResponse parsed = MosqueService.parse(overpassBody(elements: kCairoElements));
      final List<Mosque> mosques = parsed.mosques;

      expect(mosques.length, 3, reason: 'العنصر اللي ملهوش إحداثيات لازم يتخطى');
      expect(mosques[0].name, 'مسجد النور');
      expect(mosques[1].name, 'جامع الأزهر', reason: 'الاسم العربي بياخد الأولوية');
      expect(mosques[2].name, isNull);
      expect(mosques[2].displayName, 'مسجد من غير اسم مسجل على الخريطة');
      expect(mosques[0].id, 'node/1');
      expect(mosques[1].id, 'way/2');
    });

    test('تاريخ بيانات الخريطة بيتقرا من الرد', () {
      final OverpassResponse parsed = MosqueService.parse(overpassBody(elements: kCairoElements));
      expect(parsed.dataTimestamp, isNotNull);
    });

    test('رد فيه remark معناه فشل الاستعلام، مش «مفيش مساجد»', () {
      expect(
        () => MosqueService.parse(overpassBody(remark: 'runtime error: Query timed out')),
        throwsA(isA<MosqueException>()),
      );
    });

    test('رد مش JSON بيتقال عليه إنه غير متوقع', () {
      expect(
        () => MosqueService.parse('<html>504</html>'),
        throwsA(isA<MosqueException>()),
      );
    });
  });

  group('ترتيب المساجد ومسافاتها', () {
    test('المسافة والاتجاه محسوبين صح لنقطة شمال وجنوب وشرق', () {
      final List<MosqueHit> hits = MosqueService.rank(
        mosques: <Mosque>[
          const Mosque(id: 'node/1', name: 'شمال', latitude: 30.0544, longitude: 31.2357),
          const Mosque(id: 'node/2', name: 'شرق', latitude: 30.0444, longitude: 31.2457),
          const Mosque(id: 'node/3', name: 'جنوب', latitude: 30.0344, longitude: 31.2357),
        ],
        latitude: kCairoLat,
        longitude: kCairoLon,
      );

      expect(hits.length, 3);
      final MosqueHit north = hits.firstWhere((MosqueHit h) => h.mosque.name == 'شمال');
      final MosqueHit east = hits.firstWhere((MosqueHit h) => h.mosque.name == 'شرق');
      final MosqueHit south = hits.firstWhere((MosqueHit h) => h.mosque.name == 'جنوب');

      expect(north.distanceKm, closeTo(1.112, 0.01));
      expect(north.bearing, closeTo(0, 0.5));
      expect(east.bearing, closeTo(90, 0.5));
      expect(south.bearing, closeTo(180, 0.5));
      expect(east.distanceKm, lessThan(north.distanceKm));
      expect(hits.first.distanceKm, lessThanOrEqualTo(hits.last.distanceKm));
    });

    test('المسافات بأرقام عربية، ومعاها وحدة صحيحة', () {
      expect(mosqueDistanceLabel(0.42), '٤٢٠ م');
      expect(mosqueDistanceLabel(1.24), '١٫٢ كم');
      expect(mosqueDistanceLabel(13.4), '١٣ كم');
      expect(mosqueDistanceLabel(0.004), '١٠ م');
    });

    test('المسجد البعيد عن نصف قطر البحث بيتشال', () {
      final List<MosqueHit> hits = MosqueService.rank(
        mosques: <Mosque>[
          const Mosque(id: 'node/1', name: 'قريب', latitude: 30.05, longitude: 31.2357),
          const Mosque(id: 'node/2', name: 'بعيد', latitude: 30.30, longitude: 31.2357),
        ],
        latitude: kCairoLat,
        longitude: kCairoLon,
      );
      expect(hits.map((MosqueHit h) => h.mosque.name), <String>['قريب']);
    });
  });

  group('اختيار خادم Overpass', () {
    test('القاهرة وأفريقيا على الخادم الأفريقي، وتركيا وأوروبا على الأوروبي', () {
      expect(overpassRegion(latitude: kCairoLat, longitude: kCairoLon), 'af');
      expect(overpassRegion(latitude: 6.5, longitude: 3.4), 'af');
      expect(overpassRegion(latitude: 41.0082, longitude: 28.9784), 'eu');
      expect(overpassRegion(latitude: 51.5074, longitude: -0.1278), 'eu');
      expect(overpassRegion(latitude: 24.7136, longitude: 46.6753), 'as');
      expect(overpassRegion(latitude: -6.2088, longitude: 106.8456), 'as');
      expect(overpassRegion(latitude: 40.7128, longitude: -74.0060), 'na');
      expect(overpassRegion(latitude: -23.5505, longitude: -46.6333), 'sa');
      expect(overpassRegion(latitude: -33.8688, longitude: 151.2093), 'oc');
    });

    test('الاستعلام بيطلب المساجد بس، حوالين النقطة، وبمسافة بالمتر', () {
      final String query = MosqueService.buildQuery(
        latitude: kCairoLat,
        longitude: kCairoLon,
      );
      expect(query, contains('["amenity"="place_of_worship"]'));
      expect(query, contains('["religion"="muslim"]'));
      expect(query, contains('around:2000,30.044400,31.235700'));
      expect(query, contains('out center tags;'));
    });
  });

  group('خدمة المساجد والنسخة المحفوظة', () {
    late int requests;
    late List<String?> userAgents;

    MosqueService serviceWith(String body) {
      return MosqueService(
        client: MockClient((http.Request request) async {
          requests++;
          userAgents.add(request.headers['User-Agent']);
          return http.Response.bytes(utf8.encode(body), 200);
        }),
        endpoints: const <MosqueEndpoint>[
          MosqueEndpoint(url: 'https://maps.example.test/interpreter', global: true),
        ],
      );
    }

    setUp(() {
      requests = 0;
      userAgents = <String?>[];
    });

    test('أول فتح بيسأل الخادم، والتاني بياخد من النسخة المحفوظة', () async {
      final MosqueService service = serviceWith(overpassBody(elements: kCairoElements));

      final MosqueSearch first =
          await service.search(latitude: kCairoLat, longitude: kCairoLon);
      expect(first.hits.length, 3);
      expect(first.fromCache, isFalse);
      expect(requests, 1);
      expect(userAgents.single, MosqueService.userAgent);

      final MosqueSearch second =
          await service.search(latitude: kCairoLat, longitude: kCairoLon);
      expect(second.fromCache, isTrue);
      expect(second.hits.length, 3);
      expect(requests, 1, reason: 'فتح الشاشة تاني مش المفروض يضرب الخادم');
    });

    test('التحديث اليدوي بيسأل الخادم تاني', () async {
      final MosqueService service = serviceWith(overpassBody(elements: kCairoElements));
      await service.search(latitude: kCairoLat, longitude: kCairoLon);
      await service.search(latitude: kCairoLat, longitude: kCairoLon, forceRefresh: true);
      expect(requests, 2);
    });

    test('من غير نت ومعانا نسخة محفوظة: بنعرضها ونقول إنها محفوظة', () async {
      final MosqueService online = serviceWith(overpassBody(elements: kCairoElements));
      await online.search(latitude: kCairoLat, longitude: kCairoLon);

      final MosqueService offline = MosqueService(
        client: MockClient((http.Request request) async {
          throw http.ClientException('no network');
        }),
        endpoints: const <MosqueEndpoint>[
          MosqueEndpoint(url: 'https://maps.example.test/interpreter', global: true),
        ],
      );
      final MosqueSearch search =
          await offline.search(latitude: kCairoLat, longitude: kCairoLon, forceRefresh: true);

      expect(search.fromCache, isTrue);
      expect(search.hits.length, 3);
      expect(search.problem, 'مفيش اتصال بالإنترنت.');
    });

    test('من غير نت ومن غير نسخة محفوظة: خطأ واضح، مش نتيجة فاضية', () async {
      final MosqueService offline = MosqueService(
        client: MockClient((http.Request request) async {
          throw http.ClientException('no network');
        }),
        endpoints: const <MosqueEndpoint>[
          MosqueEndpoint(url: 'https://maps.example.test/interpreter', global: true),
        ],
      );
      await expectLater(
        offline.search(latitude: kCairoLat, longitude: kCairoLon),
        throwsA(isA<MosqueException>().having((MosqueException e) => e.code, 'code', 'offline')),
      );
    });

    test('الخادم المشغول (٤٢٩) بيتقال عليه مشغول', () async {
      final MosqueService busy = MosqueService(
        client: MockClient((http.Request request) async => http.Response('', 429)),
        endpoints: const <MosqueEndpoint>[
          MosqueEndpoint(url: 'https://maps.example.test/interpreter', global: true),
        ],
      );
      await expectLater(
        busy.search(latitude: kCairoLat, longitude: kCairoLon),
        throwsA(isA<MosqueException>()
            .having((MosqueException e) => e.code, 'code', 'rate_limited')),
      );
    });

    test('نتيجة فاضية من الخادم معناها «مفيش مساجد» ومش خطأ', () async {
      final MosqueService empty = serviceWith(overpassBody());
      final MosqueSearch search =
          await empty.search(latitude: kCairoLat, longitude: kCairoLon);
      expect(search.hits, isEmpty);
      expect(search.fromCache, isFalse);
    });

    test('الخادم الإقليمي الفاضي بيتأكد من الخادم العالمي قبل «مفيش مساجد»', () async {
      int calls = 0;
      final MosqueService service = MosqueService(
        client: MockClient((http.Request request) async {
          calls++;
          final bool regional = request.url.host.contains('dresel');
          return http.Response.bytes(
            utf8.encode(regional ? overpassBody() : overpassBody(elements: kCairoElements)),
            200,
          );
        }),
        endpoints: const <MosqueEndpoint>[
          MosqueEndpoint(url: 'https://ovp.dresel.systems/api-af/interpreter', global: false),
          MosqueEndpoint(url: 'https://maps.example.test/interpreter', global: true),
        ],
      );

      final MosqueSearch search =
          await service.search(latitude: kCairoLat, longitude: kCairoLon);
      expect(calls, 2);
      expect(search.hits.length, 3);
    });
  });

  group('شاشة المساجد', () {
    MosqueController controllerWith({
      required FakeLocationPlatform location,
      MosqueService? service,
      FakeMapsPlatform? maps,
    }) {
      return MosqueController(
        location: LocationGate(platform: location),
        service: service ??
            MosqueService(
              client: MockClient((http.Request request) async =>
                  http.Response.bytes(utf8.encode(overpassBody(elements: kCairoElements)), 200)),
              endpoints: const <MosqueEndpoint>[
                MosqueEndpoint(url: 'https://maps.example.test/interpreter', global: true),
              ],
            ),
        maps: maps ?? FakeMapsPlatform(),
      );
    }

    testWidgets('لما الصلاحية مرفوضة بتقول كده، ومبتسألش أي خادم', (WidgetTester tester) async {
      int requests = 0;
      final FakeLocationPlatform location = FakeLocationPlatform(
        requestResult: LocationPermission.denied,
      );
      final MosqueService service = MosqueService(
        client: MockClient((http.Request request) async {
          requests++;
          return http.Response.bytes(utf8.encode(overpassBody()), 200);
        }),
        endpoints: const <MosqueEndpoint>[
          MosqueEndpoint(url: 'https://maps.example.test/interpreter', global: true),
        ],
      );

      await pumpScreen(
        tester,
        MosqueScreen(controller: controllerWith(location: location, service: service)),
      );

      expect(find.text('صلاحية الموقع مرفوضة'), findsOneWidget);
      expect(requests, 0, reason: 'من غير موقع مفيش أي طلب شبكة');
      expect(location.requestCalls, 1, reason: 'الصلاحية بتتطلب وقت فتح الشاشة');
      expect(tester.takeException(), isNull);
    });

    testWidgets('لما فيه موقع ونتايج، بتعرض الاسم والمسافة والاتجاه', (
      WidgetTester tester,
    ) async {
      final FakeLocationPlatform location = FakeLocationPlatform(lastKnown: fixAt(kCairoLat, kCairoLon));
      await pumpScreen(tester, MosqueScreen(controller: controllerWith(location: location)));

      expect(find.text('مسجد النور'), findsOneWidget);
      expect(find.text('جامع الأزهر'), findsOneWidget);
      expect(find.text('مسجد من غير اسم مسجل على الخريطة'), findsOneWidget);
      expect(find.textContaining('١٫١ كم'), findsWidgets);
      expect(find.textContaining('شمال'), findsWidgets);
      expect(find.textContaining('OpenStreetMap'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('الضغط على مسجد بيفتحه في تطبيق خرائط بالإحداثيات الصح', (
      WidgetTester tester,
    ) async {
      final FakeLocationPlatform location = FakeLocationPlatform(lastKnown: fixAt(kCairoLat, kCairoLon));
      final FakeMapsPlatform maps = FakeMapsPlatform();
      await pumpScreen(
        tester,
        MosqueScreen(controller: controllerWith(location: location, maps: maps)),
      );

      await tester.tap(find.text('مسجد النور'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(maps.calls, 1);
      expect(maps.latitude, closeTo(30.0544, 0.0001));
      expect(maps.longitude, closeTo(31.2357, 0.0001));
      expect(maps.label, 'مسجد النور');
    });

    testWidgets('لما مفيش مساجد مسجلة، بتقول كده بصراحة', (WidgetTester tester) async {
      final FakeLocationPlatform location = FakeLocationPlatform(lastKnown: fixAt(kCairoLat, kCairoLon));
      final MosqueService service = MosqueService(
        client: MockClient((http.Request request) async =>
            http.Response.bytes(utf8.encode(overpassBody()), 200)),
        endpoints: const <MosqueEndpoint>[
          MosqueEndpoint(url: 'https://maps.example.test/interpreter', global: true),
        ],
      );
      await pumpScreen(
        tester,
        MosqueScreen(controller: controllerWith(location: location, service: service)),
      );

      expect(find.text('مفيش مساجد مسجلة حواليك'), findsOneWidget);
      expect(find.textContaining('مفيش مسجد متسجل'), findsOneWidget);
    });

    testWidgets('من غير نت بتقول مفيش اتصال، مش نتيجة فاضية', (WidgetTester tester) async {
      final FakeLocationPlatform location = FakeLocationPlatform(lastKnown: fixAt(kCairoLat, kCairoLon));
      final MosqueService service = MosqueService(
        client: MockClient((http.Request request) async {
          throw http.ClientException('no network');
        }),
        endpoints: const <MosqueEndpoint>[
          MosqueEndpoint(url: 'https://maps.example.test/interpreter', global: true),
        ],
      );
      await pumpScreen(
        tester,
        MosqueScreen(controller: controllerWith(location: location, service: service)),
      );

      expect(find.text('مفيش اتصال بالإنترنت'), findsOneWidget);
    });

    testWidgets('لما الموقع قديم محفوظ، بتقول إن النتايج حوالين مكان قديم', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'qibla.latitude': kCairoLat,
        'qibla.longitude': kCairoLon,
      });
      final FakeLocationPlatform location = FakeLocationPlatform(
        requestResult: LocationPermission.denied,
      );
      await pumpScreen(tester, MosqueScreen(controller: controllerWith(location: location)));

      expect(find.text('النتايج دي حوالين آخر موقع محفوظ'), findsOneWidget);
      expect(find.text('مسجد النور'), findsOneWidget);
    });
  });
}
