import 'dart:ui' show FontFeature;

import 'package:material_ui/material_ui.dart';

/// Colours taken from the sport: a blue running track, white lane paint and the
/// hi-vis yellow of a safety vest (used only for "go" actions).
const trackBlue = Color(0xFF1C4FD6);
const hiVis = Color(0xFFD7F23C);
const ink = Color(0xFF101B33);
const mist = Color(0xFFF3F6FB);
const night = Color(0xFF0D1730);
const routeColor = Color(0xFFD6246E);

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: trackBlue, brightness: brightness).copyWith(
    primary: dark ? const Color(0xFF9DB8FF) : trackBlue,
    onPrimary: dark ? ink : Colors.white,
    surface: dark ? night : mist,
    onSurface: dark ? const Color(0xFFEAF0FF) : ink,
  );
  return ThemeData(colorScheme: scheme, scaffoldBackgroundColor: scheme.surface);
}

/// Race-clock numerals: condensed, heavy and fixed width so they do not jitter.
TextStyle numerals(double size, {Color? color}) => TextStyle(
      fontFamily: 'sans-serif-condensed',
      fontSize: size,
      fontWeight: FontWeight.w700,
      height: 1.05,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

/// The large "go" button used to start runs and workouts.
ButtonStyle goButtonStyle() => FilledButton.styleFrom(
      backgroundColor: hiVis,
      foregroundColor: ink,
      disabledBackgroundColor: const Color(0x33FFFFFF),
      disabledForegroundColor: Colors.white,
      minimumSize: const Size.fromHeight(60),
      textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
    );
