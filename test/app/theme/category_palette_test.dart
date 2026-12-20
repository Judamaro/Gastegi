import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/app/theme/entity_visuals.dart';
import 'package:gastegi/core/storage/seed.dart';

/// La paleta de categorías es un catálogo de valores sueltos: nada de lo que
/// hay aquí falla al compilar si se rompe, y el síntoma —un formulario que abre
/// sin ninguna muestra marcada— es de los que se ven tarde.
void main() {
  final palette = AppColors.categoryPalette.map((c) => c.toARGB32()).toList();

  test('la paleta son doce colores distintos', () {
    expect(palette, hasLength(12));
    // Un repetido marcaría dos muestras a la vez: `_ColorOption` decide cuál
    // está activa comparando ARGB, no posiciones.
    expect(palette.toSet(), hasLength(palette.length));
  });

  test('el color de partida de una categoría nueva está en la paleta', () {
    expect(palette, contains(AppColors.defaultCategoryColorValue));
  });

  test('los colores de la siembra están en la paleta', () {
    // Si no, editar una categoría recién sembrada abriría el selector sin nada
    // elegido, y el primer toque cambiaría el color sin que se pidiera.
    for (final (name, color, _, _) in initialCategories) {
      expect(palette, contains(color), reason: name);
    }
  });

  test('las seis de la siembra no repiten color', () {
    final colors = initialCategories.map((c) => c.$2).toSet();
    expect(colors, hasLength(initialCategories.length));
  });

  test('pintados, todos se distinguen del fondo y entre sí', () {
    final painted = AppColors.categoryPalette.map(legibleCategoryColor);
    for (final color in painted) {
      for (final background in [
        AppColors.bg,
        AppColors.surface,
        AppColors.neutral900,
      ]) {
        final ratio =
            (color.computeLuminance() + 0.05) /
            (background.computeLuminance() + 0.05);
        expect(ratio, greaterThanOrEqualTo(3), reason: '$color');
      }
    }
    // Aclarar no puede juntar dos que el usuario eligió distintos.
    expect(painted.map((c) => c.toARGB32()).toSet(), hasLength(palette.length));
  });

  test('un color que ya se distingue no se toca', () {
    const ocio = Color(0xFF42D8D8);
    expect(legibleCategoryColor(ocio), ocio);
  });
}
