import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:stock_managament_app/app/modules/sendSMS/bindings/send_s_m_s_binding.dart';
import 'package:stock_managament_app/app/modules/sendSMS/views/send_sms_view.dart';
import 'package:stock_managament_app/constants/customWidget/constants.dart';

// 10 adet geçerli lisans kodu
const List<String> _validLicenses = [
  'ATLY-2A7F-K9QR',
  'ATLY-5B3D-M4WX',
  'ATLY-8C1E-P7ZT',
  'ATLY-3D9G-N2YS',
  'ATLY-6E4H-L5VU',
  'ATLY-1F8J-Q3XP',
  'ATLY-4G2K-R6WM',
  'ATLY-7H6L-S1TN',
  'ATLY-9I3M-T8OK',
  'ATLY-2J7N-U4PL',
];

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> with SingleTickerProviderStateMixin {
  final _controller = TextEditingController();
  final _storage = GetStorage();
  bool _loading = false;
  String? _error;
  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _animController.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    _animController.dispose();
    super.dispose();
  }

  void _login() {
    final key = _controller.text.trim().toUpperCase();

    if (key.isEmpty) {
      setState(() => _error = 'Lisans kodunu giriň');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    Future.delayed(const Duration(milliseconds: 600), () {
      if (!mounted) return;

      if (_validLicenses.contains(key)) {
        _storage.write('license_key', key);
        _storage.write('is_logged_in', true);
        SendSMSBinding().dependencies();
        Get.offAll(() => const SendSMSView());
      } else {
        setState(() {
          _loading = false;
          _error = 'Nädogry lisans kody. Täzeden synanyşyň.';
        });
        HapticFeedback.heavyImpact();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kPrimaryColor2,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: 28.w),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Logo / İkon
                  Container(
                    width: 88.w,
                    height: 88.w,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.sms_rounded, color: Colors.white, size: 44.sp),
                  ),
                  SizedBox(height: 24.h),
                  Text(
                    'SMS Ugratmak',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 26.sp,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    'Dowam etmek üçin lisans kodyňyzy giriziň',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13.sp,
                    ),
                  ),
                  SizedBox(height: 40.h),

                  // Kod giriş kutusu
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16.r),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    padding: EdgeInsets.all(24.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Lisans Kody',
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        SizedBox(height: 8.h),
                        TextField(
                          controller: _controller,
                          textCapitalization: TextCapitalization.characters,
                          style: TextStyle(
                            fontSize: 18.sp,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                            color: Colors.black87,
                          ),
                          decoration: InputDecoration(
                            hintText: 'ATLY-XXXX-XXXX',
                            hintStyle: TextStyle(
                              color: Colors.grey.shade400,
                              fontSize: 16.sp,
                              letterSpacing: 1.5,
                              fontWeight: FontWeight.w500,
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                            contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.r),
                              borderSide: BorderSide(color: Colors.grey.shade200),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.r),
                              borderSide: BorderSide(color: Colors.grey.shade200),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.r),
                              borderSide: BorderSide(color: kPrimaryColor2, width: 2),
                            ),
                            errorBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.r),
                              borderSide: const BorderSide(color: Colors.red, width: 1.5),
                            ),
                            suffixIcon: _controller.text.isNotEmpty
                                ? IconButton(
                                    icon: Icon(Icons.clear, color: Colors.grey.shade400, size: 18.sp),
                                    onPressed: () {
                                      _controller.clear();
                                      setState(() => _error = null);
                                    },
                                  )
                                : null,
                          ),
                          onChanged: (_) => setState(() => _error = null),
                          onSubmitted: (_) => _login(),
                        ),

                        // Hata mesajı
                        if (_error != null) ...[
                          SizedBox(height: 10.h),
                          Row(
                            children: [
                              Icon(Icons.error_outline, color: Colors.red.shade600, size: 16.sp),
                              SizedBox(width: 6.w),
                              Expanded(
                                child: Text(
                                  _error!,
                                  style: TextStyle(color: Colors.red.shade600, fontSize: 12.sp),
                                ),
                              ),
                            ],
                          ),
                        ],

                        SizedBox(height: 20.h),

                        // Giriş butonu
                        SizedBox(
                          width: double.infinity,
                          height: 50.h,
                          child: ElevatedButton(
                            onPressed: _loading ? null : _login,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: kPrimaryColor2,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                              elevation: 0,
                            ),
                            child: _loading
                                ? SizedBox(
                                    width: 22.w,
                                    height: 22.w,
                                    child: const CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : Text(
                                    'Giriş',
                                    style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: 32.h),
                  Text(
                    '© 2025 Atelyam SMS',
                    style: TextStyle(color: Colors.white38, fontSize: 11.sp),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
