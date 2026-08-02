import 'package:flutter/material.dart';

/// Design tokens, taken from the Figma file.
///
/// Kept in one file with no widget knowledge, so the design system is a single
/// place to edit. Nothing below reaches for a raw [Color] anywhere else.
abstract final class Tokens {
  // Surfaces
  static const Color bg = Color(0xFF0A0A0B);
  static const Color surface = Color(0xFF16171A);

  /// Raised card — used for "your best entry", which sits above the rest.
  static const Color surfaceRaised = Color(0xFF212429);
  static const Color border = Color(0xFF2A2D33);

  // Text
  static const Color text = Color(0xFFF5F5F4);
  static const Color textMuted = Color(0xFF8B8D94);

  // Accent
  static const Color accent = Color(0xFFCCFF00);
  static const Color onAccent = Color(0xFF0A0A0B);

  /// Verified. Used for the provenance check rings and the auto-verified card.
  static const Color pass = Color(0xFF3DDC84);

  /// Needs review.
  static const Color flag = Color(0xFFFFB020);

  /// The design has no red.
  ///
  /// An ineligible entry is expressed as [dimmedOpacity], not as an error
  /// colour — it is not a mistake the athlete made, it is a run that does not
  /// count. Red is reserved for nothing, deliberately.
  static const double dimmedOpacity = 0.45;

  // Radii, as drawn
  static const double radiusLarge = 18;
  static const double radiusMedium = 16;
  static const double radiusSmall = 14;
  static const double radiusBanner = 12;
  static const double radiusPill = 6;

  /// 24px gutter on every screen.
  static const EdgeInsets gutter = EdgeInsets.symmetric(horizontal: 24);
}

/// Type scale from the design.
///
/// Named after their role rather than a Material slot, because the design's
/// scale does not map cleanly onto Material's and pretending otherwise makes
/// every call site a guess.
abstract final class AppText {
  /// "STEP 1 OF 2", "ACTIVE CHALLENGE" — accent eyebrow.
  static const TextStyle eyebrowAccent = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.96,
    color: Tokens.accent,
  );

  /// "SEVEN DAY DISTANCE", "SAT 26 JUL" — muted eyebrow.
  static const TextStyle eyebrow = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.88,
    color: Tokens.textMuted,
  );

  /// "PRIZE POOL", "YOUR BEST ENTRY" — stat card label.
  static const TextStyle statLabel = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.66,
    color: Tokens.textMuted,
  );

  /// "Connect your training."
  static const TextStyle h1 = TextStyle(
    fontSize: 36,
    height: 40 / 36,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.72,
    color: Tokens.text,
  );

  /// "SEVEN DAY / DISTANCE" — the challenge title, set over two lines.
  static const TextStyle display = TextStyle(
    fontSize: 40,
    height: 1,
    fontWeight: FontWeight.w700,
    letterSpacing: -1.2,
    color: Tokens.text,
  );

  /// "Pick a run", "Leaderboard"
  static const TextStyle h2 = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.64,
    color: Tokens.text,
  );

  /// The distance numeral on a run card.
  static const TextStyle numeralLarge = TextStyle(
    fontSize: 38,
    fontWeight: FontWeight.w700,
    letterSpacing: -1.14,
    color: Tokens.text,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// The distance numeral at the top of Verify.
  static const TextStyle numeralHero = TextStyle(
    fontSize: 46,
    fontWeight: FontWeight.w700,
    letterSpacing: -1.38,
    color: Tokens.text,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// "$2,480", "2D 14H"
  static const TextStyle statValue = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.44,
    color: Tokens.text,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// The "km" that follows a numeral.
  static const TextStyle unit = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w500,
    color: Tokens.textMuted,
  );

  static const TextStyle unitHero = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w500,
    color: Tokens.textMuted,
  );

  /// Lead paragraph on Connect.
  static const TextStyle body = TextStyle(
    fontSize: 16,
    height: 24 / 16,
    color: Tokens.textMuted,
  );

  /// Rule lines, list subtitles.
  static const TextStyle bodyTight = TextStyle(
    fontSize: 15,
    height: 21 / 15,
    color: Tokens.text,
  );

  /// Row title inside a card.
  static const TextStyle rowTitle = TextStyle(
    fontSize: 14,
    height: 18 / 14,
    fontWeight: FontWeight.w600,
    color: Tokens.text,
  );

  /// The muted line under a row title.
  static const TextStyle rowSubtitle = TextStyle(
    fontSize: 13,
    height: 17 / 13,
    color: Tokens.textMuted,
  );

  /// Duration and pace on a run card.
  static const TextStyle meta = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: Tokens.textMuted,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// Source app under a run card.
  static const TextStyle metaSmall = TextStyle(
    fontSize: 12,
    color: Tokens.textMuted,
  );

  /// Primary button.
  static const TextStyle button = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.17,
  );

  /// Leaderboard athlete name.
  static const TextStyle rankName = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.16,
    color: Tokens.text,
  );

  /// Leaderboard distance, and the rank numeral.
  static const TextStyle rankValue = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.16,
    color: Tokens.text,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const TextStyle rankNumber = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.15,
    color: Tokens.textMuted,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// "NEEDS REVIEW"
  static const TextStyle pill = TextStyle(
    fontSize: 9,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.54,
  );
}

ThemeData buildTheme() {
  const scheme = ColorScheme.dark(
    surface: Tokens.bg,
    onSurface: Tokens.text,
    primary: Tokens.accent,
    onPrimary: Tokens.onAccent,
    secondary: Tokens.accent,
    onSecondary: Tokens.onAccent,
    error: Tokens.flag,
    outline: Tokens.border,
  );

  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Inter',
    colorScheme: scheme,
    scaffoldBackgroundColor: Tokens.bg,
    splashFactory: InkSparkle.splashFactory,
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: Tokens.text, displayColor: Tokens.text).copyWith(
          displayMedium: AppText.display,
          displaySmall: AppText.h1,
          headlineSmall: AppText.h2,
          titleMedium: AppText.rowTitle,
          bodyLarge: AppText.body,
          bodyMedium: AppText.bodyTight,
          bodySmall: AppText.rowSubtitle,
          labelSmall: AppText.eyebrow,
        ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Tokens.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 17,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: Tokens.text,
      ),
      iconTheme: IconThemeData(color: Tokens.text),
    ),
    dividerTheme: const DividerThemeData(color: Tokens.border, space: 1, thickness: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Tokens.accent,
        foregroundColor: Tokens.onAccent,
        disabledBackgroundColor: Tokens.surface,
        disabledForegroundColor: Tokens.textMuted,
        // 19px vertical padding on a 21px line box, as drawn.
        padding: const EdgeInsets.symmetric(vertical: 19),
        minimumSize: const Size.fromHeight(0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Tokens.radiusMedium),
        ),
        textStyle: AppText.button,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Tokens.accent,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Tokens.text,
        side: const BorderSide(color: Tokens.border),
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Tokens.radiusSmall),
        ),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Tokens.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: Tokens.border,
    ),
  );
}
