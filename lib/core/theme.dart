import 'package:material_ui/material_ui.dart';

/// Repsi's own colours: black, white and the orange of the slash in the logo.
const accent = Color(0xFFFF5A1F);
const ink = Color(0xFF141414);

/// Darker than [accent] so the route stands out from the orange roads on the map.
const routeColor = Color(0xFFE03A00);

const _display = 'BarlowCondensed';
const _shape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(4)));

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final soft = dark ? const Color(0xFF4A2010) : const Color(0xFFFFE1D4);
  final card = dark ? const Color(0xFF1F1F1F) : Colors.white;
  final text = dark ? const Color(0xFFF2F2F2) : ink;
  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
  ).copyWith(
    primary: dark ? Colors.white : ink,
    onPrimary: dark ? ink : Colors.white,
    primaryContainer: soft,
    onPrimaryContainer: text,
    secondary: accent,
    onSecondary: ink,
    secondaryContainer: soft,
    onSecondaryContainer: text,
    // Orange that is readable as text and small icons.
    tertiary: dark ? const Color(0xFFFF8552) : const Color(0xFFB8360A),
    surface: dark ? ink : const Color(0xFFF4F4F4),
    onSurface: text,
    surfaceContainerLow: card,
    surfaceContainer: card,
  );
  const button = Size(64, 48);
  const label = TextStyle(fontFamily: 'IBMPlexSans', fontSize: 15, fontWeight: FontWeight.w600);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    fontFamily: 'IBMPlexSans',
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
        fontFamily: _display,
        fontSize: 38,
        fontWeight: FontWeight.w700,
        height: 1.05,
      ),
      headlineSmall: TextStyle(fontFamily: _display, fontSize: 32, fontWeight: FontWeight.w700),
      titleLarge: TextStyle(fontFamily: _display, fontSize: 26, fontWeight: FontWeight.w700),
      titleMedium: TextStyle(fontWeight: FontWeight.w600),
    ),
    cardTheme: const CardThemeData(elevation: 0, shape: _shape, clipBehavior: Clip.antiAlias),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: _shape, minimumSize: button, textStyle: label),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: _shape, minimumSize: button, textStyle: label),
    ),
    segmentedButtonTheme: const SegmentedButtonThemeData(
      style: ButtonStyle(shape: WidgetStatePropertyAll(_shape)),
    ),
    chipTheme: const ChipThemeData(shape: _shape),
  );
}

/// Race-clock numerals: condensed, heavy and fixed width so they do not jitter.
TextStyle numerals(double size, {Color? color}) => TextStyle(
      fontFamily: _display,
      fontSize: size,
      fontWeight: FontWeight.w700,
      height: 1.05,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

/// The large "go" button used to start runs and workouts.
ButtonStyle goButtonStyle() => FilledButton.styleFrom(
      backgroundColor: accent,
      foregroundColor: ink,
      disabledBackgroundColor: const Color(0x33FFFFFF),
      disabledForegroundColor: Colors.white,
      minimumSize: const Size.fromHeight(60),
      textStyle: const TextStyle(
        fontFamily: 'IBMPlexSans',
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    );
