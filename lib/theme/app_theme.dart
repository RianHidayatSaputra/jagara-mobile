import 'package:flutter/material.dart';
import 'app_colors.dart';

abstract final class AppTheme {
  static ThemeData get light => ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.forest,
      brightness: Brightness.light,
    ),
    fontFamily: 'Roboto',
    textTheme: ThemeData.light().textTheme.apply(
      fontFamily: 'Roboto',
      decoration: TextDecoration.none,
    ),
  );
}
