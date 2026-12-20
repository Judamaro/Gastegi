import 'package:flutter/material.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/app/theme/app_spacing.dart';
import 'package:gastegi/core/widgets/tap_target.dart';

/// Botón de icono de 36×36 a la vista y 48 al toque.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.alignment = Alignment.centerRight,
  });

  final IconData icon;

  /// Qué hace. No se ve, pero es obligatorio: sin él un lector de pantalla solo
  /// dice «botón».
  final String label;
  final VoidCallback onTap;

  /// Hacia qué lado se pega el recuadro dentro de la zona de toque: al borde de
  /// la página en el que esté, para no romper su margen.
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: TapTarget(
        onTap: onTap,
        label: label,
        alignment: alignment,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          width: 36.r,
          height: 36.r,
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.divider),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Icon(icon, size: 16.r, color: AppColors.text),
        ),
      ),
    );
  }
}
