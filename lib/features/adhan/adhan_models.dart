/// صلاة واحدة هينادى لها الأذان، بوقتها الحقيقي على الموبايل.
library;

class AdhanSlot {
  const AdhanSlot({
    required this.prayer,
    required this.name,
    required this.at,
    this.voice = '',
  });

  /// Fajr أو Dhuhr أو Asr أو Maghrib أو Isha، زي مفاتيح المواقيت.
  final String prayer;

  /// الاسم بالعربي زي ما بيتعرض في الشاشة.
  final String name;

  final DateTime at;

  /// مسار الصوت اللي هيشتغل في الأذان ده جوه أصول التطبيق. بيتحفظ مع
  /// الأذان نفسه، عشان كل صلاة تشتغل بالصوت اللي اتسجلت بيه.
  final String voice;

  AdhanSlot copyWith({String? voice}) => AdhanSlot(
        prayer: prayer,
        name: name,
        at: at,
        voice: voice ?? this.voice,
      );

  Map<String, Object?> toMap() => <String, Object?>{
        'prayer': prayer,
        'name': name,
        'at': at.millisecondsSinceEpoch,
        'voice': voice,
      };

  static AdhanSlot? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final Object? prayer = raw['prayer'];
    final Object? at = raw['at'];
    if (prayer is! String || at is! num) return null;
    return AdhanSlot(
      prayer: prayer,
      name: raw['name'] is String ? raw['name'] as String : prayer,
      at: DateTime.fromMillisecondsSinceEpoch(at.toInt()),
      voice: raw['voice'] is String ? raw['voice'] as String : '',
    );
  }

  @override
  String toString() => 'AdhanSlot($prayer, $at, $voice)';
}

/// حالة الأذان زي ما هي على الجهاز دلوقتي.
class AdhanStatus {
  const AdhanStatus({
    required this.enabled,
    required this.exactAlarmAllowed,
    required this.exactAlarmSupported,
    required this.notificationsGranted,
    required this.dndAccess,
    required this.ringThroughSilent,
    required this.scheduledCount,
    this.nextAt,
    this.nextPrayer,
    this.playing = false,
    this.playingVoice,
  });

  /// المستخدم فعّل الأذان من جوه التطبيق.
  final bool enabled;

  /// «المنبهات والتنبيهات» (أندرويد ١٢ وأعلى): سويتش في إعدادات النظام.
  final bool exactAlarmAllowed;
  final bool exactAlarmSupported;

  /// صلاحية الإشعارات (أندرويد ١٣ وأعلى).
  final bool notificationsGranted;

  /// «الوصول إلى وضع عدم الإزعاج»: بيها بس نقدر نعدّي الصامت التام.
  final bool dndAccess;

  /// الخيار اللي المستخدم ظبّطه: يرن حتى لو الموبايل صامت.
  final bool ringThroughSilent;

  /// كام صلاة متسجّلة فعلاً في النظام دلوقتي.
  final int scheduledCount;

  final DateTime? nextAt;
  final String? nextPrayer;
  final bool playing;

  /// مسار الصوت اللي شغال دلوقتي، عشان الشاشة تعرف أي صوت توقف.
  final String? playingVoice;

  bool get scheduled => scheduledCount > 0;

  static AdhanStatus fromMap(Object? raw) {
    if (raw is! Map) {
      return const AdhanStatus(
        enabled: false,
        exactAlarmAllowed: false,
        exactAlarmSupported: true,
        notificationsGranted: false,
        dndAccess: false,
        ringThroughSilent: false,
        scheduledCount: 0,
      );
    }
    final Object? next = raw['nextAt'];
    return AdhanStatus(
      enabled: raw['enabled'] == true,
      exactAlarmAllowed: raw['exactAlarmAllowed'] == true,
      exactAlarmSupported: raw['exactAlarmSupported'] != false,
      notificationsGranted: raw['notificationsGranted'] == true,
      dndAccess: raw['dndAccess'] == true,
      ringThroughSilent: raw['ringThroughSilent'] == true,
      scheduledCount: raw['scheduledCount'] is num
          ? (raw['scheduledCount'] as num).toInt()
          : 0,
      nextAt: next is num ? DateTime.fromMillisecondsSinceEpoch(next.toInt()) : null,
      nextPrayer: raw['nextPrayer'] is String ? raw['nextPrayer'] as String : null,
      playing: raw['playing'] == true,
      playingVoice:
          raw['playingVoice'] is String ? raw['playingVoice'] as String : null,
    );
  }
}

/// خطأ واضح من طبقة الأذان.
class AdhanException implements Exception {
  const AdhanException(this.code, this.message);

  /// واحد من: exact_alarm_denied, notifications_denied, unsupported, unknown.
  final String code;
  final String message;

  @override
  String toString() => message;
}
