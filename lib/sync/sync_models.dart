/// قواعد دمج بيانات المزامنة بين جهازين.
///
/// كل نوع بيانات ليه قاعدة مختلفة، ومكتوبة هنا صريحة ومختبرة، عشان
/// مفيش تعارض يوصل للمستخدم على شكل «ضاع» أو «اتلغى».
library;

/// بصمة وقت التعديل: ميلي ثانية من ساعة الجهاز.
typedef Stamp = int;

/// مفتاح آية في المصحف: «سورة:آية».
String quranAyahKey(int surah, int ayah) => '$surah:$ayah';

/// بيحوّل تاريخ لمفتاح يوم «سنة-شهر-يوم» (بتوقيت الجهاز).
String dayKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

Map<String, dynamic> _mapOf(Object? value) {
  if (value is Map) {
    return value.map((Object? k, Object? v) => MapEntry<String, dynamic>(k.toString(), v));
  }
  return <String, dynamic>{};
}

int _intOf(Object? value) => value is num ? value.toInt() : 0;

/// علامات المصحف وآخر موضع قراءة.
///
/// القاعدة: كل علامة بتتحسم لوحدها ببصمتها (علامة اتشالت على جهاز مش
/// بترجع بعلامة جهاز تاني أحدث منها)، وموضع القراءة آخر واحد يغلب.
class QuranSync {
  QuranSync({
    Map<String, bool>? bookmarks,
    Map<String, int>? bookmarkStamps,
    this.lastRead,
    this.lastReadAt = 0,
  })  : bookmarks = <String, bool>{...?bookmarks},
        bookmarkStamps = <String, int>{...?bookmarkStamps};

  /// «سورة:آية» → موجودة ولا اتشالت.
  final Map<String, bool> bookmarks;

  /// «سورة:آية» → وقت آخر تغيير على العلامة.
  final Map<String, int> bookmarkStamps;

  /// آخر موضع قراءة «سورة:آية».
  final String? lastRead;

  /// وقت آخر قراءة.
  final int lastReadAt;

  bool get isEmpty => bookmarks.isEmpty && lastRead == null;

  /// العلامات الموجودة فعلاً، مرتبة.
  List<String> get activeBookmarks {
    final List<String> keys = bookmarks.entries
        .where((MapEntry<String, bool> entry) => entry.value)
        .map((MapEntry<String, bool> entry) => entry.key)
        .toList();
    keys.sort();
    return keys;
  }

  QuranSync merge(QuranSync other) {
    final Map<String, bool> mergedBookmarks = <String, bool>{...bookmarks};
    final Map<String, int> mergedStamps = <String, int>{...bookmarkStamps};
    other.bookmarks.forEach((String key, bool value) {
      final int mine = bookmarkStamps[key] ?? 0;
      final int theirs = other.bookmarkStamps[key] ?? 0;
      if (!mergedBookmarks.containsKey(key) || theirs > mine) {
        mergedBookmarks[key] = value;
        mergedStamps[key] = theirs;
      }
    });
    final bool takeOther = other.lastReadAt > lastReadAt;
    return QuranSync(
      bookmarks: mergedBookmarks,
      bookmarkStamps: mergedStamps,
      lastRead: takeOther ? other.lastRead : lastRead,
      lastReadAt: takeOther ? other.lastReadAt : lastReadAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'bookmarks': bookmarks,
        'stamps': bookmarkStamps,
        'lastRead': lastRead,
        'lastReadAt': lastReadAt,
      };

  static QuranSync fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> rawBookmarks = _mapOf(json['bookmarks']);
    final Map<String, dynamic> rawStamps = _mapOf(json['stamps']);
    return QuranSync(
      bookmarks: rawBookmarks.map((String k, dynamic v) => MapEntry<String, bool>(k, v == true)),
      bookmarkStamps: rawStamps.map((String k, dynamic v) => MapEntry<String, int>(k, _intOf(v))),
      lastRead: json['lastRead'] is String ? json['lastRead'] as String : null,
      lastReadAt: _intOf(json['lastReadAt']),
    );
  }
}

/// عدّاد السبحة.
///
/// القاعدة: العدّاد لكل يوم لوحده، والدمج بياخد الأعلى في نفس اليوم — مش
/// المجموع، لأن الجهازين بيعرضوا نفس العدّاد مش عدّادين مختلفين، والجمع
/// بيضاعف الرقم. ومفيش يوم بيتشال: كل يوم ليه مفتاحه.
class TasbihSync {
  TasbihSync({Map<String, int>? days, this.target = 33, this.targetAt = 0})
      : days = <String, int>{...?days};

  /// «سنة-شهر-يوم» → أعلى عدّاد وصل له اليوم ده.
  final Map<String, int> days;
  final int target;
  final int targetAt;

  bool get isEmpty => days.isEmpty;

  int countFor(String day) => days[day] ?? 0;

  TasbihSync merge(TasbihSync other) {
    final Map<String, int> merged = <String, int>{...days};
    other.days.forEach((String day, int count) {
      final int mine = merged[day] ?? 0;
      if (count > mine) merged[day] = count;
    });
    final bool takeTarget = other.targetAt > targetAt;
    return TasbihSync(
      days: merged,
      target: takeTarget ? other.target : target,
      targetAt: takeTarget ? other.targetAt : targetAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'days': days,
        'target': target,
        'targetAt': targetAt,
      };

  static TasbihSync fromJson(Map<String, dynamic> json) => TasbihSync(
        days: _mapOf(json['days']).map((String k, dynamic v) => MapEntry<String, int>(k, _intOf(v))),
        target: _intOf(json['target']) == 0 && json['target'] == null ? 33 : _intOf(json['target']),
        targetAt: _intOf(json['targetAt']),
      );
}

/// سجل الصيام.
///
/// القاعدة: يوم واحد = مفتاح واحد. الدمج اتحاد لكل الأيام، ولو نفس اليوم
/// اتسجل بحالتين مختلفتين على جهازين، الأحدث تعديلاً هو اللي يكسب — ومفيش
/// يوم بيختفي من السجل.
class FastingSync {
  FastingSync({Map<String, String>? days, Map<String, int>? stamps})
      : days = <String, String>{...?days},
        stamps = <String, int>{...?stamps};

  /// «سنة-شهر-يوم» → حالة اليوم: fasted أو missed أو exempt.
  final Map<String, String> days;
  final Map<String, int> stamps;

  bool get isEmpty => days.isEmpty;

  FastingSync merge(FastingSync other) {
    final Map<String, String> mergedDays = <String, String>{...days};
    final Map<String, int> mergedStamps = <String, int>{...stamps};
    other.days.forEach((String day, String status) {
      final int mine = stamps[day] ?? 0;
      final int theirs = other.stamps[day] ?? 0;
      if (!mergedDays.containsKey(day) || theirs > mine) {
        mergedDays[day] = status;
        mergedStamps[day] = theirs;
      }
    });
    return FastingSync(days: mergedDays, stamps: mergedStamps);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{'days': days, 'stamps': stamps};

  static FastingSync fromJson(Map<String, dynamic> json) => FastingSync(
        days: _mapOf(json['days']).map((String k, dynamic v) => MapEntry<String, String>(k, v.toString())),
        stamps: _mapOf(json['stamps']).map((String k, dynamic v) => MapEntry<String, int>(k, _intOf(v))),
      );
}

/// أذكار اليوم.
///
/// القاعدة: الأذكار بتتصفّر كل يوم، فالدمج جوه نفس اليوم بياخد الأعلى لكل
/// ذكر (زي السبحة، مش مجموع)، ولو الأيام مختلفة اليوم الأحدث هو اللي يهم،
/// لأن عدّاد يوم فات مش بيتعرض أصلاً.
class AdhkarSync {
  AdhkarSync({this.day = '', Map<String, int>? counts}) : counts = <String, int>{...?counts};

  final String day;
  final Map<String, int> counts;

  bool get isEmpty => counts.isEmpty;

  AdhkarSync merge(AdhkarSync other) {
    if (other.day.isEmpty) return this;
    if (day.isEmpty || other.day.compareTo(day) > 0) return other;
    if (other.day.compareTo(day) < 0) return this;
    final Map<String, int> merged = <String, int>{...counts};
    other.counts.forEach((String id, int count) {
      final int mine = merged[id] ?? 0;
      if (count > mine) merged[id] = count;
    });
    return AdhkarSync(day: day, counts: merged);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{'day': day, 'counts': counts};

  static AdhkarSync fromJson(Map<String, dynamic> json) => AdhkarSync(
        day: json['day'] is String ? json['day'] as String : '',
        counts: _mapOf(json['counts']).map((String k, dynamic v) => MapEntry<String, int>(k, _intOf(v))),
      );
}
