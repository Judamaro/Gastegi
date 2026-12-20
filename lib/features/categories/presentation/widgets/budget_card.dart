import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:gastegi/app/state/budget_row.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/app/theme/app_elevation.dart';
import 'package:gastegi/app/theme/app_spacing.dart';
import 'package:gastegi/app/theme/app_typography.dart';
import 'package:gastegi/app/theme/entity_visuals.dart';
import 'package:gastegi/app/widgets/budget_alert_badge.dart';
import 'package:gastegi/core/utils/l10n_context.dart';
import 'package:gastegi/core/widgets/color_dot.dart';
import 'package:gastegi/core/widgets/meter_bar.dart';
import 'package:gastegi/features/categories/presentation/providers/category_form_notifier.dart';

/// Tarjeta de una categoría en Presupuestos: progreso del mes y aviso de umbral.
/// Al tocarla se edita.
///
/// No usa `AppCard` porque la tarjeta entera abre el formulario, y eso pide un
/// `InkWell` por fuera del relleno para que el destello cubra todo el recuadro.
class BudgetCard extends ConsumerWidget {
  const BudgetCard({super.key, required this.row, this.selected = false});

  final BudgetRow row;

  /// La está editando el formulario de justo debajo. El recuadro y el borde de
  /// acento los pone entonces el grupo que envuelve a los dos, así que la
  /// tarjeta se pinta sin los suyos para no dibujar una caja dentro de otra.
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final form = ref.read(categoryFormProvider.notifier);
    final l10n = context.l10n;
    final money = context.money;
    final category = row.category;
    // Cero es «sin presupuesto», no un presupuesto de cero euros: medir contra
    // él daba «Quedan −208,90 € · 0% usado», justo lo que se encontraba quien
    // seguía el consejo de ponerlo a cero en una categoría que no puede borrar.
    final hasBudget = category.budget > 0;

    return Semantics(
      button: true,
      expanded: selected,
      child: InkWell(
        // Vuelve a abrir la misma categoría, que es inofensivo, y cierra la que
        // hubiera abierta de otra.
        onTap: () => form.open(category),
        // Sin radio cuando va dentro del grupo: el destello lo recorta el
        // recuadro de fuera, y redondearlo aquí lo dejaría a medias.
        borderRadius: selected ? null : BorderRadius.circular(AppRadius.md),
        child: Container(
          padding: AppSpacing.card,
          decoration: selected
              ? null
              : BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppElevation.smBorder),
                ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8.r,
            children: [
              Row(
                spacing: 8.r,
                children: [
                  ColorDot(category.color),
                  Expanded(
                    child: Text(
                      category.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: AppFontSize.body),
                    ),
                  ),
                  if (row.alert) BudgetAlertBadge(row: row),
                ],
              ),
              if (hasBudget) MeterBar(fraction: row.ratio, color: row.barColor),
              // Las dos cifras en una línea si caben y en dos si no: cortar
              // cualquiera de ellas es esconder lo que se viene a mirar.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12.r,
                runSpacing: 2.r,
                children: [
                  Text(
                    !hasBudget
                        ? l10n.budgetsNoBudget
                        : row.over
                        ? l10n.budgetsOverBy(
                            money.format(row.spent - category.budget),
                          )
                        : l10n.budgetsRemaining(
                            money.format(category.budget - row.spent),
                            (row.ratio * 100).round(),
                          ),
                    style: TextStyle(
                      fontSize: AppFontSize.caption,
                      color: row.alertColor ?? AppColors.neutral500,
                    ),
                  ),
                  Text(
                    hasBudget
                        ? l10n.budgetsSpentOfBudget(
                            money.format(row.spent),
                            money.format(category.budget),
                          )
                        : money.format(row.spent),
                    style: TextStyle(
                      fontSize: AppFontSize.caption,
                      color: AppColors.neutral400,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
