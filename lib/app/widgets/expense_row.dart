import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:gastegi/app/router/route_names.dart';
import 'package:gastegi/app/state/expense_actions_notifier.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/app/theme/app_typography.dart';
import 'package:gastegi/core/utils/l10n_context.dart';
import 'package:gastegi/core/utils/screen.dart';
import 'package:gastegi/core/widgets/amount_tile.dart';
import 'package:gastegi/core/widgets/secondary_button.dart';
import 'package:gastegi/features/expenses/domain/entities/expense.dart';
import 'package:go_router/go_router.dart';

/// Un gasto en una lista. Al tocarlo enseña debajo qué se puede hacer con él.
///
/// Cuando es el recién eliminado, en su sitio queda el aviso para deshacerlo.
class ExpenseRow extends ConsumerWidget {
  const ExpenseRow({
    super.key,
    required this.scope,
    required this.expense,
    required this.subtitle,
    this.icon,
    this.iconColor,
  });

  /// La pantalla en la que está; ver `expenseActionsProvider`.
  final String scope;
  final Expense expense;
  final String subtitle;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    watchScreen(context);
    final provider = expenseActionsProvider(scope);
    final (open, deleted) = ref.watch(
      provider.select(
        (s) => (s.openId == expense.id, s.deleted?.id == expense.id),
      ),
    );
    final actions = ref.read(provider.notifier);
    if (deleted) return _Deleted(onUndo: actions.undo);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: open,
          child: InkWell(
            onTap: () => actions.toggle(expense.id),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: kMinTouchTarget),
              child: AmountTile(
                title: expense.desc,
                subtitle: subtitle,
                amount: context.money.formatSigned(-expense.val),
                icon: icon,
                iconColor: iconColor,
              ),
            ),
          ),
        ),
        if (open)
          _Actions(
            onEdit: () {
              actions.clear();
              unawaited(context.push(RouteNames.editExpense, extra: expense));
            },
            onDelete: () => actions.delete(expense),
          ),
      ],
    );
  }
}

class _Actions extends StatefulWidget {
  const _Actions({required this.onEdit, required this.onDelete});

  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  State<_Actions> createState() => _ActionsState();
}

class _ActionsState extends State<_Actions> {
  @override
  void initState() {
    super.initState();
    // Bajo la última fila visible el panel nace fuera de pantalla, y parecería
    // que el toque no ha hecho nada. Y al revés: abrir una fila retira el aviso
    // de deshacer de otra, y si estaba más arriba la lista entera sube y se
    // lleva la que se acaba de tocar. Por eso se enseña la fila completa —la
    // `Column` de [ExpenseRow]— y no solo los botones.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.findAncestorRenderObjectOfType<RenderFlex>()?.showOnScreen(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 10.r),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        spacing: 8.r,
        children: [
          SecondaryButton(
            label: context.l10n.commonDelete,
            color: AppColors.danger,
            minHeight: kMinTouchTarget,
            onTap: widget.onDelete,
          ),
          SecondaryButton(
            label: context.l10n.commonEdit,
            minHeight: kMinTouchTarget,
            onTap: widget.onEdit,
          ),
        ],
      ),
    );
  }
}

class _Deleted extends StatelessWidget {
  const _Deleted({required this.onUndo});

  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4.r),
      child: Row(
        spacing: 8.r,
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                context.l10n.expenseDeleted,
                style: TextStyle(
                  fontSize: AppFontSize.bodySm,
                  color: AppColors.neutral500,
                ),
              ),
            ),
          ),
          SecondaryButton(
            label: context.l10n.commonUndo,
            minHeight: kMinTouchTarget,
            onTap: onUndo,
          ),
        ],
      ),
    );
  }
}
