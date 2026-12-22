/// حالة الاتصال اللي التطبيق بيقرر على أساسها ينزّل ملف ولا لأ.
///
/// القاعدة واحدة في كل حتة: التنزيل على بيانات الموبايل مش بيبدأ من غير موافقة
/// صريحة من المستخدم، والحالة اللي مش واضحة بتتحسب «مش واي فاي» عشان الأمان يبقى
/// هو الافتراضي مش التخمين.
library;

import 'package:connectivity_plus/connectivity_plus.dart';

/// نوع الاتصال، بالشكل اللي يهم التنزيل: هل ده هيكلّف المستخدم فلوس.
enum ConnectionKind {
  /// واي فاي أو إيثرنت: التنزيل مسموح من غير سؤال.
  wifi,

  /// بيانات الموبايل: التنزيل ممنوع غير بعد موافقة صريحة.
  mobile,

  /// مفيش اتصال خالص.
  none,

  /// نوع مش معروف، أو السؤال نفسه فشل. بيتحسب «مش واي فاي».
  unknown,
}

/// نتيجة طلب تنزيل جاي من الواجهة.
enum DownloadStart {
  /// التنزيل بدأ.
  started,

  /// محتاج واي فاي: مفيش تنزيل لحد ما المستخدم يوافق على البيانات بنفسه.
  needsWifi,

  /// فيه تنزيل شغال لنفس الملف بالفعل.
  busy,
}

/// اللي بنسأله قبل أي تنزيل. الاختبارات بتحط بديل بيرد من غير شبكة.
abstract class ConnectionProbe {
  Future<ConnectionKind> check();
}

/// تصنيف نتيجة `connectivity_plus`.
///
/// الواي فاي أو الإيثرنت = مسموح. بيانات الموبايل لوحدها = ممنوع من غير سؤال.
/// أي حاجة تانية (VPN لوحده، بلوتوث، نوع جديد، لستة فاضية) = [ConnectionKind.unknown].
ConnectionKind classifyConnection(List<ConnectivityResult> results) {
  if (results.isEmpty) return ConnectionKind.unknown;
  if (results.contains(ConnectivityResult.wifi) ||
      results.contains(ConnectivityResult.ethernet)) {
    return ConnectionKind.wifi;
  }
  if (results.contains(ConnectivityResult.mobile)) {
    return ConnectionKind.mobile;
  }
  if (results.every((ConnectivityResult result) => result == ConnectivityResult.none)) {
    return ConnectionKind.none;
  }
  return ConnectionKind.unknown;
}

/// القراءة الحقيقية من الجهاز.
class DeviceConnectionProbe implements ConnectionProbe {
  const DeviceConnectionProbe();

  @override
  Future<ConnectionKind> check() async {
    try {
      return classifyConnection(await Connectivity().checkConnectivity());
    } catch (_) {
      // لو السؤال نفسه فشل، مش واي فاي. مفيش تخمين في حاجة بتكلّف فلوس.
      return ConnectionKind.unknown;
    }
  }
}

/// نص سبب إن مفيش تنزيل دلوقتي، حسب نوع الاتصال.
String connectionRefusalMessage(ConnectionKind connection, String noun) {
  switch (connection) {
    case ConnectionKind.mobile:
      return 'التنزيل على بيانات الموبايل مش بيبدأ من غير موافقتك.';
    case ConnectionKind.none:
      return 'مفيش اتصال بالإنترنت دلوقتي. $noun محتاج نت مرة واحدة وقت التنزيل.';
    case ConnectionKind.unknown:
      return 'مش عارفين نوع الاتصال، فمش بننزّل من غير واي فاي.';
    case ConnectionKind.wifi:
      return '';
  }
}
