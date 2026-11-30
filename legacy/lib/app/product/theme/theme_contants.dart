// ignore_for_file: public_member_api_docs

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:stock_managament_app/constants/customWidget/constants.dart';

class AppThemes {
  static ThemeData get lightTheme {
    return ThemeData(
      brightness: Brightness.light,
      fontFamily: 'PlusJakartaSans',
      colorSchemeSeed: kPrimaryColor,
      useMaterial3: true,
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
      ),
      scaffoldBackgroundColor: Colors.white,
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        backgroundColor: kPrimaryColor,
        systemOverlayStyle:
            SystemUiOverlayStyle(statusBarColor: Colors.white, systemNavigationBarDividerColor: Colors.white, statusBarBrightness: Brightness.light, systemNavigationBarColor: Colors.white),
        elevation: 0,
      ),
      visualDensity: VisualDensity.adaptivePlatformDensity,
    );
  }
}
