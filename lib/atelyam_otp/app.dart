import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:intl/intl.dart';

import 'api.dart';
import 'sms_runner.dart';

const _forest = Color(0xFF102B20);
const _green = Color(0xFF205D3B);
const _mint = Color(0xFFD8EECF);
const _paper = Color(0xFFF6F8F3);
const _muted = Color(0xFF718478);
const _line = Color(0xFFE1EADF);
const _amber = Color(0xFFB17420);
const _danger = Color(0xFF9A4B37);
const _soft = Color(0xFFEAF4E6);
const _softShadow = [
  BoxShadow(color: Color(0x0F102B20), blurRadius: 18, offset: Offset(0, 6)),
];
const _tabular = [FontFeature.tabularFigures()];

class AtelyamOtpApp extends StatefulWidget {
  const AtelyamOtpApp({super.key});

  @override
  State<AtelyamOtpApp> createState() => _AtelyamOtpAppState();
}

class _AtelyamOtpAppState extends State<AtelyamOtpApp> {
  final api = OtpApi();
  bool loading = true;
  bool ready = false;
  String? setupError;
  int serverGeneration = 0;

  @override
  void initState() {
    super.initState();
    connect();
  }

  Future<void> connect() async {
    setState(() {
      loading = true;
      setupError = null;
    });
    try {
      final connected = await api.initialize();
      if (mounted) setState(() => ready = connected);
    } catch (error) {
      if (mounted) {
        setState(() {
          ready = false;
          setupError = error is OtpApiException ? error.message : 'Sunucu bağlantısı kurulamadı.';
        });
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    api.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ATELYAM OTP',
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Gilroy',
        scaffoldBackgroundColor: _paper,
        colorScheme: ColorScheme.fromSeed(seedColor: _green, surface: _paper),
        snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
        dialogTheme: DialogThemeData(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
            titleTextStyle: const TextStyle(fontFamily: 'Gilroy', color: _forest, fontSize: 21, fontWeight: FontWeight.w700)),
        textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: _green, textStyle: const TextStyle(fontFamily: 'Gilroy', fontWeight: FontWeight.w600))),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          hintStyle: const TextStyle(color: Color(0xFF9AAB9F), fontSize: 14),
          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: _line)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: _line)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: _green, width: 2)),
        ),
      ),
      home: loading
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : ready
              ? SmsHome(
                  key: ValueKey(serverGeneration),
                  api: api,
                  onAuthLost: () => setState(() => ready = false),
                  onServerChanged: () => setState(() => serverGeneration++),
                )
              : _DeviceSetup(
                  error: setupError,
                  onRetry: connect,
                  onServerSettings: (sheetContext) async {
                    final changed = await showModalBottomSheet<bool>(
                        context: sheetContext, isScrollControlled: true, backgroundColor: Colors.white, showDragHandle: true, builder: (_) => _ServerSettingsSheet(api: api));
                    if (changed == true && mounted) connect();
                  }),
    );
  }
}

class _DeviceSetup extends StatelessWidget {
  const _DeviceSetup({required this.error, required this.onRetry, required this.onServerSettings});

  final String? error;
  final VoidCallback onRetry;
  final ValueChanged<BuildContext> onServerSettings;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _forest,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: _paper, borderRadius: BorderRadius.circular(30)),
                  child: ClipRRect(borderRadius: BorderRadius.circular(22), child: Image.asset('assets/brand/atelyam-otp-logo.png', width: 80, height: 80)),
                ),
                const SizedBox(height: 28),
                const Text('ATELYAM OTP', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 34, letterSpacing: -.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0x22FFFFFF))),
                  child: Column(children: [
                    Text(error ?? 'Bu telefonun erişim anahtarı kurulmadı.', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFDDEBE0), fontSize: 15, height: 1.4)),
                    const SizedBox(height: 10),
                    const Text('Cihaz bağlantısını kurduktan sonra yeniden deneyin.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF91AD9A), fontSize: 12, height: 1.4)),
                  ]),
                ),
                const SizedBox(height: 26),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton(
                    onPressed: onRetry,
                    style: FilledButton.styleFrom(
                        backgroundColor: _mint,
                        foregroundColor: _forest,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        textStyle: const TextStyle(fontFamily: 'Gilroy', fontSize: 15, fontWeight: FontWeight.w700)),
                    child: const Text('Yeniden bağlan'),
                  ),
                ),
                const SizedBox(height: 12),
                TextButton.icon(
                    onPressed: () => onServerSettings(context),
                    icon: const HugeIcon(icon: HugeIcons.strokeRoundedServerCog, color: _mint, size: 17),
                    label: const Text('Sunucu ayarları', style: TextStyle(color: _mint))),
              ]),
            ),
          ),
        ),
      );
}

class SmsHome extends StatefulWidget {
  const SmsHome({super.key, required this.api, required this.onAuthLost, required this.onServerChanged});
  final OtpApi api;
  final VoidCallback onAuthLost;
  final VoidCallback onServerChanged;

  @override
  State<SmsHome> createState() => _SmsHomeState();
}

class _SmsHomeState extends State<SmsHome> with WidgetsBindingObserver {
  static const _refreshOptions = [5, 10, 12, 30, 60];
  static const _settingsChannel = MethodChannel('com.gurbanov.tous/sms');
  late final SmsRunner runner;
  final message = TextEditingController();
  final search = TextEditingController();
  SmsDashboard? dashboard;
  List<SentOtp> otps = [];
  int failedCount = 0;
  String? retrying;
  List<SmsUser> users = [];
  int tab = 0;
  int otpOffset = 0;
  int userOffset = 0;
  int userTotal = 0;
  bool otpHasMore = false;
  bool userHasMore = false;
  bool loadingOtp = false;
  bool queueingUnsent = false;
  bool loadingUsers = false;
  bool usersLoaded = false;
  int usersRequestVersion = 0;
  int previewVersion = 0;
  int? draftParts;
  bool creatingCampaign = false;
  String? loadError;
  Timer? refreshTimer;
  Timer? searchTimer;
  Timer? previewTimer;
  int refreshSeconds = 12;
  bool? notificationsEnabled;
  bool? batteryUnrestricted;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: _paper,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ));
    WidgetsBinding.instance.addObserver(this);
    runner = SmsRunner(widget.api, onProgress: () {
      loadDashboard();
      loadOtps(reset: true);
    });
    runner.addListener(_runnerChanged);
    _sendUnsentOtps();
    loadOtps(reset: true);
    _scheduleRefresh();
    _loadRefreshSeconds();
    _loadNotificationStatus();
  }

  Future<void> _loadNotificationStatus() async {
    try {
      final status = await _settingsChannel.invokeMapMethod<String, dynamic>('queueMonitorStatus');
      if (!mounted) return;
      setState(() {
        notificationsEnabled = status?['notificationsEnabled'] == true;
        batteryUnrestricted = status?['batteryUnrestricted'] == true;
      });
    } on PlatformException {
      // Keep SMS sending usable if Android settings cannot be read.
    }
  }

  Future<void> _configureNotifications() async {
    try {
      await _settingsChannel.invokeMethod<bool>(notificationsEnabled == false
          ? 'openQueueNotificationSettings' : 'requestQueueBackgroundAccess');
    } on PlatformException {
      showError(const OtpApiException('Telefon ayarlarından bildirim ve pil izinlerini kontrol edin.'));
    }
  }

  void _scheduleRefresh() {
    refreshTimer?.cancel();
    refreshTimer = Timer.periodic(Duration(seconds: refreshSeconds), (_) {
      loadDashboard();
      if (tab == 0) loadOtps(reset: true);
    });
  }

  Future<void> _loadRefreshSeconds() async {
    try {
      final saved = await _settingsChannel.invokeMethod<int>('getOtpRefreshSeconds');
      if (!mounted || !_refreshOptions.contains(saved)) return;
      setState(() => refreshSeconds = saved!);
      _scheduleRefresh();
    } catch (_) {
      // Keep the default interval if the device preference is unreadable.
    }
  }

  Future<void> _setRefreshSeconds(int seconds) async {
    try {
      await _settingsChannel.invokeMethod<int>('setOtpRefreshSeconds', {'seconds': seconds});
      if (!mounted) return;
      setState(() => refreshSeconds = seconds);
      _scheduleRefresh();
    } catch (_) {
      showError(const OtpApiException('Yenileme süresi kaydedilemedi.'));
    }
  }

  void _runnerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadNotificationStatus();
      _scheduleRefresh();
      _sendUnsentOtps();
      if (tab == 0) loadOtps(reset: true);
      runner.resumeIfWaiting();
    } else {
      refreshTimer?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    refreshTimer?.cancel();
    searchTimer?.cancel();
    previewTimer?.cancel();
    runner.removeListener(_runnerChanged);
    runner.stop();
    runner.dispose();
    message.dispose();
    search.dispose();
    super.dispose();
  }

  void showError(Object error) {
    if (!mounted) return;
    final text = error is OtpApiException ? error.message : 'İşlem tamamlanamadı.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: const Color(0xFF9A4B37)));
    if (!widget.api.signedIn) widget.onAuthLost();
  }

  /// Entering the app sends what is left; loadDashboard starts the sending.
  Future<void> _sendUnsentOtps() async {
    if (queueingUnsent) return;
    queueingUnsent = true;
    try {
      if (await queueUnsentOtps(widget.api) > 0) await loadOtps(reset: true);
    } catch (_) {
      // loadDashboard below shows the connection problem.
    } finally {
      queueingUnsent = false;
    }
    await loadDashboard();
  }

  Future<void> loadDashboard() async {
    try {
      final data = await widget.api.get('/sms/dashboard');
      if (mounted) {
        setState(() {
          dashboard = SmsDashboard.fromJson(data);
          loadError = null;
        });
        if (dashboard!.pendingOtp > 0 &&
            WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
          runner.sendPendingOtps();
        }
      }
    } catch (error) {
      if (mounted) setState(() => loadError = error.toString());
    }
  }

  Future<void> loadOtps({required bool reset}) async {
    if (loadingOtp) return;
    setState(() => loadingOtp = true);
    try {
      final offset = reset ? 0 : otpOffset;
      final data = await widget.api.get('/sms/otps?limit=10&offset=$offset');
      final next = (data['items'] as List).map((item) => SentOtp.fromJson(item as Map<String, dynamic>)).toList();
      if (mounted) {
        setState(() {
          otps = reset ? next : [...otps, ...next];
          otpOffset = data['nextOffset'] as int;
          otpHasMore = data['hasMore'] as bool;
          failedCount = data['failedCount'] as int? ?? 0;
        });
      }
    } catch (error) {
      if (mounted) showError(error);
    } finally {
      if (mounted) setState(() => loadingOtp = false);
    }
  }

  Future<void> retryOtp(SentOtp item) async {
    if (retrying != null) return;
    setState(() => retrying = '${item.region}-${item.sourceId}');
    try {
      await widget.api.post('/sms/otps/${item.region}/${item.sourceId}/resend', {});
      await loadDashboard();
      await loadOtps(reset: true);
      runner.start();
    } catch (error) {
      showError(error);
    } finally {
      if (mounted) setState(() => retrying = null);
    }
  }

  Future<void> loadUsers({required bool reset}) async {
    if (!reset && loadingUsers) return;
    final requestVersion = reset ? ++usersRequestVersion : usersRequestVersion;
    setState(() {
      loadingUsers = true;
      if (reset) {
        users = [];
        userHasMore = false;
      }
    });
    try {
      final offset = reset ? 0 : userOffset;
      final query = Uri.encodeQueryComponent(search.text.trim());
      final data = await widget.api.get('/sms/users?query=$query&limit=25&offset=$offset');
      final next = (data['items'] as List).map((item) => SmsUser.fromJson(item as Map<String, dynamic>)).toList();
      if (mounted && requestVersion == usersRequestVersion) {
        setState(() {
          users = reset ? next : [...users, ...next];
          userOffset = data['nextOffset'] as int;
          userTotal = data['total'] as int;
          userHasMore = data['hasMore'] as bool;
          usersLoaded = true;
        });
      }
    } catch (error) {
      if (mounted && requestVersion == usersRequestVersion) showError(error);
    } finally {
      if (mounted && requestVersion == usersRequestVersion) {
        setState(() => loadingUsers = false);
      }
    }
  }

  void onSearch(String value) {
    searchTimer?.cancel();
    usersLoaded = false;
    searchTimer = Timer(const Duration(milliseconds: 350), () => loadUsers(reset: true));
  }

  void onMessageChanged(String value) {
    previewTimer?.cancel();
    final version = ++previewVersion;
    final text = value.trim();
    setState(() => draftParts = null);
    if (text.isEmpty) return;
    previewTimer = Timer(const Duration(milliseconds: 250), () async {
      try {
        final parts = await SmsRunner.countParts(text);
        if (mounted && version == previewVersion) {
          setState(() => draftParts = parts);
        }
      } catch (_) {
        if (mounted && version == previewVersion) {
          setState(() => draftParts = -1);
        }
      }
    });
  }

  Future<void> createCampaign() async {
    if (creatingCampaign || dashboard == null) return;
    final text = message.text.trim();
    if (text.isEmpty || text.length > 320) {
      showError(const OtpApiException('Mesaj en fazla 320 karakter olabilir.'));
      return;
    }
    late final int parts;
    try {
      parts = await SmsRunner.countParts(text);
    } catch (_) {
      showError(const OtpApiException('SMS uzunluğu hesaplanamadı. Tekrar deneyin.'));
      return;
    }
    if (parts < 1 || parts > 5) {
      showError(const OtpApiException('Mesaj en fazla 5 SMS parçası olabilir.'));
      return;
    }
    if (!mounted) return;
    final people = dashboard!.eligibleUsers;
    final totalParts = people * parts;
    final approved = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('Toplu SMS gönderilsin mi?'),
              content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: _paper, borderRadius: BorderRadius.circular(14), border: Border.all(color: _line)),
                  child: Text(text, maxLines: 6, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _forest, fontSize: 14, height: 1.45)),
                ),
                const SizedBox(height: 16),
                _summaryRow('Alıcı', '$people kullanıcı'),
                _summaryRow('Kişi başına', '$parts SMS parçası'),
                _summaryRow('Toplam', '$totalParts parça'),
                _summaryRow('Tahmini süre', '~${(totalParts / 50).ceil()} saat (50 parça/saat)'),
              ]),
              actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    style: FilledButton.styleFrom(
                        backgroundColor: _green, padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
                    child: const Text('Gönderimi başlat'))
              ],
            ));
    if (approved != true) return;
    setState(() => creatingCampaign = true);
    try {
      await widget.api.post('/sms/campaigns', {'requestId': _newRequestId(), 'message': text, 'partCount': parts});
      message.clear();
      setState(() => draftParts = null);
      await loadDashboard();
      runner.start();
    } catch (error) {
      showError(error);
    } finally {
      if (mounted) setState(() => creatingCampaign = false);
    }
  }

  Future<void> setCampaignState(String state) async {
    final campaign = dashboard?.campaign;
    if (campaign == null) return;
    try {
      await widget.api.post('/sms/campaigns/${campaign.id}/state', {'state': state});
      if (state == 'paused') runner.stop();
      await loadDashboard();
      if (state == 'active') runner.start();
    } catch (error) {
      showError(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      bottomNavigationBar: _bottomNav(),
      body: SafeArea(
          child: Column(children: [
        _quota(),
        if (loadError != null) _loadError(),
        Expanded(
            child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: KeyedSubtree(
                    key: ValueKey(tab),
                    child: switch (tab) {
                      0 => _otpTab(),
                      1 => _campaignTab(),
                      _ => _usersTab(),
                    }))),
      ])),
    );
  }

  Widget _loadError() => Container(
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: const Color(0xFFFFEDE7), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          const HugeIcon(icon: HugeIcons.strokeRoundedInformationCircle, color: Color(0xFF9A4B37), size: 18),
          const SizedBox(width: 9),
          const Expanded(child: Text('Sunucuya bağlanılamadı.', style: TextStyle(color: Color(0xFF713C30), fontSize: 12))),
          TextButton(onPressed: loadDashboard, child: const Text('Yenile')),
        ]),
      );

  Future<void> _openServerSettings() async {
    if (runner.running || runner.waiting) {
      showError(const OtpApiException('Sunucu değiştirmeden önce SMS gönderimini durdurun.'));
      return;
    }
    final changed =
        await showModalBottomSheet<bool>(context: context, isScrollControlled: true, backgroundColor: Colors.white, showDragHandle: true, builder: (_) => _ServerSettingsSheet(api: widget.api));
    if (changed == true && mounted) widget.onServerChanged();
  }

  Widget _quota() {
    final info = dashboard;
    final used = info?.usedThisHour ?? 0;
    final remaining = info?.remainingThisHour ?? 50;
    final progress = (used / 50).clamp(0.0, 1.0);
    final busy = runner.running || runner.waiting || runner.status.isNotEmpty;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 2),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF1B4632), _forest], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Color(0x26102B20), blurRadius: 18, offset: Offset(0, 8)),
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: _paper, borderRadius: BorderRadius.circular(8)),
            child: Image.asset('assets/brand/atelyam-otp-logo.png'),
          ),
          const SizedBox(width: 9),
          const Expanded(child: Text('Saatlik SMS hakkı', style: TextStyle(color: Color(0xFFC5D9C9), fontSize: 12, fontWeight: FontWeight.w600))),
          IconButton(
              tooltip: 'Sunucu ayarları',
              onPressed: _openServerSettings,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 32, height: 32),
              icon: const HugeIcon(icon: HugeIcons.strokeRoundedServerCog, color: _mint, size: 17)),
          const SizedBox(width: 7),
          Text('$remaining', style: const TextStyle(color: Colors.white, fontSize: 23, height: 1, fontWeight: FontWeight.w700, fontFeatures: _tabular)),
          const Text(' / 50', style: TextStyle(color: Color(0xFFA7C0AE), fontSize: 12)),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 3,
            backgroundColor: const Color(0xFF315441),
            valueColor: const AlwaysStoppedAnimation(_mint),
          ),
        ),
        if (info?.nextAvailableAt != null && remaining == 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Yeni hak: ${DateFormat('HH:mm').format(info!.nextAvailableAt!)}', style: const TextStyle(color: _mint, fontSize: 12, fontWeight: FontWeight.w600)),
          ),
        if (busy) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
            decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              HugeIcon(
                  icon: runner.running
                      ? HugeIcons.strokeRoundedRefresh
                      : runner.waiting
                          ? HugeIcons.strokeRoundedClock01
                          : HugeIcons.strokeRoundedInformationCircle,
                  color: _mint,
                  size: 16),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  runner.currentPhone.isEmpty ? runner.status : '${runner.status} · ${runner.currentPhone}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFFD5E8D8), fontSize: 12, height: 1.3),
                ),
              ),
              if (runner.running || runner.waiting)
                TextButton(
                    onPressed: runner.stop,
                    style: TextButton.styleFrom(
                        foregroundColor: _mint, minimumSize: const Size(48, 34), backgroundColor: const Color(0x22FFFFFF), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                    child: const Text('Dur', style: TextStyle(fontSize: 12))),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _bottomNav() {
    final labels = ['OTP kodları', 'Toplu SMS', 'Kullanıcılar'];
    final icons = [
      HugeIcons.strokeRoundedKey01,
      HugeIcons.strokeRoundedSend,
      HugeIcons.strokeRoundedUserGroup,
    ];
    final pendingOtp = dashboard?.pendingOtp ?? 0;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _line)),
        boxShadow: [
          BoxShadow(color: Color(0x0D102B20), blurRadius: 16, offset: Offset(0, -4)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 74,
          child: Row(children: [
            for (var index = 0; index < labels.length; index++)
              Expanded(
                child: Semantics(
                  selected: tab == index,
                  label: labels[index],
                  child: InkWell(
                    onTap: () {
                      setState(() => tab = index);
                      if (index == 0) loadOtps(reset: true);
                      if (index == 2 && !usersLoaded) loadUsers(reset: true);
                    },
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          width: tab == index ? 64 : 48,
                          height: 32,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: tab == index ? _mint : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Badge(
                            isLabelVisible: index == 0 && pendingOtp > 0,
                            backgroundColor: _danger,
                            label: Text(pendingOtp > 99 ? '99+' : '$pendingOtp', style: const TextStyle(fontSize: 9)),
                            child: HugeIcon(
                              icon: icons[index],
                              size: 20,
                              color: tab == index ? _forest : _muted,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(labels[index],
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: tab == index ? FontWeight.w700 : FontWeight.w500,
                              color: tab == index ? _forest : _muted,
                            )),
                      ],
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  // ---------- shared building blocks ----------
  Widget _header(String title, String subtitle, {Widget? trailing}) => Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 30, height: 1.1, color: _forest, letterSpacing: -.6, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(subtitle, style: const TextStyle(color: _muted, fontSize: 13)),
        ])),
        if (trailing != null) trailing,
      ]);

  Widget _card({required Widget child, EdgeInsets padding = const EdgeInsets.all(18), Color color = Colors.white}) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(22), border: Border.all(color: _line), boxShadow: _softShadow),
        child: child,
      );

  Widget _sectionTitle(String text, {Widget? trailing}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(color: _forest, fontSize: 17, fontWeight: FontWeight.w700))),
          if (trailing != null) trailing,
        ]),
      );

  Widget _chip(String text, {Color color = _green, Color? background}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: background ?? color.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
      );

  Widget _note(String text, {Color color = _muted, bool icon = true}) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (icon)
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: HugeIcon(icon: HugeIcons.strokeRoundedInformationCircle, size: 15, color: color),
          ),
        if (icon) const SizedBox(width: 8),
        Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 12, height: 1.45))),
      ]);

  Widget _summaryRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 104, child: Text(label, style: const TextStyle(color: _muted, fontSize: 13))),
          Expanded(child: Text(value, style: const TextStyle(color: _forest, fontSize: 13, fontWeight: FontWeight.w700))),
        ]),
      );

  Widget _stat(String label, int value, Color color) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$value', style: TextStyle(color: color, fontSize: 20, height: 1.1, fontFeatures: _tabular, fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Text(label, style: TextStyle(color: color.withValues(alpha: .85), fontSize: 11, fontWeight: FontWeight.w600)),
          ]),
        ),
      );

  // ---------- OTP tab ----------
  String _ago(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inSeconds < 60) return 'az önce';
    if (diff.inMinutes < 60) return '${diff.inMinutes} dk önce';
    if (diff.inHours < 24) return '${diff.inHours} sa önce';
    return '${diff.inDays} gün önce';
  }

  String _errorText(String code) => switch (code) {
        '' => 'Gönderilemedi',
        'SMS_UNKNOWN' => 'Sonuç doğrulanamadı',
        'DEVICE_ERROR' => 'Cihaz hatası',
        'RESULT_ERROR_NO_SERVICE' => 'Şebeke yok',
        'RESULT_ERROR_RADIO_OFF' => 'Uçak modu açık',
        'RESULT_ERROR_GENERIC_FAILURE' => 'Operatör hatası',
        _ => code,
      };

  Widget _otpTab() {
    final pending = dashboard?.pendingOtp ?? 0;
    return RefreshIndicator(
      onRefresh: () async {
        await loadDashboard();
        await loadOtps(reset: true);
      },
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(20, 22, 20, 36), children: [
        if (notificationsEnabled != null) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: _line), borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Otomatik gönderim', style: TextStyle(color: _forest, fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 5),
              Text(notificationsEnabled == false
                  ? 'Kodların uygulama kapalıyken de gitmesi için bildirimleri açın.'
                  : batteryUnrestricted == false
                      ? 'Kodların ekran kilitliyken de gitmesi için arka plan erişimine izin verin. Pil kullanımı artabilir.'
                      : 'OTP kodları uygulama kapalıyken de kendiliğinden gönderilir. Toplu SMS için uygulamayı açın.',
                  style: const TextStyle(color: _muted, fontSize: 12, height: 1.4)),
              if (notificationsEnabled == false || batteryUnrestricted == false)
                TextButton(onPressed: _configureNotifications,
                    child: Text(notificationsEnabled == false ? 'Bildirimleri aç' : 'Arka plan erişimine izin ver')),
            ]),
          ),
          const SizedBox(height: 18),
        ],
        Row(children: [
          const Expanded(child: Text('OTP kodları', style: TextStyle(color: _forest, fontSize: 23, fontWeight: FontWeight.w700))),
          PopupMenuButton<int>(
            tooltip: 'OTP yenileme aralığı',
            initialValue: refreshSeconds,
            onSelected: _setRefreshSeconds,
            itemBuilder: (_) => [
              for (final seconds in _refreshOptions) PopupMenuItem(value: seconds, child: Text('$seconds saniye')),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: _line), borderRadius: BorderRadius.circular(12)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const HugeIcon(icon: HugeIcons.strokeRoundedClock01, size: 14, color: _green),
                const SizedBox(width: 4),
                Text('$refreshSeconds sn', style: const TextStyle(color: _forest, fontSize: 12, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
          IconButton(
              tooltip: 'Yenile',
              visualDensity: VisualDensity.compact,
              onPressed: () {
                loadDashboard();
                loadOtps(reset: true);
              },
              icon: const HugeIcon(icon: HugeIcons.strokeRoundedRefresh, color: _green, size: 19)),
        ]),
        if (pending > 0 || failedCount > 0) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 14, children: [
            if (pending > 0) Text('$pending sırada bekliyor', style: const TextStyle(color: _amber, fontSize: 12)),
            if (failedCount > 0) Text('$failedCount hatalı (24 sa)', style: const TextStyle(color: _danger, fontSize: 12)),
          ]),
        ],
        if (pending > 0) ...[
          const SizedBox(height: 12),
          const Text('Yeni OTP kodları otomatik gönderilir.',
              style: TextStyle(color: _green, fontSize: 13, fontWeight: FontWeight.w600)),
        ],
        const SizedBox(height: 18),
        if (loadingOtp && otps.isEmpty) const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
        if (!loadingOtp && otps.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Center(child: Text('Henüz kod yok.', style: TextStyle(color: _muted, fontSize: 13)))),
        for (final item in otps) _otpRow(item),
        if (otpHasMore) Center(child: TextButton(onPressed: loadingOtp ? null : () => loadOtps(reset: false), child: const Text('Daha fazla göster'))),
      ]),
    );
  }

  Widget _otpRow(SentOtp item) {
    final ok = item.sent;
    final color = ok
        ? _green
        : item.failed
            ? _danger
            : _amber;
    final isRetrying = retrying == '${item.region}-${item.sourceId}';
    final time = item.finishedAt;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: ok ? _line : color.withValues(alpha: .35)), boxShadow: _softShadow, borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        Row(children: [
          Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(13)),
              child: HugeIcon(icon: ok ? HugeIcons.strokeRoundedCheckmarkCircle01 : HugeIcons.strokeRoundedInformationCircle, color: color, size: 22)),
          const SizedBox(width: 12),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.phone, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _forest, fontSize: 15, fontFeatures: _tabular, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(time == null ? '—' : '${DateFormat('dd.MM HH:mm').format(time)} · ${_ago(time)}', style: const TextStyle(color: _muted, fontSize: 12)),
          ])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            _chip(
                ok
                    ? 'Gönderildi'
                    : item.failed
                        ? 'Hata'
                        : item.waiting
                            ? 'Bekliyor'
                            : 'Belirsiz',
                color: color),
            if (item.code.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(item.code, style: const TextStyle(color: _muted, fontSize: 13, fontFeatures: _tabular, letterSpacing: 2, fontWeight: FontWeight.w600)),
            ],
          ]),
        ]),
        if (!ok) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            decoration: BoxDecoration(color: color.withValues(alpha: .08), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              Expanded(
                  child: Text(item.waiting ? 'Henüz gönderilmedi' : item.state == 'unknown' && item.errorCode.isEmpty ? _errorText('SMS_UNKNOWN') : _errorText(item.errorCode),
                      style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600))),
              if (item.canRetry)
                FilledButton.icon(
                    onPressed: retrying != null ? null : () => retryOtp(item),
                    icon: isRetrying
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const HugeIcon(icon: HugeIcons.strokeRoundedRefresh, size: 15),
                    label: Text(item.waiting ? 'Gönder' : 'Tekrar gönder'),
                    style: FilledButton.styleFrom(
                        backgroundColor: color,
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                        textStyle: const TextStyle(fontFamily: 'Gilroy', fontSize: 12, fontWeight: FontWeight.w700)))
              else
                Text(item.waiting ? 'Gönderiliyor' : 'Kod artık geçerli değil', style: const TextStyle(color: _muted, fontSize: 11)),
            ]),
          ),
        ],
      ]),
    );
  }

  // ---------- Campaign tab ----------
  Widget _campaignTab() {
    final campaign = dashboard?.campaign;
    final partsOk = draftParts != null && draftParts! >= 1 && draftParts! <= 5;
    final partsBad = draftParts != null && !partsOk;
    final people = dashboard?.eligibleUsers ?? 0;
    final totalParts = partsOk ? people * draftParts! : 0;
    return ListView(padding: const EdgeInsets.fromLTRB(20, 22, 20, 36), children: [
      _header('Toplu SMS', '${dashboard?.eligibleUsers ?? '—'} kayıtlı kullanıcıya ulaşın'),
      const SizedBox(height: 20),
      if (campaign != null) _campaignProgress(campaign),
      if (campaign != null) const SizedBox(height: 22),
      _card(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _sectionTitle('Yeni mesaj', trailing: _chip('${message.text.length}/320', color: message.text.length > 320 ? _amber : _green)),
        TextField(
            controller: message,
            inputFormatters: [
              TextInputFormatter.withFunction((oldValue, newValue) => newValue.text.length <= 320 ? newValue : oldValue),
            ],
            minLines: 5,
            maxLines: 8,
            onChanged: onMessageChanged,
            style: const TextStyle(fontSize: 15, height: 1.45, color: _forest),
            decoration: const InputDecoration(hintText: 'Müşterilerinize göndermek istediğiniz mesajı yazın…', fillColor: _paper, alignLabelWithHint: true)),
        const SizedBox(height: 14),
        Row(children: [
          for (var i = 1; i <= 5; i++) ...[
            Expanded(
                child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 6,
              decoration: BoxDecoration(
                  color: draftParts == null
                      ? _line
                      : i <= draftParts!
                          ? (partsBad ? _amber : _green)
                          : _line,
                  borderRadius: BorderRadius.circular(4)),
            )),
            if (i < 5) const SizedBox(width: 5),
          ],
        ]),
        const SizedBox(height: 10),
        _note(
            draftParts == null
                ? message.text.trim().isEmpty
                    ? 'En fazla 320 karakter · 50 SMS parçası/saat'
                    : 'Parça sayısı hesaplanıyor…'
                : partsBad
                    ? 'En fazla 5 SMS parçası gönderebilirsiniz'
                    : '$draftParts SMS parçası / kişi · 50 parça/saat',
            color: partsBad ? _amber : _muted),
        if (partsOk) ...[
          const SizedBox(height: 16),
          Row(children: [
            _stat('Alıcı', people, _green),
            const SizedBox(width: 8),
            _stat('Toplam parça', totalParts, _forest),
            const SizedBox(width: 8),
            _stat('Tahmini saat', (totalParts / 50).ceil(), _amber),
          ]),
        ],
        const SizedBox(height: 18),
        _actionButton(
            'Tüm kullanıcılara SMS gönder',
            HugeIcons.strokeRoundedSend,
            creatingCampaign ||
                    dashboard == null ||
                    message.text.trim().isEmpty ||
                    draftParts == null ||
                    draftParts! < 1 ||
                    draftParts! > 5 ||
                    (campaign != null && campaign.pending > 0 && campaign.state != 'completed')
                ? null
                : createCampaign),
      ])),
      const SizedBox(height: 16),
      _note('Gönderim telefonun varsayılan SMS hattından yapılır. Sıra sunucuda saklanır; uygulama kapanırsa kaldığı yerden devam edebilirsiniz.'),
    ]);
  }

  Widget _campaignProgress(SmsCampaign campaign) {
    final completed = campaign.sent + campaign.failed + campaign.unknown;
    final ratio = campaign.total == 0 ? 0.0 : completed / campaign.total;
    final done = campaign.state == 'completed';
    final paused = campaign.state == 'paused';
    return _card(
      color: _mint.withValues(alpha: .55),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(done ? 'Son kampanya' : 'Aktif kampanya', style: const TextStyle(color: _forest, fontSize: 17, fontWeight: FontWeight.w700))),
          _chip(
              done
                  ? 'Tamamlandı'
                  : paused
                      ? 'Duraklatıldı'
                      : 'Devam ediyor',
              color: done
                  ? _green
                  : paused
                      ? _amber
                      : _forest,
              background: Colors.white),
          if (!done) ...[
            const SizedBox(width: 8),
            Material(
              color: Colors.white,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => setCampaignState(paused ? 'active' : 'paused'),
                child: Tooltip(
                  message: paused ? 'Devam et' : 'Duraklat',
                  child: SizedBox(width: 36, height: 36, child: Center(child: HugeIcon(icon: paused ? HugeIcons.strokeRoundedPlay : HugeIcons.strokeRoundedPause, color: _forest, size: 16))),
                ),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .7), borderRadius: BorderRadius.circular(14)),
          child: Text(campaign.message, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _forest, fontSize: 13, height: 1.4)),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('${campaign.partCount} SMS parçası / kişi', style: const TextStyle(color: Color(0xFF4A6B52), fontSize: 12)),
        ),
        const SizedBox(height: 14),
        ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: ratio, backgroundColor: const Color(0xFFA9D5A8), minHeight: 9, valueColor: const AlwaysStoppedAnimation(_green))),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: Text('$completed / ${campaign.total} işlendi', style: const TextStyle(color: _forest, fontSize: 13, fontWeight: FontWeight.w700))),
          Text('%${(ratio * 100).round()}', style: const TextStyle(color: _forest, fontSize: 13, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          _stat('Gönderildi', campaign.sent, _green),
          const SizedBox(width: 8),
          _stat('Başarısız', campaign.failed, _danger),
          const SizedBox(width: 8),
          _stat('Belirsiz', campaign.unknown, _amber),
        ]),
        if (campaign.state == 'active' && campaign.pending > 0 && !runner.running && !runner.waiting) ...[
          const SizedBox(height: 14),
          _actionButton('Gönderime devam et', HugeIcons.strokeRoundedPlay, runner.start),
        ],
      ]),
    );
  }

  // ---------- Users tab ----------
  Widget _usersTab() {
    final hasFooter = users.isEmpty || userHasMore;
    return RefreshIndicator(
      onRefresh: () => loadUsers(reset: true),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 36),
        itemCount: 1 + users.length + (hasFooter ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _header('Kullanıcılar', loadingUsers ? 'Kullanıcılar yükleniyor…' : '$userTotal SMS alabilecek hesap'),
              const SizedBox(height: 18),
              TextField(
                  controller: search,
                  onChanged: onSearch,
                  decoration: InputDecoration(
                      prefixIcon: const Center(widthFactor: 1, heightFactor: 1, child: HugeIcon(icon: HugeIcons.strokeRoundedSearch01, size: 19, color: _muted)),
                      hintText: 'Telefon veya ad ara',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: _line)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: _line)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: _green, width: 2)))),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                    onPressed: () => setState(() => tab = 1),
                    icon: const HugeIcon(icon: HugeIcons.strokeRoundedSend, size: 16, color: _forest),
                    label: const Text('Tümüne SMS hazırla'),
                    style: FilledButton.styleFrom(
                        backgroundColor: _mint,
                        foregroundColor: _forest,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        textStyle: const TextStyle(fontFamily: 'Gilroy', fontWeight: FontWeight.w700))),
              ),
              const SizedBox(height: 18),
            ]);
          }
          if (index <= users.length) return _userRow(users[index - 1]);
          if (loadingUsers) {
            return const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator()));
          }
          if (!usersLoaded) {
            return Center(child: TextButton(onPressed: () => loadUsers(reset: true), child: const Text('Kullanıcıları yeniden yükle')));
          }
          if (users.isEmpty) {
            return _empty(HugeIcons.strokeRoundedUserGroup, 'Kullanıcı bulunamadı', 'Aramayı değiştirip tekrar deneyin.');
          }
          return Center(child: TextButton(onPressed: () => loadUsers(reset: false), child: const Text('Daha fazla kullanıcı göster')));
        },
      ),
    );
  }

  Widget _userRow(SmsUser user) {
    const palette = [
      (Color(0xFFE2EBE0), Color(0xFF205D3B)),
      (Color(0xFFFFEBD2), Color(0xFF9A5B14)),
      (Color(0xFFDDEBF5), Color(0xFF2B5F85)),
      (Color(0xFFF1E2F0), Color(0xFF80447C)),
    ];
    final tone = palette[user.phone.hashCode.abs() % palette.length];
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.fromLTRB(12, 11, 14, 11),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: _line), boxShadow: _softShadow, borderRadius: BorderRadius.circular(18)),
      child: Row(children: [
        Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: tone.$1, borderRadius: BorderRadius.circular(14)),
            child: Text((user.name.isEmpty ? user.phone.substring(4, 5) : user.name.substring(0, 1)).toUpperCase(), style: TextStyle(color: tone.$2, fontSize: 19, fontWeight: FontWeight.w700))),
        const SizedBox(width: 12),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(user.name.isEmpty ? user.phone : user.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _forest, fontSize: 15, fontWeight: FontWeight.w700)),
          if (user.name.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(user.phone, style: const TextStyle(color: _muted, fontSize: 12, fontFeatures: _tabular)),
          ],
        ])),
        const HugeIcon(icon: HugeIcons.strokeRoundedCheckmarkCircle01, size: 18, color: Color(0xFF6A9F74)),
      ]),
    );
  }

  Widget _actionButton(String text, List<List<dynamic>> icon, VoidCallback? onPressed) => SizedBox(
        width: double.infinity,
        height: 56,
        child: FilledButton.icon(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFFD5DFD6),
                disabledForegroundColor: const Color(0xFF8A9B8E),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            icon: HugeIcon(icon: icon, size: 18),
            label: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
      );

  Widget _empty(List<List<dynamic>> icon, String title, String subtitle) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(children: [
          Container(width: 72, height: 72, decoration: const BoxDecoration(color: _soft, shape: BoxShape.circle), child: Center(child: HugeIcon(icon: icon, color: const Color(0xFF6A9F74), size: 30))),
          const SizedBox(height: 16),
          Text(title, style: const TextStyle(color: _forest, fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: _muted, fontSize: 13)),
        ]),
      );
}

class _ServerSettingsSheet extends StatefulWidget {
  const _ServerSettingsSheet({required this.api});

  final OtpApi api;

  @override
  State<_ServerSettingsSheet> createState() => _ServerSettingsSheetState();
}

class _ServerSettingsSheetState extends State<_ServerSettingsSheet> {
  late final TextEditingController address;
  bool busy = false;
  String? error;
  String? saved;

  @override
  void initState() {
    super.initState();
    address = TextEditingController(text: widget.api.remoteServerUrl);
  }

  @override
  void dispose() {
    address.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      busy = true;
      error = null;
      saved = null;
    });
    try {
      await widget.api.saveRemoteServerUrl(address.text);
      if (mounted) {
        setState(() => saved = 'Adres kaydedildi. Bağlantı değiştirilmedi.');
      }
    } catch (failure) {
      if (mounted) {
        setState(() => error = failure is OtpApiException ? failure.message : 'Adres kaydedilemedi.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _selectRemote() async {
    setState(() {
      busy = true;
      error = null;
      saved = null;
    });
    try {
      await widget.api.saveRemoteServerUrl(address.text);
      if (!widget.api.signedIn) {
        throw const OtpApiException('Bu telefonun erişim anahtarı kurulmadı.');
      }
      await widget.api.selectServer(widget.api.remoteServerUrl);
      if (mounted) Navigator.of(context).pop(true);
    } catch (failure) {
      if (mounted) {
        setState(() => error = failure is OtpApiException ? failure.message : 'Sunucu bağlantısı kurulamadı.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _selectLocal() async {
    setState(() {
      busy = true;
      error = null;
      saved = null;
    });
    try {
      await widget.api.selectServer(widget.api.localBaseUrl);
      if (mounted) Navigator.of(context).pop(true);
    } catch (failure) {
      if (mounted) {
        setState(() => error = failure is OtpApiException ? failure.message : 'Yerel bağlantı kurulamadı.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final remote = widget.api.usingRemoteServer;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, 4, 24, 80 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Sunucu ayarları', style: TextStyle(color: _forest, fontSize: 26, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(remote ? 'Sunucu bağlantısı etkin' : 'Yerel USB bağlantısı etkin', style: const TextStyle(color: _green, fontSize: 13, fontWeight: FontWeight.w700)),
            if (widget.api.serverFallback) ...[
              const SizedBox(height: 8),
              const Text('Sunucuya ulaşılamadığı için yerel bağlantı kullanılıyor.', style: TextStyle(color: _amber, fontSize: 12)),
            ],
            if (remote || widget.api.serverFallback) ...[
              const SizedBox(height: 4),
              TextButton(onPressed: busy ? null : _selectLocal, child: const Text('Yerel USB bağlantısını kullan')),
            ],
            const SizedBox(height: 22),
            const Text('Sunucu API adresi', style: TextStyle(color: _forest, fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 9),
            TextField(
              controller: address,
              enabled: !busy,
              keyboardType: TextInputType.url,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.none,
              decoration: const InputDecoration(prefixIcon: Icon(Icons.dns_outlined, size: 20), hintText: 'http://216.250.11.255:7000'),
            ),
            const SizedBox(height: 10),
            const Text('Sunucu: http://216.250.11.255:7000. HTTP bağlantısı şifreli değildir. HTTPS adresi de kullanabilirsiniz.',
                style: TextStyle(color: _muted, fontSize: 12, height: 1.4)),
            const SizedBox(height: 22),
            if (error != null) ...[
              Text(error!, style: const TextStyle(color: _danger, fontSize: 13)),
              const SizedBox(height: 12),
            ],
            if (saved != null) ...[
              Text(saved!, style: const TextStyle(color: _green, fontSize: 13)),
              const SizedBox(height: 12),
            ],
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(onPressed: busy ? null : _save, child: const Text('Adresi kaydet')),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: busy ? null : _selectRemote, style: FilledButton.styleFrom(backgroundColor: _green), child: const Text('Sunucuya bağlan')),
            ),
          ]),
        ),
      ),
    );
  }
}

String _newRequestId() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((value) => value.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
