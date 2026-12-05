import 'package:flutter/material.dart';
import 'package:wellmate/core/theme/colors.dart';

class AppTheme {
  static ThemeData buildTheme(Locale locale) {
    String fontFamily;

    switch (locale.languageCode) {
      case 'fa': // Dari
      case 'ps': // Pashto
        fontFamily = 'NotoNaskhArabic';
        break;
      case 'en':
      default:
        fontFamily = 'Roboto';
    }

    return ThemeData(
      fontFamily: fontFamily,
      textTheme: ThemeData.light().textTheme.apply(
        fontFamily: fontFamily,
      ),
      primarySwatch: Colors.blue,
      useMaterial3: true,

      scaffoldBackgroundColor: AppColors.background,

      canvasColor: AppColors.background,

      // Brand dialogs (warm cotton, plum actions) instead of Material's default purple.
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 22,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 16,
          height: 1.4,
          color: AppColors.textPrimary,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.appGreen),
      ),
    );
  }
}