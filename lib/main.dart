import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:stock_managament_app/app/modules/auth/login_view.dart';
import 'package:stock_managament_app/app/modules/sendSMS/bindings/send_s_m_s_binding.dart';
import 'package:stock_managament_app/app/modules/sendSMS/controllers/sms_translations.dart';
import 'package:stock_managament_app/app/modules/sendSMS/views/send_sms_view.dart';
import 'package:stock_managament_app/app/product/initialize/app_start_init.dart';
import 'package:stock_managament_app/app/product/theme/theme_contants.dart';

Future<void> main() async {
  await AppStartInit.init();

  // Ekranın kapanmasını engelle
  try {
    await WakelockPlus.enable();
  } catch (e) {
    // Wakelock hatası - kritik değil, devam edebiliriz
    print('⚠️ Wakelock enable failed: $e');
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final storage = GetStorage();
    final isLoggedIn = storage.read<bool>('is_logged_in') ?? false;
    final savedLang = storage.read<String>('lang') ?? 'tm';

    // Giriş yapılmışsa controller'ları başlat
    if (isLoggedIn) {
      SendSMSBinding().dependencies();
    }

    return ScreenUtilInit(
      designSize: const Size(360, 690),
      minTextAdapt: true,
      splitScreenMode: true,
      ensureScreenSize: true,
      builder: (_, child) {
        return GetMaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'SMS Ugratmak',
          theme: AppThemes.lightTheme,
          translations: SmsTranslations(),
          locale: Locale(savedLang),
          fallbackLocale: const Locale('tm'),
          home: isLoggedIn ? const SendSMSView() : const LoginView(),
        );
      },
    );
  }
}
