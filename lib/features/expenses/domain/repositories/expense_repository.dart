import 'package:gastegi/features/expenses/domain/entities/expense.dart';

/// Lo que el dominio necesita saber de los gastos.
abstract interface class ExpenseRepository {
  /// Gastos desde [from] (incluido), del más reciente al más antiguo.
  Future<List<Expense>> since(DateTime from);

  /// Los gastos del mes de [month], en el mismo orden que [since].
  Future<List<Expense>> inMonth(DateTime month);

  /// Suma de lo gastado entre los dos días, ambos incluidos.
  Future<double> totalBetween(DateTime from, DateTime to);

  /// El día del gasto más antiguo, o `null` si no hay ninguno.
  Future<DateTime?> firstDate();

  /// La cuenta del último gasto registrado, entre las que siguen en uso.
  Future<String?> lastAccountId();

  /// Cuántos gastos hay en total. Distingue "todavía no has registrado nada"
  /// de "no hay nada en el periodo que estás mirando".
  Future<int> count();

  /// Gasto por mes y categoría desde [from]: `YYYY-MM` → id de la categoría →
  /// importe.
  ///
  /// Desglosado y no en total porque las barras de Inicio se componen con el
  /// color de cada categoría; el total del mes es la suma de su mapa.
  Future<Map<String, Map<String, double>>> monthlyTotalsByCategory({
    required DateTime from,
  });

  /// Crea el gasto y devuelve su id. El saldo de la cuenta queda recalculado.
  Future<String> create({
    required DateTime date,
    required String description,
    required String categoryId,
    required String? accountId,
    required double amount,
  });

  /// Reescribe el gasto [id]. Los saldos de la cuenta de antes y de la de ahora
  /// quedan recalculados.
  Future<void> update(
    String id, {
    required DateTime date,
    required String description,
    required String categoryId,
    required String? accountId,
    required double amount,
  });

  /// Deshace [softDelete]: el gasto vuelve tal como estaba, con su mismo id.
  Future<void> restore(String id);

  /// Borrado lógico; el saldo de la cuenta queda recalculado.
  Future<void> softDelete(String id);
}
