import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'quran/quran_home_screen.dart';

// ============================================================
//  REDA — تطبيق إسلامي
//  النسخة ١: مواقيت الصلاة
// ============================================================

void main() => runApp(const RedaApp());

class RedaApp extends StatelessWidget {
  const RedaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0B5D45),
      brightness: Brightness.dark,
    );
    return MaterialApp(
      title: 'REDA',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: const Color(0xFF07211A),
      ),
      home: const HomeScreen(),
    );
  }
}

const Color kGreen = Color(0xFF0E7A5F);
const Color kGreenDeep = Color(0xFF0A4F3E);
const Color kGold = Color(0xFFD9B45B);
const Color kInk = Color(0xFFE8F2EE);

class PrayerTimes {
  const PrayerTimes({
    required this.timings,
    required this.hijri,
    required this.city,
  });

  final Map<String, String> timings;
  final String hijri;
  final String city;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'timings': timings,
        'hijri': hijri,
        'city': city,
      };

  static PrayerTimes fromJson(Map<String, dynamic> json) => PrayerTimes(
        timings: Map<String, String>.from(json['timings'] as Map),
        hijri: json['hijri'] as String,
        city: json['city'] as String,
      );
}

const List<({String key, String name})> kPrayers = <({String key, String name})>[
  (key: 'Fajr', name: 'الفجر'),
  (key: 'Sunrise', name: 'الشروق'),
  (key: 'Dhuhr', name: 'الظهر'),
  (key: 'Asr', name: 'العصر'),
  (key: 'Maghrib', name: 'المغرب'),
  (key: 'Isha', name: 'العشاء'),
];

/// الصلوات الخمس المفروضة.
/// الشروق بيظهر في الجدول بوقته، بس هو مش صلاة، فمينفعش يظهر كـ«الصلاة الجاية».
const List<({String key, String name})> kObligatoryPrayers =
    <({String key, String name})>[
  (key: 'Fajr', name: 'الفجر'),
  (key: 'Dhuhr', name: 'الظهر'),
  (key: 'Asr', name: 'العصر'),
  (key: 'Maghrib', name: 'المغرب'),
  (key: 'Isha', name: 'العشاء'),
];

const List<String> kHijriMonths = <String>[
  'محرم', 'صفر', 'ربيع الأول', 'ربيع الآخر', 'جمادى الأولى', 'جمادى الآخرة',
  'رجب', 'شعبان', 'رمضان', 'شوال', 'ذو القعدة', 'ذو الحجة',
];

String hijriToArabic(String raw) {
  final List<String> parts = raw.split('-');
  if (parts.length != 3) return raw;
  final int day = int.tryParse(parts[0]) ?? 0;
  final int month = int.tryParse(parts[1]) ?? 0;
  final String year = parts[2];
  final String monthName = (month >= 1 && month <= 12) ? kHijriMonths[month - 1] : '';
  return '$day $monthName $year هـ';
}

String to12Hour(String hhmm) {
  final List<String> parts = hhmm.split(':');
  if (parts.isEmpty) return hhmm;
  final int h = int.tryParse(parts[0]) ?? 0;
  final String m = parts.length > 1 ? parts[1] : '00';
  final String suffix = h < 12 ? 'ص' : 'م';
  int h12 = h % 12;
  if (h12 == 0) h12 = 12;
  return '$h12:$m $suffix';
}

int toMinutes(String hhmm) {
  final List<String> parts = hhmm.split(':');
  if (parts.isEmpty) return 0;
  final int h = int.tryParse(parts[0]) ?? 0;
  final int m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
  return h * 60 + m;
}

double minutesNow() {
  final DateTime now = DateTime.now();
  return now.hour * 60 + now.minute + now.second / 60;
}

class PrayerService {
  static const String _cacheKey = 'reda_prayer_cache';

  static Uri get _uri => Uri.https('api.aladhan.com', '/v1/timingsByCity', <String, String>{
        'city': 'Cairo',
        'country': 'Egypt',
        'method': '5',
      });

  static Future<PrayerTimes> fetch() async {
    final http.Response res = await http.get(_uri).timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw Exception('الخادم رد بخطأ ${res.statusCode}');
    }
    final Map<String, dynamic> body = jsonDecode(res.body) as Map<String, dynamic>;
    final Map<String, dynamic> data = body['data'] as Map<String, dynamic>;
    final Map<String, dynamic> timings = data['timings'] as Map<String, dynamic>;
    final Map<String, dynamic> date = data['date'] as Map<String, dynamic>;
    final Map<String, dynamic> hijri = date['hijri'] as Map<String, dynamic>;

    final Map<String, String> clean = <String, String>{};
    for (final ({String key, String name}) p in kPrayers) {
      clean[p.key] = (timings[p.key] as String).substring(0, 5);
    }

    return PrayerTimes(
      timings: clean,
      hijri: hijriToArabic(hijri['date'] as String),
      city: 'القاهرة',
    );
  }

  static Future<void> save(PrayerTimes times) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey, jsonEncode(times.toJson()));
  }

  static Future<PrayerTimes?> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_cacheKey);
    if (raw == null) return null;
    try {
      return PrayerTimes.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  PrayerTimes? _times;
  String? _error;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _load();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _times != null) setState(() {});
    });
  }

  Future<void> _load() async {
    final PrayerTimes? cached = await PrayerService.load();
    if (cached != null && mounted) setState(() => _times = cached);

    try {
      final PrayerTimes fresh = await PrayerService.fetch();
      await PrayerService.save(fresh);
      if (mounted) {
        setState(() {
          _times = fresh;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted && _times == null) {
        setState(() => _error = 'مفيش نت ومفيش نسخة محفوظة. افتح التطبيق مرة وانت متصل.');
      }
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  ({String name, String time, int minutesLeft})? _next() {
    final PrayerTimes? t = _times;
    if (t == null) return null;
    final double now = minutesNow();
    for (final ({String key, String name}) p in kObligatoryPrayers) {
      final int at = toMinutes(t.timings[p.key]!);
      if (at > now) {
        return (name: p.name, time: t.timings[p.key]!, minutesLeft: (at - now).round());
      }
    }
    final int at = toMinutes(t.timings['Fajr']!) + 24 * 60;
    return (name: 'الفجر', time: t.timings['Fajr']!, minutesLeft: (at - now).round());
  }

  String _greeting() {
    final int h = DateTime.now().hour;
    if (h < 5) return 'قيام مبارك';
    if (h < 12) return 'صباح الخير';
    if (h < 17) return 'نهارك سعيد';
    if (h < 20) return 'مساء الخير';
    return 'مساء مبارك';
  }

  @override
  Widget build(BuildContext context) {
    final ({String name, String time, int minutesLeft})? next = _next();

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _greeting(),
                        style: const TextStyle(color: Color(0xFF8FB3A6), fontSize: 14),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'REDA',
                        style: TextStyle(
                          color: kInk,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: kGreenDeep,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _times?.hijri ?? '—',
                      style: const TextStyle(color: kGold, fontSize: 12),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (_error != null)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF3A1B18),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(_error!, style: const TextStyle(color: Color(0xFFFFC9C2))),
                )
              else if (next == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 60),
                  child: Center(child: CircularProgressIndicator(color: kGold)),
                )
              else ...<Widget>[
                _NextCard(name: next.name, time: next.time, minutesLeft: next.minutesLeft),
                const SizedBox(height: 22),
                const Text(
                  'مواقيت النهاردة',
                  style: TextStyle(color: kInk, fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                ...kPrayers.map((({String key, String name}) p) {
                  final bool isNext = p.name == next.name;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                    decoration: BoxDecoration(
                      color: isNext ? kGreenDeep : const Color(0xFF0C2B22),
                      borderRadius: BorderRadius.circular(14),
                      border: isNext ? Border.all(color: kGold.withValues(alpha: 0.5)) : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          p.name,
                          style: TextStyle(
                            color: isNext ? kGold : kInk,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          to12Hour(_times!.timings[p.key]!),
                          style: TextStyle(
                            color: isNext ? kGold : const Color(0xFF8FB3A6),
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
              const SizedBox(height: 18),
              _QuranEntryCard(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext context) => const QuranHomeScreen(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NextCard extends StatelessWidget {
  const _NextCard({required this.name, required this.time, required this.minutesLeft});

  final String name;
  final String time;
  final int minutesLeft;

  String get _countdown {
    final int total = minutesLeft * 60;
    final int h = total ~/ 3600;
    final int m = (total % 3600) ~/ 60;
    final String mm = m.toString().padLeft(2, '0');
    return h > 0 ? 'باقي $h ساعة و$mm دقيقة' : 'باقي $mm دقيقة';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[kGreen, kGreenDeep],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text('الصلاة الجاية', style: TextStyle(color: Colors.white70, fontSize: 13)),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              const SizedBox(width: 12),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  to12Hour(time),
                  style: const TextStyle(color: Colors.white70, fontSize: 16),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            _countdown,
            style: const TextStyle(color: kGold, fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// مدخل القرآن الكريم من الشاشة الرئيسية.
class _QuranEntryCard extends StatelessWidget {
  const _QuranEntryCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFF0C2B22),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: kGold.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: <Widget>[
            const Icon(Icons.menu_book, color: kGold),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'القرآن الكريم',
                    style: TextStyle(color: kInk, fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'قراءة بالسور والأجزاء والصفحات · بحث · علامات · بدون إنترنت',
                    style: TextStyle(color: Color(0xFF8FB3A6), fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_left, color: Color(0xFF8FB3A6), size: 20),
          ],
        ),
      ),
    );
  }
}
