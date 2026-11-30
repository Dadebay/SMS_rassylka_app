import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_iconly/flutter_iconly.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:kartal/kartal.dart' hide FileType;
import 'package:permission_handler/permission_handler.dart';
import 'package:stock_managament_app/app/modules/sendSMS/controllers/client_model.dart';
import 'package:stock_managament_app/app/modules/sendSMS/controllers/clients_controller.dart';
import 'package:stock_managament_app/app/modules/sendSMS/models/sms_send_status.dart';
import 'package:stock_managament_app/app/modules/sendSMS/views/client_card.dart';
import 'package:stock_managament_app/app/modules/sendSMS/views/search_widget.dart';
import 'package:stock_managament_app/app/product/constants/api_constants.dart';
import 'package:stock_managament_app/constants/customWidget/constants.dart';
import 'package:stock_managament_app/constants/customWidget/widgets.dart';
import 'package:file_picker/file_picker.dart';
import 'package:excel/excel.dart' as excel;
import 'package:wakelock_plus/wakelock_plus.dart';
import 'dart:io';

class SendSMSView extends StatefulWidget {
  const SendSMSView({super.key});

  @override
  State<SendSMSView> createState() => _SendSMSViewState();
}

class _SendSMSViewState extends State<SendSMSView> {
  final ClientsController clientsController = Get.find();
  TextEditingController searchEditingController = TextEditingController();
  final Map<String, SmsSendStatus> _sendStatus = {};
  final Set<String> _selectedKeys = {};

  // 🧪 TEST MODE - Set to false for production
  final bool _testMode = false; // Test modunu aktif/pasif yapmak için

  @override
  void initState() {
    super.initState();
    // Ekranın SMS gönderirken kapanmasını engelle
    _enableWakelock();
  }

  Future<void> _enableWakelock() async {
    try {
      await WakelockPlus.enable();
    } catch (e) {
      // Wakelock hatası - kritik değil, devam edebiliriz
      print('⚠️ Wakelock enable failed: $e');
    }
  }

  @override
  void dispose() {
    // Ekrandan çıkılırken wakelock'u kapat (isteğe bağlı)
    // WakelockPlus.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'app_title'.tr,
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18.sp),
        ),
        backgroundColor: kPrimaryColor2,
        actions: [
          Obx(() {
            final count = clientsController.importedNumbers.length;
            return Stack(
              children: [
                IconButton(
                  icon: const Icon(Icons.list_alt, color: Colors.white),
                  onPressed: () => _showImportedNumbers(),
                ),
                if (count > 0)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      padding: EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      constraints: BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      child: Text(
                        count > 99 ? '99+' : count.toString(),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10.sp,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            );
          }),
          // IconButton(
          //   icon: const Icon(Icons.settings, color: Colors.white),
          //   onPressed: () => _openSettingsDialog(),
          // ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.language, color: Colors.white),
            onSelected: (langCode) {
              Get.updateLocale(Locale(langCode));
              GetStorage().write('lang', langCode);
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'tm', child: Row(children: [const Text('🇹🇲  '), Text('Türkmençe', style: TextStyle(fontSize: 14.sp))])),
              PopupMenuItem(value: 'ru', child: Row(children: [const Text('🇷🇺  '), Text('Русский', style: TextStyle(fontSize: 14.sp))])),
              PopupMenuItem(value: 'en', child: Row(children: [const Text('🇬🇧  '), Text('English', style: TextStyle(fontSize: 14.sp))])),
            ],
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton(
            heroTag: 'excel_import_fab',
            backgroundColor: Colors.green,
            onPressed: () {
              _importFromExcel();
            },
            child: Icon(
              Icons.file_upload,
              color: Colors.white,
            ),
          ),
          SizedBox(height: 10.h),
          FloatingActionButton(
            heroTag: 'sms_send_fab',
            backgroundColor: kPrimaryColor2,
            onPressed: () {
              sendMessage();
            },
            child: Icon(
              IconlyLight.message,
              color: Colors.white,
            ),
          ),
          SizedBox(height: 10.h),
          FloatingActionButton(
            heroTag: 'sms_status_fab',
            backgroundColor: Colors.white,
            onPressed: () {
              _openStatusList();
            },
            child: Icon(
              IconlyLight.document,
              color: kPrimaryColor2,
            ),
          ),
        ],
      ),
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            SearchWidget(
              controller: searchEditingController,
              onChanged: (value) {
                clientsController.onSearchTextChanged(value);
                setState(() {});
              },
              onClear: () {
                searchEditingController.clear();
                clientsController.searchResult.clear();
                setState(() {});
              },
            ),
            Padding(
              padding: context.padding.horizontalNormal,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _selectedKeys.isEmpty ? 'no_selected'.tr : '${'selected'.tr}: ${_selectedKeys.length}',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.sp, color: Colors.grey.shade700),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _selectAll(),
                    child: Text('select_all'.tr, style: TextStyle(color: kPrimaryColor2, fontSize: 12.sp)),
                  ),
                  TextButton(
                    onPressed: () => _clearSelection(),
                    child: Text('clear'.tr, style: TextStyle(color: Colors.grey.shade600, fontSize: 12.sp)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Obx(() {
                // Sadece Excel'den import edilen numaraları göster
                final importedClients = clientsController.importedNumbersAsClients();

                if (importedClients.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.file_upload, size: 80.sp, color: Colors.grey.shade300),
                        SizedBox(height: 16.h),
                        Text(
                          'import_from_excel_title'.tr,
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        SizedBox(height: 8.h),
                        Text(
                          'import_from_excel_hint'.tr,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  padding: context.padding.horizontalNormal + context.padding.onlyBottomHigh,
                  itemCount: importedClients.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final client = importedClients[index];
                    final key = _clientKey(client);
                    final isSelected = _selectedKeys.contains(key);

                    return GestureDetector(
                      onLongPress: () => _toggleSelection(client),
                      onTap: () {
                        if (_selectedKeys.isNotEmpty) _toggleSelection(client);
                      },
                      child: Stack(
                        children: [
                          ClientCard(
                            client: client,
                            index: (importedClients.length - index).toString(),
                            sendStatus: _sendStatus[key],
                            isSelected: isSelected,
                          ),
                          // Excel import badge
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Container(
                              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                              decoration: BoxDecoration(
                                color: Colors.green,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.file_download, color: Colors.white, size: 12.sp),
                                  SizedBox(width: 4.w),
                                  Text(
                                    'Excel',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10.sp,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleSelection(ClientModel client) {
    final key = _clientKey(client);
    setState(() {
      if (_selectedKeys.contains(key)) {
        _selectedKeys.remove(key);
      } else {
        _selectedKeys.add(key);
      }
    });
  }

  void _selectAll() {
    // Sadece Excel'den import edilen numaraları seç
    final importedClients = clientsController.importedNumbersAsClients();
    final clientsWithPhone = importedClients.where((client) => client.phone.trim().isNotEmpty).toList();
    setState(() {
      _selectedKeys.clear();
      _selectedKeys.addAll(clientsWithPhone.map(_clientKey));
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedKeys.clear();
    });
  }

  String _clientKey(ClientModel client) {
    final id = client.id;
    if (id != null) {
      return 'id:$id';
    }
    return 'phone:${client.phone.trim()}';
  }

  String _formatPhone(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return '';
    }
    if (trimmed.startsWith('+')) {
      return trimmed;
    }
    if (trimmed.startsWith('993')) {
      return '+$trimmed';
    }
    return '+993$trimmed';
  }

  // SMS karakter limiti (GSM-7 encoding için)
  static const int SMS_CHAR_LIMIT = 160;
  static const int SMS_MULTIPART_LIMIT = 153; // Multipart için her parça

  // Production settings
  static const int SMS_HOURLY_LIMIT_PROD = 60; // Saatlik SMS limiti (production)
  static const int WAIT_DURATION_MINUTES_PROD = 60; // Bekleme süresi (production)

  // Test settings (hızlı test için)
  static const int SMS_HOURLY_LIMIT_TEST = 5; // Test için küçük limit
  static const int WAIT_DURATION_MINUTES_TEST = 1; // Test için 1 dakika bekleme

  // Dinamik değerler
  int get SMS_HOURLY_LIMIT => _testMode ? SMS_HOURLY_LIMIT_TEST : SMS_HOURLY_LIMIT_PROD;
  int get WAIT_DURATION_MINUTES => _testMode ? WAIT_DURATION_MINUTES_TEST : WAIT_DURATION_MINUTES_PROD;

  List<String> _splitMessage(String message) {
    if (message.length <= SMS_CHAR_LIMIT) {
      return [message];
    }
    // Mesajı 153 karakterlik parçalara böl (multipart header için yer bırak)
    final List<String> parts = [];
    int start = 0;
    while (start < message.length) {
      int end = start + SMS_MULTIPART_LIMIT;
      if (end > message.length) end = message.length;
      parts.add(message.substring(start, end));
      start = end;
    }
    return parts;
  }

  static const MethodChannel _smsChannel = MethodChannel('com.gurbanov.tous/sms');

  Future<SmsSendStatus> _sendSms({required String message, required String number}) async {
    final formatted = _formatPhone(number);
    print('📱 [SMS] Formatting phone: $number -> $formatted');
    if (formatted.isEmpty) {
      print('❌ [SMS] Phone number is empty after formatting');
      return SmsSendStatus.failed;
    }

    print('📤 [SMS] Sending to: $formatted, message length: ${message.length}');

    // 🧪 TEST MODE - Gerçek SMS göndermeden simüle et
    if (_testMode) {
      print('🧪 [TEST MODE] Simulating SMS send...');
      await Future.delayed(const Duration(milliseconds: 500));
      print('✅ [TEST MODE] Simulated send completed successfully');
      return SmsSendStatus.sent;
    }

    // 📱 PRODUCTION MODE - Native Android SmsManager ile gönder
    try {
      print('📨 [SMS] Sending via native channel (supports multipart)...');
      final result = await _smsChannel.invokeMethod<String>('sendSms', {
        'phone': formatted,
        'message': message,
        'simSlot': 1,
      });
      print('📬 [SMS] Result: $result');
      return result == 'sent' ? SmsSendStatus.sent : SmsSendStatus.failed;
    } catch (e) {
      print('❌ [SMS] Native channel error: $e');
      return SmsSendStatus.failed;
    }
  }

  Future<void> _sendToClient({required ClientModel client, required String message}) async {
    final key = _clientKey(client);
    print('👤 [Client] Sending to: ${client.name} (${client.phone})');
    setState(() {
      _sendStatus[key] = SmsSendStatus.sending;
    });
    final status = await _sendSms(message: message, number: client.phone);
    print('✅ [Client] Status for ${client.name}: $status');
    setState(() {
      _sendStatus[key] = status;
    });
  }

  Future<bool> _ensureSmsPermission() async {
    print('🔐 [PERM] Checking if SMS permission is already granted...');
    if (await Permission.sms.isGranted) {
      print('✅ [PERM] SMS permission already granted');
      return true;
    }
    print('🔐 [PERM] Requesting SMS permission...');
    final status = await Permission.sms.request();
    print('🔐 [PERM] Permission request result: $status (isGranted: ${status.isGranted})');
    return status.isGranted;
  }

  Future<dynamic> sendMessage() {
    print('\n📱 [DIALOG] Opening send message dialog');
    print('🔑 [SELECT] Currently selected keys: $_selectedKeys');
    TextEditingController titleEditingController = TextEditingController();
    FocusNode focusNode = FocusNode();
    final ValueNotifier<int> charCount = ValueNotifier(0);

    // Sadece Excel'den import edilen numaraları kullan
    final importedAsClients = clientsController.importedNumbersAsClients();

    // Eğer seçili varsa sadece seçilileri, yoksa tümünü al
    final selectedImported = _selectedKeys.isEmpty ? importedAsClients : importedAsClients.where((client) => _selectedKeys.contains(_clientKey(client))).toList();

    final targetCount = selectedImported.where((client) => client.phone.trim().isNotEmpty).length;
    print('📊 [DIALOG] Target count (Imported only): $targetCount');

    titleEditingController.addListener(() {
      charCount.value = titleEditingController.text.length;
    });

    return Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          constraints: BoxConstraints(maxHeight: Get.height * 0.7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
                decoration: BoxDecoration(
                  color: kPrimaryColor2,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Row(
                  children: [
                    Icon(IconlyLight.message, color: Colors.white, size: 24.sp),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Text(
                        'send_message'.tr,
                        style: TextStyle(color: Colors.white, fontSize: 18.sp, fontWeight: FontWeight.w600),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Get.back(),
                      child: Icon(Icons.close, color: Colors.white, size: 22.sp),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(20.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Test Mode Warning
                      if (_testMode)
                        Container(
                          margin: EdgeInsets.only(bottom: 16.h),
                          padding: EdgeInsets.all(12.w),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade100,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.orange.shade600, width: 2),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.bug_report, color: Colors.orange.shade800, size: 24.sp),
                              SizedBox(width: 10.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '🧪 TEST MODE ACTIVE',
                                      style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: Colors.orange.shade900),
                                    ),
                                    SizedBox(height: 4.h),
                                    Text(
                                      'No real SMS will be sent. Batch: $SMS_HOURLY_LIMIT SMS, Wait: ${WAIT_DURATION_MINUTES}m',
                                      style: TextStyle(fontSize: 11.sp, color: Colors.orange.shade800),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                        decoration: BoxDecoration(
                          color: kPrimaryColor2.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.people, color: kPrimaryColor2, size: 20.sp),
                            SizedBox(width: 8.w),
                            Text(
                              '${'recipients'.tr}: $targetCount ${'users'.tr}',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp, color: kPrimaryColor2),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 20.h),
                      // Batch uyarısı (60+ kişi için)
                      if (targetCount > SMS_HOURLY_LIMIT)
                        Container(
                          padding: EdgeInsets.all(12.w),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.orange.shade300),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.info_outline, color: Colors.orange.shade700, size: 20.sp),
                              SizedBox(width: 10.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'batch_required'.tr,
                                      style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: Colors.orange.shade800),
                                    ),
                                    SizedBox(height: 4.h),
                                    Text(
                                      '${'batch_info'.tr.replaceFirst('%s', '$SMS_HOURLY_LIMIT').replaceFirst('%s', '$targetCount').replaceFirst('%s', '${(targetCount / SMS_HOURLY_LIMIT).ceil()}').replaceFirst('%s', '$WAIT_DURATION_MINUTES')}',
                                      style: TextStyle(fontSize: 11.sp, color: Colors.orange.shade700),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (targetCount > SMS_HOURLY_LIMIT) SizedBox(height: 16.h),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'message'.tr,
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp, color: Colors.black87),
                          ),
                          ValueListenableBuilder<int>(
                            valueListenable: charCount,
                            builder: (context, count, child) {
                              final smsCount = count == 0 ? 1 : (count / SMS_MULTIPART_LIMIT).ceil();
                              final color = count > SMS_CHAR_LIMIT ? Colors.orange : Colors.grey.shade600;
                              return Text(
                                '$count ${'chars'.tr}${count > SMS_CHAR_LIMIT ? ' ($smsCount ${'sms_count'.tr})' : ''}',
                                style: TextStyle(fontSize: 12.sp, color: color, fontWeight: FontWeight.w600),
                              );
                            },
                          ),
                        ],
                      ),
                      SizedBox(height: 8.h),
                      TextField(
                        controller: titleEditingController,
                        focusNode: focusNode,
                        maxLines: 6,
                        style: TextStyle(color: Colors.black, fontSize: 14.sp),
                        decoration: InputDecoration(
                          hintText: 'type_message'.tr,
                          hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14.sp),
                          filled: true,
                          fillColor: Colors.grey.shade50,
                          contentPadding: EdgeInsets.all(16.w),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: Colors.grey.shade300, width: 1),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: Colors.grey.shade300, width: 1),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: kPrimaryColor2, width: 2),
                          ),
                        ),
                      ),
                      SizedBox(height: 8.h),
                      ValueListenableBuilder<int>(
                        valueListenable: charCount,
                        builder: (context, count, child) {
                          if (count <= SMS_CHAR_LIMIT) return const SizedBox.shrink();
                          final smsCount = (count / SMS_MULTIPART_LIMIT).ceil();
                          return Container(
                            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.orange.shade200),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.info_outline, color: Colors.orange.shade700, size: 16.sp),
                                SizedBox(width: 8.w),
                                Expanded(
                                  child: Text(
                                    'long_message'.tr.replaceFirst('%s', '$smsCount'),
                                    style: TextStyle(fontSize: 11.sp, color: Colors.orange.shade700),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      SizedBox(height: 20.h),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => Get.back(),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.grey.shade200,
                                foregroundColor: Colors.black87,
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                elevation: 0,
                              ),
                              child: Text('cancel'.tr, style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600)),
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              onPressed: () async {
                                final message = titleEditingController.text.trim();
                                print('\n🔵 [BUTTON] Send button pressed');
                                print('📝 [MSG] Message length: ${message.length}');

                                // Mesaj parçalama bilgisi
                                final messageParts = _splitMessage(message);
                                if (messageParts.length > 1) {
                                  print('✂️ [MSG] Message will be split into ${messageParts.length} parts');
                                  for (int i = 0; i < messageParts.length; i++) {
                                    print('  Part ${i + 1}: ${messageParts[i].length} chars');
                                  }
                                }

                                if (message.isEmpty) {
                                  print('❌ [ERROR] Message is empty');
                                  showSnackBar('error_title'.tr, 'error_empty_msg'.tr, Colors.red);
                                  return;
                                }
                                print('🔐 [PERM] Checking SMS permission...');
                                final hasPermission = await _ensureSmsPermission();
                                print('🔐 [PERM] Permission granted: $hasPermission');
                                if (!hasPermission) {
                                  showSnackBar('error_title'.tr, 'error_permission'.tr, Colors.red);
                                  return;
                                }

                                // Sadece Excel'den import edilen numaraları kullan
                                final importedAsClients = clientsController.importedNumbersAsClients();
                                print('📥 [IMPORT] Imported numbers count: ${importedAsClients.length}');

                                // Eğer seçili varsa sadece seçilileri, yoksa tümünü al
                                final selectedImported = _selectedKeys.isEmpty ? importedAsClients : importedAsClients.where((client) => _selectedKeys.contains(_clientKey(client))).toList();
                                print('🎯 [SELECT] Selected imported count: ${selectedImported.length}');

                                final clientsWithPhone = selectedImported.where((client) => client.phone.trim().isNotEmpty).toList();
                                print('📞 [PHONE] Clients with phone: ${clientsWithPhone.length}');
                                for (int i = 0; i < clientsWithPhone.length; i++) {
                                  print('  [$i] ${clientsWithPhone[i].name} - ${clientsWithPhone[i].phone}');
                                }
                                if (clientsWithPhone.isEmpty) {
                                  print('❌ [ERROR] No phone numbers found');
                                  showSnackBar('error_title'.tr, 'error_no_phone'.tr, Colors.red);
                                  return;
                                }

                                Get.back();

                                // Test Mode bilgisi
                                if (_testMode) {
                                  print('\n🧪 ========== TEST MODE ACTIVE ==========');
                                  print('🧪 [TEST] No real SMS will be sent');
                                  print('🧪 [TEST] Batch limit: $SMS_HOURLY_LIMIT SMS per batch');
                                  print('🧪 [TEST] Wait time: $WAIT_DURATION_MINUTES minutes');
                                  print('🧪 ========================================\n');
                                }

                                // Batch hesaplama
                                final totalBatches = (clientsWithPhone.length / SMS_HOURLY_LIMIT).ceil();
                                final needsBatching = clientsWithPhone.length > SMS_HOURLY_LIMIT;

                                if (needsBatching) {
                                  print('⚠️ [BATCH] Total clients: ${clientsWithPhone.length}');
                                  print('⚠️ [BATCH] SMS limit per hour: $SMS_HOURLY_LIMIT');
                                  print('⚠️ [BATCH] Total batches needed: $totalBatches');
                                  print('⚠️ [BATCH] Will wait $WAIT_DURATION_MINUTES minutes between batches');
                                }

                                print('\n🚀 [START] Starting SMS sending process');
                                print('📊 [INFO] Total selected clients: ${clientsWithPhone.length}');
                                print('📝 [INFO] Message: $message');

                                // Progress dialog göster
                                _showSendingProgressDialog(
                                  totalCount: clientsWithPhone.length,
                                  needsBatching: needsBatching,
                                  totalBatches: totalBatches,
                                  onStart: () async {
                                    int sentCount = 0;
                                    int failedCount = 0;
                                    int currentBatch = 1;

                                    for (int i = 0; i < clientsWithPhone.length; i++) {
                                      // Batch kontrolü - Her 60 SMS'de bir kontrol
                                      if (i > 0 && i % SMS_HOURLY_LIMIT == 0) {
                                        currentBatch++;
                                        print('\n⏸️ [BATCH] Batch $currentBatch/$totalBatches starting');
                                        print('⏰ [WAIT] Waiting $WAIT_DURATION_MINUTES minutes to avoid spam detection...');

                                        // Batch bilgisini güncelle
                                        _updateBatchWaiting(currentBatch, totalBatches, WAIT_DURATION_MINUTES);

                                        // 1 saat bekle (geri sayım ile)
                                        await _waitWithCountdown(Duration(minutes: WAIT_DURATION_MINUTES));

                                        print('✅ [WAIT] Wait completed, resuming...');
                                      }

                                      final client = clientsWithPhone[i];
                                      print('\n--- [${i + 1}/${clientsWithPhone.length}] Batch: $currentBatch/$totalBatches ---');

                                      // Progress güncelle
                                      _updateProgress(i + 1, clientsWithPhone.length, sentCount, failedCount, client.name, currentBatch, totalBatches);

                                      await _sendToClient(client: client, message: message);
                                      final key = _clientKey(client);
                                      final status = _sendStatus[key] ?? SmsSendStatus.failed;

                                      if (status == SmsSendStatus.sent) {
                                        sentCount++;
                                        print('✅ [Count] Sent: $sentCount');
                                      } else if (status == SmsSendStatus.failed) {
                                        failedCount++;
                                        print('❌ [Count] Failed: $failedCount');
                                      }

                                      // Her SMS arasında 1 saniye bekle (spam önleme için)
                                      if (i < clientsWithPhone.length - 1) {
                                        // Batch sınırına gelmediyse normal bekleme
                                        if ((i + 1) % SMS_HOURLY_LIMIT != 0) {
                                          print('⏳ [WAIT] Waiting 1 second before next SMS...');
                                          await Future.delayed(const Duration(seconds: 1));
                                        }
                                      }
                                    }

                                    print('\n🏁 [DONE] SMS sending completed');
                                    print('📈 [RESULT] Sent: $sentCount, Failed: $failedCount\n');

                                    // Dialog kapat
                                    Get.back();

                                    // Sonuç göster
                                    showSnackBar('done'.tr, 'done_msg'.tr.replaceFirst('%s', '$sentCount').replaceFirst('%s', '$failedCount'), failedCount == 0 ? Colors.green : Colors.orange);
                                  },
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: kPrimaryColor2,
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                elevation: 0,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.send, size: 18.sp),
                                  SizedBox(width: 8.w),
                                  Text('send'.tr, style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openStatusList() {
    // Sadece Excel'den import edilen numaraları göster
    final clients = clientsController.importedNumbersAsClients();
    if (clients.isEmpty) {
      showSnackBar('Info', 'No imported numbers', Colors.orange);
      return;
    }
    int sentCount = 0;
    int failedCount = 0;
    int pendingCount = 0;
    for (final client in clients) {
      final status = _sendStatus[_clientKey(client)] ?? SmsSendStatus.idle;
      if (status == SmsSendStatus.sent) {
        sentCount++;
      } else if (status == SmsSendStatus.failed) {
        failedCount++;
      } else {
        pendingCount++;
      }
    }
    SmsSendStatus? filter;
    Get.bottomSheet(
      StatefulBuilder(
        builder: (context, setSheetState) {
          final filteredClients = filter == null
              ? clients
              : clients.where((client) {
                  final status = _sendStatus[_clientKey(client)] ?? SmsSendStatus.idle;
                  return _matchesFilter(filter!, status);
                }).toList();

          return Container(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44.w,
                    height: 5.h,
                    margin: EdgeInsets.only(bottom: 12.h),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  Text(
                    'status_title'.tr,
                    style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600),
                  ),
                  SizedBox(height: 8.h),
                  Row(
                    children: [
                      _statusTab(
                        label: '${'all'.tr} ${clients.length}',
                        isActive: filter == null,
                        color: kPrimaryColor2,
                        onTap: () => setSheetState(() => filter = null),
                      ),
                      SizedBox(width: 8.w),
                      _statusTab(
                        label: '${'sent'.tr} $sentCount',
                        isActive: filter == SmsSendStatus.sent,
                        color: Colors.green,
                        onTap: () => setSheetState(() => filter = SmsSendStatus.sent),
                      ),
                      SizedBox(width: 8.w),
                      _statusTab(
                        label: '${'failed'.tr} $failedCount',
                        isActive: filter == SmsSendStatus.failed,
                        color: Colors.red,
                        onTap: () => setSheetState(() => filter = SmsSendStatus.failed),
                      ),
                      SizedBox(width: 8.w),
                      _statusTab(
                        label: '${'pending'.tr} $pendingCount',
                        isActive: filter == SmsSendStatus.idle,
                        color: Colors.grey,
                        onTap: () => setSheetState(() => filter = SmsSendStatus.idle),
                      ),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: filteredClients.length,
                      separatorBuilder: (context, index) => SizedBox(height: 8.h),
                      itemBuilder: (context, index) {
                        final client = filteredClients[index];
                        final status = _sendStatus[_clientKey(client)] ?? SmsSendStatus.idle;
                        return Container(
                          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      client.name.isEmpty ? 'no_name'.tr : client.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp),
                                    ),
                                    SizedBox(height: 4.h),
                                    Text(
                                      client.phone.isEmpty ? 'no_phone'.tr : client.phone,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: Colors.grey.shade600, fontSize: 12.sp),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                                decoration: BoxDecoration(
                                  color: _statusColor(status).withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _statusLabel(status),
                                  style: TextStyle(color: _statusColor(status), fontWeight: FontWeight.w600, fontSize: 11.sp),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      isScrollControlled: true,
    );
  }

  bool _matchesFilter(SmsSendStatus filter, SmsSendStatus status) {
    if (filter == SmsSendStatus.idle) {
      return status == SmsSendStatus.idle || status == SmsSendStatus.sending;
    }
    return status == filter;
  }

  // Progress dialog değişkenleri
  final ValueNotifier<int> _progressCurrent = ValueNotifier(0);
  final ValueNotifier<int> _progressTotal = ValueNotifier(0);
  final ValueNotifier<int> _progressSent = ValueNotifier(0);
  final ValueNotifier<int> _progressFailed = ValueNotifier(0);
  final ValueNotifier<String> _progressCurrentClient = ValueNotifier('');
  final ValueNotifier<int> _progressCurrentBatch = ValueNotifier(1);
  final ValueNotifier<int> _progressTotalBatches = ValueNotifier(1);
  final ValueNotifier<bool> _progressIsWaiting = ValueNotifier(false);
  final ValueNotifier<String> _progressWaitMessage = ValueNotifier('');

  void _updateProgress(int current, int total, int sent, int failed, String clientName, int currentBatch, int totalBatches) {
    _progressCurrent.value = current;
    _progressTotal.value = total;
    _progressSent.value = sent;
    _progressFailed.value = failed;
    _progressCurrentClient.value = clientName;
    _progressCurrentBatch.value = currentBatch;
    _progressTotalBatches.value = totalBatches;
    _progressIsWaiting.value = false;
  }

  void _updateBatchWaiting(int currentBatch, int totalBatches, int waitMinutes) {
    _progressCurrentBatch.value = currentBatch;
    _progressTotalBatches.value = totalBatches;
    _progressIsWaiting.value = true;
    _progressWaitMessage.value = '${'batch_break'.tr} $waitMinutes min...';
  }

  Future<void> _waitWithCountdown(Duration duration) async {
    final totalSeconds = duration.inSeconds;
    for (int i = totalSeconds; i > 0; i--) {
      final minutes = i ~/ 60;
      final seconds = i % 60;
      _progressWaitMessage.value = '${'preventing_spam'.tr} ${minutes}m ${seconds}s...';
      await Future.delayed(const Duration(seconds: 1));
    }
    _progressIsWaiting.value = false;
  }

  void _showSendingProgressDialog({required int totalCount, required bool needsBatching, required int totalBatches, required Future<void> Function() onStart}) {
    _progressCurrent.value = 0;
    _progressTotal.value = totalCount;
    _progressSent.value = 0;
    _progressFailed.value = 0;
    _progressCurrentClient.value = '';
    _progressCurrentBatch.value = 1;
    _progressTotalBatches.value = totalBatches;
    _progressIsWaiting.value = false;
    _progressWaitMessage.value = '';

    Get.dialog(
      WillPopScope(
        onWillPop: () async => false, // Dialog kapatılamaz
        child: Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Container(
            padding: EdgeInsets.all(24.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(10.w),
                      decoration: BoxDecoration(
                        color: kPrimaryColor2.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(IconlyBold.send, color: kPrimaryColor2, size: 24.sp),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'sending_sms'.tr,
                            style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold, color: Colors.black87),
                          ),
                          if (_testMode)
                            Container(
                              margin: EdgeInsets.only(top: 4.h),
                              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                              decoration: BoxDecoration(
                                color: Colors.orange,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '🧪 TEST MODE',
                                style: TextStyle(fontSize: 10.sp, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 24.h),

                // Progress bar
                ValueListenableBuilder<int>(
                  valueListenable: _progressCurrent,
                  builder: (context, current, child) {
                    return ValueListenableBuilder<int>(
                      valueListenable: _progressTotal,
                      builder: (context, total, child) {
                        final progress = total > 0 ? current / total : 0.0;
                        return Column(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 12.h,
                                backgroundColor: Colors.grey.shade200,
                                valueColor: AlwaysStoppedAnimation<Color>(kPrimaryColor2),
                              ),
                            ),
                            SizedBox(height: 12.h),
                            Text(
                              '$current / $total',
                              style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600, color: kPrimaryColor2),
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),

                SizedBox(height: 20.h),

                // Stats
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    ValueListenableBuilder<int>(
                      valueListenable: _progressSent,
                      builder: (context, sent, child) {
                        return _buildStatItem(
                          icon: Icons.check_circle,
                          color: Colors.green,
                          label: 'Sent',
                          value: sent.toString(),
                        );
                      },
                    ),
                    ValueListenableBuilder<int>(
                      valueListenable: _progressFailed,
                      builder: (context, failed, child) {
                        return _buildStatItem(
                          icon: Icons.error,
                          color: Colors.red,
                          label: 'Failed',
                          value: failed.toString(),
                        );
                      },
                    ),
                    ValueListenableBuilder<int>(
                      valueListenable: _progressCurrent,
                      builder: (context, current, child) {
                        return ValueListenableBuilder<int>(
                          valueListenable: _progressTotal,
                          builder: (context, total, child) {
                            final remaining = total - current;
                            return _buildStatItem(
                              icon: Icons.hourglass_empty,
                              color: Colors.orange,
                              label: 'Remaining',
                              value: remaining.toString(),
                            );
                          },
                        );
                      },
                    ),
                  ],
                ),

                SizedBox(height: 20.h),

                // Batch bilgisi (eğer batch kullanılıyorsa)
                if (needsBatching)
                  ValueListenableBuilder<int>(
                    valueListenable: _progressCurrentBatch,
                    builder: (context, currentBatch, child) {
                      return ValueListenableBuilder<int>(
                        valueListenable: _progressTotalBatches,
                        builder: (context, totalBatches, child) {
                          return Container(
                            width: double.infinity,
                            padding: EdgeInsets.all(12.w),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.blue.shade200),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.layers, color: Colors.blue.shade700, size: 20.sp),
                                SizedBox(width: 8.w),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Batch Progress',
                                        style: TextStyle(fontSize: 11.sp, color: Colors.blue.shade600, fontWeight: FontWeight.w600),
                                      ),
                                      SizedBox(height: 2.h),
                                      Text(
                                        'Batch $currentBatch of $totalBatches',
                                        style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: Colors.blue.shade800),
                                      ),
                                      SizedBox(height: 2.h),
                                      Text(
                                        '$SMS_HOURLY_LIMIT SMS per batch • $WAIT_DURATION_MINUTES min wait',
                                        style: TextStyle(fontSize: 10.sp, color: Colors.blue.shade600),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),

                if (needsBatching) SizedBox(height: 12.h),

                // Bekleme mesajı (batch arası bekleme)
                ValueListenableBuilder<bool>(
                  valueListenable: _progressIsWaiting,
                  builder: (context, isWaiting, child) {
                    if (!isWaiting) return const SizedBox.shrink();
                    return ValueListenableBuilder<String>(
                      valueListenable: _progressWaitMessage,
                      builder: (context, message, child) {
                        return Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(14.w),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.orange.shade300, width: 2),
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.timer, color: Colors.orange.shade700, size: 32.sp),
                              SizedBox(height: 8.h),
                              Text(
                                'Batch Break',
                                style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: Colors.orange.shade800),
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                message,
                                style: TextStyle(fontSize: 13.sp, color: Colors.orange.shade700),
                              ),
                              SizedBox(height: 6.h),
                              Text(
                                'Preventing spam detection...',
                                style: TextStyle(fontSize: 11.sp, color: Colors.orange.shade600),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),

                ValueListenableBuilder<bool>(
                  valueListenable: _progressIsWaiting,
                  builder: (context, isWaiting, child) {
                    return isWaiting ? SizedBox(height: 12.h) : const SizedBox.shrink();
                  },
                ),

                // Current client
                ValueListenableBuilder<String>(
                  valueListenable: _progressCurrentClient,
                  builder: (context, clientName, child) {
                    if (clientName.isEmpty) return const SizedBox.shrink();
                    return Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sending to:',
                            style: TextStyle(fontSize: 11.sp, color: Colors.grey.shade600),
                          ),
                          SizedBox(height: 4.h),
                          Text(
                            clientName,
                            style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600, color: Colors.black87),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      barrierDismissible: false,
    );

    // Start sending
    onStart();
  }

  Widget _buildStatItem({required IconData icon, required Color color, required String label, required String value}) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28.sp),
        SizedBox(height: 6.h),
        Text(
          value,
          style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold, color: color),
        ),
        SizedBox(height: 2.h),
        Text(
          label,
          style: TextStyle(fontSize: 11.sp, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  Widget _statusTab({required String label, required Color color, required bool isActive, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
        decoration: BoxDecoration(
          color: isActive ? color.withValues(alpha: 0.15) : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isActive ? color : Colors.transparent, width: 1),
        ),
        child: Text(
          label,
          style: TextStyle(color: isActive ? color : Colors.grey.shade700, fontWeight: FontWeight.w600, fontSize: 11.sp),
        ),
      ),
    );
  }

  Color _statusColor(SmsSendStatus status) {
    switch (status) {
      case SmsSendStatus.sending:
        return Colors.orange;
      case SmsSendStatus.sent:
        return Colors.green;
      case SmsSendStatus.failed:
        return Colors.red;
      case SmsSendStatus.idle:
      default:
        return Colors.grey;
    }
  }

  String _statusLabel(SmsSendStatus status) {
    switch (status) {
      case SmsSendStatus.sending:
        return 'Gidiyor';
      case SmsSendStatus.sent:
        return 'Gitdi';
      case SmsSendStatus.failed:
        return 'Gitmedi';
      case SmsSendStatus.idle:
      default:
        return 'Hazir';
    }
  }

  void _openSettingsDialog() {
    final clientsUrlController = TextEditingController(text: ApiConstants.clientsUrl);

    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
              decoration: BoxDecoration(
                color: kPrimaryColor2,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  Icon(Icons.settings, color: Colors.white, size: 24.sp),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Text(
                      'Sazlamalar',
                      style: TextStyle(color: Colors.white, fontSize: 18.sp, fontWeight: FontWeight.w600),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Get.back(),
                    child: Icon(Icons.close, color: Colors.white, size: 22.sp),
                  ),
                ],
              ),
            ),
            // Body
            Padding(
              padding: EdgeInsets.all(20.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Müşderi API URL',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp, color: Colors.black87),
                  ),
                  SizedBox(height: 8.h),
                  TextField(
                    controller: clientsUrlController,
                    maxLines: 4,
                    style: TextStyle(fontSize: 13.sp, color: Colors.black87),
                    decoration: InputDecoration(
                      hintText: 'http://IP:PORT/clients/',
                      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13.sp),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                      contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: kPrimaryColor2, width: 2),
                      ),
                    ),
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    'Häzirki: ${ApiConstants.clientsUrl}',
                    style: TextStyle(fontSize: 11.sp, color: Colors.grey.shade500),
                  ),
                  SizedBox(height: 24.h),

                  // Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            clientsUrlController.text = ApiConstants.defaultClientsUrl;
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.grey.shade700,
                            side: BorderSide(color: Colors.grey.shade300),
                            padding: EdgeInsets.symmetric(vertical: 14.h),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: Text('Başdaky', style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: () async {
                            await ApiConstants.setClientsUrl(clientsUrlController.text);
                            Get.back();
                            // Backend kullanmıyoruz, sadece Excel
                            showSnackBar(
                              'Üstünlik',
                              'URL üstünlikli ýatda saklandy',
                              Colors.green,
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: kPrimaryColor2,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(vertical: 14.h),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            elevation: 0,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.save, size: 18.sp),
                              SizedBox(width: 8.w),
                              Text('Ýatda sakla', style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Excel'den numara import etme
  Future<void> _importFromExcel() async {
    try {
      // Dosya seçici aç
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
      );

      if (result == null || result.files.single.path == null) {
        return; // Kullanıcı iptal etti
      }

      // Loading dialog göster
      Get.dialog(
        WillPopScope(
          onWillPop: () async => false,
          child: Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: EdgeInsets.all(24.w),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: kPrimaryColor2),
                  SizedBox(height: 20.h),
                  Text(
                    'Excel dosyası okunuyor...',
                    style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
        barrierDismissible: false,
      );

      final file = File(result.files.single.path!);
      final bytes = file.readAsBytesSync();
      final excelFile = excel.Excel.decodeBytes(bytes);

      List<String> numbers = [];
      Set<String> uniqueNumbers = {}; // Duplicate kontrolü için

      // Tüm sheet'leri oku
      for (var table in excelFile.tables.keys) {
        final sheet = excelFile.tables[table];
        if (sheet == null) continue;

        // Her satırı oku
        for (var row in sheet.rows) {
          for (var cell in row) {
            if (cell?.value != null) {
              final value = cell!.value.toString().trim();
              // Sadece rakamlardan oluşan veya + ile başlayan değerleri al
              if (value.isNotEmpty && (RegExp(r'^\+?\d+$').hasMatch(value))) {
                numbers.add(value);
                uniqueNumbers.add(value);
              }
            }
          }
        }
      }

      // Loading dialog'u kapat
      Get.back();

      if (numbers.isEmpty) {
        Get.snackbar(
          'error_title'.tr,
          'Excel dosyasında telefon numarası bulunamadı',
          backgroundColor: Colors.red,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM,
        );
        return;
      }

      // Duplicate sayısını hesapla
      final duplicateCount = numbers.length - uniqueNumbers.length;

      // Controller'a ekle (duplicate'leri filtrele)
      clientsController.addImportedNumbers(uniqueNumbers.toList());

      // Başarı mesajı
      String message = '${uniqueNumbers.length} numara import edildi';
      if (duplicateCount > 0) {
        message += '\n$duplicateCount tekrarlayan numara elendi';
      }

      Get.snackbar(
        'done'.tr,
        message,
        backgroundColor: Colors.green,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        duration: Duration(seconds: 3),
      );

      setState(() {}); // UI'ı güncelle
    } catch (e) {
      // Loading dialog açıksa kapat
      if (Get.isDialogOpen ?? false) {
        Get.back();
      }

      print('Excel import error: $e');
      Get.snackbar(
        'error_title'.tr,
        'Excel dosyası okunamadı. Lütfen geçerli bir Excel dosyası seçin.',
        backgroundColor: Colors.red,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  /// Import edilmiş numaraları göster
  void _showImportedNumbers() {
    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          constraints: BoxConstraints(maxHeight: Get.height * 0.7, maxWidth: Get.width * 0.9),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
                decoration: BoxDecoration(
                  color: kPrimaryColor2,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.list_alt, color: Colors.white, size: 24.sp),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Text(
                        'imported_numbers'.tr,
                        style: TextStyle(color: Colors.white, fontSize: 18.sp, fontWeight: FontWeight.w600),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Get.back(),
                      child: Icon(Icons.close, color: Colors.white, size: 22.sp),
                    ),
                  ],
                ),
              ),
              Obx(() {
                final numbers = clientsController.importedNumbers;
                if (numbers.isEmpty) {
                  return Padding(
                    padding: EdgeInsets.all(40.w),
                    child: Column(
                      children: [
                        Icon(Icons.inbox, size: 64.sp, color: Colors.grey.shade300),
                        SizedBox(height: 16.h),
                        Text(
                          'no_imported_numbers'.tr,
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 14.sp),
                        ),
                      ],
                    ),
                  );
                }

                return Expanded(
                  child: Column(
                    children: [
                      Padding(
                        padding: EdgeInsets.all(16.w),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${numbers.length} ${'users'.tr}',
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.sp),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () {
                                Get.back();
                                Get.defaultDialog(
                                  title: 'clear_all'.tr,
                                  middleText: '${'clear_all'.tr}?',
                                  textConfirm: 'yes'.tr,
                                  textCancel: 'cancel'.tr,
                                  confirmTextColor: Colors.white,
                                  onConfirm: () {
                                    clientsController.clearAllImportedNumbers();
                                    Get.back();
                                  },
                                );
                              },
                              icon: Icon(Icons.delete_sweep, size: 18.sp, color: Colors.red),
                              label: Text('clear_all'.tr, style: TextStyle(color: Colors.red, fontSize: 12.sp)),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView.separated(
                          padding: EdgeInsets.symmetric(horizontal: 16.w),
                          itemCount: numbers.length,
                          separatorBuilder: (_, __) => Divider(height: 1),
                          itemBuilder: (context, index) {
                            final number = numbers[index];
                            return ListTile(
                              contentPadding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                              leading: CircleAvatar(
                                backgroundColor: kPrimaryColor2.withOpacity(0.1),
                                child: Icon(Icons.phone, color: kPrimaryColor2, size: 20.sp),
                              ),
                              title: Text(
                                number,
                                style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w500),
                              ),
                              trailing: IconButton(
                                icon: Icon(Icons.delete, color: Colors.red.shade400, size: 20.sp),
                                onPressed: () {
                                  clientsController.deleteImportedNumber(number);
                                },
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
