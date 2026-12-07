import 'package:flutter/material.dart';

import 'models/channel.dart';

/// Cinematic dark palette for Virtual Film Production.
class AppColors {
  static const bg = Color(0xFF0B0A10);
  static const surface = Color(0xFF15131D);
  static const surfaceHigh = Color(0xFF1F1C2A);
  static const line = Color(0xFF2B2739);
  static const text = Color(0xFFF4F2F9);
  static const muted = Color(0xFF9C98AD);
  static const ember = Color(0xFFFF7A45);
  static const violet = Color(0xFF8B6CFF);
  static const success = Color(0xFF3DD68C);
  static const warning = Color(0xFFFFB547);
  static const danger = Color(0xFFFF5D6C);

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [violet, ember],
  );
}

extension ChannelStyle on Channel {
  /// Brand colour of each platform, brightened where needed for the dark UI.
  Color get color => switch (this) {
        Channel.website => AppColors.violet,
        Channel.facebook => const Color(0xFF1877F2),
        Channel.instagram => const Color(0xFFE1306C),
        Channel.linkedin => const Color(0xFF2D8CFF),
        Channel.threads => const Color(0xFFE8E8E8),
        Channel.pinterest => const Color(0xFFE60023),
        Channel.bluesky => const Color(0xFF1185FE),
        Channel.mastodon => const Color(0xFF7B7CFF),
        Channel.tumblr => const Color(0xFF7FA3CC),
        Channel.telegram => const Color(0xFF26A5E4),
        Channel.google => const Color(0xFF34A853),
      };
}

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.violet, brightness: Brightness.dark).copyWith(
    primary: AppColors.ember,
    onPrimary: Colors.white,
    secondary: AppColors.violet,
    surface: AppColors.surface,
    onSurface: AppColors.text,
    error: AppColors.danger,
    outline: AppColors.muted,
    outlineVariant: AppColors.line,
    surfaceContainerLow: AppColors.surface,
    surfaceContainer: AppColors.surface,
    surfaceContainerHigh: AppColors.surfaceHigh,
    surfaceContainerHighest: AppColors.surfaceHigh,
  );
  final radius = BorderRadius.circular(14);
  final base = ThemeData(useMaterial3: true, brightness: Brightness.dark, colorScheme: scheme);

  return base.copyWith(
    scaffoldBackgroundColor: AppColors.bg,
    textTheme: base.textTheme.apply(bodyColor: AppColors.text, displayColor: AppColors.text),
    dividerColor: AppColors.line,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bg,
      foregroundColor: AppColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.text),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceHigh,
      border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: AppColors.ember, width: 1.4),
      ),
      labelStyle: const TextStyle(color: AppColors.muted),
      hintStyle: const TextStyle(color: AppColors.muted),
      helperStyle: const TextStyle(color: AppColors.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 50),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        foregroundColor: AppColors.text,
        side: const BorderSide(color: AppColors.line),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.ember.withAlpha(46),
      height: 68,
      labelTextStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surfaceHigh,
      side: const BorderSide(color: AppColors.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      labelStyle: const TextStyle(color: AppColors.text),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.surfaceHigh,
      contentTextStyle: TextStyle(color: AppColors.text),
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: AppColors.surface),
  );
}
