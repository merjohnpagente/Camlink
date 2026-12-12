import 'package:flutter/material.dart';

/// Colour palette from design.md. Dark is the default theme.
@immutable
class CamColors extends ThemeExtension<CamColors> {
  const CamColors({
    required this.background,
    required this.surface,
    required this.elevated,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.success,
    required this.warning,
    required this.error,
    required this.divider,
  });

  final Color background;
  final Color surface;
  final Color elevated;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color onAccent;
  final Color success;
  final Color warning;
  final Color error;
  final Color divider;

  static const dark = CamColors(
    background: Color(0xFF101110),
    surface: Color(0xFF191B19),
    elevated: Color(0xFF222522),
    textPrimary: Color(0xFFF4F5F2),
    textSecondary: Color(0xFF969B94),
    textMuted: Color(0xFF686E67),
    accent: Color(0xFFB5D98B),
    onAccent: Color(0xFF101110),
    success: Color(0xFF7CB98A),
    warning: Color(0xFFD9AC62),
    error: Color(0xFFD97878),
    divider: Color(0xFF2B2E2A),
  );

  // design.md only specifies background/surface/text/accent for light; the
  // remaining values are derived to keep the same relationships.
  static const light = CamColors(
    background: Color(0xFFF5F6F2),
    surface: Color(0xFFFFFFFF),
    elevated: Color(0xFFEDEFE9),
    textPrimary: Color(0xFF171A17),
    textSecondary: Color(0xFF777D75),
    textMuted: Color(0xFF9A9F97),
    accent: Color(0xFF607D46),
    onAccent: Color(0xFFFFFFFF),
    success: Color(0xFF4F8F5F),
    warning: Color(0xFF9C7220),
    error: Color(0xFFB04848),
    divider: Color(0xFFE2E5DE),
  );

  @override
  CamColors copyWith() => this;

  @override
  CamColors lerp(ThemeExtension<CamColors>? other, double t) {
    if (other is! CamColors) return this;
    return CamColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      elevated: Color.lerp(elevated, other.elevated, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
    );
  }
}

/// 8-point spacing system.
class Space {
  Space._();
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16; // standard component spacing
  static const double xl = 20; // screen horizontal padding
  static const double xxl = 24;
  static const double section = 28; // section spacing
  static const double huge = 40;

  static const double screenH = 20;
  static const double buttonHeight = 52;
  static const double inputHeight = 52;
  static const double minTouch = 48; // >= 44 per design.md
}

/// Corner radii, 12-18 only.
class Corners {
  Corners._();
  static const double s = 12;
  static const double m = 14;
  static const double l = 18;
  static BorderRadius get rs => BorderRadius.circular(s);
  static BorderRadius get rm => BorderRadius.circular(m);
  static BorderRadius get rl => BorderRadius.circular(l);
}

/// Motion: 150-250ms.
class Motion {
  Motion._();
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 250);
  static const Curve curve = Curves.easeOutCubic;
}

extension CamThemeX on BuildContext {
  CamColors get colors => Theme.of(this).extension<CamColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
}
