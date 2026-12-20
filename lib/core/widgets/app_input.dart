import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/app/theme/app_spacing.dart';
import 'package:gastegi/app/theme/app_typography.dart';
import 'package:gastegi/core/utils/screen.dart';
import 'package:gastegi/core/utils/text_measure.dart';

/// Campo de texto estilo .input del diseño.
class AppInput extends StatelessWidget {
  const AppInput({
    super.key,
    required this.hint,
    required this.onChanged,
    this.label,
    this.keyboardType,
    this.initialValue,
    this.inputFormatters,
    this.prefixText,
    this.suffixText,
  });

  final String hint;

  /// Nombre para lectores de pantalla, cuando el rótulo va aparte y [hint] es
  /// un ejemplo: «Efectivo» no dice que el campo sea el nombre.
  final String? label;
  final ValueChanged<String> onChanged;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;

  /// Adorno fijo a los lados del texto, para lo que no se edita: el símbolo de
  /// la moneda, que cae a un lado o a otro según el idioma.
  final String? prefixText;
  final String? suffixText;

  /// Valor de partida al editar. Usa `TextFormField`, que gestiona su propio
  /// controlador; para que se repueble al cambiar de registro, el llamante debe
  /// pasar una `key` que dependa del registro editado.
  final String? initialValue;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: AppFontSize.body, color: AppColors.text);
    // El alto se consigue con relleno y no con un mínimo: el recuadro se dibuja
    // del tamaño del texto, y un mínimo solo dejaría un hueco vacío debajo.
    final line = textHeight(
      hint,
      style: DefaultTextStyle.of(context).style.merge(style),
      scaler: MediaQuery.textScalerOf(context),
      direction: Directionality.of(context),
    );
    final padding = math.max(9.r, (kMinTouchTarget - line) / 2);
    return Semantics(
      label: label,
      child: TextFormField(
        initialValue: initialValue,
        onChanged: onChanged,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        cursorColor: AppColors.accent,
        style: style,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            fontSize: AppFontSize.body,
            color: AppColors.neutral500,
          ),
          prefixText: prefixText,
          suffixText: suffixText,
          prefixStyle: TextStyle(
            fontSize: AppFontSize.body,
            color: AppColors.text,
          ),
          suffixStyle: TextStyle(
            fontSize: AppFontSize.body,
            color: AppColors.text,
          ),
          isDense: true,
          filled: true,
          fillColor: AppColors.surface,
          contentPadding: EdgeInsets.symmetric(
            horizontal: 10.r,
            vertical: padding,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            borderSide: const BorderSide(color: AppColors.divider),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            borderSide: const BorderSide(color: AppColors.accent),
          ),
        ),
      ),
    );
  }
}
