import 'package:material_ui/material_ui.dart';

/// Teal, matching the web app (Tailwind teal-600).
const brandTeal = Color(0xFF0D9488);

ThemeData buildTheme() {
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: brandTeal),
    appBarTheme: const AppBarTheme(centerTitle: false),
  );
}
