import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// The Pantry colours for one mode. Read them in a widget with `context.pantry`.
class PantryColors extends ThemeExtension<PantryColors> {
  const PantryColors({
    required this.bg,
    required this.card,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.onAccent,
    required this.soft,
    required this.line,
    required this.nav,
    required this.plankTop,
    required this.plankBottom,
    required this.ghost,
  });

  final Color bg, card, ink, muted, accent, onAccent, soft, line, nav, plankTop, plankBottom, ghost;

  // Oat and caramel.
  static const light = PantryColors(
    bg: Color(0xFFF3E7DA),
    card: Color(0xFFFFF8F1),
    ink: Color(0xFF3A2418),
    muted: Color(0xFF76594A),
    accent: Color(0xFFA65A2E),
    onAccent: Colors.white,
    soft: Color(0xFFE8D5C3),
    line: Color(0xFFE2CDB9),
    nav: Color(0xFFFFF8F1),
    plankTop: Color(0xFFC9A07A),
    plankBottom: Color(0xFFA67B55),
    ghost: Color(0xFFBFA28A),
  );

  // Walnut and amber.
  static const dark = PantryColors(
    bg: Color(0xFF2A1A12),
    card: Color(0xFF3A2519),
    ink: Color(0xFFF6E9DC),
    muted: Color(0xFFCBB09A),
    accent: Color(0xFFE8A25B),
    onAccent: Color(0xFF2A1A12),
    soft: Color(0xFF47301F),
    line: Color(0xFF4A3324),
    nav: Color(0xFF1E120B),
    plankTop: Color(0xFF6B4630),
    plankBottom: Color(0xFF4B2F1F),
    ghost: Color(0xFF6A4A35),
  );

  @override
  PantryColors copyWith() => this;

  @override
  PantryColors lerp(PantryColors? other, double t) => t < 0.5 ? this : (other ?? this);
}

// Greys out finished bags. A colour matrix stays inside its box, unlike a saturation blend.
const greyscale = ColorFilter.matrix(<double>[
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0, 0, 0, 1, 0,
]);

extension PantryTheme on BuildContext {
  PantryColors get pantry => Theme.of(this).extension<PantryColors>()!;
}

ThemeData buildAppTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? PantryColors.dark : PantryColors.light;
  final scheme = ColorScheme.fromSeed(seedColor: c.accent, brightness: brightness).copyWith(
    primary: c.accent,
    onPrimary: c.onAccent,
    surface: c.card,
    onSurface: c.ink,
    secondaryContainer: c.soft,
    onSecondaryContainer: c.ink,
    outline: c.line,
  );

  // Italic serif for headings, clean sans for everything else.
  TextStyle serif(double size) => GoogleFonts.newsreader(
        fontSize: size,
        fontStyle: FontStyle.italic,
        fontWeight: FontWeight.w500,
        color: c.ink,
      );
  final base = brightness == Brightness.dark ? ThemeData.dark().textTheme : ThemeData.light().textTheme;
  final textTheme = GoogleFonts.dmSansTextTheme(base)
      .apply(bodyColor: c.ink, displayColor: c.ink)
      .copyWith(headlineLarge: serif(34), headlineMedium: serif(28), headlineSmall: serif(24), titleLarge: serif(22));

  final fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: c.line),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
    textTheme: textTheme,
    extensions: [c],
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      foregroundColor: c.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: serif(24),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: c.accent,
        foregroundColor: c.onAccent,
        elevation: 0,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: GoogleFonts.dmSans(fontWeight: FontWeight.w700, fontSize: 15), // a plain TextStyle fell back to Roboto
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.card,
      border: fieldBorder,
      enabledBorder: fieldBorder,
      focusedBorder: fieldBorder.copyWith(borderSide: BorderSide(color: c.accent, width: 1.5)),
    ),
    cardTheme: CardThemeData(color: c.card, elevation: 0),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: c.accent,
      foregroundColor: c.onAccent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
  );
}
