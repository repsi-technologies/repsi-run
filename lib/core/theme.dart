import 'package:material_ui/material_ui.dart';

/// Repsi's colours: deep teal, white and one orange action per screen.
/// They follow the main Repsi app, see its DESIGN.md.
const accent = Color(0xFFFF6A2B);

/// The label on [accent]. White on orange is too faint to read.
const ink = Color(0xFF0F2B2D);

/// Full-colour panels, the same in light and dark. Text on it is white.
const panel = Color(0xFF0F4A4C);

/// Darker than [accent] so the route stands out from the orange roads on the map.
const routeColor = Color(0xFFE03A00);

const cardRadius = BorderRadius.all(Radius.circular(24));
const tileRadius = BorderRadius.all(Radius.circular(14));

const _display = 'Gabarito';
const _body = 'Figtree';

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  Color pick(int light, int night) => Color(dark ? night : light);
  final text = pick(0xFF0F3336, 0xFFF2F6F5);
  final card = pick(0xFFFFFFFF, 0xFF113031);
  final scheme = ColorScheme.fromSeed(seedColor: panel, brightness: brightness).copyWith(
    primary: pick(0xFF0F4A4C, 0xFFD9ECE9),
    onPrimary: pick(0xFFFFFFFF, 0xFF0F2B2D),
    // Quiet teal fills.
    primaryContainer: pick(0xFFD9ECE9, 0xFF1F4547),
    onPrimaryContainer: text,
    secondary: accent,
    onSecondary: ink,
    // Highlights and selected chips.
    secondaryContainer: pick(0xFFFFE4D6, 0xFF4A2A1C),
    onSecondaryContainer: text,
    // Orange that is readable as text and small icons.
    tertiary: pick(0xFFB93C0B, 0xFFFF9A6E),
    surface: pick(0xFFF2F6F5, 0xFF0A1F20),
    onSurface: text,
    onSurfaceVariant: pick(0xFF4A6668, 0xFFB4CBC8),
    surfaceContainerLowest: card,
    surfaceContainerLow: card,
    surfaceContainer: card,
    surfaceContainerHigh: card,
    surfaceContainerHighest: pick(0xFFE3EDEB, 0xFF1F4547),
    outline: pick(0xFF6B8587, 0xFF7F9C9B),
    outlineVariant: pick(0xFFCFDEDB, 0xFF1F4547),
    surfaceTint: Colors.transparent,
  );
  const button = Size(64, 48);
  const label = TextStyle(fontFamily: _body, fontSize: 16, fontWeight: FontWeight.w600);
  const cardShape = RoundedRectangleBorder(borderRadius: cardRadius);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    fontFamily: _body,
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
        fontFamily: _display,
        fontSize: 32,
        fontWeight: FontWeight.w700,
        height: 1.1,
      ),
      headlineSmall: TextStyle(
        fontFamily: _display,
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 1.15,
      ),
      titleLarge: TextStyle(fontFamily: _display, fontSize: 24, fontWeight: FontWeight.w700),
      titleMedium: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: 0),
      bodyLarge: TextStyle(letterSpacing: 0),
      bodyMedium: TextStyle(fontSize: 15, letterSpacing: 0),
      bodySmall: TextStyle(fontSize: 13, letterSpacing: 0),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    cardTheme: const CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: cardShape,
      clipBehavior: Clip.antiAlias,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: button,
        textStyle: label,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: button,
        textStyle: label,
        side: BorderSide(color: scheme.outline, width: 1.5),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: button,
        textStyle: label,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: button,
        textStyle: label,
        side: BorderSide(color: scheme.outlineVariant),
        backgroundColor: card,
        foregroundColor: text,
        selectedBackgroundColor: scheme.primary,
        selectedForegroundColor: scheme.onPrimary,
      ),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide(color: scheme.outlineVariant),
      backgroundColor: card,
      selectedColor: scheme.secondaryContainer,
      labelStyle: TextStyle(fontFamily: _body, fontSize: 15, color: text),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: card,
      border: OutlineInputBorder(
        borderRadius: tileRadius,
        borderSide: BorderSide(color: scheme.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: tileRadius,
        borderSide: BorderSide(color: scheme.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: tileRadius,
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      indicatorColor: scheme.primaryContainer,
      elevation: 0,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(32))),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    expansionTileTheme: const ExpansionTileThemeData(shape: Border(), collapsedShape: Border()),
  );
}

/// Large numbers: heavy and fixed width so they do not jitter while they count.
TextStyle numerals(double size, {Color? color}) => TextStyle(
      fontFamily: _display,
      fontSize: size,
      fontWeight: FontWeight.w700,
      height: 1.1,
      letterSpacing: 0,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

/// The large "go" button used to start runs and workouts.
ButtonStyle goButtonStyle() => _bigButton(accent, ink);

/// Same size as [goButtonStyle], for the other button on a teal panel.
ButtonStyle plainButtonStyle() => _bigButton(Colors.white, ink);

ButtonStyle _bigButton(Color background, Color foreground) => FilledButton.styleFrom(
      backgroundColor: background,
      foregroundColor: foreground,
      disabledBackgroundColor: const Color(0x33FFFFFF),
      disabledForegroundColor: Colors.white,
      minimumSize: const Size.fromHeight(60),
      textStyle: const TextStyle(fontFamily: _body, fontSize: 18, fontWeight: FontWeight.w700),
    );
