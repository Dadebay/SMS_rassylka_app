import 'dart:async';
import 'dart:convert';

import 'package:atelyam_otp/atelyam_otp/api.dart';
import 'package:atelyam_otp/atelyam_otp/sms_runner.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const permission = MethodChannel('flutter.baseflow.com/permissions/methods');
  const native = MethodChannel('com.gurbanov.tous/sms');
  const wake = 'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle';

  setUp(() {
    messenger.setMockMethodCallHandler(permission, (_) async => {Permission.sms.value: 1});
    messenger.setMockMethodCallHandler(native, (call) async {
      if (call.method == 'getServerSettings') return <String, String>{};
      if (call.method == 'deviceToken') return 'a' * 43;
      if (call.method == 'startQueueMonitor') return true;
      throw StateError('No real SMS may be sent in this test');
    });
    messenger.setMockMessageHandler(wake, (_) async => const StandardMessageCodec().encodeMessage([null]));
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(permission, null);
    messenger.setMockMethodCallHandler(native, null);
    messenger.setMockMessageHandler(wake, null);
  });

  test('automatic OTP polling is isolated from manual campaigns and honors pause', () async {
    final claims = <Uri>[];
    final claimed = Completer<void>();
    final api = OtpApi(client: MockClient((request) async {
      if (request.url.path.endsWith('/claim')) {
        claims.add(request.url);
        if (!claimed.isCompleted) claimed.complete();
        return http.Response('{"job":null,"remainingThisHour":50}', 200);
      }
      return http.Response('{}', 200);
    }));
    addTearDown(api.close);
    expect(await api.initialize(), isTrue);
    final runner = SmsRunner(api);
    addTearDown(runner.dispose);
    runner.sendPendingOtps();
    await claimed.future.timeout(const Duration(seconds: 2));
    await pumpEventQueue();
    expect(claims.single.queryParameters['kind'], 'otp');
    expect(runner.running, isFalse);
    runner.stop();
    runner.sendPendingOtps();
    await pumpEventQueue();
    expect(claims.length, 1);
    await runner.start();
    expect(claims.length, 2);
    expect(claims.last.query, isEmpty);
  });

  test('entering the app queues only unsent codes of the last week', () async {
    final resent = <String>[];
    Map<String, dynamic> code(int id, String state, Duration age, {bool canRetry = true}) => {
          'id': id, 'region': 'TM', 'sourceId': id, 'phone': '+99361000000', 'code': '0000',
          'state': state, 'canRetry': canRetry,
          'finishedAt': DateTime.now().subtract(age).toUtc().toIso8601String(),
        };
    final api = OtpApi(client: MockClient((request) async {
      if (request.url.path.endsWith('/resend')) {
        resent.add(request.url.path.split('/').reversed.elementAt(1));
        // One conflict must not stop the others.
        return http.Response('{"error":"busy"}', resent.length == 1 ? 409 : 200);
      }
      return http.Response(jsonEncode({
        'items': [
          code(1, 'waiting', const Duration(hours: 2)),
          code(2, 'waiting', const Duration(hours: 25)),
          code(3, 'failed', const Duration(hours: 1)),
          code(4, 'unknown', const Duration(days: 2)),
          code(5, 'failed', const Duration(hours: 1), canRetry: false),
          code(6, 'sent', const Duration(days: 2), canRetry: false),
          code(7, 'waiting', const Duration(days: 8)),
        ],
      }), 200);
    }));
    addTearDown(api.close);
    expect(await api.initialize(), isTrue);
    expect(await queueUnsentOtps(api), 2);
    expect(resent, ['2', '3', '4']);
  });
}
