import 'package:flutter_test/flutter_test.dart';
import 'package:gastegi/app/state/budget_row.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/features/budgets/domain/budget_rules.dart';
import 'package:gastegi/features/categories/domain/entities/category.dart';

void main() {
  BudgetRow row(double ratio) => BudgetRow(
    // Roja, como la Comida de la siembra.
    category: const Category(
      id: 'c',
      name: 'Comida',
      colorValue: 0xFFCD3D3E,
      iconKey: 'forkKnife',
      budget: 100,
    ),
    spent: ratio * 100,
    ratio: ratio,
    alert: ratio >= budgetAlertThreshold,
    over: ratio >= 1,
  );

  test('ámbar al acercarse, rojo al pasarse', () {
    expect(row(0.9).barColor, AppColors.warning);
    expect(row(1).barColor, AppColors.danger);
  });

  test('una categoría roja dentro de presupuesto no parece excedida', () {
    expect(row(0.89).alertColor, isNull);
    expect(row(0.89).barColor, AppColors.neutral400);
  });
}
