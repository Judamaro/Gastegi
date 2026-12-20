import 'package:flutter/material.dart';
import 'package:gastegi/core/utils/screen.dart';

/// Hace que [child] se pueda tocar en al menos 48 dp de lado sin dibujarlo más
/// grande: lo que falta es margen que también responde.
///
/// El margen ocupa sitio. Dejarlo salir por fuera haría que dos controles
/// vecinos se disputaran el mismo toque.
class TapTarget extends StatelessWidget {
  const TapTarget({
    super.key,
    required this.onTap,
    required this.child,
    this.label,
    this.selected,
    this.borderRadius,
    this.alignment = Alignment.center,
  });

  final VoidCallback onTap;
  final Widget child;

  /// Nombre para lectores de pantalla, si [child] no lleva texto propio.
  final String? label;

  /// Si es una opción entre varias, si es la elegida. Nulo si no lo es.
  final bool? selected;
  final BorderRadius? borderRadius;

  /// Dónde cae [child] dentro del margen.
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: borderRadius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: kMinTouchTarget,
            minHeight: kMinTouchTarget,
          ),
          child: Align(
            alignment: alignment,
            widthFactor: 1,
            heightFactor: 1,
            child: child,
          ),
        ),
      ),
    );
  }
}
