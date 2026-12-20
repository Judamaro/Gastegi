import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastegi/app/state/app_data_notifier.dart';
import 'package:gastegi/features/expenses/data/repositories/expense_repository_impl.dart';
import 'package:gastegi/features/expenses/domain/entities/expense.dart';

/// Qué fila de gasto está abierta y cuál se acaba de eliminar. Como mucho una
/// de las dos cosas: hacer la segunda cierra la primera.
@immutable
class ExpenseActionsState {
  const ExpenseActionsState({this.openId, this.deleted});

  final String? openId;

  /// El gasto recién eliminado, mientras se pueda deshacer. Entero y no su id:
  /// ya no está en ninguna lista, y hay que saber en qué sitio dejar el aviso.
  final Expense? deleted;
}

/// Las acciones sobre una fila de gasto: abrirla, eliminarla y deshacer.
///
/// Vive en `app/` porque la misma fila sale en el historial y en el detalle de
/// categoría, que son dos funcionalidades y no pueden importarse.
class ExpenseActionsNotifier extends Notifier<ExpenseActionsState> {
  @override
  ExpenseActionsState build() {
    // Cualquier otra escritura retira el «Deshacer». No es solo limpieza: sin
    // esto se podría eliminar la categoría, ya sin gastos, y deshacer después
    // devolvería un gasto colgado de una categoría que no existe.
    ref.listen(appDataProvider, (_, _) => clear());
    return const ExpenseActionsState();
  }

  void clear() => state = const ExpenseActionsState();

  void toggle(String id) =>
      state = ExpenseActionsState(openId: state.openId == id ? null : id);

  Future<void> delete(Expense expense) async {
    final repo = ref.read(expenseRepositoryProvider);
    final ran = await ref
        .read(appDataProvider.notifier)
        .write(() => repo.softDelete(expense.id));
    // Después de escribir: la recarga acaba de pasar por `clear`.
    if (ran && ref.mounted) state = ExpenseActionsState(deleted: expense);
  }

  Future<void> undo() async {
    final expense = state.deleted;
    if (expense == null) return;
    final repo = ref.read(expenseRepositoryProvider);
    // Si el cerrojo estaba echado el aviso sigue ahí, y se puede volver a tocar.
    final ran = await ref
        .read(appDataProvider.notifier)
        .write(() => repo.restore(expense.id));
    if (ran && ref.mounted) clear();
  }
}

/// Uno por pantalla, para que abrir una fila en el detalle de una categoría no
/// la abra también en el historial. La clave es [historyScope] o el id de la
/// categoría.
final expenseActionsProvider = NotifierProvider.autoDispose
    .family<ExpenseActionsNotifier, ExpenseActionsState, String>(
      (_) => ExpenseActionsNotifier(),
    );

const String historyScope = 'history';

/// [expenses] con el recién eliminado en el sitio que ocupaba, para que el
/// aviso de deshacer salga donde se estaba mirando.
///
/// La lista llega ordenada como la sirve el repositorio: del día más reciente
/// al más antiguo, y dentro del día, lo último registrado primero.
List<Expense> withDeleted(List<Expense> expenses, Expense? deleted) {
  if (deleted == null) return expenses;
  bool goesBefore(Expense e) {
    final byDay = deleted.date.compareTo(e.date);
    return byDay != 0 ? byDay > 0 : deleted.createdAt > e.createdAt;
  }

  // Sin él primero: un mes que se lee aparte puede tardar un frame en
  // enterarse del borrado y traerlo todavía.
  final rest = [
    for (final e in expenses)
      if (e.id != deleted.id) e,
  ];
  final at = rest.indexWhere(goesBefore);
  return rest..insert(at < 0 ? rest.length : at, deleted);
}
