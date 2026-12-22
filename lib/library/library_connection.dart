/// حالة الاتصال اللي المكتبة بتقرر على أساسها تنزيل كتاب ولا لأ.
///
/// القاعدة: التنزيل على بيانات الموبايل مش بيبدأ من غير موافقة صريحة من
/// المستخدم. والحالة اللي مش واضحة بتتحسب «مش واي فاي»، عشان الأمان يبقى هو
/// الافتراضي مش التخمين.
library;

import 'package:connectivity_plus/connectivity_plus.dart';

/// نوع الاتصال، بالشكل اللي يهم المكتبة: هل التنزيل ده هيكلّف المستخدم فلوس.
enum LibraryConnection {
  /// واي فاي أو إيثرنت: التنزيل مسموح من غير سؤال.
  wifi,

  /// بيانات الموبايل: التنزيل ممنوع غير بعد موافقة صريحة.
  mobile,

  /// مفيش اتصال خالص.
  none,

  /// نوع مش معروف، أو السؤال نفسه فشل. بيتحسب «مش واي فاي».
  unknown,
}

/// اللي المكتبة بتسأله قبل أي تنزيل. الاختبارات بتحط بديل بيرد من غير شبكة.
abstract class LibraryConnectionProbe {
  Future<LibraryConnection> check();
}

/// تصنيف نتيجة `connectivity_plus`.
///
/// الواي فاي أو الإيثرنت = مسموح. بيانات الموبايل لوحدها = ممنوع من غير سؤال.
/// أي حاجة تانية (VPN لوحده، بلوتوث، نوع جديد، لستة فاضية) = [LibraryConnection.unknown].
LibraryConnection classifyConnection(List<ConnectivityResult> results) {
  if (results.isEmpty) return LibraryConnection.unknown;
  if (results.contains(ConnectivityResult.wifi) ||
      results.contains(ConnectivityResult.ethernet)) {
    return LibraryConnection.wifi;
  }
  if (results.contains(ConnectivityResult.mobile)) {
    return LibraryConnection.mobile;
  }
  if (results.every(
    (ConnectivityResult result) => result == ConnectivityResult.none,
  )) {
    return LibraryConnection.none;
  }
  return LibraryConnection.unknown;
}

/// القراءة الحقيقية من الجهاز.
class DeviceConnectionProbe implements LibraryConnectionProbe {
  const DeviceConnectionProbe();

  @override
  Future<LibraryConnection> check() async {
    try {
      return classifyConnection(await Connectivity().checkConnectivity());
    } catch (_) {
      // لو السؤال نفسه فشل، مش واي فاي. مفيش تخمين في حاجة بتكلّف فلوس.
      return LibraryConnection.unknown;
    }
  }
}
