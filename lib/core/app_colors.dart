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
    // ── Backgrounds: 쿨톤 near-black (네온이 돋보이도록) ──
    scaffoldBg: Color(0xFF07070D),
    cardBg: Color(0xFF14141F),
    cardBgElevated: Color(0xFF1F1F2E),
    inputBg: Color(0xFF16161F),
    dialogBg: Color(0xFF14141F),
    appBarBg: Color(0xFF07070D),
    // ── Text: 고대비 쿨 화이트 (배경 대비 충분) ──
    textPrimary: Color(0xFFF4F6FF),
    textSecondary: Color(0xFFC2C8E0),
    textTertiary: Color(0xFF9298B5),
    textDisabled: Color(0xFF5E6479),
    textHint: Color(0xFF464B60),
    // ── Borders ──
    divider: Color(0x14FFFFFF),
    border: Color(0x33FFFFFF),
    borderSubtle: Color(0x0DFFFFFF),
    // ── Neon accents ──
    accent: Color(0xFFC44DFF), // 네온 퍼플
    accentSurface: Color(0xFF1F0F33),
    accentButton: Color(0xFF9D2EFF),
    success: Color(0xFF3DFFB0), // 네온 민트
    successSurface: Color(0xFF0C2A1E),
    warning: Color(0xFFFFC53D), // 네온 앰버
    warningSurface: Color(0xFF2E2410),
    error: Color(0xFFFF4D6D), // 네온 레드핑크
    info: Color(0xFF2EE6FF), // 네온 시안
    infoSurface: Color(0xFF0C2630),
    chipBg: Color(0xFF1F1F2E),
    chipSelectedBg: Color(0xFF34155C),
    myPartyBg: Color(0xFF1F0F33),
    myPartyBorder: Color(0xFF9D2EFF),
    iconPrimary: Color(0xFFF4F6FF),
    iconSecondary: Color(0xFF9298B5),
  );

  static const light = AppColors(
    // ── Backgrounds: 부드러운 파스텔 화이트 ──
    scaffoldBg: Color(0xFFF7F5FC),
    cardBg: Color(0xFFFFFFFF),
    cardBgElevated: Color(0xFFF2EDFB),
    inputBg: Color(0xFFF1EDF8),
    dialogBg: Color(0xFFFFFFFF),
    appBarBg: Color(0xFFFBF9FF),
    // ── Text: 진한 인디고 (파스텔 배경 대비 AA 확보) ──
    textPrimary: Color(0xFF1E1B2E),
    textSecondary: Color(0xFF4A4660),
    textTertiary: Color(0xFF6E6A85),
    textDisabled: Color(0xFFA8A4BC),
    textHint: Color(0xFFC4C0D6),
    // ── Borders ──
    divider: Color(0xFFE8E3F2),
    border: Color(0xFFD6CFE6),
    borderSubtle: Color(0xFFF0ECF8),
    // ── Pastel accents (텍스트/버튼은 대비 위해 진한 톤 유지) ──
    accent: Color(0xFF7C3AED), // 가독성 있는 바이올렛
    accentSurface: Color(0xFFEFE4FF), // 파스텔 라벤더
    accentButton: Color(0xFF7C3AED),
    success: Color(0xFF1E874A),
    successSurface: Color(0xFFE4F6EC),
    warning: Color(0xFFB5650A),
    warningSurface: Color(0xFFFCEFD9),
    error: Color(0xFFD92D52),
    info: Color(0xFF2563C9),
    infoSurface: Color(0xFFE1ECFD),
    chipBg: Color(0xFFF0EBFA),
    chipSelectedBg: Color(0xFFE4D4FF),
    myPartyBg: Color(0xFFEFE4FF),
    myPartyBorder: Color(0xFF7C3AED),
    iconPrimary: Color(0xFF1E1B2E),
    iconSecondary: Color(0xFF6E6A85),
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
