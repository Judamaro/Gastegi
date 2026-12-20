import 'package:flutter/material.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/app/theme/app_spacing.dart';
import 'package:gastegi/app/theme/app_typography.dart';

/// Botón .btn-secondary: borde divisor, texto normal.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.color,
    this.minHeight = 0,
  });

  final String label;
  final VoidCallback onTap;

  /// Color del texto y del borde. Nulo, los de siempre.
  final Color? color;

  /// Alto mínimo en dp reales, sin escalar. Ver `kMinTouchTarget`.
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        padding: EdgeInsets.symmetric(horizontal: 12.r, vertical: 8.r),
        decoration: BoxDecoration(
          border: Border.all(color: color ?? AppColors.divider),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        // Centra cuando `minHeight` sobra, sin ensanchar el botón.
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            label,
            style: TextStyle(
              fontSize: AppFontSize.body,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}
