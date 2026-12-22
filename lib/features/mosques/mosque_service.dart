import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../qibla/qibla_math.dart' show bearingBetween, distanceKmBetween;
import 'mosque_geo.dart';
import 'mosque_models.dart';

/// خطأ في جلب المساجد، برسالة صالحة للعرض للمستخدم.
class MosqueException implements Exception {
  const MosqueException(this.code, this.message);

  /// واحد من: offline, timeout, rate_limited, server, bad_data, failed.
  final String code;
  final String message;

  @override
  String toString() => message;
}

/// نتيجة بحث واحدة: المساجد، ومصدرها، وأي مشكلة حصلت.
class MosqueSearch {
  const MosqueSearch({
    required this.hits,
    required this.fromCache,
    this.cachedAt,
    this.dataTimestamp,
    this.problem,
    this.endpoint,
  });

  final List<MosqueHit> hits;

  /// النتيجة دي من النسخة المحفوظة على الجهاز، مش من الشبكة دلوقتي.
  final bool fromCache;

  /// وقت حفظ النسخة المحفوظة.
  final DateTime? cachedAt;

  /// تاريخ بيانات الخريطة نفسها كما قالها الخادم (`timestamp_osm_base`).
  final DateTime? dataTimestamp;

  /// سبب استخدام النسخة المحفوظة، لما يكون فيه محاولة اتصال فشلت.
  final String? problem;

  final String? endpoint;
}

/// خادم Overpass واحد.
class MosqueEndpoint {
  const MosqueEndpoint({required this.url, required this.global});

  final String url;

  /// الخادم ده فيه بيانات العالم كله، مش قارة واحدة.
  final bool global;
}

/// مصدر المساجد القريبة: OpenStreetMap عن طريق Overpass API، مع نسخة محفوظة
/// على الجهاز عشان فتح الشاشة تاني ما يضربش الخادم.
///
/// المصدر مجاني ومش محتاج مفتاح. سياسة الاستخدام بتاعة الخوادم المستخدمة
/// بتسمح باستخدامها في التطبيقات، وبتطلب User-Agent بيعرّف التطبيق. عشان كده
/// كل طلب بيروح بـ User-Agent فيه اسم التطبيق ونسخته.
class MosqueService {
  MosqueService({
    http.Client? client,
    Future<SharedPreferences> Function()? preferences,
    DateTime Function()? clock,
    List<MosqueEndpoint>? endpoints,
  })  : _client = client ?? http.Client(),
        _preferences = preferences ?? SharedPreferences.getInstance,
        _clock = clock ?? DateTime.now,
        _fixedEndpoints = endpoints;

  final http.Client _client;
  final Future<SharedPreferences> Function() _preferences;
  final DateTime Function() _clock;
  final List<MosqueEndpoint>? _fixedEndpoints;

  /// نصف قطر البحث بالمتر. ٢ كم بيدي مساجد المشي القريب من غير طلب كبير.
  static const int searchRadiusMeters = 2000;

  /// أقصى عدد مساجد بنعرضه، الأقرب الأول.
  static const int maxResults = 40;

  /// النتيجة المحفوظة بتفضل صالحة للاستخدام من غير شبكة لمدة يوم.
  static const Duration cacheTtl = Duration(hours: 24);

  /// أقل من كده بنعتبر الموقع المحفوظ لنفس المنطقة (حوالي ٢ كم).
  static const double cacheSameAreaDegrees = 0.02;

  static const String cacheKey = 'reda_mosques_cache_v1';

  static const Duration requestTimeout = Duration(seconds: 20);

  /// التعريف اللي بيتبعت مع كل طلب، زي ما سياسة الاستخدام بتطلب.
  static const String userAgent =
      'REDA/1.3.3 (Flutter; Android; +https://github.com/mredazz3000/REDA)';

  /// نص الإسناد المطلوب تحت رخصة ODbL.
  static const String attribution =
      'بيانات المساجد من OpenStreetMap، © مساهمو OpenStreetMap، متاحة تحت رخصة ODbL.';

  /// الخوادم بالترتيب: إقليمي سريع وحديث، وبعده خادمين عالميين.
  ///
  /// كلهم مجانيين ومن غير مفتاح، وسياساتهم بتسمح باستخدامهم في التطبيقات.
  static List<MosqueEndpoint> endpointsFor({
    required double latitude,
    required double longitude,
  }) {
    final String region = overpassRegion(latitude: latitude, longitude: longitude);
    return <MosqueEndpoint>[
      MosqueEndpoint(
        url: 'https://ovp.dresel.systems/api-$region/interpreter',
        global: false,
      ),
      const MosqueEndpoint(
        url: 'https://maps.vk.com/osm/tools/overpass/api/interpreter',
        global: true,
      ),
      const MosqueEndpoint(
        url: 'https://overpass.private.coffee/api/interpreter',
        global: true,
      ),
    ];
  }

  /// استعلام Overpass: عُقد ومسارات، الموسومة بمسجد جامع للمسلمين، حوالين نقطة.
  static String buildQuery({
    required double latitude,
    required double longitude,
    int radiusMeters = searchRadiusMeters,
  }) {
    final String around =
        '$radiusMeters,${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)}';
    return '[out:json][timeout:25];('
        'node(around:$around)["amenity"="place_of_worship"]["religion"="muslim"];'
        'way(around:$around)["amenity"="place_of_worship"]["religion"="muslim"];'
        ');out center tags;';
  }

  List<MosqueEndpoint> _endpoints(double latitude, double longitude) =>
      _fixedEndpoints ?? endpointsFor(latitude: latitude, longitude: longitude);

  /// بيجيب المساجد حوالين نقطة.
  ///
  /// لو فيه نسخة محفوظة حديثة لنفس المنطقة بيرجّعها على طول من غير شبكة. لو
  /// الشبكة فشلت وبنسخة محفوظة قديمة، بيرجّعها ومعاها سبب الفشل.
  Future<MosqueSearch> search({
    required double latitude,
    required double longitude,
    bool forceRefresh = false,
  }) async {
    final _MosqueCache? cached = await _readCache(latitude: latitude, longitude: longitude);
    if (!forceRefresh && cached != null && cached.isFresh(_clock())) {
      return MosqueSearch(
        hits: rank(
          mosques: cached.mosques,
          latitude: latitude,
          longitude: longitude,
        ),
        fromCache: true,
        cachedAt: cached.at,
        dataTimestamp: cached.dataTimestamp,
        endpoint: cached.endpoint,
      );
    }

    MosqueException? problem;
    final List<MosqueEndpoint> endpoints = _endpoints(latitude, longitude);
    for (int index = 0; index < endpoints.length; index++) {
      final MosqueEndpoint endpoint = endpoints[index];
      try {
        final OverpassResponse parsed = await _fetch(
          endpoint: endpoint,
          latitude: latitude,
          longitude: longitude,
        );
        final List<MosqueHit> hits = rank(
          mosques: parsed.mosques,
          latitude: latitude,
          longitude: longitude,
        );
        final bool hasGlobalAfter = endpoints.skip(index + 1).any((MosqueEndpoint e) => e.global);
        if (hits.isEmpty && !endpoint.global && hasGlobalAfter) {
          // الخادم الإقليمي رجع فاضي: يمكن المستخدم على حدود قارة تانية.
          // بنسأل الخادم العالمي قبل ما نقول للمستخدم «مفيش مساجد».
          continue;
        }
        await _writeCache(
          latitude: latitude,
          longitude: longitude,
          mosques: parsed.mosques,
          dataTimestamp: parsed.dataTimestamp,
          endpoint: endpoint.url,
        );
        return MosqueSearch(
          hits: hits,
          fromCache: false,
          dataTimestamp: parsed.dataTimestamp,
          endpoint: endpoint.url,
        );
      } on MosqueException catch (error) {
        problem = error;
        continue;
      }
    }

    if (cached != null) {
      return MosqueSearch(
        hits: rank(mosques: cached.mosques, latitude: latitude, longitude: longitude),
        fromCache: true,
        cachedAt: cached.at,
        dataTimestamp: cached.dataTimestamp,
        problem: problem?.message ?? 'خدمة الخرائط مش متاحة دلوقتي.',
        endpoint: cached.endpoint,
      );
    }
    throw problem ?? const MosqueException('failed', 'حصل خطأ وإحنا بنجيب المساجد.');
  }

  Future<OverpassResponse> _fetch({
    required MosqueEndpoint endpoint,
    required double latitude,
    required double longitude,
  }) async {
    http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse(endpoint.url),
            headers: const <String, String>{
              'User-Agent': userAgent,
              'Accept': 'application/json',
            },
            body: <String, String>{
              'data': buildQuery(latitude: latitude, longitude: longitude),
            },
          )
          .timeout(requestTimeout);
    } on TimeoutException {
      throw const MosqueException('timeout', 'خدمة الخرائط اتأخرت في الرد.');
    } on http.ClientException {
      throw const MosqueException('offline', 'مفيش اتصال بالإنترنت.');
    } catch (_) {
      throw const MosqueException('offline', 'مفيش اتصال بالإنترنت.');
    }

    if (response.statusCode == 429) {
      throw const MosqueException(
        'rate_limited',
        'خدمة الخرائط مشغولة دلوقتي. استنى شوية وجرّب تاني.',
      );
    }
    if (response.statusCode != 200) {
      throw MosqueException('server', 'خدمة الخرائط ردت بخطأ ${response.statusCode}.');
    }
    return parse(utf8.decode(response.bodyBytes, allowMalformed: true));
  }

  /// بيقرا رد Overpass. مفيش أي استنتاج: العناصر اللي ملهاش إحداثيات بتتخطى،
  /// والعناصر اللي ملهاش اسم بتفضل من غير اسم.
  static OverpassResponse parse(String body) {
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } catch (_) {
      throw const MosqueException('bad_data', 'رد خدمة الخرائط وصل بشكل غير متوقع.');
    }
    if (decoded is! Map) {
      throw const MosqueException('bad_data', 'رد خدمة الخرائط وصل بشكل غير متوقع.');
    }
    final Object? remark = decoded['remark'];
    if (remark is String && remark.trim().isNotEmpty) {
      // Overpass بيرجع ٢٠٠ ومعاه remark لما الاستعلام يفشل. ده مش «مفيش نتايج».
      throw const MosqueException('server', 'خدمة الخرائط مقدرتش تنفّذ الطلب دلوقتي.');
    }

    final Object? rawElements = decoded['elements'];
    if (rawElements is! List) {
      throw const MosqueException('bad_data', 'رد خدمة الخرائط وصل بشكل غير متوقع.');
    }

    DateTime? dataTimestamp;
    final Object? osm3s = decoded['osm3s'];
    if (osm3s is Map) {
      final Object? stamp = osm3s['timestamp_osm_base'];
      if (stamp is String) dataTimestamp = DateTime.tryParse(stamp)?.toLocal();
    }

    final List<Mosque> mosques = <Mosque>[];
    for (final Object? raw in rawElements) {
      if (raw is! Map) continue;
      final Object? type = raw['type'];
      final Object? id = raw['id'];
      double? latitude = _number(raw['lat']);
      double? longitude = _number(raw['lon']);
      if (latitude == null || longitude == null) {
        final Object? center = raw['center'];
        if (center is Map) {
          latitude = _number(center['lat']);
          longitude = _number(center['lon']);
        }
      }
      if (latitude == null || longitude == null) continue;
      if (latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) continue;

      final Object? tags = raw['tags'];
      final String? name = tags is Map ? _nameFrom(tags) : null;
      mosques.add(Mosque(
        id: '${type is String ? type : 'node'}/${id ?? '${latitude}_$longitude'}',
        name: name,
        latitude: latitude,
        longitude: longitude,
      ));
    }
    return OverpassResponse(mosques: mosques, dataTimestamp: dataTimestamp);
  }

  static String? _nameFrom(Map<dynamic, dynamic> tags) {
    for (final String key in const <String>['name:ar', 'name', 'name:en', 'alt_name', 'official_name']) {
      final Object? value = tags[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  static double? _number(Object? value) => value is num ? value.toDouble() : null;

  /// بيرتّب المساجد بالأقرب، ويحسب لكل واحد المسافة والاتجاه، ويشيل المكرر.
  static List<MosqueHit> rank({
    required List<Mosque> mosques,
    required double latitude,
    required double longitude,
    int limit = maxResults,
  }) {
    final List<MosqueHit> hits = <MosqueHit>[];
    final Set<String> seen = <String>{};
    for (final Mosque mosque in mosques) {
      final String key = '${mosque.name ?? ''}|'
          '${mosque.latitude.toStringAsFixed(4)}|${mosque.longitude.toStringAsFixed(4)}';
      if (!seen.add(key)) continue;
      final double km = distanceKmBetween(
        fromLatitude: latitude,
        fromLongitude: longitude,
        toLatitude: mosque.latitude,
        toLongitude: mosque.longitude,
      );
      if (km > searchRadiusMeters / 1000 + 0.05) continue;
      hits.add(MosqueHit(
        mosque: mosque,
        distanceKm: km,
        bearing: bearingBetween(
          fromLatitude: latitude,
          fromLongitude: longitude,
          toLatitude: mosque.latitude,
          toLongitude: mosque.longitude,
        ),
      ));
    }
    hits.sort((MosqueHit a, MosqueHit b) => a.distanceKm.compareTo(b.distanceKm));
    if (hits.length > limit) return hits.sublist(0, limit);
    return hits;
  }

  Future<_MosqueCache?> _readCache({
    required double latitude,
    required double longitude,
  }) async {
    try {
      final SharedPreferences prefs = await _preferences();
      final String? raw = prefs.getString(cacheKey);
      if (raw == null) return null;
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final Object? lat = decoded['lat'];
      final Object? lon = decoded['lon'];
      final Object? at = decoded['at'];
      if (lat is! num || lon is! num || at is! num) return null;
      if ((lat.toDouble() - latitude).abs() > cacheSameAreaDegrees) return null;
      if ((lon.toDouble() - longitude).abs() > cacheSameAreaDegrees) return null;
      final Object? list = decoded['mosques'];
      final List<Mosque> mosques = <Mosque>[];
      if (list is List) {
        for (final Object? item in list) {
          final Mosque? mosque = Mosque.fromJson(item);
          if (mosque != null) mosques.add(mosque);
        }
      }
      final Object? dataAt = decoded['dataAt'];
      final Object? endpoint = decoded['endpoint'];
      return _MosqueCache(
        mosques: mosques,
        at: DateTime.fromMillisecondsSinceEpoch(at.toInt()),
        dataTimestamp: dataAt is String ? DateTime.tryParse(dataAt) : null,
        endpoint: endpoint is String ? endpoint : null,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCache({
    required double latitude,
    required double longitude,
    required List<Mosque> mosques,
    required DateTime? dataTimestamp,
    required String endpoint,
  }) async {
    try {
      final SharedPreferences prefs = await _preferences();
      await prefs.setString(
        cacheKey,
        jsonEncode(<String, Object?>{
          'lat': latitude,
          'lon': longitude,
          'at': _clock().millisecondsSinceEpoch,
          'dataAt': dataTimestamp?.toIso8601String(),
          'endpoint': endpoint,
          'mosques': mosques.map((Mosque m) => m.toJson()).toList(),
        }),
      );
    } catch (_) {
      // الحفظ للراحة بس: لو فشل، الشاشة بتفضل شغالة بالنتيجة الحالية.
    }
  }
}

class OverpassResponse {
  const OverpassResponse({required this.mosques, required this.dataTimestamp});

  final List<Mosque> mosques;
  final DateTime? dataTimestamp;
}

class _MosqueCache {
  const _MosqueCache({
    required this.mosques,
    required this.at,
    required this.dataTimestamp,
    required this.endpoint,
  });

  final List<Mosque> mosques;
  final DateTime at;
  final DateTime? dataTimestamp;
  final String? endpoint;

  bool isFresh(DateTime now) => now.difference(at) < MosqueService.cacheTtl;
}
