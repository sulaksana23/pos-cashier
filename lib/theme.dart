import 'package:material_ui/material_ui.dart';

/// Colors of the POS web app, so both read as one product.
abstract final class PosColors {
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF52617A);
  static const line = Color(0xFFDDE4EC);
  static const paper = Color(0xFFF3F7FA);
  static const teal = Color(0xFF0E7490);
  static const deep = Color(0xFF134E60);
  static const foam = Color(0xFFC5E3EB);
  static const mist = Color(0xFFD9F1F7);
  static const amber = Color(0xFF92500A);
  static const amberMist = Color(0xFFFDEFD3);
  static const rose = Color(0xFFBE123C);
}

/// Instrument Sans is a variable font, so the weight has to be set on its axis too.
TextStyle type(double size, int weight, {double? height, Color? color}) =>
    TextStyle(
      fontFamily: 'InstrumentSans',
      fontSize: size,
      height: height,
      color: color,
      letterSpacing: size >= 22 ? -0.4 : 0,
      fontWeight: FontWeight.values[weight ~/ 100 - 1],
      fontVariations: [FontVariation('wght', weight.toDouble())],
      // Digits of equal width, so amounts line up.
      fontFeatures: const [FontFeature.tabularFigures()],
    );

final posTheme = _build();

Color _tabColor(Set<WidgetState> states) =>
    states.contains(WidgetState.selected) ? PosColors.deep : PosColors.muted;

ThemeData _build() {
  final colors = ColorScheme.fromSeed(seedColor: PosColors.teal).copyWith(
    primary: PosColors.teal,
    onPrimary: Colors.white,
    primaryContainer: PosColors.mist,
    onPrimaryContainer: PosColors.deep,
    secondaryContainer: PosColors.mist,
    onSecondaryContainer: PosColors.deep,
    surface: Colors.white,
    onSurface: PosColors.ink,
    onSurfaceVariant: PosColors.muted,
    outline: const Color(0xFF8593A6),
    outlineVariant: PosColors.line,
    error: PosColors.rose,
  );
  final text = TextTheme(
    displaySmall: type(28, 600, height: 1.1),
    headlineMedium: type(22, 600, height: 1.2),
    titleLarge: type(17, 600, height: 1.3),
    titleMedium: type(15, 600, height: 1.35),
    titleSmall: type(13, 600, height: 1.35),
    bodyLarge: type(14, 400, height: 1.4),
    bodyMedium: type(14, 400, height: 1.4),
    bodySmall: type(12, 400, height: 1.35, color: PosColors.muted),
    labelLarge: type(14, 600),
    labelMedium: type(12, 500),
    labelSmall: type(12, 500),
  );
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(14),
  );
  OutlineInputBorder field(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );

  return ThemeData(
    colorScheme: colors,
    fontFamily: 'InstrumentSans',
    iconTheme: const IconThemeData(size: 22),
    textTheme: text,
    scaffoldBackgroundColor: PosColors.paper,
    dividerTheme: const DividerThemeData(color: PosColors.line, thickness: 1),
    appBarTheme: AppBarThemeData(
      backgroundColor: PosColors.deep,
      foregroundColor: Colors.white,
      scrolledUnderElevation: 0,
      titleTextStyle: type(17, 600, color: Colors.white),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: PosColors.mist,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(color: _tabColor(states)),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => type(
          12,
          states.contains(WidgetState.selected) ? 700 : 500,
          color: _tabColor(states),
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Colors.white,
      indicatorColor: PosColors.mist,
      selectedIconTheme: const IconThemeData(color: PosColors.deep),
      unselectedIconTheme: const IconThemeData(color: PosColors.muted),
      selectedLabelTextStyle: type(12, 700, color: PosColors.deep),
      unselectedLabelTextStyle: type(12, 500, color: PosColors.muted),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      isDense: true,
      fillColor: Colors.white,
      hintStyle: type(14, 400, color: PosColors.muted),
      labelStyle: type(14, 400, color: PosColors.muted),
      helperStyle: type(12, 400, color: PosColors.muted),
      helperMaxLines: 3,
      errorMaxLines: 3,
      border: field(const Color(0xFF8593A6)),
      enabledBorder: field(const Color(0xFFB7C3D0)),
      focusedBorder: field(PosColors.teal, 2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: buttonShape,
        textStyle: type(15, 600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: buttonShape,
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFFB7C3D0)),
        textStyle: type(15, 600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(textStyle: type(14, 600)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: PosColors.teal,
      showCheckmark: false,
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.selected)
              ? PosColors.teal
              : const Color(0xFFB7C3D0),
        ),
      ),
      labelStyle: type(13, 500).copyWith(
        color: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : PosColors.ink,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      shape: const StadiumBorder(),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      dragHandleColor: Color(0xFFB7C3D0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      textStyle: type(14, 500, color: PosColors.ink),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      titleTextStyle: type(17, 600, color: PosColors.ink),
      contentTextStyle: type(14, 400, height: 1.45, color: PosColors.ink),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: PosColors.ink,
      contentTextStyle: type(14, 500, color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
