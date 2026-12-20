import 'package:flutter/material.dart';
import 'package:gastegi/app/theme/app_colors.dart';

/// `ThemeData` de la aplicación, construido a partir de los tokens de Nocturne.
abstract final class AppTheme {
  /// Tema oscuro (el único que tiene la app).
  ///
  /// Se construye una sola vez: el `builder` de `ScreenUtilPlusInit` lo pide en
  /// **cada cambio de métricas**, y montar un `ThemeData` en cada rotación es
  /// trabajo tirado. No lleva ninguna medida en `.r` ni en `.sp`, así que
  /// guardarlo no congela la escala de la pantalla.
  static final ThemeData dark = _build();

  static ThemeData _build() {
    final base = ThemeData(
      brightness: Brightness.dark,
      // Va empaquetada en `assets/fonts/`: la app no sale a la red.
      fontFamily: 'Inter',
      scaffoldBackgroundColor: AppColors.bg,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.accent,
        surface: AppColors.surface,
        onSurface: AppColors.text,
      ),
      splashFactory: NoSplash.splashFactory,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.text,
        displayColor: AppColors.text,
      ),
    );
  }
}
