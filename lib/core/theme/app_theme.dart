import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../brand/brand.dart';
import 'app_colors.dart';
import 'app_typography.dart';

/// Tema aplikasi. Terpisah dari main.dart supaya bisa dipakai di tes.
ThemeData rextraTheme() => ThemeData(
      useMaterial3: true,
      fontFamily: 'Poppins',
      colorScheme: ColorScheme.fromSeed(
        seedColor: Brand.blue,
        primary: Brand.blue,
        secondary: const Color(0xFF102542),
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: Brand.canvas,
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        titleTextStyle: Brand.title(19),
        contentTextStyle: Brand.text(14),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: Color(0xFF102542)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary600,
          foregroundColor: Colors.white,
          minimumSize: Size(double.infinity, 52.h),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Brand.buttonRadius),
          ),
          textStyle: AppTypography.bodyLarge.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary100,
          foregroundColor: AppColors.primary600,
          minimumSize: Size(double.infinity, 52.h),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Brand.buttonRadius),
          ),
          textStyle: AppTypography.bodyLarge.copyWith(
            color: AppColors.primary600,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
