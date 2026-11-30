import 'package:atelyam_otp/atelyam_otp/api.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.gurbanov.tous/sms');
  final monitored = <String>[];
  setUp(() {
    monitored.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'deviceToken') return 'a' * 43;
      if (call.method == 'getServerSettings') {
        return {'activeUrl': 'http://216.250.11.255:7000'};
      }
      if (call.method == 'startQueueMonitor') {
        monitored.add((call.arguments as Map)['url'] as String);
      }
      return true;
    });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null));

  test('monitor follows the authenticated server, including fallback and successful switching', () async {
    var productionAvailable = false;
    final api = OtpApi(client: MockClient((request) async => http.Response('{}',
        request.url.host == '216.250.11.255' && !productionAvailable ? 503 : 200)));
    addTearDown(api.close);
    expect(await api.initialize(), isTrue);
    expect(monitored, ['http://127.0.0.1:8080']);
    await expectLater(api.selectServer('http://216.250.11.255:7000'), throwsA(isA<OtpApiException>()));
    expect(monitored.length, 1);
    productionAvailable = true;
    await api.selectServer('http://216.250.11.255:7000');
    expect(monitored.last, 'http://216.250.11.255:7000');
  });
}
