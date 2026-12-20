import 'package:flutter/material.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:gastegi/app/state/budget_row.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/app/theme/app_icons.dart';
import 'package:gastegi/app/theme/app_typography.dart';
import 'package:gastegi/core/utils/l10n_context.dart';

/// «Alerta» o «Excedido». Solo tiene sentido con `row.alert`.
///
/// Lleva icono y palabra además del color: ámbar y rojo son justo los dos que
/// más se confunden.
class BudgetAlertBadge extends StatelessWidget {
  const BudgetAlertBadge({super.key, required this.row});

  final BudgetRow row;

  @override
  Widget build(BuildContext context) {
    final color = row.alertColor ?? AppColors.neutral400;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.r, vertical: 3.r),
      decoration: BoxDecoration(
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4.r,
        children: [
          Icon(AppIcons.warning, size: 11.r, color: color),
          Text(
            row.over
                ? context.l10n.budgetsAlertOver
                : context.l10n.budgetsAlertNear,
            style: TextStyle(fontSize: AppFontSize.caption, color: color),
          ),
        ],
      ),
    );
  }
}
