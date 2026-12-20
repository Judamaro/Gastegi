import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/app/theme/app_icons.dart';
import 'package:gastegi/app/theme/app_typography.dart';
import 'package:gastegi/core/utils/l10n_context.dart';
import 'package:gastegi/core/utils/screen.dart';
import 'package:gastegi/core/widgets/secondary_button.dart';
import 'package:gastegi/features/accounts/domain/entities/account.dart';
import 'package:gastegi/features/accounts/presentation/providers/account_form_notifier.dart';

/// Las cuentas archivadas, plegadas al final de Cuentas.
///
/// Plegadas porque archivar es pedir que dejen de estorbar; el recuento del
/// título basta para saber que siguen ahí.
class ArchivedAccounts extends StatefulWidget {
  const ArchivedAccounts({super.key, required this.accounts});

  final List<Account> accounts;

  @override
  State<ArchivedAccounts> createState() => _ArchivedAccountsState();
}

class _ArchivedAccountsState extends State<ArchivedAccounts> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    watchScreen(context);
    final l10n = context.l10n;
    final secondary = TextStyle(
      fontSize: AppFontSize.bodySm,
      color: AppColors.neutral500,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _open,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: kMinTouchTarget),
              child: Row(
                spacing: 8.r,
                children: [
                  Expanded(
                    child: Text(
                      l10n.accountsArchived(widget.accounts.length),
                      style: secondary,
                    ),
                  ),
                  Icon(
                    _open ? AppIcons.caretUp : AppIcons.caretDown,
                    size: 16.r,
                    color: AppColors.neutral500,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_open) ...[
          Text(l10n.accountsArchivedNote, style: secondary),
          SizedBox(height: 8.r),
          for (final a in widget.accounts) _ArchivedRow(account: a),
        ],
      ],
    );
  }
}

class _ArchivedRow extends ConsumerWidget {
  const _ArchivedRow({required this.account});

  final Account account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4.r),
      child: Row(
        spacing: 12.r,
        children: [
          // Nombre y saldo en dos líneas: en una, con el botón al lado, un
          // saldo largo dejaba el nombre en tres letras.
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  account.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppFontSize.body),
                ),
                Text(
                  context.money.formatSigned(account.balance),
                  style: TextStyle(
                    fontSize: AppFontSize.bodySm,
                    color: AppColors.neutral500,
                  ),
                ),
              ],
            ),
          ),
          // Con varias archivadas, «Restaurar» a secas no dice cuál.
          Semantics(
            button: true,
            label: context.l10n.accountsRestoreNamed(account.name),
            excludeSemantics: true,
            onTap: () =>
                ref.read(accountFormProvider.notifier).restore(account.id),
            child: SecondaryButton(
              label: context.l10n.accountsRestore,
              minHeight: kMinTouchTarget,
              onTap: () =>
                  ref.read(accountFormProvider.notifier).restore(account.id),
            ),
          ),
        ],
      ),
    );
  }
}
