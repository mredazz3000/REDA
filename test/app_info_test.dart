import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:reda/app/app_info.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('version label comes from the installed package metadata', () async {
    const MethodChannel channel = MethodChannel('reda/app-info');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      expect(call.method, 'getAppVersion');
      return <String, Object?>{'version': '1.3.3', 'buildNumber': '7'};
    });

    expect(await loadAppVersionLabel(), 'نسخة ١.٣.٣ (٧)');

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
}
