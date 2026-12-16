import 'package:flutter/material.dart';

enum AppThemeStyle {
  solid,
  gradientLinear,
  gradientDiagonal,
}

enum AppColorTheme {
  royalBlue,
  emeraldGreen,
  royalPurple,
  sunsetOrange,
  crimsonRose,
  oceanTeal,
  skyMist,
  mintBreeze,
  lavenderGlow,
  warmSand,
  pearlIce,
  peachBlossom,
  babyPink,
  sunshineLemon,
  aquaBreeze,
  pistachioLight,
  lilacCloud,
  cloudSilver,
  cottonCandy,
  vanillaCream,
  morningDew,
  apricotGlow,
  roseQuartz,
  glacierWhite,
}

class U3mGradientTheme extends ThemeExtension<U3mGradientTheme> {
  final AppThemeStyle style;
  final bool isGlass;
  final LinearGradient? appBarGradient;
  final LinearGradient? scaffoldGradient;
  final LinearGradient? pillGradient;
  final LinearGradient? cardGradient;
  final LinearGradient? navBarGradient;
  final LinearGradient? accentGradient;

  const U3mGradientTheme({
    required this.style,
    this.isGlass = false,
    this.appBarGradient,
    this.scaffoldGradient,
    this.pillGradient,
    this.cardGradient,
    this.navBarGradient,
    this.accentGradient,
  });

  @override
  U3mGradientTheme copyWith({
    AppThemeStyle? style,
    bool? isGlass,
    LinearGradient? appBarGradient,
    LinearGradient? scaffoldGradient,
    LinearGradient? pillGradient,
    LinearGradient? cardGradient,
    LinearGradient? navBarGradient,
    LinearGradient? accentGradient,
  }) {
    return U3mGradientTheme(
      style: style ?? this.style,
      isGlass: isGlass ?? this.isGlass,
      appBarGradient: appBarGradient ?? this.appBarGradient,
      scaffoldGradient: scaffoldGradient ?? this.scaffoldGradient,
      pillGradient: pillGradient ?? this.pillGradient,
      cardGradient: cardGradient ?? this.cardGradient,
      navBarGradient: navBarGradient ?? this.navBarGradient,
      accentGradient: accentGradient ?? this.accentGradient,
    );
  }

  @override
  U3mGradientTheme lerp(ThemeExtension<U3mGradientTheme>? other, double t) {
    if (other is! U3mGradientTheme) return this;
    return U3mGradientTheme(
      style: t < 0.5 ? style : other.style,
      isGlass: t < 0.5 ? isGlass : other.isGlass,
      appBarGradient: LinearGradient.lerp(appBarGradient, other.appBarGradient, t),
      scaffoldGradient: LinearGradient.lerp(scaffoldGradient, other.scaffoldGradient, t),
      pillGradient: LinearGradient.lerp(pillGradient, other.pillGradient, t),
      cardGradient: LinearGradient.lerp(cardGradient, other.cardGradient, t),
      navBarGradient: LinearGradient.lerp(navBarGradient, other.navBarGradient, t),
      accentGradient: LinearGradient.lerp(accentGradient, other.accentGradient, t),
    );
  }
}

class AppThemePalette {
  final AppColorTheme theme;
  final String nameEn;
  final String nameAr;
  final bool isLightTheme;
  final Color primaryLight;
  final Color secondaryLight;
  final Color appBarLight;
  final Color appBarForegroundLight;
  final Color? gradientMidLight;
  final Color gradientEndLight;
  final Color scaffoldLight;
  final Color? scaffoldGradientMidLight;
  final Color scaffoldGradientEndLight;
  final Color primaryDark;
  final Color secondaryDark;
  final Color appBarDark;
  final Color gradientEndDark;
  final Color scaffoldDark;
  final Color scaffoldGradientEndDark;
  final Color cardDark;

  const AppThemePalette({
    required this.theme,
    required this.nameEn,
    required this.nameAr,
    this.isLightTheme = false,
    required this.primaryLight,
    required this.secondaryLight,
    required this.appBarLight,
    this.appBarForegroundLight = Colors.white,
    this.gradientMidLight,
    required this.gradientEndLight,
    required this.scaffoldLight,
    this.scaffoldGradientMidLight,
    required this.scaffoldGradientEndLight,
    required this.primaryDark,
    required this.secondaryDark,
    required this.appBarDark,
    required this.gradientEndDark,
    required this.scaffoldDark,
    required this.scaffoldGradientEndDark,
    required this.cardDark,
  });
}

class AppTheme {
  // Brand accent palette (kept for compatibility across screens)
  static const Color primaryBlue = Color(0xFF1E40AF);
  static const Color deepNavy = Color(0xFF0B2559);
  static const Color accentCyan = Color(0xFF0EA5E9);
  static const Color groupTeal = Color(0xFF0D9488);
  static const Color buddyPurple = Color(0xFF7C3AED);

  static const Map<AppColorTheme, AppThemePalette> palettes = {
    AppColorTheme.royalBlue: AppThemePalette(
      theme: AppColorTheme.royalBlue,
      nameEn: 'Royal Blue',
      nameAr: 'أزرق ملكي',
      primaryLight: Color(0xFF1D4ED8),
      secondaryLight: Color(0xFF0284C7),
      appBarLight: Color(0xFF0F2B66),
      gradientEndLight: Color(0xFF0284C7),
      scaffoldLight: Color(0xFFEFF3F9),
      scaffoldGradientEndLight: Color(0xFFBFDBFE),
      primaryDark: Color(0xFF60A5FA),
      secondaryDark: Color(0xFF38BDF8),
      appBarDark: Color(0xFF0E1A33),
      gradientEndDark: Color(0xFF163566),
      scaffoldDark: Color(0xFF0A101F),
      scaffoldGradientEndDark: Color(0xFF112142),
      cardDark: Color(0xFF152036),
    ),
    AppColorTheme.emeraldGreen: AppThemePalette(
      theme: AppColorTheme.emeraldGreen,
      nameEn: 'Emerald',
      nameAr: 'أخضر زمردي',
      primaryLight: Color(0xFF059669),
      secondaryLight: Color(0xFF0D9488),
      appBarLight: Color(0xFF064E3B),
      gradientEndLight: Color(0xFF0D9488),
      scaffoldLight: Color(0xFFECFDF5),
      scaffoldGradientEndLight: Color(0xFFA7F3D0),
      primaryDark: Color(0xFF34D399),
      secondaryDark: Color(0xFF2DD4BF),
      appBarDark: Color(0xFF062E24),
      gradientEndDark: Color(0xFF0A4A42),
      scaffoldDark: Color(0xFF071A15),
      scaffoldGradientEndDark: Color(0xFF0B2B25),
      cardDark: Color(0xFF102A23),
    ),
    AppColorTheme.royalPurple: AppThemePalette(
      theme: AppColorTheme.royalPurple,
      nameEn: 'Purple',
      nameAr: 'بنفسجي',
      primaryLight: Color(0xFF7C3AED),
      secondaryLight: Color(0xFF9333EA),
      appBarLight: Color(0xFF3B0764),
      gradientEndLight: Color(0xFF7C3AED),
      scaffoldLight: Color(0xFFF5F3FF),
      scaffoldGradientEndLight: Color(0xFFDDD6FE),
      primaryDark: Color(0xFFA78BFA),
      secondaryDark: Color(0xFFC084FC),
      appBarDark: Color(0xFF230E3B),
      gradientEndDark: Color(0xFF42196E),
      scaffoldDark: Color(0xFF120A1E),
      scaffoldGradientEndDark: Color(0xFF211238),
      cardDark: Color(0xFF1E1330),
    ),
    AppColorTheme.sunsetOrange: AppThemePalette(
      theme: AppColorTheme.sunsetOrange,
      nameEn: 'Sunset',
      nameAr: 'برتقالي غروب',
      primaryLight: Color(0xFFEA580C),
      secondaryLight: Color(0xFFD97706),
      appBarLight: Color(0xFF7C2D12),
      gradientEndLight: Color(0xFFEA580C),
      scaffoldLight: Color(0xFFFFF7ED),
      scaffoldGradientEndLight: Color(0xFFFED7AA),
      primaryDark: Color(0xFFFB923C),
      secondaryDark: Color(0xFFFBBF24),
      appBarDark: Color(0xFF3A1609),
      gradientEndDark: Color(0xFF6B2810),
      scaffoldDark: Color(0xFF1A0D07),
      scaffoldGradientEndDark: Color(0xFF2D160B),
      cardDark: Color(0xFF2A160D),
    ),
    AppColorTheme.crimsonRose: AppThemePalette(
      theme: AppColorTheme.crimsonRose,
      nameEn: 'Crimson',
      nameAr: 'أحمر ياقوتي',
      primaryLight: Color(0xFFE11D48),
      secondaryLight: Color(0xFFDB2777),
      appBarLight: Color(0xFF881337),
      gradientEndLight: Color(0xFFE11D48),
      scaffoldLight: Color(0xFFFFF1F2),
      scaffoldGradientEndLight: Color(0xFFFECDD3),
      primaryDark: Color(0xFFFB7185),
      secondaryDark: Color(0xFFF472B6),
      appBarDark: Color(0xFF3B0B1B),
      gradientEndDark: Color(0xFF691230),
      scaffoldDark: Color(0xFF1A080E),
      scaffoldGradientEndDark: Color(0xFF2F0D1A),
      cardDark: Color(0xFF2B101A),
    ),
    AppColorTheme.oceanTeal: AppThemePalette(
      theme: AppColorTheme.oceanTeal,
      nameEn: 'Ocean Teal',
      nameAr: 'فيروزي',
      primaryLight: Color(0xFF0D9488),
      secondaryLight: Color(0xFF0284C7),
      appBarLight: Color(0xFF134E4A),
      gradientEndLight: Color(0xFF0284C7),
      scaffoldLight: Color(0xFFF0FDFA),
      scaffoldGradientEndLight: Color(0xFF99F6E4),
      primaryDark: Color(0xFF2DD4BF),
      secondaryDark: Color(0xFF38BDF8),
      appBarDark: Color(0xFF0B2E2C),
      gradientEndDark: Color(0xFF0D3D59),
      scaffoldDark: Color(0xFF071A19),
      scaffoldGradientEndDark: Color(0xFF0A282D),
      cardDark: Color(0xFF112A29),
    ),
    AppColorTheme.skyMist: AppThemePalette(
      theme: AppColorTheme.skyMist,
      nameEn: 'Soft Sky',
      nameAr: 'سماوي فاتح',
      isLightTheme: true,
      primaryLight: Color(0xFF0284C7),
      secondaryLight: Color(0xFF0D9488),
      appBarLight: Color(0xFF7DD3FC),
      appBarForegroundLight: Color(0xFF0C4A6E),
      gradientMidLight: Color(0xFFBAE6FD),
      gradientEndLight: Color(0xFF99F6E4),
      scaffoldLight: Color(0xFFE0F2FE),
      scaffoldGradientMidLight: Color(0xFFF0F9FF),
      scaffoldGradientEndLight: Color(0xFFCCFBF1),
      primaryDark: Color(0xFF7DD3FC),
      secondaryDark: Color(0xFF38BDF8),
      appBarDark: Color(0xFF0C2D48),
      gradientEndDark: Color(0xFF134E6F),
      scaffoldDark: Color(0xFF081929),
      scaffoldGradientEndDark: Color(0xFF0E2942),
      cardDark: Color(0xFF102A42),
    ),
    AppColorTheme.mintBreeze: AppThemePalette(
      theme: AppColorTheme.mintBreeze,
      nameEn: 'Mint Light',
      nameAr: 'نعناعي فاتح',
      isLightTheme: true,
      primaryLight: Color(0xFF059669),
      secondaryLight: Color(0xFF0284C7),
      appBarLight: Color(0xFF6EE7B7),
      appBarForegroundLight: Color(0xFF064E3B),
      gradientMidLight: Color(0xFFA7F3D0),
      gradientEndLight: Color(0xFFBAE6FD),
      scaffoldLight: Color(0xFFD1FAE5),
      scaffoldGradientMidLight: Color(0xFFECFDF5),
      scaffoldGradientEndLight: Color(0xFFE0F2FE),
      primaryDark: Color(0xFF6EE7B7),
      secondaryDark: Color(0xFF34D399),
      appBarDark: Color(0xFF0B3529),
      gradientEndDark: Color(0xFF105944),
      scaffoldDark: Color(0xFF071E17),
      scaffoldGradientEndDark: Color(0xFF0D3025),
      cardDark: Color(0xFF113127),
    ),
    AppColorTheme.lavenderGlow: AppThemePalette(
      theme: AppColorTheme.lavenderGlow,
      nameEn: 'Soft Lavender',
      nameAr: 'لافندر فاتح',
      isLightTheme: true,
      primaryLight: Color(0xFF7C3AED),
      secondaryLight: Color(0xFFEC4899),
      appBarLight: Color(0xFFC4B5FD),
      appBarForegroundLight: Color(0xFF3B0764),
      gradientMidLight: Color(0xFFE9D5FF),
      gradientEndLight: Color(0xFFFBCFE8),
      scaffoldLight: Color(0xFFEDE9FE),
      scaffoldGradientMidLight: Color(0xFFFAF5FF),
      scaffoldGradientEndLight: Color(0xFFFCE7F3),
      primaryDark: Color(0xFFC4B5FD),
      secondaryDark: Color(0xFFA78BFA),
      appBarDark: Color(0xFF2B144A),
      gradientEndDark: Color(0xFF47217A),
      scaffoldDark: Color(0xFF160B26),
      scaffoldGradientEndDark: Color(0xFF24123D),
      cardDark: Color(0xFF23133A),
    ),
    AppColorTheme.warmSand: AppThemePalette(
      theme: AppColorTheme.warmSand,
      nameEn: 'Warm Gold',
      nameAr: 'ذهبي فاتح',
      isLightTheme: true,
      primaryLight: Color(0xFFD97706),
      secondaryLight: Color(0xFFEA580C),
      appBarLight: Color(0xFFFDE047),
      appBarForegroundLight: Color(0xFF713F12),
      gradientMidLight: Color(0xFFFEF08A),
      gradientEndLight: Color(0xFFFDBA74),
      scaffoldLight: Color(0xFFFEF9C3),
      scaffoldGradientMidLight: Color(0xFFFFFBEB),
      scaffoldGradientEndLight: Color(0xFFFFEDD5),
      primaryDark: Color(0xFFFCD34D),
      secondaryDark: Color(0xFFFBBF24),
      appBarDark: Color(0xFF3B2108),
      gradientEndDark: Color(0xFF63370E),
      scaffoldDark: Color(0xFF1C1005),
      scaffoldGradientEndDark: Color(0xFF2D1908),
      cardDark: Color(0xFF2E1B0A),
    ),
    AppColorTheme.pearlIce: AppThemePalette(
      theme: AppColorTheme.pearlIce,
      nameEn: 'Pearl Ice',
      nameAr: 'لؤلؤي ثلجي',
      isLightTheme: true,
      primaryLight: Color(0xFF2563EB),
      secondaryLight: Color(0xFFA855F7),
      appBarLight: Color(0xFF93C5FD),
      appBarForegroundLight: Color(0xFF0F2B66),
      gradientMidLight: Color(0xFFE0F2FE),
      gradientEndLight: Color(0xFFF5D0FE),
      scaffoldLight: Color(0xFFDBEAFE),
      scaffoldGradientMidLight: Color(0xFFF8FAFC),
      scaffoldGradientEndLight: Color(0xFFFAE8FF),
      primaryDark: Color(0xFF93C5FD),
      secondaryDark: Color(0xFF7DD3FC),
      appBarDark: Color(0xFF0F2544),
      gradientEndDark: Color(0xFF173B66),
      scaffoldDark: Color(0xFF081221),
      scaffoldGradientEndDark: Color(0xFF0F213B),
      cardDark: Color(0xFF13253F),
    ),
    AppColorTheme.peachBlossom: AppThemePalette(
      theme: AppColorTheme.peachBlossom,
      nameEn: 'Peach Blossom',
      nameAr: 'خوخي ناعم',
      isLightTheme: true,
      primaryLight: Color(0xFFEA580C),
      secondaryLight: Color(0xFFE11D48),
      appBarLight: Color(0xFFFDBA74),
      appBarForegroundLight: Color(0xFF7C2D12),
      gradientMidLight: Color(0xFFFFEDD5),
      gradientEndLight: Color(0xFFFDA4AF),
      scaffoldLight: Color(0xFFFFEDD5),
      scaffoldGradientMidLight: Color(0xFFFFFBF7),
      scaffoldGradientEndLight: Color(0xFFFFE4E6),
      primaryDark: Color(0xFFFDBA74),
      secondaryDark: Color(0xFFFDA4AF),
      appBarDark: Color(0xFF3D1C0E),
      gradientEndDark: Color(0xFF52202A),
      scaffoldDark: Color(0xFF1A0D08),
      scaffoldGradientEndDark: Color(0xFF291314),
      cardDark: Color(0xFF2B1710),
    ),
    AppColorTheme.babyPink: AppThemePalette(
      theme: AppColorTheme.babyPink,
      nameEn: 'Soft Pink',
      nameAr: 'وردي فاتح',
      isLightTheme: true,
      primaryLight: Color(0xFFDB2777),
      secondaryLight: Color(0xFF8B5CF6),
      appBarLight: Color(0xFFF9A8D4),
      appBarForegroundLight: Color(0xFF831843),
      gradientMidLight: Color(0xFFFCE7F3),
      gradientEndLight: Color(0xFFC4B5FD),
      scaffoldLight: Color(0xFFFCE7F3),
      scaffoldGradientMidLight: Color(0xFFFFF7FA),
      scaffoldGradientEndLight: Color(0xFFEDE9FE),
      primaryDark: Color(0xFFF9A8D4),
      secondaryDark: Color(0xFFD8B4FE),
      appBarDark: Color(0xFF3D1029),
      gradientEndDark: Color(0xFF351745),
      scaffoldDark: Color(0xFF1A0813),
      scaffoldGradientEndDark: Color(0xFF230D24),
      cardDark: Color(0xFF2D1122),
    ),
    AppColorTheme.sunshineLemon: AppThemePalette(
      theme: AppColorTheme.sunshineLemon,
      nameEn: 'Soft Sunshine',
      nameAr: 'ليموني مشرق',
      isLightTheme: true,
      primaryLight: Color(0xFFCA8A04),
      secondaryLight: Color(0xFF16A34A),
      appBarLight: Color(0xFFFEF08A),
      appBarForegroundLight: Color(0xFF713F12),
      gradientMidLight: Color(0xFFFEF9C3),
      gradientEndLight: Color(0xFFBBF7D0),
      scaffoldLight: Color(0xFFFEF9C3),
      scaffoldGradientMidLight: Color(0xFFFFFDF4),
      scaffoldGradientEndLight: Color(0xFFDCFCE7),
      primaryDark: Color(0xFFFDE047),
      secondaryDark: Color(0xFFFDBA74),
      appBarDark: Color(0xFF3A2A08),
      gradientEndDark: Color(0xFF4B280A),
      scaffoldDark: Color(0xFF191205),
      scaffoldGradientEndDark: Color(0xFF261907),
      cardDark: Color(0xFF2B200A),
    ),
    AppColorTheme.aquaBreeze: AppThemePalette(
      theme: AppColorTheme.aquaBreeze,
      nameEn: 'Aqua Breeze',
      nameAr: 'أكوا فاتح',
      isLightTheme: true,
      primaryLight: Color(0xFF0891B2),
      secondaryLight: Color(0xFF6366F1),
      appBarLight: Color(0xFF67E8F9),
      appBarForegroundLight: Color(0xFF164E63),
      gradientMidLight: Color(0xFFCFFAFE),
      gradientEndLight: Color(0xFFA5B4FC),
      scaffoldLight: Color(0xFFCFFAFE),
      scaffoldGradientMidLight: Color(0xFFF0FDFA),
      scaffoldGradientEndLight: Color(0xFFE0E7FF),
      primaryDark: Color(0xFF67E8F9),
      secondaryDark: Color(0xFF7DD3FC),
      appBarDark: Color(0xFF0B323D),
      gradientEndDark: Color(0xFF0F2C4C),
      scaffoldDark: Color(0xFF06191F),
      scaffoldGradientEndDark: Color(0xFF0A1D2E),
      cardDark: Color(0xFF102A33),
    ),
    AppColorTheme.pistachioLight: AppThemePalette(
      theme: AppColorTheme.pistachioLight,
      nameEn: 'Soft Pistachio',
      nameAr: 'فستقي فاتح',
      isLightTheme: true,
      primaryLight: Color(0xFF16A34A),
      secondaryLight: Color(0xFFCA8A04),
      appBarLight: Color(0xFF86EFAC),
      appBarForegroundLight: Color(0xFF14532D),
      gradientMidLight: Color(0xFFDCFCE7),
      gradientEndLight: Color(0xFFFEF08A),
      scaffoldLight: Color(0xFFDCFCE7),
      scaffoldGradientMidLight: Color(0xFFF7FEE7),
      scaffoldGradientEndLight: Color(0xFFFEF9C3),
      primaryDark: Color(0xFF86EFAC),
      secondaryDark: Color(0xFF5EEAD4),
      appBarDark: Color(0xFF0B3520),
      gradientEndDark: Color(0xFF0C3836),
      scaffoldDark: Color(0xFF061B10),
      scaffoldGradientEndDark: Color(0xFF09211D),
      cardDark: Color(0xFF102E1E),
    ),
    AppColorTheme.lilacCloud: AppThemePalette(
      theme: AppColorTheme.lilacCloud,
      nameEn: 'Lilac Cloud',
      nameAr: 'ليلكي ناعم',
      isLightTheme: true,
      primaryLight: Color(0xFF7C3AED),
      secondaryLight: Color(0xFF0284C7),
      appBarLight: Color(0xFFD8B4FE),
      appBarForegroundLight: Color(0xFF4C1D95),
      gradientMidLight: Color(0xFFF3E8FF),
      gradientEndLight: Color(0xFFBAE6FD),
      scaffoldLight: Color(0xFFF3E8FF),
      scaffoldGradientMidLight: Color(0xFFFCF9FF),
      scaffoldGradientEndLight: Color(0xFFE0F2FE),
      primaryDark: Color(0xFFD8B4FE),
      secondaryDark: Color(0xFFF9A8D4),
      appBarDark: Color(0xFF2B144A),
      gradientEndDark: Color(0xFF41143A),
      scaffoldDark: Color(0xFF140A24),
      scaffoldGradientEndDark: Color(0xFF200C24),
      cardDark: Color(0xFF23133A),
    ),
    AppColorTheme.cloudSilver: AppThemePalette(
      theme: AppColorTheme.cloudSilver,
      nameEn: 'Cloud Silver',
      nameAr: 'فضي سحابي',
      isLightTheme: true,
      primaryLight: Color(0xFF475569),
      secondaryLight: Color(0xFF0284C7),
      appBarLight: Color(0xFFCBD5E1),
      appBarForegroundLight: Color(0xFF0F172A),
      gradientMidLight: Color(0xFFF1F5F9),
      gradientEndLight: Color(0xFFBAE6FD),
      scaffoldLight: Color(0xFFE2E8F0),
      scaffoldGradientMidLight: Color(0xFFF8FAFC),
      scaffoldGradientEndLight: Color(0xFFE0F2FE),
      primaryDark: Color(0xFFCBD5E1),
      secondaryDark: Color(0xFF94A3B8),
      appBarDark: Color(0xFF1E293B),
      gradientEndDark: Color(0xFF334155),
      scaffoldDark: Color(0xFF0B111D),
      scaffoldGradientEndDark: Color(0xFF162033),
      cardDark: Color(0xFF1A2538),
    ),
    AppColorTheme.cottonCandy: AppThemePalette(
      theme: AppColorTheme.cottonCandy,
      nameEn: 'Cotton Candy',
      nameAr: 'غزل البنات',
      isLightTheme: true,
      primaryLight: Color(0xFFEC4899),
      secondaryLight: Color(0xFF38BDF8),
      appBarLight: Color(0xFFFBCFE8),
      appBarForegroundLight: Color(0xFF831843),
      gradientMidLight: Color(0xFFF5D0FE),
      gradientEndLight: Color(0xFF93C5FD),
      scaffoldLight: Color(0xFFFCE7F3),
      scaffoldGradientMidLight: Color(0xFFFAF5FF),
      scaffoldGradientEndLight: Color(0xFFDBEAFE),
      primaryDark: Color(0xFFF472B6),
      secondaryDark: Color(0xFF7DD3FC),
      appBarDark: Color(0xFF3B122E),
      gradientEndDark: Color(0xFF123052),
      scaffoldDark: Color(0xFF1A0918),
      scaffoldGradientEndDark: Color(0xFF0C1C33),
      cardDark: Color(0xFF281229),
    ),
    AppColorTheme.vanillaCream: AppThemePalette(
      theme: AppColorTheme.vanillaCream,
      nameEn: 'Vanilla Cream',
      nameAr: 'فانيليا كريمي',
      isLightTheme: true,
      primaryLight: Color(0xFFD97706),
      secondaryLight: Color(0xFFFB923C),
      appBarLight: Color(0xFFFEF3C7),
      appBarForegroundLight: Color(0xFF78350F),
      gradientMidLight: Color(0xFFFFFBEB),
      gradientEndLight: Color(0xFFFED7AA),
      scaffoldLight: Color(0xFFFEF3C7),
      scaffoldGradientMidLight: Color(0xFFFFFDF7),
      scaffoldGradientEndLight: Color(0xFFFFEDD5),
      primaryDark: Color(0xFFFCD34D),
      secondaryDark: Color(0xFFFDBA74),
      appBarDark: Color(0xFF3A240A),
      gradientEndDark: Color(0xFF52280D),
      scaffoldDark: Color(0xFF1A1106),
      scaffoldGradientEndDark: Color(0xFF2B180A),
      cardDark: Color(0xFF2B1D0D),
    ),
    AppColorTheme.morningDew: AppThemePalette(
      theme: AppColorTheme.morningDew,
      nameEn: 'Morning Dew',
      nameAr: 'ندى الصباح',
      isLightTheme: true,
      primaryLight: Color(0xFF059669),
      secondaryLight: Color(0xFF0EA5E9),
      appBarLight: Color(0xFFA7F3D0),
      appBarForegroundLight: Color(0xFF065F46),
      gradientMidLight: Color(0xFFCCFBF1),
      gradientEndLight: Color(0xFF93C5FD),
      scaffoldLight: Color(0xFFD1FAE5),
      scaffoldGradientMidLight: Color(0xFFF0FDFA),
      scaffoldGradientEndLight: Color(0xFFDBEAFE),
      primaryDark: Color(0xFF6EE7B7),
      secondaryDark: Color(0xFF7DD3FC),
      appBarDark: Color(0xFF0A3327),
      gradientEndDark: Color(0xFF0F2D4D),
      scaffoldDark: Color(0xFF061B15),
      scaffoldGradientEndDark: Color(0xFF0B1C30),
      cardDark: Color(0xFF102C25),
    ),
    AppColorTheme.apricotGlow: AppThemePalette(
      theme: AppColorTheme.apricotGlow,
      nameEn: 'Apricot Glow',
      nameAr: 'مشمشي مضيء',
      isLightTheme: true,
      primaryLight: Color(0xFFEA580C),
      secondaryLight: Color(0xFFF43F5E),
      appBarLight: Color(0xFFFDBA74),
      appBarForegroundLight: Color(0xFF7C2D12),
      gradientMidLight: Color(0xFFFECACA),
      gradientEndLight: Color(0xFFF9A8D4),
      scaffoldLight: Color(0xFFFFEDD5),
      scaffoldGradientMidLight: Color(0xFFFFF1F2),
      scaffoldGradientEndLight: Color(0xFFFCE7F3),
      primaryDark: Color(0xFFFDBA74),
      secondaryDark: Color(0xFFFDA4AF),
      appBarDark: Color(0xFF421C0A),
      gradientEndDark: Color(0xFF4F1329),
      scaffoldDark: Color(0xFF1D0D07),
      scaffoldGradientEndDark: Color(0xFF290B17),
      cardDark: Color(0xFF2F1711),
    ),
    AppColorTheme.roseQuartz: AppThemePalette(
      theme: AppColorTheme.roseQuartz,
      nameEn: 'Rose Quartz',
      nameAr: 'روز كوارتز',
      isLightTheme: true,
      primaryLight: Color(0xFFE11D48),
      secondaryLight: Color(0xFFA855F7),
      appBarLight: Color(0xFFFECDD3),
      appBarForegroundLight: Color(0xFF881337),
      gradientMidLight: Color(0xFFFCE7F3),
      gradientEndLight: Color(0xFFD8B4FE),
      scaffoldLight: Color(0xFFFFE4E6),
      scaffoldGradientMidLight: Color(0xFFFFF5F7),
      scaffoldGradientEndLight: Color(0xFFF3E8FF),
      primaryDark: Color(0xFFFDA4AF),
      secondaryDark: Color(0xFFD8B4FE),
      appBarDark: Color(0xFF420E20),
      gradientEndDark: Color(0xFF33144D),
      scaffoldDark: Color(0xFF1C0710),
      scaffoldGradientEndDark: Color(0xFF1F0C30),
      cardDark: Color(0xFF2D101E),
    ),
    AppColorTheme.glacierWhite: AppThemePalette(
      theme: AppColorTheme.glacierWhite,
      nameEn: 'Glacier White',
      nameAr: 'أبيض جليدي',
      isLightTheme: true,
      primaryLight: Color(0xFF0284C7),
      secondaryLight: Color(0xFF14B8A6),
      appBarLight: Color(0xFFE0F2FE),
      appBarForegroundLight: Color(0xFF0F172A),
      gradientMidLight: Color(0xFFFFFFFF),
      gradientEndLight: Color(0xFF99F6E4),
      scaffoldLight: Color(0xFFF0F9FF),
      scaffoldGradientMidLight: Color(0xFFFFFFFF),
      scaffoldGradientEndLight: Color(0xFFCCFBF1),
      primaryDark: Color(0xFF7DD3FC),
      secondaryDark: Color(0xFF5EEAD4),
      appBarDark: Color(0xFF0E2438),
      gradientEndDark: Color(0xFF0D3836),
      scaffoldDark: Color(0xFF07131E),
      scaffoldGradientEndDark: Color(0xFF082221),
      cardDark: Color(0xFF112638),
    ),
  };

  static AppColorTheme parseTheme(String? raw) {
    if (raw == null || raw.isEmpty) return AppColorTheme.royalBlue;
    return AppColorTheme.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => AppColorTheme.royalBlue,
    );
  }

  static AppThemeStyle parseThemeStyle(String? raw) {
    if (raw == null || raw.isEmpty) return AppThemeStyle.solid;
    return AppThemeStyle.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => AppThemeStyle.solid,
    );
  }

  static AppThemePalette paletteOf(AppColorTheme theme) {
    return palettes[theme] ?? palettes[AppColorTheme.royalBlue]!;
  }

  static bool isGlassOf(BuildContext context) {
    return Theme.of(context).extension<U3mGradientTheme>()?.isGlass ?? false;
  }

  static BoxDecoration? glassCardDecorationOf(
    BuildContext context, {
    double radius = 15,
  }) {
    if (!isGlassOf(context)) return null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [
                const Color(0xFF224264).withOpacity(0.46),
                const Color(0xFF0A1624).withOpacity(0.28),
                const Color(0xFF183654).withOpacity(0.48),
              ]
            : [
                Colors.white.withOpacity(0.68),
                const Color(0xFFEBF3FC).withOpacity(0.26),
                const Color(0xFFCDDCED).withOpacity(0.44),
              ],
        stops: const [0.0, 0.48, 1.0],
      ),
      borderRadius: BorderRadius.circular(radius),
      boxShadow: [
        BoxShadow(
          color: isDark
              ? Colors.black.withOpacity(0.72)
              : const Color(0xFF0F172A).withOpacity(0.26),
          blurRadius: 24,
          offset: const Offset(0, 9),
        ),
        if (isDark)
          BoxShadow(
            color: const Color(0xFF38BDF8).withOpacity(0.20),
            blurRadius: 16,
            spreadRadius: 1,
          ),
      ],
    );
  }

  /// Renders the 3D brushed-chrome gradient rim + inner crystal bevel + diagonal reflection.
  static Widget glassCardInnerOverlay(
    BuildContext context, {
    required Widget child,
    double radius = 15,
  }) {
    if (!isGlassOf(context)) return child;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _ChromeBevelBorderPainter(
                radius: radius,
                isDark: isDark,
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: Container(
              margin: const EdgeInsets.all(3.0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular((radius - 3.0).clamp(4, 24)),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFFBAE6FD).withOpacity(0.30)
                      : Colors.white.withOpacity(0.92),
                  width: 1.1,
                ),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? [
                          const Color(0xFFE0F2FE).withOpacity(0.22),
                          const Color(0xFFBAE6FD).withOpacity(0.05),
                          Colors.transparent,
                          const Color(0xFFBAE6FD).withOpacity(0.08),
                        ]
                      : [
                          Colors.white.withOpacity(0.76),
                          Colors.white.withOpacity(0.22),
                          Colors.transparent,
                          Colors.white.withOpacity(0.28),
                        ],
                  stops: const [0.0, 0.25, 0.45, 1.0],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static LinearGradient? cardGradientOf(BuildContext context) {
    return Theme.of(context).extension<U3mGradientTheme>()?.cardGradient;
  }

  static LinearGradient? navBarGradientOf(BuildContext context) {
    return Theme.of(context).extension<U3mGradientTheme>()?.navBarGradient;
  }

  static LinearGradient? accentGradientOf(BuildContext context) {
    return Theme.of(context).extension<U3mGradientTheme>()?.accentGradient;
  }

  static Widget? appBarFlexibleSpaceOf(BuildContext context) {
    final ext = Theme.of(context).extension<U3mGradientTheme>();
    final grad = ext?.appBarGradient;
    if (grad == null) return null;
    return Container(decoration: BoxDecoration(gradient: grad));
  }

  static Widget wrapBodyWithGradient(BuildContext context, Widget child) {
    final ext = Theme.of(context).extension<U3mGradientTheme>();
    final grad = ext?.scaffoldGradient;
    if (grad == null) return child;
    if (ext?.isGlass == true) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(gradient: grad),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              top: -30,
              left: -50,
              child: IgnorePointer(
                child: Container(
                  width: 300,
                  height: 300,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: isDark
                          ? [
                              const Color(0xFF38BDF8).withOpacity(0.32),
                              Colors.transparent,
                            ]
                          : [
                              const Color(0xFF76A8E0).withOpacity(0.78),
                              Colors.transparent,
                            ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 180,
              right: -70,
              child: IgnorePointer(
                child: Container(
                  width: 320,
                  height: 320,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: isDark
                          ? [
                              const Color(0xFF0EA5E9).withOpacity(0.28),
                              Colors.transparent,
                            ]
                          : [
                              const Color(0xFFF2B45C).withOpacity(0.72),
                              Colors.transparent,
                            ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 60,
              left: -40,
              child: IgnorePointer(
                child: Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: isDark
                          ? [
                              const Color(0xFF1D4ED8).withOpacity(0.30),
                              Colors.transparent,
                            ]
                          : [
                              const Color(0xFF8CB8E4).withOpacity(0.75),
                              Colors.transparent,
                            ],
                    ),
                  ),
                ),
              ),
            ),
            child,
          ],
        ),
      );
    }
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(gradient: grad),
      child: child,
    );
  }

  static U3mGradientTheme _buildGradientExt({
    required AppThemeStyle style,
    required Color appBarStart,
    Color? appBarMid,
    required Color appBarEnd,
    required Color scaffoldStart,
    Color? scaffoldMid,
    required Color scaffoldEnd,
    required Color primaryColor,
    required Color secondaryColor,
    required Color cardBase,
    required bool isDark,
  }) {
    if (style == AppThemeStyle.solid) {
      return const U3mGradientTheme(style: AppThemeStyle.solid);
    }
    final isDiagonal = style == AppThemeStyle.gradientDiagonal;
    final barBegin = isDiagonal ? Alignment.topLeft : Alignment.centerLeft;
    final barEnd = isDiagonal ? Alignment.bottomRight : Alignment.centerRight;
    final bodyBegin = isDiagonal ? Alignment.topLeft : Alignment.topCenter;
    final bodyEnd = isDiagonal ? Alignment.bottomRight : Alignment.bottomCenter;
    final resolvedBarMid =
        appBarMid ?? Color.lerp(appBarStart, appBarEnd, 0.5) ?? appBarStart;
    final resolvedBodyMid =
        scaffoldMid ?? Color.lerp(scaffoldStart, scaffoldEnd, 0.5) ?? scaffoldStart;

    final isLightBar = appBarStart.computeLuminance() > 0.45;
    final pillStart = isLightBar
        ? (Color.lerp(appBarStart, Colors.white, 0.25) ?? appBarStart)
        : (Color.lerp(appBarStart, Colors.white, isDark ? 0.14 : 0.16) ?? appBarStart);
    final pillEnd = isLightBar
        ? (Color.lerp(appBarEnd, Colors.white, 0.25) ?? appBarEnd)
        : (Color.lerp(appBarEnd, Colors.white, isDark ? 0.14 : 0.16) ?? appBarEnd);

    final cardColors = isDark
        ? <Color>[
            cardBase,
            Color.lerp(cardBase, appBarStart, 0.35) ?? cardBase,
            Color.lerp(cardBase, appBarEnd, 0.45) ?? cardBase,
          ]
        : <Color>[
            Colors.white,
            Color.lerp(Colors.white, appBarStart, 0.22) ?? Colors.white,
            Color.lerp(Colors.white, appBarEnd, 0.34) ?? Colors.white,
          ];

    final navBarColors = isDark
        ? <Color>[
            appBarStart,
            Color.lerp(appBarStart, appBarEnd, 0.5) ?? appBarStart,
            appBarEnd,
          ]
        : <Color>[
            Color.lerp(Colors.white, appBarStart, 0.32) ?? Colors.white,
            Colors.white,
            Color.lerp(Colors.white, appBarEnd, 0.35) ?? Colors.white,
          ];

    return U3mGradientTheme(
      style: style,
      appBarGradient: LinearGradient(
        colors: [appBarStart, resolvedBarMid, appBarEnd],
        stops: const [0.0, 0.5, 1.0],
        begin: barBegin,
        end: barEnd,
      ),
      scaffoldGradient: LinearGradient(
        colors: [scaffoldStart, resolvedBodyMid, scaffoldEnd],
        stops: const [0.0, 0.5, 1.0],
        begin: bodyBegin,
        end: bodyEnd,
      ),
      pillGradient: LinearGradient(
        colors: [pillStart, pillEnd],
        begin: barBegin,
        end: barEnd,
      ),
      cardGradient: LinearGradient(
        colors: cardColors,
        stops: const [0.0, 0.5, 1.0],
        begin: barBegin,
        end: barEnd,
      ),
      navBarGradient: LinearGradient(
        colors: navBarColors,
        stops: const [0.0, 0.5, 1.0],
        begin: barBegin,
        end: barEnd,
      ),
      accentGradient: LinearGradient(
        colors: [primaryColor, secondaryColor],
        begin: barBegin,
        end: barEnd,
      ),
    );
  }

  static TextTheme _compactTextTheme(TextTheme base) {
    return base.copyWith(
      headlineLarge:
          base.headlineLarge?.copyWith(fontSize: 22, fontWeight: FontWeight.w800),
      headlineMedium:
          base.headlineMedium?.copyWith(fontSize: 19, fontWeight: FontWeight.w700),
      headlineSmall:
          base.headlineSmall?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
      titleLarge:
          base.titleLarge?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
      titleMedium:
          base.titleMedium?.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
      titleSmall:
          base.titleSmall?.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600),
      bodyLarge: base.bodyLarge?.copyWith(fontSize: 13.5),
      bodyMedium: base.bodyMedium?.copyWith(fontSize: 12.5),
      bodySmall: base.bodySmall?.copyWith(fontSize: 11.5),
      labelLarge:
          base.labelLarge?.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600),
      labelMedium: base.labelMedium?.copyWith(fontSize: 11),
      labelSmall: base.labelSmall?.copyWith(fontSize: 10),
    );
  }

  static U3mGradientTheme _buildGlassExt({required bool isDark}) {
    if (isDark) {
      return U3mGradientTheme(
        style: AppThemeStyle.gradientDiagonal,
        isGlass: true,
        appBarGradient: const LinearGradient(
          colors: [Color(0xFF08121E), Color(0xFF0F2033), Color(0xFF091522)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        scaffoldGradient: const LinearGradient(
          colors: [Color(0xFF060D16), Color(0xFF0D1B2A), Color(0xFF07111C)],
          stops: [0.0, 0.5, 1.0],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        pillGradient: const LinearGradient(
          colors: [Color(0xFF1E3A5F), Color(0xFF0D253C)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        cardGradient: LinearGradient(
          colors: [
            const Color(0xFF223E5C).withOpacity(0.48),
            const Color(0xFF0C1826).withOpacity(0.38),
            const Color(0xFF18304A).withOpacity(0.50),
          ],
          stops: const [0.0, 0.5, 1.0],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        navBarGradient: LinearGradient(
          colors: [
            const Color(0xFF122234).withOpacity(0.62),
            const Color(0xFF08101A).withOpacity(0.80),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        accentGradient: const LinearGradient(
          colors: [Color(0xFF7DB9EE), Color(0xFF3072AF), Color(0xFF194B7A)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      );
    }

    return U3mGradientTheme(
      style: AppThemeStyle.gradientDiagonal,
      isGlass: true,
      appBarGradient: const LinearGradient(
        colors: [Color(0xFFE5EEF6), Color(0xFFF3F5F8), Color(0xFFF5EFE3)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      scaffoldGradient: const LinearGradient(
        colors: [Color(0xFFB5CBE0), Color(0xFFD4E0EC), Color(0xFFEADCC3), Color(0xFFBED0E2)],
        stops: [0.0, 0.38, 0.74, 1.0],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      pillGradient: LinearGradient(
        colors: [
          Colors.white.withOpacity(0.90),
          const Color(0xFFE2E8F0).withOpacity(0.75),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
      cardGradient: LinearGradient(
        colors: [
          Colors.white.withOpacity(0.66),
          const Color(0xFFF8FBFF).withOpacity(0.38),
          const Color(0xFFE6EEF6).withOpacity(0.56),
        ],
        stops: const [0.0, 0.5, 1.0],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      navBarGradient: LinearGradient(
        colors: [
          Colors.white.withOpacity(0.58),
          const Color(0xFFECF2F8).withOpacity(0.78),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
      accentGradient: const LinearGradient(
        colors: [Color(0xFF7DB9EE), Color(0xFF3072AF), Color(0xFF194B7A)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
    );
  }

  static ThemeData light([
    AppColorTheme colorTheme = AppColorTheme.royalBlue,
    AppThemeStyle style = AppThemeStyle.solid,
    bool glassEnabled = false,
  ]) {
    final p = paletteOf(colorTheme);
    final isLightBar = glassEnabled || p.appBarLight.computeLuminance() > 0.45;
    final gradExt = glassEnabled
        ? _buildGlassExt(isDark: false)
        : _buildGradientExt(
            style: style,
            appBarStart: p.appBarLight,
            appBarMid: p.gradientMidLight,
            appBarEnd: p.gradientEndLight,
            scaffoldStart: p.scaffoldLight,
            scaffoldMid: p.scaffoldGradientMidLight,
            scaffoldEnd: p.scaffoldGradientEndLight,
            primaryColor: p.primaryLight,
            secondaryColor: p.secondaryLight,
            cardBase: Colors.white,
            isDark: false,
          );
    final primary = glassEnabled ? const Color(0xFF1E3A5F) : p.primaryLight;
    final secondary = glassEnabled ? const Color(0xFF0F766E) : p.secondaryLight;
    final appBarBg = glassEnabled ? const Color(0xFFEAF0F6) : p.appBarLight;
    final appBarFg = glassEnabled ? const Color(0xFF0F172A) : p.appBarForegroundLight;
    final scaffoldBg = glassEnabled ? const Color(0xFFE5EDF5) : p.scaffoldLight;
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.light,
      primary: primary,
      secondary: secondary,
      tertiary: const Color(0xFF7C3AED),
      surface: glassEnabled ? const Color(0xFFF4F8FC) : const Color(0xFFFFFFFF),
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      visualDensity: VisualDensity.compact,
    );
    return base.copyWith(
      extensions: <ThemeExtension<dynamic>>[gradExt],
      textTheme: _compactTextTheme(base.textTheme),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        toolbarHeight: 54,
        backgroundColor: appBarBg,
        foregroundColor: appBarFg,
        elevation: glassEnabled ? 0 : 4,
        shadowColor: isLightBar
            ? Colors.black.withOpacity(0.12)
            : appBarBg.withOpacity(0.45),
        iconTheme: IconThemeData(color: appBarFg),
        actionsIconTheme: IconThemeData(color: appBarFg),
        titleTextStyle: TextStyle(
          color: appBarFg,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        elevation: glassEnabled ? 0 : 10,
        shadowColor: const Color(0xFF0F172A).withOpacity(0.22),
        indicatorColor: primary.withOpacity(0.14),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? primary : const Color(0xFF475569),
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? primary : const Color(0xFF64748B),
          );
        }),
      ),
      cardTheme: CardTheme(
        color: glassEnabled ? Colors.white.withOpacity(0.72) : Colors.white,
        elevation: glassEnabled ? 2 : 6,
        shadowColor: const Color(0xFF0F172A).withOpacity(0.22),
        margin: const EdgeInsets.only(bottom: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: glassEnabled
                ? Colors.white.withOpacity(0.95)
                : const Color(0xFFCBD5E1).withOpacity(0.75),
            width: glassEnabled ? 1.5 : 1.0,
          ),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        dense: true,
        visualDensity: VisualDensity.compact,
        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.primaryLight, width: 1.8),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.primaryLight,
        foregroundColor: Colors.white,
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primaryLight,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  static ThemeData dark([
    AppColorTheme colorTheme = AppColorTheme.royalBlue,
    AppThemeStyle style = AppThemeStyle.solid,
    bool glassEnabled = false,
  ]) {
    final p = paletteOf(colorTheme);
    final gradExt = glassEnabled
        ? _buildGlassExt(isDark: true)
        : _buildGradientExt(
            style: style,
            appBarStart: p.appBarDark,
            appBarEnd: p.gradientEndDark,
            scaffoldStart: p.scaffoldDark,
            scaffoldEnd: p.scaffoldGradientEndDark,
            primaryColor: p.primaryLight,
            secondaryColor: p.secondaryDark,
            cardBase: p.cardDark,
            isDark: true,
          );
    final primary = glassEnabled ? const Color(0xFF38BDF8) : p.primaryDark;
    final secondary = glassEnabled ? const Color(0xFF22D3EE) : p.secondaryDark;
    final appBarBg = glassEnabled ? const Color(0xFF0B1624) : p.appBarDark;
    final scaffoldBg = glassEnabled ? const Color(0xFF060D16) : p.scaffoldDark;
    final cardBg = glassEnabled ? const Color(0xFF14263C) : p.cardDark;
    final colorScheme = ColorScheme.fromSeed(
      seedColor: p.primaryLight,
      brightness: Brightness.dark,
      primary: primary,
      secondary: secondary,
      tertiary: const Color(0xFFA78BFA),
      surface: cardBg,
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      visualDensity: VisualDensity.compact,
    );
    return base.copyWith(
      extensions: <ThemeExtension<dynamic>>[gradExt],
      textTheme: _compactTextTheme(base.textTheme),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        toolbarHeight: 54,
        backgroundColor: appBarBg,
        foregroundColor: Colors.white,
        elevation: glassEnabled ? 0 : 4,
        shadowColor: Colors.black.withOpacity(0.6),
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: appBarBg,
        elevation: glassEnabled ? 0 : 10,
        indicatorColor: primary.withOpacity(0.24),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? primary : const Color(0xFF94A3B8),
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? primary : const Color(0xFF94A3B8),
          );
        }),
      ),
      cardTheme: CardTheme(
        color: glassEnabled ? cardBg.withOpacity(0.65) : cardBg,
        elevation: glassEnabled ? 4 : 8,
        shadowColor: Colors.black.withOpacity(0.75),
        margin: const EdgeInsets.only(bottom: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: glassEnabled
                ? const Color(0xFFBAE6FD).withOpacity(0.60)
                : const Color(0xFF334155).withOpacity(0.75),
            width: glassEnabled ? 1.5 : 1.0,
          ),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        dense: true,
        visualDensity: VisualDensity.compact,
        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: p.cardDark,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF334155)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF334155)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.primaryDark, width: 1.8),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.primaryLight,
        foregroundColor: Colors.white,
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primaryLight,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}

class _ChromeBevelBorderPainter extends CustomPainter {
  final double radius;
  final bool isDark;

  const _ChromeBevelBorderPainter({
    required this.radius,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(1.3),
      Radius.circular(radius),
    );
    final grad = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: isDark
          ? const [
              Color(0xFFE0F2FE),
              Color(0xFF38BDF8),
              Color(0xFFBAE6FD),
              Color(0xFF0369A1),
              Color(0xFFE0F2FE),
            ]
          : const [
              Color(0xFFFFFFFF),
              Color(0xFF94A3B8),
              Color(0xFFFFFFFF),
              Color(0xFF64748B),
              Color(0xFFFFFFFF),
            ],
      stops: const [0.0, 0.24, 0.48, 0.74, 1.0],
    );
    final paint = Paint()
      ..shader = grad.createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _ChromeBevelBorderPainter oldDelegate) {
    return oldDelegate.radius != radius || oldDelegate.isDark != isDark;
  }
}
