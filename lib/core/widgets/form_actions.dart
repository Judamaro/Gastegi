import 'package:flutter/material.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/core/utils/l10n_context.dart';
import 'package:gastegi/core/widgets/primary_button.dart';
import 'package:gastegi/core/widgets/secondary_button.dart';

/// Los botones al pie de un formulario en línea.
class FormActions extends StatelessWidget {
  const FormActions({
    super.key,
    required this.onCancel,
    required this.onSave,
    this.onDelete,
  });

  final VoidCallback onCancel;
  final VoidCallback onSave;

  /// Nulo al dar de alta: todavía no hay nada que eliminar.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final onDelete = this.onDelete;
    return OverflowBar(
      // «Eliminar» en el extremo opuesto a «Guardar». Y si no caben en una
      // línea, debajo: lo que se viene a hacer es guardar.
      alignment: onDelete == null
          ? MainAxisAlignment.end
          : MainAxisAlignment.spaceBetween,
      overflowAlignment: OverflowBarAlignment.end,
      overflowDirection: VerticalDirection.up,
      spacing: 8.r,
      overflowSpacing: 8.r,
      children: [
        if (onDelete != null)
          SecondaryButton(
            label: l10n.commonDelete,
            color: AppColors.danger,
            onTap: onDelete,
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8.r,
          children: [
            SecondaryButton(label: l10n.commonCancel, onTap: onCancel),
            // Ancho mínimo y no fijo: el botón conserva su presencia y crece
            // con la etiqueta cuando el tamaño de letra del sistema la alarga.
            ConstrainedBox(
              constraints: BoxConstraints(minWidth: 110.r),
              child: PrimaryButton(label: l10n.commonSave, onTap: onSave),
            ),
          ],
        ),
      ],
    );
  }
}
