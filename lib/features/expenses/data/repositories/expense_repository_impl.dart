import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastegi/core/storage/balances.dart';
import 'package:gastegi/core/storage/database_provider.dart';
import 'package:gastegi/core/utils/date_utils.dart';
import 'package:gastegi/features/expenses/data/models/expense_model.dart';
import 'package:gastegi/features/expenses/domain/entities/expense.dart';
import 'package:gastegi/features/expenses/domain/repositories/expense_repository.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

/// Lectura y escritura de gastos.
class ExpenseRepositoryImpl implements ExpenseRepository {
  const ExpenseRepositoryImpl(this._db);

  final Database _db;
  static const _uuid = Uuid();

  /// Gastos desde [from] (incluido), del más reciente al más antiguo.
  ///
  /// El `LEFT JOIN` sobre cuentas **no** filtra los tombstones a propósito: así
  /// el historial de un gasto sigue mostrando el nombre de su cuenta aunque el
  /// usuario la haya borrado después.
  @override
  Future<List<Expense>> since(DateTime from) =>
      _where('e.spent_on >= ?', [dayKey(from)]);

  @override
  Future<List<Expense>> inMonth(DateTime month) => _where(
    'e.spent_on >= ? AND e.spent_on < ?',
    [dayKey(monthStart(month)), dayKey(addMonths(month, 1))],
  );

  Future<List<Expense>> _where(String condition, List<Object> args) async {
    final rows = await _db.rawQuery('''
      SELECT e.*, c.name AS category_name, a.name AS account_name
      FROM expenses e
      JOIN categories c ON c.id = e.category_id
      LEFT JOIN accounts a ON a.id = e.account_id
      WHERE $condition AND e.deleted_at IS NULL
      ORDER BY e.spent_on DESC, e.created_at DESC
      ''', args);
    return rows.map(ExpenseModel.fromRow).toList();
  }

  @override
  Future<double> totalBetween(DateTime from, DateTime to) async {
    final rows = await _db.rawQuery(
      '''
      SELECT SUM(amount) AS total FROM expenses
      WHERE spent_on BETWEEN ? AND ? AND deleted_at IS NULL
      ''',
      [dayKey(from), dayKey(to)],
    );
    return (rows.single['total'] as num?)?.toDouble() ?? 0;
  }

  @override
  Future<DateTime?> firstDate() async {
    final rows = await _db.rawQuery(
      'SELECT MIN(spent_on) AS first FROM expenses WHERE deleted_at IS NULL',
    );
    final first = rows.single['first'] as String?;
    return first == null ? null : DateTime.parse(first);
  }

  /// Por fecha de registro y no por la del gasto: apuntar hoy uno de la semana
  /// pasada también dice qué cuenta se está usando.
  @override
  Future<String?> lastAccountId() async {
    final rows = await _db.rawQuery('''
      SELECT e.account_id
      FROM expenses e
      JOIN accounts a ON a.id = e.account_id
      WHERE e.deleted_at IS NULL AND a.deleted_at IS NULL AND a.archived = 0
      ORDER BY e.created_at DESC, e.rowid DESC
      LIMIT 1
      ''');
    return rows.isEmpty ? null : rows.single['account_id'] as String?;
  }

  /// Cuántos gastos hay en total. Distingue "todavía no has registrado nada"
  /// de "no hay nada en el periodo que estás mirando".
  @override
  Future<int> count() async =>
      Sqflite.firstIntValue(
        await _db.rawQuery(
          'SELECT COUNT(*) FROM expenses WHERE deleted_at IS NULL',
        ),
      ) ??
      0;

  /// Gasto por mes y categoría desde [from].
  ///
  /// Agrupa por `category_id` y no necesita el `JOIN` de [since]: quien pinta
  /// el desglose ya tiene las categorías cargadas, y el id no se mueve cuando
  /// el usuario renombra una.
  @override
  Future<Map<String, Map<String, double>>> monthlyTotalsByCategory({
    required DateTime from,
  }) async {
    final rows = await _db.rawQuery(
      '''
      SELECT substr(spent_on, 1, 7) AS ym, category_id, SUM(amount) AS total
      FROM expenses
      WHERE spent_on >= ? AND deleted_at IS NULL
      GROUP BY ym, category_id
      ''',
      [dayKey(from)],
    );
    final sums = <String, Map<String, double>>{};
    for (final r in rows) {
      sums.putIfAbsent(
        r['ym']! as String,
        () => <String, double>{},
      )[r['category_id']! as String] = (r['total'] as num?)?.toDouble() ?? 0;
    }
    return sums;
  }

  /// Inserta el gasto y recalcula saldos en una sola transacción: si algo
  /// falla, no queda un gasto sin reflejar en el saldo de su cuenta.
  @override
  Future<String> create({
    required DateTime date,
    required String description,
    required String categoryId,
    required String? accountId,
    required double amount,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.transaction((txn) async {
      await txn.insert('expenses', {
        'id': id,
        'spent_on': dayKey(date),
        'description': description,
        'category_id': categoryId,
        'account_id': accountId,
        'amount': amount,
        'created_at': now,
        'updated_at': now,
      });
      await recomputeBalances(txn);
    });
    return id;
  }

  @override
  Future<void> update(
    String id, {
    required DateTime date,
    required String description,
    required String categoryId,
    required String? accountId,
    required double amount,
  }) => _db.transaction((txn) async {
    await txn.update(
      'expenses',
      {
        'spent_on': dayKey(date),
        'description': description,
        'category_id': categoryId,
        'account_id': accountId,
        'amount': amount,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
    await recomputeBalances(txn);
  });

  @override
  Future<void> restore(String id) => _db.transaction((txn) async {
    await txn.update(
      'expenses',
      {'deleted_at': null, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
    await recomputeBalances(txn);
  });

  /// Borrado lógico: la fila sobrevive como tombstone para que el borrado se
  /// pueda propagar cuando exista sincronización.
  @override
  Future<void> softDelete(String id) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.transaction((txn) async {
      await txn.update(
        'expenses',
        {'deleted_at': now, 'updated_at': now},
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [id],
      );
      await recomputeBalances(txn);
    });
  }
}

/// El repositorio de expenses, atado a la base de datos del ámbito.
final expenseRepositoryProvider = Provider<ExpenseRepository>(
  (ref) => ExpenseRepositoryImpl(ref.watch(databaseProvider)),
);
