import 'package:flutter/material.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/app/theme/app_spacing.dart';

/// Lo que se está editando y su formulario, dentro de un solo recuadro con el
/// borde en acento.
///
/// Comparten caja a propósito: pegados y con el mismo contorno se leen como una
/// cosa —«esta es la que estás tocando»—, y no como una tarjeta cualquiera con
/// un panel suelto debajo. Por eso las dos piezas se pintan sin recuadro
/// propio; el de fuera es el único.
class EditingGroup extends StatelessWidget {
  const EditingGroup({super.key, required this.card, required this.form});

  final Widget card;
  final Widget form;

  @override
  Widget build(BuildContext context) {
    return Container(
      // El destello del `InkWell` de la tarjeta se sale del borde redondeado si
      // no se recorta aquí.
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.accent400, width: 1.5.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          card,
          Divider(height: 1.r, thickness: 1.r, color: AppColors.divider),
          form,
        ],
      ),
    );
  }
}
