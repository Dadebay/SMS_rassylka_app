import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:atelyam_otp/atelyam_otp/api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.gurbanov.tous/sms');

  test('accepts only the selected production HTTP origin remotely', () async {
    final saved = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      saved.add((call.arguments as Map)['url'] as String);
      return true;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance
        .defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final api = OtpApi();
    addTearDown(api.close);

    await api.saveRemoteServerUrl('http://216.250.11.255:7000/');
    expect(api.remoteServerUrl, 'http://216.250.11.255:7000');
    await api.saveRemoteServerUrl('https://example.com');
    expect(saved.length, 2);

    for (final url in [
      'http://example.com',
      'http://216.250.11.255:8080',
      'http://216.250.11.255:7000/other',
      'http://216.250.11.255.example.com:7000',
      'http://216.250.11.255:7000@other.example',
      'http://216.250.11.255:7000?redirect=other',
      'http://127.0.0.1:8080',
    ]) {
      await expectLater(api.saveRemoteServerUrl(url),
          throwsA(isA<OtpApiException>()), reason: url);
    }
    expect(saved.length, 2);
  });
}
