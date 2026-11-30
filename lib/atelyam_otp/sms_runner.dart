import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'api.dart';

class SmsRunner extends ChangeNotifier {
  SmsRunner(this.api, {this.onProgress});

  final OtpApi api;
  final VoidCallback? onProgress;
  static const _channel = MethodChannel('com.gurbanov.tous/sms');

  static Future<int> countParts(String message) async =>
      await _channel.invokeMethod<int>('smsParts', {'message': message}) ?? 0;

  bool running = false;
  bool waiting = false;
  bool _stopRequested = false;
  int processed = 0;
  int sent = 0;
  int failed = 0;
  int unknown = 0;
  String status = '';
  String currentPhone = '';
  DateTime? resumeAt;
  Timer? _resumeTimer;
  bool _otpOnly = false;

  void sendPendingOtps() {
    if (running || waiting || _stopRequested) return;
    unawaited(start(otpOnly: true));
  }

  Future<void> start({bool otpOnly = false}) async {
    if (running) return;
    _resumeTimer?.cancel();
    final smsPermission = await Permission.sms.request();
    if (!smsPermission.isGranted) {
      status = 'SMS izni verilmedi. Ayarlardan izin verip yeniden deneyin.';
      notifyListeners();
      return;
    }
    _stopRequested = false;
    _otpOnly = otpOnly;
    running = true;
    waiting = false;
    resumeAt = null;
    status = 'Sıradaki SMS hazırlanıyor';
    notifyListeners();
    try {
      await WakelockPlus.enable();
      while (!_stopRequested) {
        final claim = SmsClaim.fromJson(
            await api.post(otpOnly ? '/sms/claim?kind=otp' : '/sms/claim', {}));
        final job = claim.job;
        if (job == null) {
          if (claim.nextAvailableAt != null) {
            resumeAt = claim.nextAvailableAt;
            waiting = true;
            status = 'SMS parçası hakkı bekleniyor. Kalan mesajlar sırada.';
            _scheduleResume();
          } else {
            status = 'Gönderim sırası tamamlandı.';
          }
          break;
        }
        currentPhone = job.phone;
        status =
            job.kind == 'otp' ? 'OTP gönderiliyor' : 'Toplu SMS gönderiliyor';
        notifyListeners();
        var accepted = false;
        var uncertain = false;
        var errorCode = '';
        try {
          final result = await _channel.invokeMethod<String>('sendSms', {
            'phone': job.phone,
            'message': job.message,
            'expectedParts': job.partCount,
          });
          accepted = result == 'sent';
        } on PlatformException catch (error) {
          errorCode = error.code;
          uncertain = error.code == 'SMS_UNKNOWN';
        } catch (_) {
          errorCode = 'DEVICE_ERROR';
        }
        if (!uncertain) {
          await api.post('/sms/jobs/${job.id}/result', {
            'leaseToken': job.leaseToken,
            'sent': accepted,
            'errorCode': errorCode,
          });
        }
        processed++;
        if (uncertain) {
          unknown++;
        } else if (accepted) {
          sent++;
        } else {
          failed++;
        }
        onProgress?.call();
        notifyListeners();
      }
    } on OtpApiException catch (error) {
      status = '${error.message} Gönderim durdu; yeniden başlatabilirsiniz.';
      waiting = false;
    } catch (_) {
      status = 'Gönderim durdu. Bağlantıyı kontrol edip yeniden başlatın.';
      waiting = false;
    } finally {
      running = false;
      currentPhone = '';
      try {
        await WakelockPlus.disable();
      } catch (_) {}
      notifyListeners();
    }
  }

  void _scheduleResume() {
    _resumeTimer?.cancel();
    final remaining = resumeAt?.difference(DateTime.now()) ?? Duration.zero;
    _resumeTimer = Timer(
        remaining.isNegative
            ? const Duration(seconds: 2)
            : remaining + const Duration(seconds: 2), () {
      if (!_stopRequested && api.signedIn) start(otpOnly: _otpOnly);
    });
  }

  void stop() {
    _stopRequested = true;
    _resumeTimer?.cancel();
    waiting = false;
    resumeAt = null;
    status = 'Gönderim duraklatıldı.';
    notifyListeners();
  }

  void resumeIfWaiting() {
    if (!waiting || running || _stopRequested) return;
    if (resumeAt == null || !DateTime.now().isBefore(resumeAt!)) {
      start(otpOnly: _otpOnly);
    }
  }

  @override
  void dispose() {
    _resumeTimer?.cancel();
    super.dispose();
  }
}
