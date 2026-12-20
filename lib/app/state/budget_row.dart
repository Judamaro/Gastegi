import 'package:flutter/widgets.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/features/budgets/domain/budget_rules.dart';
import 'package:gastegi/features/categories/domain/entities/category.dart';

/// El color de aviso de un presupuesto gastado en [ratio], o `null` si va bien.
Color? budgetAlertColor(double ratio) => ratio >= 1
    ? AppColors.danger
    : ratio >= budgetAlertThreshold
    ? AppColors.warning
    : null;

/// Fila derivada de la pantalla de presupuestos: cuánto lleva gastado una
/// categoría respecto de lo que tenía asignado.
class BudgetRow {
  const BudgetRow({
    required this.category,
    required this.spent,
    required this.ratio,
    required this.alert,
    required this.over,
  });

  final Category category;
  final double spent;

  /// Gastado sobre presupuestado. 0 si la categoría no tiene presupuesto.
  final double ratio;

  /// Se ha superado el umbral de aviso.
  final bool alert;

  /// Se ha pasado del presupuesto.
  final bool over;

  /// Ámbar cerca del límite, rojo al pasarlo y `null` si no hay nada que avisar.
  Color? get alertColor => budgetAlertColor(ratio);

  /// Neutra mientras todo va bien, y no del color de la categoría: las hay
  /// rojas y amarillas, y su barra se leería como un aviso. De qué categoría es
  /// ya lo dice el punto junto al nombre.
  Color get barColor => alertColor ?? AppColors.neutral400;
}
