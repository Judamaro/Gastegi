import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil_plus/flutter_screenutil_plus.dart';
import 'package:gastegi/app/router/route_names.dart';
import 'package:gastegi/app/state/app_data_notifier.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/app/theme/app_icons.dart';
import 'package:gastegi/app/theme/app_spacing.dart';
import 'package:gastegi/app/theme/app_typography.dart';
import 'package:gastegi/app/theme/entity_visuals.dart';
import 'package:gastegi/core/utils/l10n_context.dart';
import 'package:gastegi/core/widgets/app_card.dart';
import 'package:gastegi/core/widgets/app_chip.dart';
import 'package:gastegi/core/widgets/app_input.dart';
import 'package:gastegi/core/widgets/field_label.dart';
import 'package:gastegi/core/widgets/form_actions.dart';
import 'package:gastegi/core/widgets/kicker.dart';
import 'package:gastegi/core/widgets/money_input.dart';
import 'package:gastegi/core/widgets/reveal_on_mount.dart';
import 'package:gastegi/core/widgets/tap_target.dart';
import 'package:gastegi/features/categories/presentation/category_failure_message.dart';
import 'package:gastegi/features/categories/presentation/providers/category_form_notifier.dart';
import 'package:gastegi/l10n/generated/app_localizations.dart';
import 'package:go_router/go_router.dart';

/// Alta y edición de una categoría con su presupuesto, en línea bajo su tarjeta.
class CategoryForm extends ConsumerWidget {
  const CategoryForm({super.key, this.attached = false});

  /// Va cosido bajo la tarjeta de la categoría que edita, dentro del recuadro
  /// que comparte con ella. Entonces no pone el suyo: serían dos cajas, una
  /// dentro de otra.
  final bool attached;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(categoryFormProvider);
    final form = ref.read(categoryFormProvider.notifier);
    final l10n = context.l10n;
    // La key ata los campos al registro editado: sin ella, `TextFormField`
    // conservaría el texto de la categoría anterior al cambiar de una a otra.
    final formKey = state.editingId ?? 'new';

    // El color que ya tenía la categoría se ofrece siempre, aunque no sea de la
    // paleta: sin él se abriría sin nada marcado y probar otro no tendría
    // vuelta atrás.
    final saved = state.isEditing
        ? ref.watch(appDataProvider).categoryById(state.editingId!)?.colorValue
        : null;
    final palette = [
      ...AppColors.categoryPalette,
      if (saved != null &&
          AppColors.categoryPalette.every((c) => c.toARGB32() != saved))
        Color(saved),
    ];

    final fields = <Widget>[
      if (state.editingId case final id?)
        Row(
          spacing: 8.r,
          children: [
            Expanded(child: Kicker(l10n.categoryFormEditTitle)),
            TapTarget(
              onTap: () => context.go(RouteNames.budgetDetailOf(id)),
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4.r,
                children: [
                  Text(
                    l10n.categorySeeExpenses,
                    style: TextStyle(
                      fontSize: AppFontSize.label,
                      color: AppColors.accent300,
                    ),
                  ),
                  Icon(
                    AppIcons.caretRight,
                    size: 12.r,
                    color: AppColors.accent300,
                  ),
                ],
              ),
            ),
          ],
        )
      else
        Kicker(l10n.categoryFormNewTitle),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 5.r,
        children: [
          ExcludeSemantics(child: FieldLabel(l10n.categoryFormName)),
          AppInput(
            label: l10n.categoryFormName,
            key: ValueKey('cat-name-$formKey'),
            hint: l10n.categoryFormNameHint,
            initialValue: state.name,
            onChanged: form.setName,
          ),
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 5.r,
        children: [
          FieldLabel(l10n.categoryFormIcon),
          Wrap(
            spacing: 6.r,
            children: [
              for (final key in AppIcons.categoryIconKeys)
                AppChip(
                  label: _iconLabel(l10n, key),
                  icon: AppIcons.resolve(key),
                  active: state.iconKey == key,
                  onTap: () => form.pickIcon(key),
                ),
            ],
          ),
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 5.r,
        children: [
          FieldLabel(l10n.categoryFormColor),
          Wrap(
            children: [
              for (final (i, color) in palette.indexed)
                _ColorOption(
                  color: color,
                  label: l10n.categoryColorOption(
                    _colorName(l10n, color),
                    i + 1,
                    palette.length,
                  ),
                  // El ARGB y no el `Color`: es lo que guarda la entidad, y
                  // comparar objetos de color aquí sería comparar de más.
                  active: state.colorValue == color.toARGB32(),
                  onTap: () => form.pickColor(color.toARGB32()),
                ),
            ],
          ),
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 5.r,
        children: [
          ExcludeSemantics(child: FieldLabel(l10n.categoryFormBudget)),
          // Sin `allowNegative`: el esquema tiene un CHECK (budget >= 0), y
          // un presupuesto en negativo no significa nada.
          MoneyInput(
            label: l10n.categoryFormBudget,
            key: ValueKey('cat-budget-$formKey'),
            hint: l10n.accountFormAmountHint,
            initialValue: state.budget,
            onChanged: form.setBudget,
          ),
        ],
      ),
      if (state.failure != null)
        Text(
          categoryFailureMessage(l10n, state.failure!),
          style: TextStyle(
            fontSize: AppFontSize.label,
            color: AppColors.danger,
          ),
        ),
      FormActions(
        onCancel: form.close,
        onSave: form.submit,
        onDelete: state.editingId == null
            ? null
            : () => form.askDelete(state.editingId!),
      ),
    ];

    if (!attached) {
      return RevealOnMount(
        child: AppCard(gap: 12, elevated: true, children: fields),
      );
    }
    return RevealOnMount(
      child: Padding(
        padding: AppSpacing.card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12.r,
          children: fields,
        ),
      ),
    );
  }
}

/// Muestra de color elegible.
///
/// No reutiliza `ColorDot`: aquí el punto tiene que ser un objetivo táctil y
/// enseñar cuál está elegido, y engordar `ColorDot` con eso lo complicaría en
/// las cinco pantallas donde solo hace de viñeta.
class _ColorOption extends StatelessWidget {
  const _ColorOption({
    required this.color,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final Color color;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TapTarget(
      onTap: onTap,
      label: label,
      selected: active,
      alignment: Alignment.centerLeft,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: Container(
        // El anillo no toca la muestra: entre los dos queda un hueco del color
        // de la tarjeta. Pegado se pierde sobre los tonos claros —la paleta
        // termina en blanco y el anillo es casi blanco—, y el color elegido
        // parecería sin elegir. Hueco y anillo ocupan sitio siempre, con el
        // borde transparente cuando no toca, para que la muestra no dé un
        // salto al elegirla.
        padding: EdgeInsets.all(2.r),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: active ? AppColors.text : Colors.transparent,
            width: 2.r,
          ),
        ),
        child: Container(
          // 26 y no 34: la paleta son treinta y una muestras, y con el punto
          // grande el selector se comía media pantalla de formulario.
          width: 26.r,
          height: 26.r,
          // Como se verá puesta, no como se guarda.
          decoration: BoxDecoration(
            color: legibleCategoryColor(color),
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

/// Nombre del tono, para quien no ve la muestra. La paleta es una rueda, así que
/// sale del ángulo y no de una lista que habría que mantener a la par.
String _colorName(AppLocalizations l10n, Color color) {
  final hsl = HSLColor.fromColor(color);
  if (hsl.saturation < 0.1 || hsl.lightness > 0.95) return l10n.colorWhite;
  return switch (hsl.hue) {
    < 12 || >= 345 => l10n.colorRed,
    < 42 => l10n.colorOrange,
    < 66 => l10n.colorYellow,
    < 160 => l10n.colorGreen,
    < 195 => l10n.colorTurquoise,
    < 252 => l10n.colorBlue,
    < 290 => l10n.colorPurple,
    _ => l10n.colorPink,
  };
}

/// Nombre visible de un icono de categoría.
String _iconLabel(AppLocalizations l10n, String key) => switch (key) {
  'forkKnife' => l10n.categoryIconFood,
  'bus' => l10n.categoryIconTransport,
  'houseLine' => l10n.categoryIconHome,
  'popcorn' => l10n.categoryIconLeisure,
  'heartbeat' => l10n.categoryIconHealth,
  'shoppingBag' => l10n.categoryIconShopping,
  // Una clave desconocida puede llegar de un dispositivo con la app más nueva
  // cuando exista sincronización; mejor mostrarla que romper la pantalla.
  _ => key,
};
