import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:flutter/services.dart';

class OtpApiException implements Exception {
  const OtpApiException(this.message, [this.statusCode]);
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

class OtpApi {
  OtpApi({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client() {
    localBaseUrl = _validatedUrl(baseUrl ??
        const String.fromEnvironment('ATELYAM_ADMIN_API_BASE_URL',
            defaultValue: 'http://127.0.0.1:8080'));
    this.baseUrl = localBaseUrl;
  }

  final http.Client _client;
  late final String localBaseUrl;
  late String baseUrl;
  String remoteServerUrl = 'http://216.250.11.255:7000';
  bool serverFallback = false;
  static const _channel = MethodChannel('com.gurbanov.tous/sms');
  String? _deviceToken;

  bool get signedIn => _deviceToken != null;
  bool get usingRemoteServer => baseUrl != localBaseUrl;

  static String _validatedUrl(String input, {bool remoteOnly = false}) {
    final url = input.trim().replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        url.length > 300) {
      throw const OtpApiException('Geçerli bir API adresi girin.');
    }
    final localHttp = uri.scheme == 'http' &&
        (uri.host == '127.0.0.1' ||
            uri.host == 'localhost' ||
            uri.host == '10.0.2.2');
    // The deployment owner explicitly selected HTTP for this existing server.
    // Keep other remote HTTP destinations blocked.
    final productionHttp = uri.scheme == 'http' &&
        uri.host == '216.250.11.255' &&
        uri.port == 7000 &&
        uri.path.isEmpty;
    if (uri.scheme != 'https' &&
        !productionHttp &&
        (!localHttp || remoteOnly)) {
      throw const OtpApiException(
          'HTTPS veya http://216.250.11.255:7000 adresini kullanın.');
    }
    return url;
  }

  Future<void> saveRemoteServerUrl(String input) async {
    final url = _validatedUrl(input, remoteOnly: true);
    await _channel.invokeMethod<bool>('setRemoteServerUrl', {'url': url});
    remoteServerUrl = url;
  }

  Future<void> selectServer(String input) async {
    final url = _validatedUrl(input);
    final previousUrl = baseUrl;
    final token = _deviceToken;
    baseUrl = url;
    try {
      await get('/sms/dashboard');
      await _channel.invokeMethod<bool>('setActiveServerUrl', {'url': url});
      serverFallback = false;
    } catch (_) {
      baseUrl = previousUrl;
      _deviceToken = token;
      rethrow;
    }
    await _startQueueMonitor();
  }

  Future<bool> initialize() async {
    final settings =
        await _channel.invokeMapMethod<String, dynamic>('getServerSettings');
    remoteServerUrl = settings?['remoteUrl'] as String? ?? remoteServerUrl;
    final activeUrl = settings?['activeUrl'] as String? ?? '';
    baseUrl = activeUrl.isEmpty ? localBaseUrl : _validatedUrl(activeUrl);
    serverFallback = false;
    final token = (await _channel.invokeMethod<String>('deviceToken'))?.trim();
    if (token == null || token.length != 43) return false;
    _deviceToken = token;
    try {
      await get('/sms/dashboard');
    } catch (remoteError) {
      if (baseUrl == localBaseUrl) rethrow;
      baseUrl = localBaseUrl;
      _deviceToken = token;
      try {
        await get('/sms/dashboard');
      } catch (_) {
        throw remoteError;
      }
      serverFallback = true;
    }
    await _startQueueMonitor();
    return true;
  }

  Future<void> _startQueueMonitor() async {
    try {
      await _channel.invokeMethod<bool>('startQueueMonitor', {'url': baseUrl});
    } on PlatformException {
      // Notification settings must not prevent the existing foreground SMS workflow.
    }
  }

  void signOut() {
    _deviceToken = null;
  }

  Future<Map<String, dynamic>> get(String path) => _request('GET', path);
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) =>
      _request('POST', path, body: body);

  Future<Map<String, dynamic>> _request(String method, String path,
      {Map<String, dynamic>? body}) async {
    if (!signedIn) throw const OtpApiException('Oturum açın.');
    final headers = <String, String>{
      'Authorization': 'Bearer $_deviceToken',
      if (body != null) 'Content-Type': 'application/json',
    };
    try {
      final request = http.Request(method, Uri.parse('$baseUrl/api/admin$path'))
        ..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      final streamed =
          await _client.send(request).timeout(const Duration(seconds: 15));
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode == 401) signOut();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw OtpApiException(_error(response), response.statusCode);
      }
      return jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
    } on OtpApiException {
      rethrow;
    } catch (_) {
      throw OtpApiException(usingRemoteServer
          ? 'Sunucuya bağlanılamadı. API adresini ve internet bağlantısını kontrol edin.'
          : 'Bağlantı kurulamadı. USB bağlantısını ve API sunucusunu kontrol edin.');
    }
  }

  static String _error(http.Response response) {
    try {
      final data =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      return data['error']?.toString() ??
          'İstek başarısız (${response.statusCode}).';
    } catch (_) {
      return 'İstek başarısız (${response.statusCode}).';
    }
  }

  void close() => _client.close();
}

class SmsCampaign {
  SmsCampaign.fromJson(Map<String, dynamic> json)
      : id = json['id'] as String,
        message = json['message'] as String,
        partCount = json['partCount'] as int? ?? 1,
        state = json['state'] as String,
        total = json['total'] as int,
        sent = json['sent'] as int,
        failed = json['failed'] as int,
        unknown = json['unknown'] as int,
        pending = json['pending'] as int;
  final String id, message, state;
  final int partCount;
  final int total, sent, failed, unknown, pending;
}

class SmsDashboard {
  SmsDashboard.fromJson(Map<String, dynamic> json)
      : pendingOtp = json['pendingOtp'] as int,
        olderOtp = json['olderOtp'] as int,
        eligibleUsers = json['eligibleUsers'] as int,
        usedThisHour = json['usedThisHour'] as int,
        remainingThisHour = json['remainingThisHour'] as int,
        limitPerHour = json['limitPerHour'] as int,
        nextAvailableAt =
            DateTime.tryParse(json['nextAvailableAt']?.toString() ?? '')
                ?.toLocal(),
        campaign = json['campaign'] is Map<String, dynamic>
            ? SmsCampaign.fromJson(json['campaign'] as Map<String, dynamic>)
            : null;
  final int pendingOtp,
      olderOtp,
      eligibleUsers,
      usedThisHour,
      remainingThisHour,
      limitPerHour;
  final DateTime? nextAvailableAt;
  final SmsCampaign? campaign;
}

class OtpItem {
  OtpItem.fromJson(Map<String, dynamic> json)
      : id = json['id'] as int,
        region = json['region'] as String,
        phone = json['phone'] as String,
        code = json['code'] as String,
        created = DateTime.parse(json['created'] as String).toLocal();
  final int id;
  final String region, phone, code;
  final DateTime created;
  String get fullPhone => phone.startsWith('+')
      ? phone
      : '${region == 'UZ' ? '+998' : '+993'}$phone';
}

class SmsUser {
  SmsUser.fromJson(Map<String, dynamic> json)
      : id = json['id'] as int,
        phone = json['phone'] as String,
        name = json['name'] as String;
  final int id;
  final String phone, name;
}

class SmsClaim {
  SmsClaim.fromJson(Map<String, dynamic> json)
      : job = json['job'] is Map<String, dynamic>
            ? SmsClaimedJob.fromJson(json['job'] as Map<String, dynamic>)
            : null,
        nextAvailableAt =
            DateTime.tryParse(json['nextAvailableAt']?.toString() ?? '')
                ?.toLocal();
  final SmsClaimedJob? job;
  final DateTime? nextAvailableAt;
}

class SmsClaimedJob {
  SmsClaimedJob.fromJson(Map<String, dynamic> json)
      : id = json['id'] as int,
        kind = json['kind'] as String,
        phone = json['phone'] as String,
        message = json['message'] as String,
        partCount = json['partCount'] as int? ?? 1,
        leaseToken = json['leaseToken'] as String;
  final int id, partCount;
  final String kind, phone, message, leaseToken;
}

/// Puts codes from the last week that never went out back in the sending queue.
/// Waiting codes younger than a day are skipped: the server already offers
/// them, and queueing one while it is being sent would send it twice.
Future<int> queueUnsentOtps(OtpApi api) async {
  final data = await api.get('/sms/otps?limit=50&offset=0');
  final now = DateTime.now();
  var queued = 0;
  for (final json in data['items'] as List) {
    final item = SentOtp.fromJson(json as Map<String, dynamic>);
    final at = item.finishedAt;
    if (item.sent || !item.canRetry || at == null) continue;
    final age = now.difference(at);
    if (age > const Duration(days: 7) || (item.waiting && age < const Duration(days: 1))) continue;
    try {
      await api.post('/sms/otps/${item.region}/${item.sourceId}/resend', {});
      queued++;
    } on OtpApiException {
      if (!api.signedIn) rethrow;
      // Already being sent or replaced by a newer code; go on with the others.
    }
  }
  return queued;
}

class SentOtp {
  SentOtp.fromJson(Map<String, dynamic> json)
      : id = json['id'] as int,
        region = json['region'] as String,
        sourceId = json['sourceId'] as int,
        phone = json['phone'] as String,
        code = json['code'] as String,
        state = json['state'] as String,
        errorCode = json['errorCode'] as String? ?? '',
        finishedAt =
            DateTime.tryParse(json['finishedAt']?.toString() ?? '')?.toLocal(),
        canRetry = json['canRetry'] as bool? ?? false;
  final int id, sourceId;
  final String region, phone, code, state, errorCode;
  final DateTime? finishedAt;
  final bool canRetry;
  bool get sent => state == 'sent';
  bool get failed => state == 'failed';
  bool get waiting => state == 'waiting';
}
