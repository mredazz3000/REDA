import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import 'prayer_location.dart';

class PrayerCity {
  const PrayerCity({
    required this.id,
    required this.name,
    required this.asciiName,
    required this.countryCode,
    required this.countryName,
    required this.latitude,
    required this.longitude,
    required this.population,
    required this.arabicAliases,
    required this.timeZone,
  });

  final String id;
  final String name;
  final String asciiName;
  final String countryCode;
  final String countryName;
  final double latitude;
  final double longitude;
  final int population;
  final List<String> arabicAliases;

  /// The city's IANA time zone from the GeoNames export, e.g. `Asia/Riyadh`.
  final String timeZone;

  String get localizedName => arabicAliases.isNotEmpty ? arabicAliases.first : name;
  String get localizedCountry => localizedCountryName(countryCode, countryName);
  String get label => '$localizedName · $localizedCountry';

  PrayerLocation toLocation() => PrayerLocation.fromCity(
        id: id,
        cityName: localizedName,
        countryCode: countryCode,
        countryName: localizedCountry,
        latitude: latitude,
        longitude: longitude,
        timeZone: timeZone,
      );

  Iterable<String> get searchTerms sync* {
    yield name;
    yield asciiName;
    yield* arabicAliases;
  }
}

/// Offline searchable global city catalogue based on the bundled GeoNames dump.
class PrayerCityCatalogue {
  PrayerCityCatalogue._(List<PrayerCity> items)
      : cities = items,
        _searchable = items.map((PrayerCity city) {
          final Set<String> terms = <String>{};
          for (final String value in city.searchTerms) {
            terms.addAll(_withArticleVariants(normalizePrayerCityQuery(value)));
          }
          return (city: city, terms: terms.toList(growable: false));
        }).toList(growable: false);

  static const String _citiesAsset = 'assets/cities/geonames-cities.json';
  static const String _countriesAsset = 'assets/cities/geonames-countries.json';
  static Future<PrayerCityCatalogue>? _shared;

  final List<PrayerCity> cities;
  final List<({PrayerCity city, List<String> terms})> _searchable;

  static Future<PrayerCityCatalogue> load({AssetBundle? bundle}) {
    if (bundle != null) return _load(bundle);
    return _shared ??= _load(rootBundle);
  }

  static Future<PrayerCityCatalogue> _load(AssetBundle bundle) async {
    final List<String> json = await Future.wait<String>(<Future<String>>[
      bundle.loadString(_citiesAsset),
      bundle.loadString(_countriesAsset),
    ]);
    final Map<String, dynamic> countries =
        Map<String, dynamic>.from(jsonDecode(json[1]) as Map);
    final List<dynamic> rows = jsonDecode(json[0]) as List<dynamic>;
    final List<PrayerCity> cities = rows.map((dynamic row) {
      final Map<String, dynamic> item = Map<String, dynamic>.from(row as Map);
      final String countryCode = item['country'] as String;
      final List<String> aliases = (item['ar'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<String>()
          .toList(growable: false);
      return PrayerCity(
        id: '${item['id']}',
        name: item['name'] as String,
        asciiName: item['ascii'] as String,
        countryCode: countryCode,
        countryName: countries[countryCode] as String? ?? countryCode,
        latitude: (item['lat'] as num).toDouble(),
        longitude: (item['lon'] as num).toDouble(),
        population: (item['population'] as num).toInt(),
        arabicAliases: aliases,
        timeZone: item['tz'] as String,
      );
    }).toList(growable: false);
    return PrayerCityCatalogue._(cities);
  }

  PrayerCity? cityById(String id) {
    for (final PrayerCity city in cities) {
      if (city.id == id) return city;
    }
    return null;
  }

  /// Prefix and substring search across native, ASCII and Arabic alternate names.
  /// Arabic normalization accepts hamza/alef forms, diacritics, and optional ال.
  List<PrayerCity> search(String query, {int limit = 80}) {
    final String normalizedQuery = normalizePrayerCityQuery(query);
    if (normalizedQuery.isEmpty) return cities.take(limit).toList(growable: false);
    final Set<String> queryForms = _withArticleVariants(normalizedQuery);
    final List<({int score, PrayerCity city})> matches = <({int score, PrayerCity city})>[];
    for (final ({PrayerCity city, List<String> terms}) entry in _searchable) {
      int? best;
      for (final String candidate in entry.terms) {
        for (final String form in queryForms) {
          if (candidate == form) {
            best = 0;
          } else if (candidate.startsWith(form) && (best == null || best > 1)) {
            best = 1;
          } else if (candidate.contains(form) && (best == null || best > 2)) {
            best = 2;
          }
        }
      }
      if (best != null) matches.add((score: best, city: entry.city));
    }
    matches.sort((a, b) {
      final int byMatch = a.score.compareTo(b.score);
      if (byMatch != 0) return byMatch;
      return b.city.population.compareTo(a.city.population);
    });
    return matches.take(limit).map((item) => item.city).toList(growable: false);
  }

  /// Resolve the closest listed city for a fresh device fix. If no city is within
  /// 80 km, leave the location unnamed and use the global default method.
  PrayerCity? nearestCity(double latitude, double longitude, {double maxDistanceKm = 80}) {
    PrayerCity? nearest;
    double nearestDistance = double.infinity;
    for (final PrayerCity city in cities) {
      final double cityDistance = _distanceKm(
        city.latitude,
        city.longitude,
        latitude,
        longitude,
      );
      if (cityDistance < nearestDistance) {
        nearestDistance = cityDistance;
        nearest = city;
      }
    }
    if (nearestDistance > maxDistanceKm) return null;
    return nearest;
  }

  static String normalizePrayerCityQuery(String value) {
    String normalized = value
        .toLowerCase()
        .replaceAll(RegExp(r'[\u064b-\u065f\u0670\u0640]'), '')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ٱ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه');
    normalized = normalized.replaceAll(RegExp(r'[^a-z0-9\u0600-\u06ff]+'), ' ').trim();
    return normalized.replaceAll(RegExp(r'\s+'), ' ');
  }

  static Set<String> _withArticleVariants(String value) {
    final Set<String> variants = <String>{value};
    if (value.startsWith('ال') && value.length > 2) {
      variants.add(value.substring(2));
    }
    return variants;
  }

  static double _distanceKm(double lat1, double lon1, double lat2, double lon2) {
    const double earthRadiusKm = 6371;
    final double phi1 = lat1 * math.pi / 180;
    final double phi2 = lat2 * math.pi / 180;
    final double dPhi = (lat2 - lat1) * math.pi / 180;
    final double dLambda = (lon2 - lon1) * math.pi / 180;
    final double a = math.pow(math.sin(dPhi / 2), 2).toDouble() +
        math.cos(phi1) * math.cos(phi2) * math.pow(math.sin(dLambda / 2), 2).toDouble();
    return earthRadiusKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }
}
