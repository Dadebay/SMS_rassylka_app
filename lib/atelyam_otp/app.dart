import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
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
          setupError = error is OtpApiException
              ? error.message
              : 'Sunucu bağlantısı kurulamadı.';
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
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _line)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _line)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _green, width: 2)),
        ),
      ),
      home: loading
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : ready
              ? SmsHome(
                  api: api,
                  onAuthLost: () => setState(() => ready = false),
                )
              : _DeviceSetup(error: setupError, onRetry: connect),
    );
  }
}

class _DeviceSetup extends StatelessWidget {
  const _DeviceSetup({required this.error, required this.onRetry});

  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _forest,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.asset('assets/brand/logo-dark.png',
                        width: 76, height: 76)),
                const SizedBox(height: 29),
                const Text('ATELYAM OTP',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 15),
                Text(error ?? 'Bu telefonun erişim anahtarı kurulmadı.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Color(0xFFC4D9CA), fontSize: 15)),
                const SizedBox(height: 22),
                const Text(
                    'Cihaz bağlantısını kurduktan sonra yeniden deneyin.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF91AD9A), fontSize: 12)),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: onRetry,
                    style: FilledButton.styleFrom(
                        backgroundColor: _mint, foregroundColor: _forest),
                    child: const Text('Yeniden bağlan'),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}

class SmsHome extends StatefulWidget {
  const SmsHome({super.key, required this.api, required this.onAuthLost});
  final OtpApi api;
  final VoidCallback onAuthLost;

  @override
  State<SmsHome> createState() => _SmsHomeState();
}

class _SmsHomeState extends State<SmsHome> with WidgetsBindingObserver {
  late final SmsRunner runner;
  final message = TextEditingController();
  final search = TextEditingController();
  SmsDashboard? dashboard;
  List<OtpItem> otps = [];
  List<SmsUser> users = [];
  int tab = 0;
  int otpOffset = 0;
  int userOffset = 0;
  int userTotal = 0;
  int simSlot = 0;
  bool otpHasMore = false;
  bool userHasMore = false;
  bool loadingOtp = false;
  bool loadingUsers = false;
  int usersRequestVersion = 0;
  bool creatingCampaign = false;
  String? loadError;
  Timer? refreshTimer;
  Timer? searchTimer;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: _paper,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: _paper,
      systemNavigationBarIconBrightness: Brightness.dark,
    ));
    WidgetsBinding.instance.addObserver(this);
    runner = SmsRunner(widget.api, onProgress: () {
      loadDashboard();
      loadOtps(reset: true);
    });
    runner.addListener(_runnerChanged);
    loadDashboard();
    loadOtps(reset: true);
    loadUsers(reset: true);
    refreshTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      loadDashboard();
      if (tab == 0) loadOtps(reset: true);
    });
  }

  void _runnerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      loadDashboard();
      runner.resumeIfWaiting();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    refreshTimer?.cancel();
    searchTimer?.cancel();
    runner.removeListener(_runnerChanged);
    runner.stop();
    runner.dispose();
    message.dispose();
    search.dispose();
    super.dispose();
  }

  void showError(Object error) {
    if (!mounted) return;
    final text =
        error is OtpApiException ? error.message : 'İşlem tamamlanamadı.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(text), backgroundColor: const Color(0xFF9A4B37)));
    if (!widget.api.signedIn) widget.onAuthLost();
  }

  Future<void> loadDashboard() async {
    try {
      final data = await widget.api.get('/sms/dashboard');
      if (mounted) {
        setState(() {
          dashboard = SmsDashboard.fromJson(data);
          loadError = null;
        });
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
      final data =
          await widget.api.get('/otps?state=unsent&limit=30&offset=$offset');
      final next = (data['items'] as List)
          .map((item) => OtpItem.fromJson(item as Map<String, dynamic>))
          .toList();
      if (mounted) {
        setState(() {
          otps = reset ? next : [...otps, ...next];
          otpOffset = data['nextOffset'] as int;
          otpHasMore = data['hasMore'] as bool;
        });
      }
    } catch (error) {
      if (mounted) showError(error);
    } finally {
      if (mounted) setState(() => loadingOtp = false);
    }
  }

  Future<void> loadUsers({required bool reset}) async {
    if (!reset && loadingUsers) return;
    final requestVersion = reset ? ++usersRequestVersion : usersRequestVersion;
    setState(() => loadingUsers = true);
    try {
      final offset = reset ? 0 : userOffset;
      final query = Uri.encodeQueryComponent(search.text.trim());
      final data = await widget.api
          .get('/sms/users?query=$query&limit=50&offset=$offset');
      final next = (data['items'] as List)
          .map((item) => SmsUser.fromJson(item as Map<String, dynamic>))
          .toList();
      if (mounted && requestVersion == usersRequestVersion) {
        setState(() {
          users = reset ? next : [...users, ...next];
          userOffset = data['nextOffset'] as int;
          userTotal = data['total'] as int;
          userHasMore = data['hasMore'] as bool;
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
    searchTimer =
        Timer(const Duration(milliseconds: 350), () => loadUsers(reset: true));
  }

  Future<void> createCampaign() async {
    if (creatingCampaign || dashboard == null) return;
    final text = message.text.trim();
    if (text.isEmpty || text.length > 70) {
      showError(const OtpApiException(
          'Mesaj tek SMS’e sığmalı: en fazla 70 karakter.'));
      return;
    }
    final people = dashboard!.eligibleUsers;
    final approved = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: const Text('Toplu SMS gönderilsin mi?'),
              content: Text(
                  '$people kullanıcıya bu mesaj sırayla gönderilecek. Saatte en fazla 50 SMS gönderilir; tüm sıranın tamamlanması yaklaşık ${(people / 50).ceil()} saat sürebilir.\n\n“$text”'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Vazgeç')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Gönderimi başlat'))
              ],
            ));
    if (approved != true) return;
    setState(() => creatingCampaign = true);
    try {
      await widget.api.post(
          '/sms/campaigns', {'requestId': _newRequestId(), 'message': text});
      message.clear();
      await loadDashboard();
      runner.start(selectedSim: simSlot);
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
      await widget.api
          .post('/sms/campaigns/${campaign.id}/state', {'state': state});
      if (state == 'paused') runner.stop();
      await loadDashboard();
      if (state == 'active') runner.start(selectedSim: simSlot);
    } catch (error) {
      showError(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      body: SafeArea(
          child: Column(children: [
        _header(),
        _quota(),
        if (loadError != null) _loadError(),
        _tabs(),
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
        decoration: BoxDecoration(
            color: const Color(0xFFFFEDE7),
            borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          const HugeIcon(
              icon: HugeIcons.strokeRoundedInformationCircle,
              color: Color(0xFF9A4B37),
              size: 18),
          const SizedBox(width: 9),
          const Expanded(
              child: Text('Sunucuya bağlanılamadı.',
                  style: TextStyle(color: Color(0xFF713C30), fontSize: 12))),
          TextButton(onPressed: loadDashboard, child: const Text('Yenile')),
        ]),
      );

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(23, 19, 20, 14),
        child: Row(children: [
          ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: Image.asset('assets/brand/logo-dark.png',
                  width: 42, height: 42)),
          const SizedBox(width: 12),
          const Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('ATELYAM OTP',
                    style: TextStyle(
                        color: _forest,
                        fontSize: 21,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -.5)),
                Text('SMS gönderim merkezi',
                    style: TextStyle(color: _muted, fontSize: 12)),
              ])),
          PopupMenuButton<int>(
              tooltip: 'Gönderici SIM',
              icon: const HugeIcon(
                  icon: HugeIcons.strokeRoundedSimcard01,
                  color: _forest,
                  size: 18),
              onSelected: (value) => setState(() => simSlot = value),
              itemBuilder: (_) => [
                    CheckedPopupMenuItem(
                        value: 0,
                        checked: simSlot == 0,
                        child: const Text('Varsayılan SIM')),
                    CheckedPopupMenuItem(
                        value: 1,
                        checked: simSlot == 1,
                        child: const Text('SIM 1')),
                    CheckedPopupMenuItem(
                        value: 2,
                        checked: simSlot == 2,
                        child: const Text('SIM 2')),
                  ]),
        ]),
      );

  Widget _quota() {
    final info = dashboard;
    final used = info?.usedThisHour ?? 0;
    final remaining = info?.remainingThisHour ?? 50;
    final progress = (used / 50).clamp(0.0, 1.0);
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 19),
      padding: const EdgeInsets.fromLTRB(21, 19, 21, 17),
      decoration: BoxDecoration(
          color: _forest,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
                color: Color(0x1C102B20), blurRadius: 18, offset: Offset(0, 8))
          ]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: Text('Saatlik SMS hakkı',
                  style: TextStyle(color: Color(0xFFC5D9C9), fontSize: 13))),
          HugeIcon(icon: HugeIcons.strokeRoundedFlash, color: _mint, size: 17),
        ]),
        const SizedBox(height: 2),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('$remaining',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 51,
                  height: 1,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -2)),
          const Padding(
              padding: EdgeInsets.only(bottom: 5, left: 7),
              child: Text('/ 50 kaldı',
                  style: TextStyle(color: Color(0xFFA7C0AE), fontSize: 13))),
          const Spacer(),
          Text('$used gönderim',
              style: const TextStyle(color: _mint, fontSize: 12)),
        ]),
        const SizedBox(height: 16),
        ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: const Color(0xFF315441),
                valueColor: const AlwaysStoppedAnimation(_mint))),
        if (info?.nextAvailableAt != null && remaining == 0)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
                'Yeni hak: ${DateFormat('HH:mm').format(info!.nextAvailableAt!)}',
                style: const TextStyle(color: _mint, fontSize: 12)),
          ),
        if (runner.running || runner.waiting || runner.status.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(height: 1, color: const Color(0xFF345540)),
          const SizedBox(height: 11),
          Row(children: [
            HugeIcon(
                icon: runner.running
                    ? HugeIcons.strokeRoundedRefresh
                    : runner.waiting
                        ? HugeIcons.strokeRoundedClock01
                        : HugeIcons.strokeRoundedInformationCircle,
                color: _mint,
                size: 16),
            const SizedBox(width: 8),
            Expanded(
                child: Text(
                    runner.currentPhone.isEmpty
                        ? runner.status
                        : '${runner.status} · ${runner.currentPhone}',
                    maxLines: 2,
                    style: const TextStyle(
                        color: Color(0xFFD5E8D8), fontSize: 11))),
            if (runner.running || runner.waiting)
              TextButton(
                  onPressed: runner.stop,
                  child: const Text('Dur',
                      style: TextStyle(color: _mint, fontSize: 12))),
          ]),
        ],
      ]),
    );
  }

  Widget _tabs() {
    final labels = ['OTP kodları', 'Toplu SMS', 'Kullanıcılar'];
    final icons = [
      HugeIcons.strokeRoundedKey01,
      HugeIcons.strokeRoundedSend,
      HugeIcons.strokeRoundedUserGroup
    ];
    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(children: [
          for (var index = 0; index < labels.length; index++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: index == 2 ? 0 : 6),
                child: InkWell(
                    onTap: () {
                      setState(() => tab = index);
                      if (index == 2) loadUsers(reset: true);
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                            color: tab == index ? _forest : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border:
                                tab == index ? null : Border.all(color: _line)),
                        child: Column(children: [
                          HugeIcon(
                              icon: icons[index],
                              size: 16,
                              color: tab == index ? _mint : _muted),
                          const SizedBox(height: 4),
                          Text(labels[index],
                              maxLines: 1,
                              style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      tab == index ? Colors.white : _forest)),
                        ]))),
              ),
            ),
        ]));
  }

  Widget _otpTab() =>
      ListView(padding: const EdgeInsets.fromLTRB(21, 23, 21, 35), children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                const Text('Bekleyen kodlar',
                    style: TextStyle(
                        fontSize: 28,
                        height: 1.1,
                        color: _forest,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 5),
                Text(
                    '${dashboard?.pendingOtp ?? '—'} SMS gönderilmeyi bekliyor',
                    style: const TextStyle(color: _muted, fontSize: 12)),
              ])),
          IconButton(
              tooltip: 'Yenile',
              onPressed: () {
                loadDashboard();
                loadOtps(reset: true);
              },
              icon: const HugeIcon(
                  icon: HugeIcons.strokeRoundedRefresh, size: 18)),
        ]),
        const SizedBox(height: 20),
        _actionButton(
            'Bekleyen OTP’leri gönder',
            HugeIcons.strokeRoundedArrowUp01,
            dashboard?.pendingOtp == 0 || runner.running || runner.waiting
                ? null
                : () => runner.start(selectedSim: simSlot)),
        const SizedBox(height: 11),
        const Text(
            'Önce OTP kodları, ardından varsa toplu SMS sırası gönderilir.',
            style: TextStyle(color: _muted, fontSize: 11, height: 1.4)),
        if ((dashboard?.olderOtp ?? 0) > 0) ...[
          const SizedBox(height: 8),
          Text(
              '${dashboard!.olderOtp} eski kod gönderim dışında. Yalnızca son 10 dakikadaki kodlar gönderilir.',
              style: const TextStyle(color: _amber, fontSize: 11, height: 1.4)),
        ],
        const SizedBox(height: 18),
        if (loadingOtp && otps.isEmpty)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(30),
                  child: CircularProgressIndicator())),
        if (!loadingOtp && otps.isEmpty)
          _empty(HugeIcons.strokeRoundedMessageDone01, 'Bekleyen OTP yok',
              'Yeni giriş kodları burada görünecek.'),
        for (final item in otps) _otpRow(item),
        if (otpHasMore)
          Center(
              child: TextButton(
                  onPressed: loadingOtp ? null : () => loadOtps(reset: false),
                  child: const Text('Daha fazla kod göster'))),
      ]);

  Widget _otpRow(OtpItem item) => Container(
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: _line),
            borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: const Color(0xFFE8F2E5),
                  borderRadius: BorderRadius.circular(11)),
              child: const HugeIcon(
                  icon: HugeIcons.strokeRoundedMessage01,
                  color: _green,
                  size: 17)),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(item.fullPhone,
                    style: const TextStyle(
                        color: _forest,
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 3),
                Text(
                    '${item.region} · ${DateFormat('dd.MM HH:mm').format(item.created)}',
                    style: const TextStyle(color: _muted, fontSize: 11)),
              ])),
          Text(item.code,
              style: const TextStyle(
                  color: _green,
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 2)),
        ]),
      );

  Widget _campaignTab() {
    final campaign = dashboard?.campaign;
    return ListView(
        padding: const EdgeInsets.fromLTRB(21, 23, 21, 36),
        children: [
          const Text('Toplu SMS',
              style: TextStyle(
                  fontSize: 28,
                  height: 1.1,
                  color: _forest,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 5),
          Text('${dashboard?.eligibleUsers ?? '—'} kayıtlı kullanıcıya ulaşın',
              style: const TextStyle(color: _muted, fontSize: 12)),
          const SizedBox(height: 21),
          if (campaign != null) _campaignProgress(campaign),
          if (campaign != null) const SizedBox(height: 24),
          const Text('Mesajınız',
              style: TextStyle(
                  color: _forest, fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          TextField(
              controller: message,
              maxLength: 70,
              minLines: 4,
              maxLines: 5,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                  hintText:
                      'Müşterilerinize göndermek istediğiniz kısa mesajı yazın…',
                  alignLabelWithHint: true,
                  counterText: '')),
          const SizedBox(height: 10),
          Row(children: [
            const HugeIcon(
                icon: HugeIcons.strokeRoundedInformationCircle,
                size: 15,
                color: _muted),
            const SizedBox(width: 6),
            const Expanded(
                child: Text('50 SMS/saat · Mesaj tek parça olmalı',
                    style: TextStyle(color: _muted, fontSize: 11))),
            Text('${message.text.length}/70',
                style: TextStyle(
                    color: message.text.length > 70 ? _amber : _muted,
                    fontSize: 11)),
          ]),
          const SizedBox(height: 19),
          _actionButton(
              'Tüm kullanıcılara SMS gönder',
              HugeIcons.strokeRoundedSend,
              creatingCampaign ||
                      dashboard == null ||
                      message.text.trim().isEmpty ||
                      (campaign != null &&
                          campaign.pending > 0 &&
                          campaign.state != 'completed')
                  ? null
                  : createCampaign),
          const SizedBox(height: 13),
          const Text(
              'Gönderim telefondaki SIM üzerinden yapılır. Sıra sunucuda saklanır; uygulama kapanırsa kaldığı yerden devam edebilirsiniz.',
              style: TextStyle(color: _muted, fontSize: 11, height: 1.5)),
        ]);
  }

  Widget _campaignProgress(SmsCampaign campaign) {
    final completed = campaign.sent + campaign.failed + campaign.unknown;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration:
          BoxDecoration(color: _mint, borderRadius: BorderRadius.circular(17)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(
                  campaign.state == 'completed'
                      ? 'Son kampanya'
                      : 'Gönderim devam ediyor',
                  style: const TextStyle(
                      color: _forest,
                      fontSize: 17,
                      fontWeight: FontWeight.w600))),
          if (campaign.state != 'completed')
            IconButton(
                tooltip: campaign.state == 'paused' ? 'Devam et' : 'Duraklat',
                onPressed: () => setCampaignState(
                    campaign.state == 'paused' ? 'active' : 'paused'),
                icon: HugeIcon(
                    icon: campaign.state == 'paused'
                        ? HugeIcons.strokeRoundedPlay
                        : HugeIcons.strokeRoundedPause,
                    color: _forest,
                    size: 18)),
        ]),
        const SizedBox(height: 4),
        Text(campaign.message,
            style: const TextStyle(color: _forest, fontSize: 13), maxLines: 3),
        const SizedBox(height: 15),
        ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
                value: campaign.total == 0 ? 0 : completed / campaign.total,
                backgroundColor: const Color(0xFFA9D5A8),
                minHeight: 7,
                valueColor: const AlwaysStoppedAnimation(_green))),
        const SizedBox(height: 11),
        Text('$completed / ${campaign.total} işlendi',
            style: const TextStyle(
                color: _forest, fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Text(
            '${campaign.sent} gönderildi  ·  ${campaign.failed} başarısız  ·  ${campaign.unknown} belirsiz',
            style: const TextStyle(color: Color(0xFF4A6B52), fontSize: 11)),
        if (campaign.state == 'active' &&
            campaign.pending > 0 &&
            !runner.running &&
            !runner.waiting) ...[
          const SizedBox(height: 15),
          _actionButton('Gönderime devam et', HugeIcons.strokeRoundedPlay,
              () => runner.start(selectedSim: simSlot)),
        ],
      ]),
    );
  }

  Widget _usersTab() =>
      ListView(padding: const EdgeInsets.fromLTRB(21, 23, 21, 35), children: [
        const Text('Kullanıcılar',
            style: TextStyle(
                fontSize: 28,
                height: 1.1,
                color: _forest,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 5),
        Text('$userTotal SMS alabilecek hesap',
            style: const TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 17),
        TextField(
            controller: search,
            onChanged: onSearch,
            decoration: const InputDecoration(
                prefixIcon: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: HugeIcon(
                        icon: HugeIcons.strokeRoundedSearch01, size: 18)),
                hintText: 'Telefon veya ad ara')),
        const SizedBox(height: 14),
        OutlinedButton.icon(
            onPressed: () => setState(() => tab = 1),
            icon: const HugeIcon(icon: HugeIcons.strokeRoundedSend, size: 16),
            label: const Text('Tümüne SMS hazırla'),
            style: OutlinedButton.styleFrom(
                foregroundColor: _green,
                side: const BorderSide(color: _line),
                padding: const EdgeInsets.symmetric(vertical: 13))),
        const SizedBox(height: 15),
        if (loadingUsers && users.isEmpty)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(30),
                  child: CircularProgressIndicator())),
        if (!loadingUsers && users.isEmpty)
          _empty(HugeIcons.strokeRoundedUserGroup, 'Kullanıcı bulunamadı',
              'Aramayı değiştirip tekrar deneyin.'),
        for (final user in users) _userRow(user),
        if (userHasMore)
          Center(
              child: TextButton(
                  onPressed:
                      loadingUsers ? null : () => loadUsers(reset: false),
                  child: const Text('Daha fazla kullanıcı göster'))),
      ]);

  Widget _userRow(SmsUser user) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: _line),
            borderRadius: BorderRadius.circular(13)),
        child: Row(children: [
          Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: const Color(0xFFE2EBE0),
                  borderRadius: BorderRadius.circular(11)),
              child: Text(
                  (user.name.isEmpty
                          ? user.phone.substring(4, 5)
                          : user.name.substring(0, 1))
                      .toUpperCase(),
                  style: const TextStyle(
                      color: _green,
                      fontSize: 19,
                      fontWeight: FontWeight.w600))),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(user.name.isEmpty ? user.phone : user.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: _forest,
                        fontSize: 14,
                        fontWeight: FontWeight.w600)),
                if (user.name.isNotEmpty)
                  Text(user.phone,
                      style: const TextStyle(color: _muted, fontSize: 11)),
              ])),
          const HugeIcon(
              icon: HugeIcons.strokeRoundedCheckmarkCircle01,
              size: 15,
              color: Color(0xFF6A9F74)),
        ]),
      );

  Widget _actionButton(
          String text, List<List<dynamic>> icon, VoidCallback? onPressed) =>
      SizedBox(
        width: double.infinity,
        height: 54,
        child: FilledButton.icon(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFFAFC1B2),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13))),
            icon: HugeIcon(icon: icon, size: 16),
            label: Text(text,
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w600))),
      );

  Widget _empty(List<List<dynamic>> icon, String title, String subtitle) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 46),
        child: Column(children: [
          HugeIcon(icon: icon, color: const Color(0xFF9CB7A2), size: 30),
          const SizedBox(height: 12),
          Text(title,
              style: const TextStyle(
                  color: _forest, fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 5),
          Text(subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, fontSize: 12)),
        ]),
      );
}

String _newRequestId() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex =
      bytes.map((value) => value.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
