import 'package:material_ui/material_ui.dart';

/// Color tokens taken from the FinEase Figma file (Colors page / variables).
class AppColors {
  AppColors._();

  // Primary teal scale
  static const primary = Color(0xFF2E8B8B); // Primary/500 main
  static const primaryDark = Color(0xFF1E4243); // card gradient start
  static const primaryLight = Color(0xFFE6F3F3);

  // Text
  static const heading = Color(0xFF0C2527); // Heading/main
  static const body = Color(0xFF637477); // Body/main
  static const muted = Color(0xFFA3B0B1);

  // Surfaces
  static const background = Color(0xFFF8F9FA); // Bachground/main
  static const white = Color(0xFFFFFFFF);
  static const stroke = Color(0xFFE7EBEB); // Stroke
  static const disabled = Color(0xFFE7EBEB);
  static const disabledText = Color(0xFFA3B0B1);

  // Semantic
  static const success = Color(0xFF2EB872);
  static const error = Color(0xFFE5484D);
  static const warning = Color(0xFFF5A524);

  static const cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryDark, primary],
  );
}
