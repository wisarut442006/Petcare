import 'package:material_ui/material_ui.dart';

/// Which palette the app uses: "B3 Sky" (blue) when true, "B1 Sage" (green)
/// when false. The names below (sage, sageDark…) mean "primary", whichever
/// palette is on.
const kSky = true;

/// Pawbean palette: one calm accent on a light tinted ground, warm pastels
/// kept for status (butter = waiting, red = cancelled / overdue).
abstract final class AppColors {
  static const bg = kSky ? Color(0xFFF4F7FC) : Color(0xFFF5F7F1);
  static const card = Color(0xFFFFFFFF);
  static const ink = kSky ? Color(0xFF1B2433) : Color(0xFF1F2A24);
  static const muted = kSky ? Color(0xFF5B6576) : Color(0xFF5D6A61);
  static const line = kSky ? Color(0xFFE1E7F0) : Color(0xFFE3E8E2);
  static const grey = kSky ? Color(0xFFEDF1F7) : Color(0xFFEDF1EA);

  /// Track behind a two-way switch (appointments: upcoming | past).
  static const switchTrack = kSky ? Color(0xFFE3EAF5) : Color(0xFFE3EAE1);

  /// Track of an on/off switch while it is off (white thumb on top).
  static const switchOff = kSky ? Color(0xFFBCC7D8) : Color(0xFFBECABF);

  static const sage = kSky ? Color(0xFF3B6FD8) : Color(0xFF4F7A5E); // primary
  static const sageDark = kSky ? Color(0xFF2552A8) : Color(0xFF35573F);
  static const sageTint = kSky ? Color(0xFFDCE7FB) : Color(0xFFDCE8DD);
  static const sageDeco = kSky ? Color(0xFFC6D6F6) : Color(0xFFC8DBCA);

  static const peach = Color(0xFFFBE3D4);
  static const peachInk = Color(0xFF9A3412);
  static const lavender = Color(0xFFE6E1F7);
  static const lavenderInk = Color(0xFF5B3FA8);
  static const butter = Color(0xFFFFF0C2);
  static const butterInk = Color(0xFF854D0E);
  static const sky = Color(0xFFDCE7FB);
  static const skyInk = Color(0xFF2552A8);
  static const mint = Color(0xFFD8F0E4);
  static const mintInk = Color(0xFF166534);

  /// Card of vaccines still to book on the notifications page.
  static const vaccineCard = kSky ? Color(0xFF2F5FC2) : Color(0xFF35573F);

  static const navInactive = kSky ? Color(0xFFC1CAD8) : Color(0xFFC5D0C8);
  static const error = Color(0xFFB42318);
  static const errorTint = Color(0xFFFDE2DF);

  /// Pet avatar colours (one green for every pet; add pairs to tell pets apart).
  static const pastels = [(sageTint, sageDark)];

  /// The same pet always gets the same pastel.
  static (Color, Color) pastelFor(String seed) {
    var h = 0;
    for (final c in seed.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return pastels[h % pastels.length];
  }
}

const _font = 'Prompt';
const _pill = StadiumBorder();

ThemeData buildTheme() {
  const cs = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.sage,
    onPrimary: Colors.white,
    primaryContainer: AppColors.sageTint,
    onPrimaryContainer: AppColors.sageDark,
    secondary: AppColors.ink,
    onSecondary: Colors.white,
    secondaryContainer: AppColors.peach,
    onSecondaryContainer: AppColors.peachInk,
    tertiary: AppColors.butterInk,
    onTertiary: Colors.white,
    tertiaryContainer: AppColors.butter,
    onTertiaryContainer: AppColors.butterInk,
    error: AppColors.error,
    onError: Colors.white,
    errorContainer: AppColors.errorTint,
    onErrorContainer: AppColors.error,
    surface: AppColors.bg,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.muted,
    surfaceContainerLowest: AppColors.card,
    surfaceContainerLow: AppColors.card,
    surfaceContainer: AppColors.card,
    surfaceContainerHigh: AppColors.grey,
    surfaceContainerHighest: AppColors.switchTrack,
    outline: kSky ? Color(0xFF8792A5) : Color(0xFF8C978F),
    outlineVariant: AppColors.line,
    inverseSurface: AppColors.ink,
    onInverseSurface: AppColors.bg,
    inversePrimary: AppColors.sageTint,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    fontFamily: _font,
    scaffoldBackgroundColor: AppColors.bg,
  );
  final text = base.textTheme
      .copyWith(
        headlineMedium: const TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w600,
        ),
        headlineSmall: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w600,
        ),
        titleLarge: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        titleMedium: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        titleSmall: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        bodyLarge: const TextStyle(fontSize: 16),
        bodyMedium: const TextStyle(fontSize: 14),
        bodySmall: const TextStyle(fontSize: 13, color: AppColors.muted),
        labelLarge: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
      )
      .apply(
        fontFamily: _font,
        bodyColor: AppColors.ink,
        displayColor: AppColors.ink,
      );

  final round16 = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(16),
  );
  OutlineInputBorder field(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: c, width: w),
  );

  return base.copyWith(
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.bg,
      foregroundColor: AppColors.ink,
      iconTheme: const IconThemeData(color: AppColors.sageDark),
      actionsIconTheme: const IconThemeData(color: AppColors.sageDark),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(fontSize: 22),
    ),
    cardTheme: CardThemeData(
      color: AppColors.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: AppColors.sage,
      contentPadding: EdgeInsets.symmetric(horizontal: 20),
      subtitleTextStyle: TextStyle(
        fontFamily: _font,
        fontSize: 13,
        color: AppColors.muted,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: _pill,
        textStyle: text.labelLarge,
        padding: const EdgeInsets.symmetric(horizontal: 24),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: _pill,
        foregroundColor: AppColors.ink,
        backgroundColor: AppColors.card,
        side: const BorderSide(color: AppColors.line),
        textStyle: text.labelLarge,
        padding: const EdgeInsets.symmetric(horizontal: 24),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.sageDark,
        minimumSize: const Size(48, 44),
        shape: _pill,
        textStyle: text.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: AppColors.sageDark),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors.sage,
      foregroundColor: Colors.white,
      elevation: 2,
      focusElevation: 2,
      hoverElevation: 3,
      highlightElevation: 3,
      shape: _pill,
      extendedTextStyle: text.labelLarge,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: field(AppColors.line),
      enabledBorder: field(AppColors.line),
      focusedBorder: field(AppColors.sage, 1.6),
      errorBorder: field(AppColors.error),
      focusedErrorBorder: field(AppColors.error, 1.6),
      labelStyle: const TextStyle(color: AppColors.muted),
      floatingLabelStyle: const TextStyle(color: AppColors.sageDark),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: Colors.white,
      unselectedLabelColor: AppColors.ink,
      labelStyle: text.titleSmall,
      unselectedLabelStyle: text.titleSmall?.copyWith(
        fontWeight: FontWeight.w400,
      ),
      indicatorSize: TabBarIndicatorSize.tab,
      indicator: const ShapeDecoration(color: AppColors.sage, shape: _pill),
      dividerHeight: 0,
      splashBorderRadius: BorderRadius.circular(999),
      labelPadding: const EdgeInsets.symmetric(horizontal: 18),
      overlayColor: WidgetStateProperty.all(Colors.transparent),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.card,
      selectedColor: AppColors.sage,
      secondarySelectedColor: AppColors.sage,
      checkmarkColor: Colors.white,
      side: const BorderSide(color: AppColors.line),
      shape: _pill,
      labelStyle: text.bodyMedium,
      secondaryLabelStyle: text.bodyMedium?.copyWith(color: Colors.white),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStateProperty.all(_pill),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.sage
              : AppColors.card,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) =>
              s.contains(WidgetState.selected) ? Colors.white : AppColors.ink,
        ),
        side: WidgetStateProperty.all(const BorderSide(color: AppColors.line)),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.card,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: AppColors.navInactive,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white),
      shape: round16,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.card,
      surfaceTintColor: Colors.transparent,
      shape: round16,
      textStyle: text.bodyMedium,
    ),
    dividerTheme: const DividerThemeData(color: AppColors.line, space: 1),
    datePickerTheme: const DatePickerThemeData(
      backgroundColor: AppColors.bg,
      surfaceTintColor: Colors.transparent,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) {
        final on = s.contains(WidgetState.selected);
        final c = on ? AppColors.sage : AppColors.switchOff;
        return s.contains(WidgetState.disabled) ? c.withValues(alpha: 0.45) : c;
      }),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    badgeTheme: const BadgeThemeData(backgroundColor: Color(0xFFE5484D)),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.sage,
    ),
  );
}
