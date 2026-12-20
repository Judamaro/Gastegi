import 'dart:math' as math;

import 'package:flutter/foundation.dart' hide Category;
import 'package:gastegi/app/state/budget_row.dart';
import 'package:gastegi/core/utils/date_utils.dart';
import 'package:gastegi/features/accounts/domain/entities/account.dart';
import 'package:gastegi/features/budgets/domain/budget_rules.dart';
import 'package:gastegi/features/categories/domain/entities/category.dart';
import 'package:gastegi/features/expenses/domain/entities/expense.dart';

/// Foto inmutable de los datos de la app.
///
/// Los datos viven en SQLite; esto es una copia del mes en curso que se
/// reemplaza **entera** tras cada escritura. Que sea inmutable es lo que
/// permite que los providers derivados comparen y solo repinten lo que de
/// verdad ha cambiado.
///
/// Todos los cálculos derivados son funciones puras de esta foto, así que no
/// pueden quedarse desfasados respecto de ella.
@immutable
class AppData {
  AppData({
    required this.categories,
    required this.accounts,
    required this.archivedAccounts,
    required this.window,
    required this.monthlySums,
    required this.prevTotal,
    required this.expenseCount,
    required this.firstExpenseDate,
    required this.lastAccountId,
    required this.today,
    required this.monthAnchor,
  });

  /// Estado antes de la primera carga.
  AppData.empty(DateTime now)
    : categories = const [],
      accounts = const [],
      archivedAccounts = const [],
      window = const [],
      monthlySums = const {},
      prevTotal = 0,
      expenseCount = 0,
      firstExpenseDate = null,
      lastAccountId = null,
      today = dateOnly(now),
      monthAnchor = monthStart(now);

  /// Cuántos meses hacia atrás cubre la gráfica de barras.
  static const int monthsBack = 5;

  /// Días previos al mes que se cargan, para que "últimos 7/15 días" siga
  /// funcionando durante los primeros días de mes.
  static const int windowPadDays = 14;

  final List<Category> categories;

  /// Las cuentas en uso. Las archivadas van aparte, en [archivedAccounts]: no
  /// suman en [patrimonio] ni se pueden elegir en ningún formulario.
  final List<Account> accounts;
  final List<Account> archivedAccounts;

  /// Gastos del mes en curso más [windowPadDays] días previos. El historial
  /// necesita la ventana entera: sus rangos por días alcanzan el mes anterior
  /// a principios de mes.
  final List<Expense> window;

  /// Gasto por mes y categoría, indexado por `YYYY-MM` e **id** de categoría.
  ///
  /// Desglosado y no en total porque las barras de Inicio se componen con el
  /// color de cada categoría. El total de un mes es la suma de su mapa, y de
  /// ahí sale [monthTotals].
  final Map<String, Map<String, double>> monthlySums;

  /// Lo gastado el mes anterior hasta [prevThrough], para la comparación de
  /// Inicio.
  ///
  /// No el mes entero: a día 12, doce días contra treinta y uno salen siempre a
  /// la baja, y la app felicitaba a quien iba gastando de más.
  final double prevTotal;

  /// Gastos registrados en total, en cualquier fecha.
  final int expenseCount;

  /// El día del gasto más antiguo: hasta ahí se puede retroceder en Historial.
  final DateTime? firstExpenseDate;

  /// La cuenta del último gasto registrado, si sigue en [accounts]. Es la que
  /// propone «Nuevo gasto».
  final String? lastAccountId;

  final DateTime today;

  /// Primer día del mes en curso.
  final DateTime monthAnchor;

  /// Los del mes en curso: base de casi todos los derivados. Se calcula una
  /// vez por foto y no en cada lectura.
  late final List<Expense> expenses = window
      .where((e) => sameMonth(e.date, monthAnchor))
      .toList();

  // ── El mes ─────────────────────────────────────────────────────────────

  int get daysInCurrentMonth => daysInMonth(monthAnchor);

  /// Primer día del mes anterior.
  DateTime get prevMonthAnchor => addMonths(monthAnchor, -1);

  /// Último día del mes anterior que entra en [prevTotal].
  DateTime get prevThrough => sameDayPrevMonth(today);

  // ── Totales del mes ────────────────────────────────────────────────────

  /// Si el usuario no ha registrado nunca nada, en cualquier fecha.
  bool get hasNoExpensesAtAll => expenseCount == 0;

  late final double total = expenses.fold(0, (a, e) => a + e.val);

  /// Gasto del mes por categoría, indexado por **id**.
  ///
  /// Por id y no por nombre: el nombre lo escribe el usuario y puede cambiar
  /// bajo los pies de cualquier cosa que lo guarde. El nombre para pintar sale
  /// de la propia [Category], que se busca con ese id.
  late final Map<String, double> catTotals = () {
    final totals = {for (final c in categories) c.id: 0.0};
    for (final e in expenses) {
      totals[e.categoryId] = (totals[e.categoryId] ?? 0) + e.val;
    }
    return totals;
  }();

  /// Gasto por día del mes y categoría (índice 0 = día 1), indexado por **id**
  /// y en el orden de [categories].
  ///
  /// Una sola pasada acumulando: recorrer los gastos una vez por día sería
  /// O(días × gastos) para un resultado que sale en O(gastos).
  ///
  /// Aquí no hay una versión sin desglosar porque nadie la pinta: la tendencia
  /// de Inicio apila una banda por categoría, y el total de un día es la suma
  /// de su columna.
  late final Map<String, List<double>> dailyCatTotals = () {
    final totals = {
      for (final c in categories) c.id: List.filled(daysInCurrentMonth, 0.0),
    };
    for (final e in expenses) {
      (totals[e.categoryId] ??= List.filled(
        daysInCurrentMonth,
        0.0,
      ))[e.day - 1] += e.val;
    }
    return totals;
  }();

  /// El día del mes en que más se ha gastado y cuánto.
  (DateTime, double) get topDay {
    var day = 0;
    var top = 0.0;
    for (var i = 0; i < daysInCurrentMonth; i++) {
      final amount = dailyCatTotals.values.fold(0.0, (a, d) => a + d[i]);
      if (amount > top) (day, top) = (i, amount);
    }
    return (DateTime(monthAnchor.year, monthAnchor.month, day + 1), top);
  }

  /// Barras de los últimos 6 meses, desglosadas por categoría; el mes en curso
  /// usa el desglose en vivo.
  ///
  /// Devuelve el mes y el id de cada categoría, no etiquetas ni colores: poner
  /// aquí cualquiera de las dos cosas obligaría a este archivo a conocer el
  /// idioma del usuario o a importar Flutter.
  late final List<(DateTime, Map<String, double>)> monthCatTotals = [
    for (var i = monthsBack; i > 0; i--)
      () {
        final m = addMonths(monthAnchor, -i);
        return (m, monthlySums[monthKey(m)] ?? const <String, double>{});
      }(),
    (monthAnchor, catTotals),
  ];

  /// El total de cada uno de esos meses.
  late final List<(DateTime, double)> monthTotals = [
    for (final (m, cats) in monthCatTotals) (m, _sum(cats)),
  ];

  static double _sum(Map<String, double>? amounts) =>
      amounts == null ? 0 : amounts.values.fold(0.0, (a, v) => a + v);

  /// Variación respecto de los mismos días del mes anterior, en tanto por uno y **con signo**.
  ///
  /// Un número y no una etiqueta: escribir aquí `+12,5%` es texto para el
  /// usuario fuera de `lib/l10n/`, y además con la coma española clavada. Lo
  /// formatea la página con el patrón del idioma activo.
  ///
  /// 0 cuando no hay mes anterior, por lo mismo que [_cmpFrac]: las divisiones
  /// van defendidas. Quien pinta ya lo filtra con [canCompare], que es lo que
  /// decide si la comparación se enseña siquiera.
  double get deltaFraction =>
      prevTotal <= 0 ? 0 : (total - prevTotal) / prevTotal;

  bool get canCompare => prevTotal > 0;

  double get cmpNowFrac => _cmpFrac(total);
  double get cmpPrevFrac => _cmpFrac(prevTotal);

  double _cmpFrac(double value) {
    final denominator = math.max(total, prevTotal);
    return denominator <= 0 ? 0 : value / denominator;
  }

  // ── Búsquedas ──────────────────────────────────────────────────────────

  /// La categoría con ese id, o `null` si ya no existe: puede haberse borrado
  /// mientras alguien seguía apuntando a ella.
  Category? categoryById(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  // ── Cuentas ────────────────────────────────────────────────────────────

  late final double patrimonio = accounts.fold(0, (a, c) => a + c.balance);

  bool get canTransfer => accounts.length > 1;

  // ── Presupuestos ───────────────────────────────────────────────────────

  late final double totalBudget = categories.fold(0, (a, c) => a + c.budget);

  /// Lo gastado en las categorías que tienen presupuesto.
  ///
  /// No [total]: lo que se gasta donde no hay presupuesto no consume ninguno, y
  /// contarlo daría por agotado el de las demás.
  late final double budgetedSpent = budgetRows
      .where((r) => r.category.budget > 0)
      .fold(0, (a, r) => a + r.spent);

  double get budgetedRatio => totalBudget > 0 ? budgetedSpent / totalBudget : 0;

  /// Los presupuestos que avisan, del más gastado al menos.
  late final List<BudgetRow> budgetAlerts =
      budgetRows.where((r) => r.alert).toList()
        ..sort((a, b) => b.ratio.compareTo(a.ratio));

  late final List<BudgetRow> budgetRows = [
    for (final c in categories)
      () {
        final spent = catTotals[c.id] ?? 0;
        final r = c.budget > 0 ? spent / c.budget : 0.0;
        return BudgetRow(
          category: c,
          spent: spent,
          ratio: r,
          alert: c.budget > 0 && r >= budgetAlertThreshold,
          over: c.budget > 0 && r >= 1,
        );
      }(),
  ];
}
