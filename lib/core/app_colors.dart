import 'package:flutter/material.dart';

class AppColors extends ThemeExtension<AppColors> {
  // ── Backgrounds ───────────────────────────────────────────
  final Color scaffoldBg;
  final Color cardBg;
  final Color cardBgElevated;
  final Color inputBg;
  final Color dialogBg;
  final Color appBarBg;

  // ── Text ──────────────────────────────────────────────────
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textDisabled;
  final Color textHint;

  // ── Borders & Dividers ────────────────────────────────────
  final Color divider;
  final Color border;
  final Color borderSubtle;

  // ── Accent ────────────────────────────────────────────────
  final Color accent;
  final Color accentSurface;
  final Color accentButton;

  // ── Semantic ──────────────────────────────────────────────
  final Color success;
  final Color successSurface;
  final Color warning;
  final Color warningSurface;
  final Color error;
  final Color info;
  final Color infoSurface;

  // ── Interactive ───────────────────────────────────────────
  final Color chipBg;
  final Color chipSelectedBg;
  final Color myPartyBg;
  final Color myPartyBorder;

  // ── Icon ──────────────────────────────────────────────────
  final Color iconPrimary;
  final Color iconSecondary;

  const AppColors({
    required this.scaffoldBg,
    required this.cardBg,
    required this.cardBgElevated,
    required this.inputBg,
    required this.dialogBg,
    required this.appBarBg,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.textDisabled,
    required this.textHint,
    required this.divider,
    required this.border,
    required this.borderSubtle,
    required this.accent,
    required this.accentSurface,
    required this.accentButton,
    required this.success,
    required this.successSurface,
    required this.warning,
    required this.warningSurface,
    required this.error,
    required this.info,
    required this.infoSurface,
    required this.chipBg,
    required this.chipSelectedBg,
    required this.myPartyBg,
    required this.myPartyBorder,
    required this.iconPrimary,
    required this.iconSecondary,
  });

  static const dark = AppColors(
    scaffoldBg: Color(0xFF0A0A0F),
    cardBg: Color(0xFF1E1E2C),
    cardBgElevated: Color(0xFF2A2A3E),
    inputBg: Color(0xFF2A2A2A),
    dialogBg: Color(0xFF1E1E1E),
    appBarBg: Colors.black,
    textPrimary: Colors.white,
    textSecondary: Colors.white70,
    textTertiary: Colors.white54,
    textDisabled: Colors.white38,
    textHint: Colors.white24,
    divider: Colors.white12,
    border: Colors.white24,
    borderSubtle: Colors.white10,
    accent: Colors.purpleAccent,
    accentSurface: Color(0xFF1E1040),
    accentButton: Color(0xFF7B2FBE),
    success: Colors.greenAccent,
    successSurface: Color(0xFF1A3A1A),
    warning: Colors.orangeAccent,
    warningSurface: Color(0xFF3A2A1A),
    error: Colors.redAccent,
    info: Colors.blueAccent,
    infoSurface: Color(0xFF1A2A3A),
    chipBg: Color(0xFF2A2A3E),
    chipSelectedBg: Color(0xFF3A1F6B),
    myPartyBg: Color(0xFF1E1040),
    myPartyBorder: Color(0xFF7B2FBE),
    iconPrimary: Colors.white,
    iconSecondary: Colors.white54,
  );

  static const light = AppColors(
    scaffoldBg: Color(0xFFF5F5F5),
    cardBg: Colors.white,
    cardBgElevated: Color(0xFFF0F0F5),
    inputBg: Color(0xFFF0F0F0),
    dialogBg: Colors.white,
    appBarBg: Colors.white,
    textPrimary: Color(0xFF1A1A2E),
    textSecondary: Color(0xFF555566),
    textTertiary: Color(0xFF888899),
    textDisabled: Color(0xFFAAAAAA),
    textHint: Color(0xFFCCCCCC),
    divider: Color(0xFFE0E0E0),
    border: Color(0xFFCCCCCC),
    borderSubtle: Color(0xFFEEEEEE),
    accent: Colors.purpleAccent,
    accentSurface: Color(0xFFF3E8FF),
    accentButton: Color(0xFF7B2FBE),
    success: Color(0xFF2E7D32),
    successSurface: Color(0xFFE8F5E9),
    warning: Colors.orange,
    warningSurface: Color(0xFFFFF3E0),
    error: Colors.redAccent,
    info: Colors.blueAccent,
    infoSurface: Color(0xFFE3F2FD),
    chipBg: Color(0xFFEEEEF5),
    chipSelectedBg: Color(0xFFE8D5FF),
    myPartyBg: Color(0xFFF3E8FF),
    myPartyBorder: Color(0xFF7B2FBE),
    iconPrimary: Color(0xFF1A1A2E),
    iconSecondary: Color(0xFF888899),
  );

  @override
  AppColors copyWith({
    Color? scaffoldBg,
    Color? cardBg,
    Color? cardBgElevated,
    Color? inputBg,
    Color? dialogBg,
    Color? appBarBg,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? textDisabled,
    Color? textHint,
    Color? divider,
    Color? border,
    Color? borderSubtle,
    Color? accent,
    Color? accentSurface,
    Color? accentButton,
    Color? success,
    Color? successSurface,
    Color? warning,
    Color? warningSurface,
    Color? error,
    Color? info,
    Color? infoSurface,
    Color? chipBg,
    Color? chipSelectedBg,
    Color? myPartyBg,
    Color? myPartyBorder,
    Color? iconPrimary,
    Color? iconSecondary,
  }) {
    return AppColors(
      scaffoldBg: scaffoldBg ?? this.scaffoldBg,
      cardBg: cardBg ?? this.cardBg,
      cardBgElevated: cardBgElevated ?? this.cardBgElevated,
      inputBg: inputBg ?? this.inputBg,
      dialogBg: dialogBg ?? this.dialogBg,
      appBarBg: appBarBg ?? this.appBarBg,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      textDisabled: textDisabled ?? this.textDisabled,
      textHint: textHint ?? this.textHint,
      divider: divider ?? this.divider,
      border: border ?? this.border,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      accent: accent ?? this.accent,
      accentSurface: accentSurface ?? this.accentSurface,
      accentButton: accentButton ?? this.accentButton,
      success: success ?? this.success,
      successSurface: successSurface ?? this.successSurface,
      warning: warning ?? this.warning,
      warningSurface: warningSurface ?? this.warningSurface,
      error: error ?? this.error,
      info: info ?? this.info,
      infoSurface: infoSurface ?? this.infoSurface,
      chipBg: chipBg ?? this.chipBg,
      chipSelectedBg: chipSelectedBg ?? this.chipSelectedBg,
      myPartyBg: myPartyBg ?? this.myPartyBg,
      myPartyBorder: myPartyBorder ?? this.myPartyBorder,
      iconPrimary: iconPrimary ?? this.iconPrimary,
      iconSecondary: iconSecondary ?? this.iconSecondary,
    );
  }

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      scaffoldBg: Color.lerp(scaffoldBg, other.scaffoldBg, t)!,
      cardBg: Color.lerp(cardBg, other.cardBg, t)!,
      cardBgElevated: Color.lerp(cardBgElevated, other.cardBgElevated, t)!,
      inputBg: Color.lerp(inputBg, other.inputBg, t)!,
      dialogBg: Color.lerp(dialogBg, other.dialogBg, t)!,
      appBarBg: Color.lerp(appBarBg, other.appBarBg, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      textDisabled: Color.lerp(textDisabled, other.textDisabled, t)!,
      textHint: Color.lerp(textHint, other.textHint, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSurface: Color.lerp(accentSurface, other.accentSurface, t)!,
      accentButton: Color.lerp(accentButton, other.accentButton, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSurface: Color.lerp(successSurface, other.successSurface, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSurface: Color.lerp(warningSurface, other.warningSurface, t)!,
      error: Color.lerp(error, other.error, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoSurface: Color.lerp(infoSurface, other.infoSurface, t)!,
      chipBg: Color.lerp(chipBg, other.chipBg, t)!,
      chipSelectedBg: Color.lerp(chipSelectedBg, other.chipSelectedBg, t)!,
      myPartyBg: Color.lerp(myPartyBg, other.myPartyBg, t)!,
      myPartyBorder: Color.lerp(myPartyBorder, other.myPartyBorder, t)!,
      iconPrimary: Color.lerp(iconPrimary, other.iconPrimary, t)!,
      iconSecondary: Color.lerp(iconSecondary, other.iconSecondary, t)!,
    );
  }
}

extension AppColorsExtension on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>() ?? AppColors.dark;
}
