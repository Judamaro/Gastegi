import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:gastegi/app/router/route_names.dart';
import 'package:gastegi/app/state/app_data_notifier.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/app/theme/app_icons.dart';
import 'package:gastegi/app/theme/app_spacing.dart';
import 'package:gastegi/app/theme/app_typography.dart';
import 'package:gastegi/core/utils/l10n_context.dart';
import 'package:gastegi/core/utils/screen.dart';
import 'package:gastegi/core/widgets/app_card.dart';
import 'package:gastegi/core/widgets/app_icon_button.dart';
import 'package:gastegi/core/widgets/editing_group.dart';
import 'package:gastegi/core/widgets/kicker.dart';
import 'package:gastegi/core/widgets/primary_button.dart';
import 'package:gastegi/features/accounts/presentation/providers/account_form_notifier.dart';
import 'package:gastegi/features/accounts/presentation/providers/transfer_form_notifier.dart';
import 'package:gastegi/features/accounts/presentation/widgets/account_card.dart';
import 'package:gastegi/features/accounts/presentation/widgets/account_form.dart';
import 'package:gastegi/features/accounts/presentation/widgets/archived_accounts.dart';
import 'package:gastegi/features/accounts/presentation/widgets/delete_account_confirm.dart';
import 'package:gastegi/features/accounts/presentation/widgets/transfer_form.dart';
import 'package:go_router/go_router.dart';

/// Cuentas: saldo total, alta y edición de cuentas, y transferencias.
class AccountsPage extends ConsumerWidget {
  const AccountsPage({super.key, this.returnToExpense = false});

  /// Se ha llegado aquí desde «Nuevo gasto», que necesitaba una cuenta.
  final bool returnToExpense;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    watchScreen(context);
    final data = ref.watch(appDataProvider);
    final form = ref.watch(accountFormProvider);
    final transferOpen = ref.watch(transferFormProvider.select((s) => s.open));
    // Solo con la primera cuenta: la marca se queda en la ruta de la pestaña, y
    // sin esta condición crear otra más adelante abriría un gasto sin venir a
    // cuento.
    ref.listen(appDataProvider.select((d) => d.accounts.length), (prev, next) {
      if (returnToExpense && prev == 0 && next > 0) {
        unawaited(context.push(RouteNames.addExpense));
      }
    });
    final openForm = ref.read(accountFormProvider.notifier).open;
    final l10n = context.l10n;

    return SingleChildScrollView(
      padding: AppSpacing.page,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14.r,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.accountsTitle,
                  style: TextStyle(
                    fontSize: AppFontSize.title,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              AppIconButton(
                icon: AppIcons.plusCircle,
                label: l10n.accountFormNewTitle,
                onTap: openForm,
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Kicker(l10n.accountsTotalBalance, size: 11),
              SizedBox(height: 4.r),
              // El patrimonio es la cifra más larga de la app: puede ser
              // negativo y de siete dígitos, y ahora lleva moneda y decimales.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  context.money.formatSigned(data.patrimonio),
                  style: AppTextStyles.hero(AppFontSize.displayMd),
                ),
              ),
            ],
          ),
          // El alta, pegada al «+» que la abre; la edición, bajo su tarjeta.
          if (form.open && !form.isEditing)
            const AccountForm(key: ValueKey('acct-form-new')),
          if (data.accounts.isEmpty && !form.open)
            AppCard(
              gap: 10,
              children: [
                Kicker(l10n.accountsEmptyKicker),
                Text(
                  l10n.accountsEmptyBody,
                  style: TextStyle(
                    fontSize: AppFontSize.bodySm,
                    color: AppColors.neutral500,
                  ),
                ),
                PrimaryButton(label: l10n.accountsCreate, onTap: openForm),
              ],
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10.r,
              children: [
                for (final a in data.accounts) ...[
                  if (form.open && form.editingId == a.id)
                    EditingGroup(
                      card: AccountCard(account: a, selected: true),
                      form: AccountForm(
                        key: ValueKey('acct-form-${a.id}'),
                        attached: true,
                      ),
                    )
                  else
                    AccountCard(account: a),
                  if (form.pendingDeleteId == a.id)
                    DeleteAccountConfirm(account: a),
                ],
              ],
            ),
          // Con menos de dos cuentas no hay nada entre lo que transferir.
          if (data.canTransfer)
            PrimaryButton(
              label: l10n.accountsTransfer,
              icon: AppIcons.arrowsLeftRight,
              onTap: ref.read(transferFormProvider.notifier).open,
            ),
          if (transferOpen && data.canTransfer) const TransferForm(),
          if (data.archivedAccounts.isNotEmpty)
            ArchivedAccounts(accounts: data.archivedAccounts),
        ],
      ),
    );
  }
}
