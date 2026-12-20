import 'package:flutter_test/flutter_test.dart';
import 'package:gastegi/app/state/budget_row.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/features/categories/domain/entities/category.dart';

void main() {
  BudgetRow row({bool alert = false, bool over = false}) => BudgetRow(
    // Roja, como la Comida de la siembra.
    category: const Category(
      id: 'c',
      name: 'Comida',
      colorValue: 0xFFCD3D3E,
      iconKey: 'forkKnife',
      budget: 100,
    ),
    spent: 0,
    ratio: 0,
    alert: alert,
    over: over,
  );

  test('ámbar al acercarse, rojo al pasarse', () {
    expect(row(alert: true).barColor, AppColors.warning);
    expect(row(alert: true, over: true).barColor, AppColors.danger);
  });

  test('una categoría roja dentro de presupuesto no parece excedida', () {
    expect(row().alertColor, isNull);
    expect(row().barColor, AppColors.neutral400);
  });
}
