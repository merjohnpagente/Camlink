import 'package:flutter/material.dart';

import 'tokens.dart';

/// Typography scale from design.md (Inter).
/// Display 30/Bold, Screen title 25/Semibold, Section 18/Semibold,
/// Body 14/Regular, Secondary 12/Regular, Small label 11/Medium.
TextTheme _textTheme(CamColors c) {
  TextStyle s(double size, FontWeight w, Color color, {double? height, double? ls}) =>
      TextStyle(
        fontFamily: 'Inter',
        fontSize: size,
        fontWeight: w,
        color: color,
        height: height,
        letterSpacing: ls,
      );
  return TextTheme(
    displayLarge: s(30, FontWeight.w700, c.textPrimary, height: 1.2, ls: -0.4),
    headlineMedium: s(25, FontWeight.w600, c.textPrimary, height: 1.2, ls: -0.3),
    titleMedium: s(18, FontWeight.w600, c.textPrimary, height: 1.3),
    titleSmall: s(14, FontWeight.w600, c.textPrimary, height: 1.4),
    bodyLarge: s(14, FontWeight.w400, c.textPrimary, height: 1.45),
    bodyMedium: s(14, FontWeight.w400, c.textPrimary, height: 1.45),
    bodySmall: s(12, FontWeight.w400, c.textSecondary, height: 1.4),
    labelLarge: s(14, FontWeight.w600, c.textPrimary),
    labelMedium: s(12, FontWeight.w500, c.textSecondary),
    labelSmall: s(11, FontWeight.w500, c.textSecondary, ls: 0.2),
  );
}

ThemeData buildCamTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? CamColors.dark : CamColors.light;
  final text = _textTheme(c);

  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.accent,
    onPrimary: c.onAccent,
    secondary: c.accent,
    onSecondary: c.onAccent,
    error: c.error,
    onError: c.background,
    surface: c.surface,
    onSurface: c.textPrimary,
    surfaceContainerHighest: c.elevated,
    outline: c.divider,
    outlineVariant: c.divider,
  );

  OutlineInputBorder border(Color color, [double w = 1]) => OutlineInputBorder(
        borderRadius: Corners.rs,
        borderSide: BorderSide(color: color, width: w),
      );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: 'Inter',
    colorScheme: scheme,
    scaffoldBackgroundColor: c.background,
    canvasColor: c.background,
    splashFactory: InkRipple.splashFactory,
    dividerColor: c.divider,
    dividerTheme: DividerThemeData(color: c.divider, thickness: 1, space: 1),
    textTheme: text,
    extensions: [c],
    appBarTheme: AppBarTheme(
      backgroundColor: c.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleMedium,
      iconTheme: IconThemeData(color: c.textPrimary, size: 22),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
    }),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.accent,
        foregroundColor: c.onAccent,
        disabledBackgroundColor: c.elevated,
        disabledForegroundColor: c.textMuted,
        minimumSize: const Size.fromHeight(Space.buttonHeight),
        shape: RoundedRectangleBorder(borderRadius: Corners.rs),
        textStyle: text.labelLarge,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.textPrimary,
        minimumSize: const Size.fromHeight(Space.buttonHeight),
        side: BorderSide(color: c.divider),
        shape: RoundedRectangleBorder(borderRadius: Corners.rs),
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.accent,
        minimumSize: const Size(Space.minTouch, Space.minTouch),
        textStyle: text.labelLarge,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: Space.l, vertical: 16),
      hintStyle: text.bodyMedium?.copyWith(color: c.textMuted),
      labelStyle: text.bodySmall,
      border: border(c.divider),
      enabledBorder: border(c.divider),
      focusedBorder: border(c.accent, 1.5),
      errorBorder: border(c.error),
      focusedErrorBorder: border(c.error, 1.5),
      errorStyle: text.bodySmall?.copyWith(color: c.error),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.elevated,
      contentTextStyle: text.bodyMedium,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: Corners.rs),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Corners.l)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: Corners.rl),
      titleTextStyle: text.titleMedium,
      contentTextStyle: text.bodyMedium,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? c.onAccent : c.textSecondary),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? c.accent : c.elevated),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.accent,
      linearTrackColor: c.elevated,
    ),
  );
}
