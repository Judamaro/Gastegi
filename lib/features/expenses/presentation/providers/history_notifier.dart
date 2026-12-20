import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastegi/app/state/app_data_notifier.dart';
import 'package:gastegi/app/state/expense_actions_notifier.dart';
import 'package:gastegi/core/utils/date_utils.dart';
import 'package:gastegi/features/expenses/data/repositories/expense_repository_impl.dart';
import 'package:gastegi/features/expenses/domain/entities/expense.dart';
import 'package:gastegi/features/expenses/presentation/models/history_item.dart';
import 'package:gastegi/features/expenses/presentation/models/history_range.dart';

/// Centinela para distinguir "no me pases este campo" de "ponlo a null" en
/// [HistoryFilter.copyWith].
const Object _keep = Object();

/// Filtros del historial.
@immutable
class HistoryFilter {
  const HistoryFilter({
    this.search = '',
    this.categoryId,
    this.month,
    this.range = HistoryRange.month,
    this.resets = 0,
  });

  final String search;

  /// Id de la categoría por la que se filtra; `null` es "todas".
  ///
  /// El id y no el nombre: el nombre lo escribe el usuario y renombrar una
  /// categoría vaciaba el historial sin decir por qué. Antes de eso era el
  /// literal `'Todas'`, que hacía de etiqueta y de valor de control a la vez:
  /// en cuanto ese texto se traduzca, deja de coincidir consigo mismo.
  final String? categoryId;

  /// Primer día del mes que se mira, o `null` si es el que está en curso.
  ///
  /// Nulo y no su fecha: así, al cambiar de mes con la app abierta, el
  /// historial pasa al nuevo en vez de quedarse en el que acaba de cerrar.
  final DateTime? month;

  /// Solo tiene sentido en el mes en curso: los rangos por días cuentan desde
  /// hoy.
  final HistoryRange range;

  /// Cuántas veces se han quitado los filtros de golpe.
  ///
  /// La página lo usa de `key`: el buscador no lleva controlador propio, así
  /// que vaciar [search] desde aquí dejaría el texto viejo escrito.
  final int resets;

  /// El mes no cuenta: es dónde se mira, no qué se descarta.
  bool get isActive =>
      search.trim().isNotEmpty ||
      categoryId != null ||
      range != HistoryRange.month;

  HistoryFilter copyWith({
    String? search,
    Object? categoryId = _keep,
    HistoryRange? range,
  }) => HistoryFilter(
    search: search ?? this.search,
    categoryId: identical(categoryId, _keep)
        ? this.categoryId
        : categoryId as String?,
    month: month,
    range: range ?? this.range,
    resets: resets,
  );
}

class HistoryNotifier extends Notifier<HistoryFilter> {
  @override
  HistoryFilter build() {
    // Si la categoría filtrada desaparece, el historial se quedaría mostrando
    // una lista vacía sin explicación.
    ref.listen(appDataProvider, (_, data) {
      final id = state.categoryId;
      if (id != null && !data.categories.any((c) => c.id == id)) {
        state = state.copyWith(categoryId: null);
      }
    });
    return const HistoryFilter();
  }

  void setSearch(String value) => state = state.copyWith(search: value);

  /// [id] nulo significa "todas las categorías".
  void setCategory(String? id) => state = state.copyWith(categoryId: id);

  /// Tocar el rango que ya está puesto lo quita y devuelve el mes entero.
  void toggleRange(HistoryRange range) => state = state.copyWith(
    range: state.range == range ? HistoryRange.month : range,
  );

  /// Cambia de mes sin soltar la búsqueda ni la categoría: comparar lo mismo
  /// en dos meses es para lo que sirve moverse.
  void setMonth(DateTime month) => state = HistoryFilter(
    search: state.search,
    categoryId: state.categoryId,
    month: _pastMonth(month),
    resets: state.resets,
  );

  /// Quita los filtros y se queda en el mismo mes.
  void clear() =>
      state = HistoryFilter(month: state.month, resets: state.resets + 1);

  /// Enseña entero el mes de [date], sin los filtros de la visita anterior.
  ///
  /// Es a donde se llega desde fuera: tras guardar un gasto, que escondido por
  /// un filtro viejo parecería perdido, y desde las barras de Inicio, cuyo
  /// total tiene que cuadrar con lo que aquí se lista.
  void showMonthOf(DateTime date) =>
      state = HistoryFilter(month: _pastMonth(date), resets: state.resets + 1);

  DateTime? _pastMonth(DateTime date) =>
      sameMonth(date, ref.read(appDataProvider).monthAnchor)
      ? null
      : monthStart(date);
}

final historyFilterProvider = NotifierProvider<HistoryNotifier, HistoryFilter>(
  HistoryNotifier.new,
);

/// Los gastos de un mes ya cerrado, leídos al pedirlo: `AppData` solo tiene en
/// memoria el mes en curso.
///
/// Observa `appDataProvider` para releerse tras cada escritura, que es lo que
/// allí se consigue recargando la foto entera.
final _monthExpensesProvider = FutureProvider.autoDispose
    .family<List<Expense>, DateTime>((ref, month) {
      ref.watch(appDataProvider);
      return ref.watch(expenseRepositoryProvider).inMonth(month);
    });

/// `null` mientras se lee un mes que no estaba en memoria. Dura un instante,
/// pero sin distinguirlo la página diría que el mes está vacío.
final _visibleExpensesProvider = Provider.autoDispose<List<Expense>?>((ref) {
  final month = ref.watch(historyFilterProvider.select((f) => f.month));
  return month == null
      ? ref.watch(appDataProvider.select((d) => d.window))
      : ref.watch(_monthExpensesProvider(month)).value;
});

final historyLoadingProvider = Provider.autoDispose<bool>(
  (ref) => ref.watch(_visibleExpensesProvider) == null,
);

/// Gastos que pasan los filtros.
///
/// Recorre la ventana entera y no solo el mes: los rangos por días deben poder
/// alcanzar el mes anterior cuando estamos a principios de mes.
final filteredExpensesProvider = Provider.autoDispose<List<Expense>>((ref) {
  final data = ref.watch(appDataProvider);
  final filter = ref.watch(historyFilterProvider);
  final q = filter.search.trim().toLowerCase();

  return (ref.watch(_visibleExpensesProvider) ?? const <Expense>[])
      .where(
        (e) =>
            (filter.month != null ||
                filter.range.includes(e.date, data.today, data.monthAnchor)) &&
            (filter.categoryId == null || e.categoryId == filter.categoryId) &&
            // La búsqueda libre sí va contra el nombre: es texto que el
            // usuario está leyendo en pantalla, no un enlace entre tablas.
            (q.isEmpty ||
                e.desc.toLowerCase().contains(q) ||
                e.categoryName.toLowerCase().contains(q)),
      )
      .toList();
});

/// Los gastos filtrados, agrupados por día del más reciente al más antiguo.
///
/// La clave es el día, no su etiqueta: escribir aquí "Hoy" obligaría a este
/// archivo a conocer el idioma del usuario.
final historyGroupsProvider =
    Provider.autoDispose<List<(DateTime, List<Expense>)>>((ref) {
      return _groupByDay(ref.watch(filteredExpensesProvider));
    });

List<(DateTime, List<Expense>)> _groupByDay(List<Expense> expenses) {
  final byDay = <DateTime, List<Expense>>{};
  for (final e in expenses) {
    byDay.putIfAbsent(dateOnly(e.date), () => []).add(e);
  }
  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return [for (final d in days) (d, byDay[d]!)];
}

/// Los grupos aplanados a una sola lista indexable.
///
/// Es lo que consume `SliverList.builder` en la página: una lista perezosa
/// necesita `itemCount` y un índice, y recorrer grupos anidados obligaría a
/// construirlos todos para saber en cuál cae la fila N.
final historyItemsProvider = Provider.autoDispose<List<HistoryItem>>((ref) {
  final groups = _groupByDay(
    withDeleted(
      ref.watch(filteredExpensesProvider),
      ref.watch(expenseActionsProvider(historyScope).select((s) => s.deleted)),
    ),
  );
  return [
    for (final (day, items) in groups) ...[
      HistoryDay(day),
      for (final e in items) HistoryEntry(e),
    ],
  ];
});
