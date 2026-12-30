import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Typography tokens from the FinEase Figma file (Typography page).
/// Figma uses "General Sans Variable" for UI text and "Satoshi Variable" for display numbers.
class AppText {
  AppText._();

  static const _gs = 'GeneralSans';
  static const _sat = 'Satoshi';

  /// Display/Bold — Satoshi 34/41, +0.6% tracking (balances, big amounts)
  static const display = TextStyle(
    fontFamily: _sat,
    fontSize: 34,
    height: 41 / 34,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.2,
    color: AppColors.heading,
  );

  /// Large title — General Sans 28/34 semibold (screen titles like "What's your email?")
  static const largeTitle = TextStyle(
    fontFamily: _gs,
    fontSize: 28,
    height: 34 / 28,
    fontWeight: FontWeight.w600,
    color: AppColors.heading,
  );

  static const title2 = TextStyle(
    fontFamily: _gs,
    fontSize: 22,
    height: 28 / 22,
    fontWeight: FontWeight.w600,
    color: AppColors.heading,
  );

  /// Heading/Semi bold — 17/22
  static const heading = TextStyle(
    fontFamily: _gs,
    fontSize: 17,
    height: 22 / 17,
    fontWeight: FontWeight.w600,
    color: AppColors.heading,
  );

  /// Body — 17/22 regular
  static const body = TextStyle(
    fontFamily: _gs,
    fontSize: 17,
    height: 22 / 17,
    fontWeight: FontWeight.w400,
    color: AppColors.heading,
  );

  /// Subheading/medium — 15/20
  static const subheading = TextStyle(
    fontFamily: _gs,
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.24,
    color: AppColors.heading,
  );

  static const subheadingSemibold = TextStyle(
    fontFamily: _gs,
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.24,
    color: AppColors.heading,
  );

  /// Footnote — 13/18
  static const footnote = TextStyle(
    fontFamily: _gs,
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.08,
    color: AppColors.body,
  );

  static const footnoteMedium = TextStyle(
    fontFamily: _gs,
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.08,
    color: AppColors.body,
  );

  static const footnoteSemibold = TextStyle(
    fontFamily: _gs,
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.08,
    color: AppColors.heading,
  );

  /// Caption1/Semibold — 12/16
  static const caption1 = TextStyle(
    fontFamily: _gs,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w600,
    color: AppColors.body,
  );

  /// Caption2/Semibold — 11/13
  static const caption2 = TextStyle(
    fontFamily: _gs,
    fontSize: 11,
    height: 13 / 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.07,
    color: AppColors.heading,
  );
}
