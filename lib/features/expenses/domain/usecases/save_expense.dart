import 'package:gastegi/features/categories/domain/entities/category.dart';
import 'package:gastegi/features/expenses/domain/repositories/expense_repository.dart';

/// Registra un gasto o corrige uno que ya existe.
///
/// Importa la entidad `Category` de otra funcionalidad, que es la única
/// dependencia entre features que la arquitectura permite: `domain` contra
/// `domain`, nunca contra su `data` ni su `presentation`.
class SaveExpense {
  const SaveExpense(this._repository);

  final ExpenseRepository _repository;

  /// Con [id] nulo crea; si no, edita. Devuelve el id del gasto.
  ///
  /// Si la descripción viene vacía se usa el nombre de la categoría: una fila
  /// del historial sin texto no le dice nada al usuario.
  Future<String> call({
    String? id,
    required DateTime date,
    required String description,
    required Category category,
    required String? accountId,
    required double amount,
  }) async {
    final trimmed = description.trim();
    final text = trimmed.isEmpty ? category.name : trimmed;
    if (id != null) {
      await _repository.update(
        id,
        date: date,
        description: text,
        categoryId: category.id,
        accountId: accountId,
        amount: amount,
      );
      return id;
    }
    return _repository.create(
      date: date,
      description: text,
      categoryId: category.id,
      accountId: accountId,
      amount: amount,
    );
  }
}
