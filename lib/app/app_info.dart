// اسم التطبيق ونسخته، في مكان واحد.
import 'package:flutter/services.dart';
const String kAppName = 'REDA | رضا';
const String kAppVersion = '1.4.11';
const String kAppBuild = '19';
const String kAppVersionLabel = 'نسخة ١.٤.١١ (١٩)';

const MethodChannel _appInfoChannel = MethodChannel('reda/app-info');

/// Reads the installed package metadata generated from pubspec's version field.
Future<String> loadAppVersionLabel() async {
  try {
    final Map<Object?, Object?>? details =
        await _appInfoChannel.invokeMapMethod<Object?, Object?>('getAppVersion');
    final Object? version = details?['version'];
    final Object? buildNumber = details?['buildNumber'];
    if (version is! String || version.isEmpty || buildNumber == null) {
      return 'نسخة غير متاحة';
    }
    return 'نسخة ${_arabicDigits(version)} (${_arabicDigits('$buildNumber')})';
  } on PlatformException {
    return 'نسخة غير متاحة';
  } on MissingPluginException {
    return 'نسخة غير متاحة';
  }
}

String _arabicDigits(String value) {
  const String western = '0123456789';
  const String arabic = '٠١٢٣٤٥٦٧٨٩';
  return value.replaceAllMapped(RegExp(r'\d'), (Match match) {
    final int index = western.indexOf(match.group(0)!);
    return index < 0 ? match.group(0)! : arabic[index];
  });
}
