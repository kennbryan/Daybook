import 'package:flutter/material.dart';

/// ---------- Colors ----------
class AppColors {
  AppColors._();

  static const bg = Color(0xFFF6F5F1);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF16161A);
  static const inkSoft = Color(0xFF232329);
  static const inkTrack = Color(0xFF2E2E35);
  static const muted = Color(0xFF6E6C73);
  static const mutedOnInk = Color(0xFFA6A4AC);
  static const line = Color(0xFFE7E5DF);
  static const lineSoft = Color(0xFFF0EEE8);
  static const checkOff = Color(0xFFD3D1C7);
  static const textOnInk = Color(0xFFF2F1EC);

  static const accent = Color(0xFFC6F432);
  static const accentInk = Color(0xFF1E2A00);
  static const accentInkSoft = Color(0xFF3A4D00);

  static const streak = Color(0xFFC25418);
  static const incomeText = Color(0xFF157A52);
  static const expenseText = Color(0xFFC2412A);
  static const expenseOnInk = Color(0xFFFF8A73);
  static const backdrop = Color(0xFF3A3A40);



  /// Insight metric colors.
  static const metricSleep = Color(0xFF3C3489);
  static const metricSpend = Color(0xFFB23A24);

  /// Index 0 = mood 1 (Awful) … index 4 = mood 5 (Great)
  static const mood = <Color>[
    Color(0xFFE5484D),
    Color(0xFFF5894A),
    Color(0xFFF2C94C),
    Color(0xFF8BCF6A),
    Color(0xFF3FB58A),
  ];
  static const moodLabels = <String>['Awful', 'Bad', 'Okay', 'Good', 'Great'];

  /// Heatmap level 0..3
  static const heat = <Color>[
    Color(0xFFEFEDE7),
    Color(0xFFDDF08A),
    Color(0xFFA8D11F),
    Color(0xFF16161A),
  ];
}

/// Background + foreground pair for habit icon tiles.
class HabitPalette {
  final Color bg;
  final Color fg;
  const HabitPalette(this.bg, this.fg);

  static const lavender = HabitPalette(Color(0xFFEEEDFE), Color(0xFF3C3489));
  static const sky = HabitPalette(Color(0xFFE6F1FB), Color(0xFF0C447C));
  static const mint = HabitPalette(Color(0xFFE1F5EE), Color(0xFF085041));
  static const rose = HabitPalette(Color(0xFFFBEAF0), Color(0xFF72243E));
  static const peach = HabitPalette(Color(0xFFFAECE7), Color(0xFF712B13));

  static const lemon = HabitPalette(Color(0xFFFBF2CC), Color(0xFF5E4500));
  static const lime = HabitPalette(Color(0xFFEBF7C2), Color(0xFF344A00));
  static const teal = HabitPalette(Color(0xFFDBF2F4), Color(0xFF0B4A53));
  static const violet = HabitPalette(Color(0xFFF4E6FB), Color(0xFF5B1D7A));
  static const slate = HabitPalette(Color(0xFFE8EBF0), Color(0xFF2C3A4F));

  /// The colors people can pick, by the name stored in the habit.
  static const byName = {
    'lavender': lavender,
    'sky': sky,
    'mint': mint,
    'rose': rose,
    'peach': peach,
    'lemon': lemon,
    'lime': lime,
    'teal': teal,
    'violet': violet,
    'slate': slate,
  };

  /// Maps a habit `color` from the API (palette name or the spec's base hex)
  /// to a tile palette. Unknown values fall back to lavender.
  static HabitPalette forKey(String key) {
    final name = key.toLowerCase();
    return byName[name] ??
        switch (name) {
          '#7fb3f5' => sky,
          '#3fb58a' => mint,
          '#ed93b1' => rose,
          '#f5894a' => peach,
          _ => lavender,
        };
  }
}

/// Pill / notice color pairs.
class StatusColors {
  final Color bg;
  final Color fg;
  final Color? border;
  const StatusColors(this.bg, this.fg, [this.border]);

  static const success = StatusColors(Color(0xFFE6F4EC), Color(0xFF0F5A3A), Color(0xFFBFE3CF));
  static const warning = StatusColors(Color(0xFFFFF1DD), Color(0xFF8A4A0C));
  static const waiting = StatusColors(Color(0xFFEEEDFE), Color(0xFF3C3489));
  static const info = StatusColors(Color(0xFFE6F1FB), Color(0xFF0C447C));
  static const danger = StatusColors(Color(0xFFFDE8E4), Color(0xFFB23A24));

  static const noticeWarning = StatusColors(Color(0xFFFFF4E8), Color(0xFF9A4A12), Color(0xFFF7D9BC));
  static const noticeGood = StatusColors(Color(0xFFE1F5EE), Color(0xFF04342C), Color(0xFFB7E6D4));
  static const noticeTip = StatusColors(Color(0xFFEEF8C9), Color(0xFF2A3A00), Color(0xFFD9EE8F));
}

/// ---------- Spacing & radius ----------
class AppSpace {
  AppSpace._();
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;

  static const screenH = 20.0;
  static const screenTop = 22.0;
  static const screenBottom = 14.0;
  static const sectionGap = 12.0;
}

class AppRadius {
  AppRadius._();
  static const hero = 26.0;
  static const card = 24.0;
  static const smallCard = 20.0;
  static const notice = 18.0;
  static const button = 14.0;
  static const primaryButton = 17.0;
  static const tile = 13.0;
  static const sheet = 30.0;
  static const pill = 999.0;
}

/// ---------- Text ----------
class AppText {
  AppText._();

  /// Bundled font family (pubspec.yaml).
  static const family = 'PlusJakartaSans';

  static TextStyle _s(double size, FontWeight w,
          {double ls = 0, Color color = AppColors.ink, double? height}) =>
      TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: w,
        letterSpacing: ls,
        color: color,
        height: height,
      );

  static final display = _s(36, FontWeight.w800, ls: -1.1);
  static final title = _s(26, FontWeight.w700, ls: -0.5);
  static final titleSm = _s(24, FontWeight.w700, ls: -0.5);
  static final headline = _s(23, FontWeight.w700, ls: -0.45, height: 1.25);
  static final heading = _s(17, FontWeight.w700);
  static final headingSm = _s(16, FontWeight.w700);
  static final body = _s(15, FontWeight.w600);
  static final bodyMedium = _s(15, FontWeight.w500);
  static final label = _s(13, FontWeight.w600, color: AppColors.muted);
  static final caption = _s(12, FontWeight.w500, color: AppColors.muted);
  static final captionStrong = _s(12, FontWeight.w600, color: AppColors.muted);
  static final tiny = _s(11, FontWeight.w600, color: AppColors.muted);

  /// Free-form style for one-off sizes from the HTML reference.
  static TextStyle custom(double size, FontWeight weight,
          {Color color = AppColors.ink, double ls = 0, double? height}) =>
      _s(size, weight, color: color, ls: ls, height: height);

  /// Apply to any number that changes (amounts, counters, percentages).
  static TextStyle tabular(TextStyle s) =>
      s.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}

/// ---------- Theme ----------
ThemeData buildAppTheme() {
  final base = ThemeData(useMaterial3: true, brightness: Brightness.light, fontFamily: AppText.family);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: const ColorScheme.light(
      primary: AppColors.ink,
      onPrimary: Colors.white,
      secondary: AppColors.accent,
      onSecondary: AppColors.accentInk,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      outline: AppColors.line,
      error: AppColors.expenseText,
    ),
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    dividerTheme: const DividerThemeData(color: AppColors.lineSoft, thickness: 1, space: 1),
    cardTheme: const CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.card)),
        side: BorderSide(color: AppColors.line),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.accentInk,
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.primaryButton)),
        textStyle: const TextStyle(fontFamily: AppText.family, fontSize: 16, fontWeight: FontWeight.w700),
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        backgroundColor: AppColors.surface,
        minimumSize: const Size(44, 44),
        side: const BorderSide(color: AppColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
        textStyle: const TextStyle(fontFamily: AppText.family, fontSize: 14, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      hintStyle: const TextStyle(fontFamily: AppText.family, fontSize: 15, color: AppColors.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.ink, width: 1.5),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      modalBarrierColor: Color(0xB33A3A40),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.ink,
      elevation: 0,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
      contentTextStyle: const TextStyle(fontFamily: AppText.family, 
          fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textOnInk),
    ),
  );
}
