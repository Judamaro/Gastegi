import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:gastegi/app/router/route_names.dart';
import 'package:gastegi/app/state/app_data_notifier.dart';
import 'package:gastegi/app/state/expense_actions_notifier.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/app/theme/app_icons.dart';
import 'package:gastegi/app/theme/app_spacing.dart';
import 'package:gastegi/app/theme/app_typography.dart';
import 'package:gastegi/app/theme/entity_visuals.dart';
import 'package:gastegi/app/widgets/expense_row.dart';
import 'package:gastegi/core/utils/date_utils.dart';
import 'package:gastegi/core/utils/l10n_context.dart';
import 'package:gastegi/core/utils/screen.dart';
import 'package:gastegi/core/widgets/app_chip.dart';
import 'package:gastegi/core/widgets/app_input.dart';
import 'package:gastegi/core/widgets/primary_button.dart';
import 'package:gastegi/core/widgets/secondary_button.dart';
import 'package:gastegi/features/categories/domain/entities/category.dart';
import 'package:gastegi/features/expenses/domain/entities/expense.dart';
import 'package:gastegi/features/expenses/presentation/models/history_item.dart';
import 'package:gastegi/features/expenses/presentation/models/history_range.dart';
import 'package:gastegi/features/expenses/presentation/providers/history_notifier.dart';
import 'package:go_router/go_router.dart';

/// Historial: búsqueda, filtros por rango y categoría, gastos agrupados por día.
///
/// La lista es **perezosa**. Con un `Column` dentro de un
/// `SingleChildScrollView` se construía una fila por cada gasto de la ventana,
/// estuviera o no en pantalla: con dos años de uso son casi dos mil filas para
/// enseñar nueve, y cada pulsación en el buscador las rehacía todas.
class HistoryPage extends ConsumerWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    watchScreen(context);
    final data = ref.watch(appDataProvider);
    final filter = ref.watch(historyFilterProvider);
    final filters = ref.read(historyFilterProvider.notifier);
    final items = ref.watch(historyItemsProvider);
    // Otros filtros son otra lista: el aviso de deshacer ya no pinta nada ahí.
    ref.listen(
      historyFilterProvider,
      (_, _) => ref.invalidate(expenseActionsProvider(historyScope)),
    );
    final l10n = context.l10n;
    final dates = context.dates;
    final page = AppSpacing.page;

    final filtered = ref.watch(filteredExpensesProvider);
    final month = filter.month ?? data.monthAnchor;

    return CustomScrollView(
      // Al quitar los filtros de golpe se rehace: vacía el buscador y vuelve
      // arriba, que es donde sale el gasto recién guardado.
      key: ValueKey(filter.resets),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(page.left, page.top, page.right, 0),
          // Cabecera fija en número de widgets: da igual cuántos gastos haya.
          sliver: SliverList.list(
            children: [
              Text(
                l10n.historyTitle,
                style: TextStyle(
                  fontSize: AppFontSize.title,
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox(height: 12.r),
              _MonthSelector(month: month),
              SizedBox(height: 12.r),
              AppInput(
                hint: l10n.historySearchHint,
                onChanged: filters.setSearch,
              ),
              SizedBox(height: 12.r),
              // Cuentan desde hoy: en un mes cerrado no dicen nada.
              if (filter.month == null) ...[
                Wrap(
                  spacing: 6.r,
                  children: [
                    for (final (range, label) in [
                      (HistoryRange.last15, l10n.historyRangeLast15),
                      (HistoryRange.last7, l10n.historyRangeLast7),
                    ])
                      AppChip(
                        label: label,
                        active: filter.range == range,
                        onTap: () => filters.toggleRange(range),
                      ),
                  ],
                ),
                SizedBox(height: 12.r),
              ],
              Wrap(
                spacing: 6.r,
                children: [
                  // `null` es "todas": el chip lleva etiqueta, pero el filtro
                  // guarda el id, no texto de interfaz ni nombres.
                  AppChip(
                    label: l10n.commonAll,
                    active: filter.categoryId == null,
                    onTap: () => filters.setCategory(null),
                  ),
                  for (final c in data.categories)
                    AppChip(
                      label: c.name,
                      active: filter.categoryId == c.id,
                      onTap: () => filters.setCategory(c.id),
                    ),
                ],
              ),
              if (filtered.isNotEmpty) ...[
                SizedBox(height: 16.r),
                _Summary(expenses: filtered),
              ],
            ],
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: page.left),
          sliver: SliverList.builder(
            itemCount: items.length,
            itemBuilder: (context, i) => switch (items[i]) {
              HistoryDay(:final day) => Padding(
                padding: EdgeInsets.only(top: 18.r, bottom: 4.r),
                child: Text(
                  dates.dayLabel(day, data.today).toUpperCase(),
                  semanticsLabel: dates.dayLabel(day, data.today),
                  style: TextStyle(
                    fontSize: AppFontSize.caption,
                    letterSpacing: 0.9,
                    color: AppColors.neutral500,
                  ),
                ),
              ),
              // La categoría se busca **una vez** por fila y se pasa entera; el
              // icono y el color salían antes de dos búsquedas separadas.
              HistoryEntry(:final expense) => _ExpenseRow(
                expense: expense,
                category: data.categoryById(expense.categoryId),
              ),
            },
          ),
        ),
        if (items.isEmpty && !ref.watch(historyLoadingProvider))
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(page.left, 36.r, page.right, 24.r),
              child: Column(
                spacing: 12.r,
                children: [
                  Text(
                    // Tres vacíos distintos: la app recién instalada, los
                    // filtros que no encuentran nada y un mes que empieza sin
                    // gastos. Culpar a los filtros en los otros dos despista.
                    data.hasNoExpensesAtAll
                        ? l10n.historyEmptyEver
                        : filter.isActive
                        ? l10n.historyEmptyForFilters
                        : filter.month != null
                        ? l10n.historyEmptyMonth(dates.monthInline(month))
                        : l10n.homeNoExpensesInMonth(dates.monthInline(month)),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: AppFontSize.bodySm,
                      color: AppColors.neutral500,
                    ),
                  ),
                  if (data.hasNoExpensesAtAll)
                    PrimaryButton(
                      label: l10n.homeRegisterFirst,
                      onTap: () => context.push(RouteNames.addExpense),
                    )
                  else if (filter.isActive)
                    SecondaryButton(
                      label: l10n.historyClearFilters,
                      onTap: filters.clear,
                    ),
                ],
              ),
            ),
          ),
        SliverToBoxAdapter(child: SizedBox(height: page.bottom)),
      ],
    );
  }
}

/// Una fila de gasto del historial.
class _ExpenseRow extends StatelessWidget {
  const _ExpenseRow({required this.expense, required this.category});

  final Expense expense;

  /// Puede faltar: el gasto guarda el nombre de la categoría, no su fila.
  final Category? category;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ExpenseRow(
      scope: historyScope,
      expense: expense,
      subtitle: l10n.historyExpenseSubtitle(
        expense.categoryName,
        expense.accountName ?? l10n.commonNoAccount,
      ),
      icon: category?.icon,
      iconColor: category?.color,
    );
  }
}

/// «‹ Agosto 2026 ›», del mes del primer gasto al que está en curso.
class _MonthSelector extends ConsumerWidget {
  const _MonthSelector({required this.month});

  final DateTime month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appDataProvider);
    final setMonth = ref.read(historyFilterProvider.notifier).setMonth;
    final l10n = context.l10n;
    final first = monthStart(data.firstExpenseDate ?? data.monthAnchor);
    return Row(
      children: [
        _MonthArrow(
          icon: AppIcons.caretLeft,
          label: l10n.historyPreviousMonth,
          onTap: month.isAfter(first)
              ? () => setMonth(addMonths(month, -1))
              : null,
        ),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Text(
              context.dates.monthTitle(month),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppFontSize.body,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        _MonthArrow(
          icon: AppIcons.caretRight,
          label: l10n.historyNextMonth,
          onTap: month.isBefore(data.monthAnchor)
              ? () => setMonth(addMonths(month, 1))
              : null,
        ),
      ],
    );
  }
}

class _MonthArrow extends StatelessWidget {
  const _MonthArrow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;

  /// Nulo cuando no hay más meses por ese lado.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: SizedBox.square(
          dimension: kMinTouchTarget,
          child: Icon(
            icon,
            size: 18.r,
            color: onTap == null ? AppColors.divider : AppColors.text,
          ),
        ),
      ),
    );
  }
}

/// Cuántos gastos se están viendo y cuánto suman.
class _Summary extends StatelessWidget {
  const _Summary({required this.expenses});

  final List<Expense> expenses;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 12.r,
      children: [
        Expanded(
          child: Text(
            context.l10n.historyCount(expenses.length),
            style: TextStyle(
              fontSize: AppFontSize.bodySm,
              color: AppColors.neutral500,
            ),
          ),
        ),
        Text(
          context.money.format(expenses.fold(0, (a, e) => a + e.val)),
          style: TextStyle(
            fontSize: AppFontSize.subtitle,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
