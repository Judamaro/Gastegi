/// Traducción de lo que guarda el dominio —un ARGB, una clave de icono— a los
/// tipos de Flutter que pintan las pantallas.
///
/// Vive en `app/theme/` y no en la presentación de `categories` porque el mapeo
/// "clave guardada → glifo y paleta" es una decisión del sistema de diseño, y
/// lo necesitan varias funcionalidades: si viviera dentro de una de ellas, las
/// demás tendrían que importar el `presentation/` de una feature ajena. `app/`
/// está por encima de `features/`, así que esta dependencia baja y no cicla:
/// las entidades no importan nada.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/app/theme/app_icons.dart';
import 'package:gastegi/features/accounts/domain/entities/account.dart';
import 'package:gastegi/features/categories/domain/entities/category.dart';

/// [color] con la luminosidad justa para distinguirse del fondo: 3:1, lo que
/// WCAG pide a iconos y gráficas.
///
/// Se mide contra `neutral900`, el más claro de los fondos sobre los que se
/// pinta una categoría; los demás contrastan más. Sube la luminosidad y no
/// mezcla con blanco, que apagaría el tono que distingue unas de otras.
///
/// Se corrige al pintar y no en la paleta: el color elegido ya está guardado en
/// la base de datos de cada usuario, y así también vale para los de antes.
Color legibleCategoryColor(Color color) {
  final background = AppColors.neutral900.computeLuminance() + 0.05;
  var hsl = HSLColor.fromColor(color);
  var result = color;
  while ((result.computeLuminance() + 0.05) / background < 3 &&
      hsl.lightness < 1) {
    hsl = hsl.withLightness(math.min(1, hsl.lightness + 0.01));
    result = hsl.toColor();
  }
  return result;
}

extension CategoryVisuals on Category {
  /// Para pintar. El que se guarda y se compara es [colorValue].
  Color get color => legibleCategoryColor(Color(colorValue));

  IconData get icon => AppIcons.resolve(iconKey);
}

extension AccountVisuals on Account {
  IconData get icon => AppIcons.resolve(iconKey);
}
