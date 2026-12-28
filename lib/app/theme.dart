import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'palette.dart';

ThemeData buildTheme(Palette palette, Brightness brightness) {
  final accent = palette.lilac;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: accent.fill,
        brightness: brightness,
      ).copyWith(
        primary: accent.fill,
        onPrimary: accent.ink,
        surface: palette.canvas,
        onSurface: palette.ink,
        onSurfaceVariant: palette.inkSoft,
        outline: palette.line,
        error: palette.rose.text,
      );

  TextStyle title(double size, FontWeight weight, double height) => TextStyle(
    fontFamily: 'Gabarito',
    fontFamilyFallback: const ['Vazirmatn'],
    fontSize: size,
    fontWeight: weight,
    height: height,
    letterSpacing: size > 30 ? -.6 : 0,
    color: palette.ink,
  );

  TextStyle body(double size, FontWeight weight, double height, Color color) =>
      TextStyle(
        fontFamily: 'Figtree',
        fontFamilyFallback: const ['Vazirmatn'],
        letterSpacing: 0,
        fontSize: size,
        fontWeight: weight,
        height: height,
        color: color,
      );

  final textTheme = TextTheme(
    displayLarge: title(116, FontWeight.w800, .9),
    displaySmall: title(38, FontWeight.w800, 1.04),
    headlineMedium: title(26, FontWeight.w800, 1.1),
    titleLarge: title(21, FontWeight.w700, 1.2),
    titleMedium: title(17.5, FontWeight.w600, 1.25),
    bodyLarge: body(16, FontWeight.w500, 1.45, palette.ink),
    bodyMedium: body(15, FontWeight.w500, 1.45, palette.inkSoft),
    bodySmall: body(13.5, FontWeight.w500, 1.4, palette.inkSoft),
    labelLarge: title(17.5, FontWeight.w700, 1.2),
    labelMedium: body(13.5, FontWeight.w700, 1.2, palette.ink),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.canvas,
    fontFamily: 'Figtree',
    textTheme: textTheme,
    extensions: [palette],
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: palette.ink,
      titleTextStyle: textTheme.headlineMedium,
      systemOverlayStyle: overlayStyle(brightness),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: palette.ink,
      contentTextStyle: textTheme.bodyMedium!.copyWith(color: palette.canvas),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? accent.ink
            : palette.inkSoft,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? accent.fill
            : palette.raised,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.surface,
      hintStyle: textTheme.bodyMedium,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      border: _outline(palette.surface),
      enabledBorder: _outline(palette.surface),
      focusedBorder: _outline(accent.text, 2),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: accent.text,
      linearTrackColor: palette.raised,
    ),
    splashFactory: InkSparkle.splashFactory,
  );
}

/// System bar icons for a background of this [brightness]. The bottom bar can lie on
/// another one.
SystemUiOverlayStyle overlayStyle(
  Brightness brightness, {
  Brightness? navigation,
}) {
  Brightness against(Brightness background) =>
      background == Brightness.dark ? Brightness.light : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: against(brightness),
    statusBarBrightness: brightness,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: against(navigation ?? brightness),
    systemNavigationBarContrastEnforced: false,
  );
}

OutlineInputBorder _outline(Color color, [double width = 1]) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(22),
      borderSide: BorderSide(color: color, width: width),
    );
