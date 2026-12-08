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
}

class U3mGradientTheme extends ThemeExtension<U3mGradientTheme> {
  final AppThemeStyle style;
  final LinearGradient? appBarGradient;
  final LinearGradient? scaffoldGradient;
  final LinearGradient? pillGradient;

  const U3mGradientTheme({
    required this.style,
    this.appBarGradient,
    this.scaffoldGradient,
    this.pillGradient,
  });

  @override
  U3mGradientTheme copyWith({
    AppThemeStyle? style,
    LinearGradient? appBarGradient,
    LinearGradient? scaffoldGradient,
    LinearGradient? pillGradient,
  }) {
    return U3mGradientTheme(
      style: style ?? this.style,
      appBarGradient: appBarGradient ?? this.appBarGradient,
      scaffoldGradient: scaffoldGradient ?? this.scaffoldGradient,
      pillGradient: pillGradient ?? this.pillGradient,
    );
  }

  @override
  U3mGradientTheme lerp(ThemeExtension<U3mGradientTheme>? other, double t) {
    if (other is! U3mGradientTheme) return this;
    return U3mGradientTheme(
      style: t < 0.5 ? style : other.style,
      appBarGradient: LinearGradient.lerp(appBarGradient, other.appBarGradient, t),
      scaffoldGradient: LinearGradient.lerp(scaffoldGradient, other.scaffoldGradient, t),
      pillGradient: LinearGradient.lerp(pillGradient, other.pillGradient, t),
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
  final Color gradientEndLight;
  final Color scaffoldLight;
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
    required this.gradientEndLight,
    required this.scaffoldLight,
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
      scaffoldGradientEndLight: Color(0xFFDBEAFE),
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
      scaffoldGradientEndLight: Color(0xFFD1FAE5),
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
      scaffoldGradientEndLight: Color(0xFFEDE9FE),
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
      scaffoldGradientEndLight: Color(0xFFFFEDD5),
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
      scaffoldGradientEndLight: Color(0xFFFFE4E6),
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
      scaffoldGradientEndLight: Color(0xFFCCFBF1),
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
      secondaryLight: Color(0xFF38BDF8),
      appBarLight: Color(0xFF0369A1),
      gradientEndLight: Color(0xFF38BDF8),
      scaffoldLight: Color(0xFFF0F9FF),
      scaffoldGradientEndLight: Color(0xFFDBEAFE),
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
      primaryLight: Color(0xFF10B981),
      secondaryLight: Color(0xFF34D399),
      appBarLight: Color(0xFF047857),
      gradientEndLight: Color(0xFF34D399),
      scaffoldLight: Color(0xFFF0FDF4),
      scaffoldGradientEndLight: Color(0xFFD1FAE5),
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
      primaryLight: Color(0xFF8B5CF6),
      secondaryLight: Color(0xFFA78BFA),
      appBarLight: Color(0xFF5B21B6),
      gradientEndLight: Color(0xFFA78BFA),
      scaffoldLight: Color(0xFFFAF5FF),
      scaffoldGradientEndLight: Color(0xFFF3E8FF),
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
      secondaryLight: Color(0xFFF59E0B),
      appBarLight: Color(0xFF92400E),
      gradientEndLight: Color(0xFFF59E0B),
      scaffoldLight: Color(0xFFFFFBEB),
      scaffoldGradientEndLight: Color(0xFFFEF3C7),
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
      secondaryLight: Color(0xFF38BDF8),
      appBarLight: Color(0xFFDBEAFE),
      appBarForegroundLight: Color(0xFF0F2B66),
      gradientEndLight: Color(0xFFE0F2FE),
      scaffoldLight: Color(0xFFF8FAFC),
      scaffoldGradientEndLight: Color(0xFFE0F2FE),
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
      secondaryLight: Color(0xFFFB923C),
      appBarLight: Color(0xFFFFEDD5),
      appBarForegroundLight: Color(0xFF7C2D12),
      gradientEndLight: Color(0xFFFECDD3),
      scaffoldLight: Color(0xFFFFFBF7),
      scaffoldGradientEndLight: Color(0xFFFFEDD5),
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
      secondaryLight: Color(0xFFF472B6),
      appBarLight: Color(0xFFFCE7F3),
      appBarForegroundLight: Color(0xFF831843),
      gradientEndLight: Color(0xFFF3E8FF),
      scaffoldLight: Color(0xFFFFF7FA),
      scaffoldGradientEndLight: Color(0xFFFCE7F3),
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
      secondaryLight: Color(0xFFF59E0B),
      appBarLight: Color(0xFFFEF9C3),
      appBarForegroundLight: Color(0xFF713F12),
      gradientEndLight: Color(0xFFFFEDD5),
      scaffoldLight: Color(0xFFFFFDF4),
      scaffoldGradientEndLight: Color(0xFFFEF3C7),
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
      secondaryLight: Color(0xFF22D3EE),
      appBarLight: Color(0xFFCFFAFE),
      appBarForegroundLight: Color(0xFF164E63),
      gradientEndLight: Color(0xFFDBEAFE),
      scaffoldLight: Color(0xFFF4FEFF),
      scaffoldGradientEndLight: Color(0xFFE0F2FE),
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
      secondaryLight: Color(0xFF4ADE80),
      appBarLight: Color(0xFFDCFCE7),
      appBarForegroundLight: Color(0xFF14532D),
      gradientEndLight: Color(0xFFCCFBF1),
      scaffoldLight: Color(0xFFF6FEF9),
      scaffoldGradientEndLight: Color(0xFFDCFCE7),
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
      secondaryLight: Color(0xFFC084FC),
      appBarLight: Color(0xFFF3E8FF),
      appBarForegroundLight: Color(0xFF4C1D95),
      gradientEndLight: Color(0xFFFCE7F3),
      scaffoldLight: Color(0xFFFCF9FF),
      scaffoldGradientEndLight: Color(0xFFF3E8FF),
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
      secondaryLight: Color(0xFF64748B),
      appBarLight: Color(0xFFE2E8F0),
      appBarForegroundLight: Color(0xFF0F172A),
      gradientEndLight: Color(0xFFF1F5F9),
      scaffoldLight: Color(0xFFF8FAFC),
      scaffoldGradientEndLight: Color(0xFFE2E8F0),
      primaryDark: Color(0xFFCBD5E1),
      secondaryDark: Color(0xFF94A3B8),
      appBarDark: Color(0xFF1E293B),
      gradientEndDark: Color(0xFF334155),
      scaffoldDark: Color(0xFF0B111D),
      scaffoldGradientEndDark: Color(0xFF162033),
      cardDark: Color(0xFF1A2538),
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
    required Color appBarEnd,
    required Color scaffoldStart,
    required Color scaffoldEnd,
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
    final isLightBar = appBarStart.computeLuminance() > 0.55;
    final pillStart = isLightBar
        ? (Color.lerp(appBarStart, Colors.white, 0.25) ?? appBarStart)
        : (Color.lerp(appBarStart, Colors.white, isDark ? 0.14 : 0.16) ?? appBarStart);
    final pillEnd = isLightBar
        ? (Color.lerp(appBarEnd, Colors.white, 0.25) ?? appBarEnd)
        : (Color.lerp(appBarEnd, Colors.white, isDark ? 0.14 : 0.16) ?? appBarEnd);

    return U3mGradientTheme(
      style: style,
      appBarGradient: LinearGradient(
        colors: [appBarStart, appBarEnd],
        begin: barBegin,
        end: barEnd,
      ),
      scaffoldGradient: LinearGradient(
        colors: [scaffoldStart, scaffoldEnd],
        begin: bodyBegin,
        end: bodyEnd,
      ),
      pillGradient: LinearGradient(
        colors: [pillStart, pillEnd],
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

  static ThemeData light([
    AppColorTheme colorTheme = AppColorTheme.royalBlue,
    AppThemeStyle style = AppThemeStyle.solid,
  ]) {
    final p = paletteOf(colorTheme);
    final isLightBar = p.appBarLight.computeLuminance() > 0.55;
    final gradExt = _buildGradientExt(
      style: style,
      appBarStart: p.appBarLight,
      appBarEnd: p.gradientEndLight,
      scaffoldStart: p.scaffoldLight,
      scaffoldEnd: p.scaffoldGradientEndLight,
      isDark: false,
    );
    final colorScheme = ColorScheme.fromSeed(
      seedColor: p.primaryLight,
      brightness: Brightness.light,
      primary: p.primaryLight,
      secondary: p.secondaryLight,
      tertiary: const Color(0xFF7C3AED),
      surface: const Color(0xFFFFFFFF),
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.scaffoldLight,
      visualDensity: VisualDensity.compact,
    );
    return base.copyWith(
      extensions: <ThemeExtension<dynamic>>[gradExt],
      textTheme: _compactTextTheme(base.textTheme),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        toolbarHeight: 54,
        backgroundColor: p.appBarLight,
        foregroundColor: p.appBarForegroundLight,
        elevation: 4,
        shadowColor: isLightBar
            ? Colors.black.withOpacity(0.12)
            : p.appBarLight.withOpacity(0.45),
        iconTheme: IconThemeData(color: p.appBarForegroundLight),
        actionsIconTheme: IconThemeData(color: p.appBarForegroundLight),
        titleTextStyle: TextStyle(
          color: p.appBarForegroundLight,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        elevation: 10,
        shadowColor: const Color(0xFF0F172A).withOpacity(0.22),
        indicatorColor: p.primaryLight.withOpacity(0.14),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? p.primaryLight : const Color(0xFF475569),
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? p.primaryLight : const Color(0xFF64748B),
          );
        }),
      ),
      cardTheme: CardTheme(
        color: Colors.white,
        elevation: 6,
        shadowColor: const Color(0xFF0F172A).withOpacity(0.28),
        margin: const EdgeInsets.only(bottom: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: const Color(0xFFCBD5E1).withOpacity(0.75),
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
  ]) {
    final p = paletteOf(colorTheme);
    final gradExt = _buildGradientExt(
      style: style,
      appBarStart: p.appBarDark,
      appBarEnd: p.gradientEndDark,
      scaffoldStart: p.scaffoldDark,
      scaffoldEnd: p.scaffoldGradientEndDark,
      isDark: true,
    );
    final colorScheme = ColorScheme.fromSeed(
      seedColor: p.primaryLight,
      brightness: Brightness.dark,
      primary: p.primaryDark,
      secondary: p.secondaryDark,
      tertiary: const Color(0xFFA78BFA),
      surface: p.cardDark,
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.scaffoldDark,
      visualDensity: VisualDensity.compact,
    );
    return base.copyWith(
      extensions: <ThemeExtension<dynamic>>[gradExt],
      textTheme: _compactTextTheme(base.textTheme),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        toolbarHeight: 54,
        backgroundColor: p.appBarDark,
        foregroundColor: Colors.white,
        elevation: 4,
        shadowColor: Colors.black.withOpacity(0.6),
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.appBarDark,
        elevation: 10,
        indicatorColor: p.primaryDark.withOpacity(0.24),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? p.primaryDark : const Color(0xFF94A3B8),
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? p.primaryDark : const Color(0xFF94A3B8),
          );
        }),
      ),
      cardTheme: CardTheme(
        color: p.cardDark,
        elevation: 8,
        shadowColor: Colors.black.withOpacity(0.75),
        margin: const EdgeInsets.only(bottom: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: const Color(0xFF334155).withOpacity(0.75),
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
