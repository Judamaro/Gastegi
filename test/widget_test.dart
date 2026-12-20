import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastegi/app/app.dart';
import 'package:gastegi/app/router/app_router.dart';
import 'package:gastegi/app/router/app_tab_bar.dart';
import 'package:gastegi/app/router/route_names.dart';
import 'package:gastegi/app/state/app_data_notifier.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/app/theme/app_icons.dart';
import 'package:gastegi/app/theme/app_typography.dart';
import 'package:gastegi/app/widgets/budget_alert_badge.dart';
import 'package:gastegi/core/utils/formatters.dart';
import 'package:gastegi/core/utils/text_measure.dart';
import 'package:gastegi/core/widgets/app_input.dart';
import 'package:gastegi/core/widgets/meter_bar.dart';
import 'package:gastegi/features/accounts/data/repositories/account_repository_impl.dart';
import 'package:gastegi/features/accounts/presentation/widgets/account_card.dart';
import 'package:gastegi/features/accounts/presentation/widgets/account_form.dart';
import 'package:gastegi/features/categories/presentation/pages/budgets_page.dart';
import 'package:gastegi/features/categories/presentation/pages/category_detail_page.dart';
import 'package:gastegi/features/categories/presentation/widgets/budget_card.dart';
import 'package:gastegi/features/categories/presentation/widgets/category_form.dart';
import 'package:gastegi/features/categories/presentation/widgets/delete_category_confirm.dart';
import 'package:gastegi/features/dashboard/presentation/pages/home_page.dart';
import 'package:gastegi/features/expenses/data/repositories/expense_repository_impl.dart';
import 'package:gastegi/features/expenses/presentation/pages/history_page.dart';
import 'package:gastegi/features/expenses/presentation/providers/add_expense_notifier.dart';
import 'package:gastegi/features/expenses/presentation/widgets/amount_field.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/test_db.dart';

void main() {
  setUpAll(() async {
    await initTestLocale();
  });

  late Database db;

  setUp(() async => db = await openTestDb());
  tearDown(() async => db.close());

  /// Monta la app en un viewport concreto.
  ///
  /// Por defecto, el teléfono de 390×844 del marco iOS del diseño, donde la
  /// escala vale 1 y las medidas coinciden con las escritas en el código.
  /// [textScale] es el ajuste de tamaño de letra del sistema, que la app acota
  /// a 1.3× por su cuenta.
  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    // Sin esto la app arrancaría en inglés: el dispositivo de prueba dice
    // en_US y ya no hay un `locale` fijo en MaterialApp.
    tester.platformDispatcher.localesTestValue = const [Locale('es')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    final container = await buildLoadedContainer(db);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const GastegiApp(),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('la app arranca vacía y sin excepciones', (tester) async {
    await pumpApp(tester);

    expect(find.text('Agosto 2026'.toUpperCase()), findsOneWidget);
    expect(find.text('gastado este mes'), findsOneWidget);
    expect(
      find.text('Todavía no has registrado ningún gasto.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('la navegación por pestañas cambia de pantalla', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();
    expect(find.text('Buscar gasto…'), findsOneWidget);
    expect(find.text('Todavía no hay gastos registrados'), findsOneWidget);

    await tester.tap(find.text('Presupuesto'));
    await tester.pumpAndSettle();
    expect(find.text('Presupuestos'), findsOneWidget);

    await tester.tap(find.text('Cuentas').last);
    await tester.pumpAndSettle();
    expect(find.text('Saldo total'.toUpperCase()), findsOneWidget);
  });

  testWidgets('un importe del máximo de cifras no desborda ninguna pantalla', (
    tester,
  ) async {
    // La cifra más larga que admite la app —`maxIntegerDigits` enteros y dos
    // decimales— con su moneda puesta. Las pantallas que la enseñan en grande
    // la ponen al lado de otro texto, y sin encogerla el `Row` desborda con
    // las rayas amarillas.
    final accountId = await AccountRepositoryImpl(db).create(
      name: 'Efectivo',
      kind: 'Dinero en mano',
      iconKey: 'money',
      initialBalance: 999999999.99,
    );
    final categoryId =
        (await db.query('categories', limit: 1)).single['id']! as String;
    await ExpenseRepositoryImpl(db).create(
      date: testNow,
      description: 'Coche',
      categoryId: categoryId,
      accountId: accountId,
      amount: 123456789.89,
    );

    await pumpApp(tester);
    // Inicio: total del mes, dona y leyenda por categoría.
    expect(tester.takeException(), isNull);

    for (final tab in ['Historial', 'Presupuesto', 'Cuentas']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }

    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(amountFieldKey),
      '${'9' * maxIntegerDigits},99',
    );
    await tester.pumpAndSettle();
    // La cifra y el símbolo ya no son el mismo widget: el símbolo va en un
    // `Text` al lado del campo, con el espacio duro que trae el idioma.
    expect(find.text('999.999.999,99'), findsOneWidget);
    expect(find.text('\u00A0€'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // `takeException` no ve un texto encogido, así que la cifra se comprueba
    // aparte: en 390×844 la escala vale 1 y `displayXl` son 44 exactos. Que
    // haya bajado es lo que prueba la medición que sustituyó al `FittedBox`.
    final editableFinder = find.descendant(
      of: find.byKey(amountFieldKey),
      matching: find.byType(EditableText),
    );
    final editable = tester.widget<EditableText>(editableFinder);
    final style = editable.style;
    expect(style.fontSize!, lessThan(44), reason: 'la cifra se ha encogido');
    expect(
      style.fontSize!,
      greaterThanOrEqualTo(20),
      reason: 'sin llegar al suelo',
    );
    // Y con la caja de línea del visor, no la apretada de `hero`: el
    // `EditableText` recorta a su caja y con 1 em la cifra pierde la parte de
    // arriba. Con la tipografía de repuesto de los tests no se ve, así que se
    // comprueba el estilo.
    expect(style.height, AppTextStyles.heroInputHeight);

    // Y el campo cabe la cifra que pinta.
    //
    // El ajuste medía con un estilo sin familia tipográfica —la pone el tema y
    // el `TextField` la hereda—, o sea con la del sistema. En Android es
    // Roboto, más estrecha que Inter: la medida se quedaba corta, el ajuste
    // creía que la cifra más larga cabía a cuerpo entero y el campo salía
    // estrecho. Como el campo se desplaza por dentro para no perder de vista el
    // cursor, que está al final, lo que desaparecía era el primer dígito.
    //
    // Aquí no se descarga ninguna tipografía, así que medir y pintar caen las
    // dos en la de repuesto y esta aserción no reproduce el fallo por sí sola:
    // lo que fija es la invariante y la familia con la que se mide.
    expect(style.fontFamily, isNotNull, reason: 'mide con la del tema');
    final pintada = (TextPainter(
      text: TextSpan(text: editable.controller.text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(tester.element(editableFinder)),
      maxLines: 1,
    )..layout()).width;
    expect(
      tester.getRect(editableFinder).width,
      greaterThanOrEqualTo(pintada),
      reason: 'la cifra no se desplaza por dentro',
    );

    // `appRouter` es una instancia global y conserva la ruta entre tests: sin
    // volver a una pestaña, el siguiente arranca en /add y no encuentra la
    // barra de navegación.
    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('girar la pantalla reescala la interfaz', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Presupuesto'));
    await tester.pumpAndSettle();

    double titleSize() =>
        tester.widget<Text>(find.text('Presupuestos')).style!.fontSize!;
    expect(titleSize(), closeTo(20, 0.01));

    tester.view.physicalSize = const Size(844 * 3, 390 * 3);
    await tester.pumpAndSettle();

    // 20 × min(844/390, 700/844) = 16.59. Si sale 20, la pantalla no se ha
    // reconstruido y arrastra la escala del retrato: es lo que pasa sin la
    // llamada a `watchScreen`, porque go_router cachea el Navigator de cada
    // rama del shell y solo lo rehace si cambia la ruta.
    expect(titleSize(), closeTo(16.59, 0.05));

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('en tableta el contenido se acota y se centra', (tester) async {
    await pumpApp(tester, size: const Size(768, 1024));

    // Sin tope, Inicio ocuparía los 768 dp de ancho y las líneas de texto
    // saldrían ilegibles de tan largas.
    final home = tester.getRect(find.byType(HomePage));
    expect(home.width, 600);
    expect(home.center.dx, closeTo(384, 0.01), reason: 'centrado');
  });

  testWidgets('en tableta apaisada la navegación va al lado', (tester) async {
    final id = (await db.query('categories', limit: 1)).single['id']! as String;
    await ExpenseRepositoryImpl(db).create(
      date: testNow,
      description: 'Compra',
      categoryId: id,
      accountId: null,
      amount: 10,
    );
    await pumpApp(tester, size: const Size(1280, 800));

    final barra = tester.getRect(find.byType(AppTabBar));
    expect(barra.left, 0);
    expect(barra.height, 800);
    // Y las gráficas, en una segunda columna junto a la dona.
    final dona = tester.getRect(find.byType(PieChart));
    final tendencia = tester.getRect(find.byType(LineChart));
    expect(tendencia.left, greaterThan(dona.right));

    // Las demás pantallas conservan su tope: son de una columna.
    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(HistoryPage)).width, 600);

    // Girarla devuelve la barra abajo sin sacar de la pestaña.
    tester.view.physicalSize = const Size(800 * 3, 1280 * 3);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(AppTabBar)).bottom, 1280);
    expect(find.byType(HistoryPage), findsOneWidget);
    expect(tester.takeException(), isNull);

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('Inicio enseña los presupuestos que avisan, y solo esos', (
    tester,
  ) async {
    final ids = {
      for (final r in await db.query('categories'))
        r['name']! as String: r['id']! as String,
    };
    // Presupuestos de la siembra: 200 en Ocio y 120 en Salud.
    for (final (name, amount) in [
      ('Ocio', 208.9),
      ('Salud', 110.0),
      ('Hogar', 5.0),
    ]) {
      await ExpenseRepositoryImpl(db).create(
        date: testNow,
        description: name,
        categoryId: ids[name]!,
        accountId: null,
        amount: amount,
      );
    }
    await pumpApp(tester);

    expect(find.byType(BudgetAlertBadge), findsNWidgets(2));
    // El excedido, primero.
    expect(
      tester.getRect(find.text('Excedido')).top,
      lessThan(tester.getRect(find.text('Alerta')).top),
    );
    await tester.tap(find.text('Excedido'));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryDetailPage), findsOneWidget);

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('la cuenta se edita bajo su tarjeta y se elimina desde ahí', (
    tester,
  ) async {
    for (final name in ['Efectivo', 'Visa']) {
      await AccountRepositoryImpl(
        db,
      ).create(name: name, kind: '', iconKey: 'money', initialBalance: 10);
    }
    final container = await pumpApp(tester);
    await tester.tap(find.text('Cuentas'));
    await tester.pumpAndSettle();
    expect(find.text('Eliminar'), findsNothing);

    await tester.tap(find.text('Efectivo'));
    await tester.pumpAndSettle();
    final form = tester.getRect(find.byType(AccountForm));
    expect(
      form.top,
      greaterThan(
        tester.getRect(find.widgetWithText(AccountCard, 'Efectivo')).top,
      ),
    );
    expect(
      form.bottom,
      lessThan(tester.getRect(find.widgetWithText(AccountCard, 'Visa')).top),
    );

    // El primer toque solo abre la confirmación.
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(find.byType(AccountForm), findsNothing);
    expect(container.read(appDataProvider).accounts, hasLength(2));
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(container.read(appDataProvider).accounts.single.name, 'Visa');

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('el importe máximo cabe en el móvil pequeño al 1.3× de texto', (
    tester,
  ) async {
    // El peor caso del catálogo, y el que `responsive_test.dart` no ve: allí
    // nadie teclea la cifra más larga. El cuerpo del visor tiene suelo, así que
    // llega un punto en el que encoger ya no basta y lo único que evita las
    // rayas amarillas es que el campo se acote y se desplace por dentro.
    await pumpApp(tester, size: const Size(320, 568), textScale: 1.3);

    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(amountFieldKey),
      '${'9' * maxIntegerDigits},99',
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // La tipografía de las pruebas mide cada glifo como un cuadrado, mucho más
    // ancha que la real: este es el caso en el que el suelo se toca de verdad.
    final field = tester.getRect(find.byType(AmountField));
    final editable = tester.getRect(
      find.descendant(
        of: find.byKey(amountFieldKey),
        matching: find.byType(EditableText),
      ),
    );
    expect(editable.left, greaterThanOrEqualTo(field.left));
    expect(editable.right, lessThanOrEqualTo(field.right));

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('en apaisado, «Nuevo gasto» va en una sola columna', (
    tester,
  ) async {
    await pumpApp(tester, size: const Size(844, 390));

    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();

    // Antes los campos vivían en una columna y el teclado propio en otra, a su
    // derecha. Sin teclado, todo baja en una sola columna que se desplaza.
    final amount = tester.getRect(find.byType(AmountField));
    final category = tester.getRect(find.text('Categoría'));
    expect(category.top, greaterThan(amount.bottom), reason: 'bajo el importe');
    expect(category.left, lessThan(amount.right), reason: 'misma columna');
    expect(tester.takeException(), isNull);

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  // El teclado del sistema come alto, y esta pantalla está fuera del shell de
  // pestañas, así que no le vale el ajuste que esconde la barra: lo único que
  // la salva es que la columna se desplace.
  for (final (nombre, size) in const <(String, Size)>[
    ('en vertical', Size(390, 844)),
    ('en apaisado', Size(844, 390)),
  ]) {
    testWidgets(
      'con el teclado del sistema puesto se llega a Guardar, $nombre',
      (tester) async {
        await pumpApp(tester, size: size);

        await tester.tap(find.text('Agregar'));
        await tester.pumpAndSettle();

        const teclado = 200.0;
        tester.view.viewInsets = const FakeViewPadding(bottom: teclado * 3);
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Guardar gasto'));
        await tester.pumpAndSettle();
        expect(
          tester.getRect(find.text('Guardar gasto')).bottom,
          lessThanOrEqualTo(size.height - teclado),
          reason: 'por encima del teclado',
        );
        expect(tester.takeException(), isNull);

        tester.view.viewInsets = FakeViewPadding.zero;
        appRouter.go(RouteNames.home);
        await tester.pumpAndSettle();
      },
    );
  }

  testWidgets('el campo del importe arranca enfocado', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();

    // El teclado del sistema sube al abrir: teclear el importe es lo primero
    // que se hace aquí, y esperar un toque más sería un gesto de más.
    final field = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(amountFieldKey),
        matching: find.byType(EditableText),
      ),
    );
    expect(field.focusNode.hasFocus, isTrue);

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('el teclado del sistema oculta la barra de pestañas', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.byType(AppTabBar), findsOneWidget);

    // Lo que hace el sistema al abrir su teclado. El `Scaffold` encoge el
    // cuerpo hasta el borde del teclado, y con la barra puesta al formulario
    // de la cuenta no le quedaba sitio ni para el botón de guardar.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 3);
    await tester.pumpAndSettle();
    expect(find.byType(AppTabBar), findsNothing);

    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(find.byType(AppTabBar), findsOneWidget);
  });

  testWidgets('crear una cuenta la refleja en el saldo total', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Cuentas').last);
    await tester.pumpAndSettle();
    expect(find.text('Sin cuentas'.toUpperCase()), findsOneWidget);

    await tester.tap(find.text('Crear cuenta'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('acct-name-new')),
      'Efectivo',
    );
    await tester.enterText(
      find.byKey(const ValueKey('acct-balance-new')),
      '480',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    // Con la secuencia de escape a propósito: el espacio antes del símbolo es
    // duro (U+00A0), y escrito a mano no coincidiría.
    expect(find.text('480,00\u00A0€'), findsWidgets);
    expect(find.text('Efectivo'), findsOneWidget);
  });

  testWidgets('crear una categoría y cambiar su presupuesto', (tester) async {
    final container = await pumpApp(tester);

    await tester.tap(find.text('Presupuesto').last);
    await tester.pumpAndSettle();
    // Los seis de la siembra: 500 + 180 + 400 + 200 + 120 + 240.
    expect(container.read(appDataProvider).totalBudget, 1640);

    // El «+» de la cabecera, no el de la pestaña «Agregar», que usa el mismo
    // icono.
    await tester.tap(
      find.descendant(
        of: find.byType(BudgetsPage),
        matching: find.byIcon(AppIcons.plusCircle),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('cat-name-new')),
      'Viajes',
    );
    await tester.enterText(find.byKey(const ValueKey('cat-budget-new')), '300');
    // El formulario nace al final de la lista, fuera de pantalla.
    await tester.ensureVisible(find.text('Guardar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(container.read(appDataProvider).totalBudget, 1940);
    // El espacio antes del símbolo es duro (U+00A0).
    expect(find.textContaining('de 1.940,00 €'), findsOneWidget);

    // Y editar el presupuesto de una que ya existía: tocar su tarjeta abre el
    // formulario con el importe puesto.
    final comidaId = container
        .read(appDataProvider)
        .categoryNamed('Comida')!
        .id;
    await tester.ensureVisible(find.text('Comida'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Comida'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ValueKey('cat-budget-$comidaId')), '600');
    await tester.ensureVisible(find.text('Guardar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(
      container.read(appDataProvider).categoryNamed('Comida')!.budget,
      600,
    );
    expect(container.read(appDataProvider).totalBudget, 2040);

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('el formulario se abre bajo su categoría y a la vista', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Presupuesto').last);
    await tester.pumpAndSettle();

    // El peor caso, y el recorrido de una persona: se baja la lista y se toca
    // la última tarjeta donde haya quedado, al pie de la ventana.
    await tester.drag(find.byType(BudgetCard).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    // El nombre acotado a la tarjeta: las etiquetas de los iconos del
    // formulario repiten los nombres de las categorías de la siembra.
    final title = find.descendant(
      of: find.byType(BudgetCard),
      matching: find.text('Compras'),
    );
    expect(tester.getRect(title).center.dy, greaterThan(600), reason: 'al pie');

    await tester.tap(title);
    await tester.pumpAndSettle();

    final card = tester.getRect(find.widgetWithText(BudgetCard, 'Compras'));
    final form = tester.getRect(find.byType(CategoryForm));
    expect(
      form.top,
      greaterThanOrEqualTo(card.bottom),
      reason: 'debajo de su tarjeta',
    );
    expect(
      form.top - card.bottom,
      lessThanOrEqualTo(2),
      reason: 'pegado a ella, solo el filete de separación',
    );
    // Y los dos dentro del mismo recuadro, con el borde en acento: es lo que
    // dice cuál se está editando.
    expect(find.byWidgetPredicate(_accentFramed), findsOneWidget);
    // Y entero dentro de la ventana de 844: abrirlo desde el pie sin llevarlo
    // a la vista lo dejaba casi todo por debajo del borde.
    expect(form.top, greaterThanOrEqualTo(0));
    expect(form.bottom, lessThanOrEqualTo(844), reason: 'sin desplazarse');

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('pedir el borrado cierra el formulario de edición', (
    tester,
  ) async {
    // `askDelete` apaga `open` pero conserva `editingId`: sin mirar los dos,
    // la tarjeta enseñaba a la vez el formulario y la confirmación.
    await pumpApp(tester);
    await tester.tap(find.text('Presupuesto').last);
    await tester.pumpAndSettle();

    final card = find.widgetWithText(BudgetCard, 'Ocio');
    await tester.tap(find.descendant(of: card, matching: find.text('Ocio')));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryForm), findsOneWidget);

    await tester.ensureVisible(find.text('Eliminar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();

    expect(find.byType(CategoryForm), findsNothing);
    expect(find.byType(DeleteCategoryConfirm), findsOneWidget);
    expect(find.byWidgetPredicate(_accentFramed), findsNothing);

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('renombrar una categoría no saca de su detalle', (tester) async {
    // El detalle vive en la rama de Inicio y sobrevive dentro del
    // `IndexedStack` mientras se renombra desde la pestaña de Presupuesto. La
    // ruta guarda el id, así que el cambio de nombre lo atraviesa y la página
    // se queda donde estaba, ya con el nombre nuevo.
    final container = await pumpApp(tester);
    final ocioId = container.read(appDataProvider).categoryNamed('Ocio')!.id;
    appRouter.go(RouteNames.categoryDetailOf(ocioId));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryDetailPage), findsOneWidget);

    await tester.tap(find.text('Presupuesto').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Ocio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ocio'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(ValueKey('cat-name-$ocioId')),
      'Tiempo libre',
    );
    await tester.ensureVisible(find.text('Guardar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Inicio').last);
    await tester.pumpAndSettle();
    expect(find.byType(CategoryDetailPage), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(CategoryDetailPage),
        matching: find.text('Tiempo libre'),
      ),
      findsWidgets,
    );

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('borrar una categoría sí saca de su detalle', (tester) async {
    // Lo que el id no puede salvar: la categoría deja de existir. Sin la
    // salida, la pestaña se quedaba en blanco y sin botón de volver, que es
    // parte de esa misma página.
    final container = await pumpApp(tester);
    final ocioId = container.read(appDataProvider).categoryNamed('Ocio')!.id;
    appRouter.go(RouteNames.categoryDetailOf(ocioId));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryDetailPage), findsOneWidget);

    await tester.tap(find.text('Presupuesto').last);
    await tester.pumpAndSettle();
    final card = find.widgetWithText(BudgetCard, 'Ocio');
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: card, matching: find.text('Ocio')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Eliminar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(container.read(appDataProvider).categoryNamed('Ocio'), isNull);

    await tester.tap(find.text('Inicio').last);
    await tester.pumpAndSettle();
    expect(find.byType(CategoryDetailPage), findsNothing);
    expect(find.text('gastado este mes'), findsOneWidget);

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('el gasto se guarda, aparece bajo HOY y baja el saldo', (
    tester,
  ) async {
    await AccountRepositoryImpl(db).create(
      name: 'Efectivo',
      kind: 'Dinero en mano',
      iconKey: 'money',
      initialBalance: 200,
    );
    final container = await pumpApp(tester);

    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    expect(find.text('Nuevo gasto'), findsOneWidget);

    await tester.enterText(find.byKey(amountFieldKey), '50');
    await tester.pumpAndSettle();
    // Hay que repintar entre pulsaciones para que los chips reaccionen.
    await tester.tap(find.text('Comida'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Efectivo'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Guardar gasto'));
    await tester.pumpAndSettle();

    expect(find.text('Buscar gasto…'), findsOneWidget);
    expect(find.text('HOY'), findsOneWidget);
    expect(find.text('Comida · Efectivo'), findsOneWidget);
    expect(container.read(appDataProvider).patrimonio, 150);

    // Y el formulario vuelve limpio. El controlador del campo no se entera solo
    // de que `save()` ha vaciado el estado: sin la sincronización, al volver
    // aquí seguiría escrito el importe del gasto anterior.
    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    expect(find.text('50'), findsNothing);
    expect(find.text('0'), findsOneWidget, reason: 'el cero de la pista');

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('cerrar y reabrir «Nuevo gasto» enseña el borrador', (
    tester,
  ) async {
    // El estado sobrevive a la pantalla: si los campos no lo enseñan, se
    // guarda un importe que no se ve.
    final container = await pumpApp(tester);
    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(amountFieldKey), '1250');
    await tester.enterText(find.byType(AppInput), 'Taxi');
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(AppIcons.x));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();

    expect(container.read(addExpenseProvider).amount, '1250');
    expect(find.text('1.250'), findsOneWidget);
    expect(find.text('Taxi'), findsOneWidget);

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('guardar a medias dice qué falta y no guarda', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Escribe un importe'), findsNothing);

    await tester.tap(find.text('Guardar gasto'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Escribe un importe'), findsOneWidget);
    expect(find.textContaining('Elige una categoría'), findsOneWidget);

    // Cada línea se retira al cumplirla.
    await tester.enterText(find.byKey(amountFieldKey), '5');
    await tester.pumpAndSettle();
    expect(find.textContaining('Escribe un importe'), findsNothing);
    expect(find.textContaining('Elige una categoría'), findsOneWidget);
    expect(await ExpenseRepositoryImpl(db).count(), 0);

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('el gasto recién guardado se ve aunque hubiera filtros', (
    tester,
  ) async {
    await AccountRepositoryImpl(
      db,
    ).create(name: 'Efectivo', kind: '', iconKey: 'money', initialBalance: 200);
    await pumpApp(tester);
    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(AppInput), 'xyz');
    await tester.tap(find.text('Hogar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(amountFieldKey), '7');
    await tester.enterText(find.byType(AppInput), 'Helado');
    // La única cuenta ya viene elegida: solo se toca la categoría.
    await tester.tap(find.text('Comida'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar gasto'));
    await tester.pumpAndSettle();

    expect(find.text('Helado'), findsOneWidget);
    expect(find.text('xyz'), findsNothing, reason: 'el buscador se vacía');

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('sin resultados se pueden quitar los filtros', (tester) async {
    await ExpenseRepositoryImpl(db).create(
      date: testNow,
      description: 'Pan',
      categoryId:
          (await db.query('categories', limit: 1)).single['id']! as String,
      accountId: null,
      amount: 2,
    );
    await pumpApp(tester);
    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(AppInput), 'xyz');
    await tester.pumpAndSettle();
    expect(find.text('Pan'), findsNothing);

    await tester.tap(find.text('Quitar filtros'));
    await tester.pumpAndSettle();
    expect(find.text('Pan'), findsOneWidget);
    expect(find.text('xyz'), findsNothing);

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('crear la cuenta que faltaba devuelve al gasto a medias', (
    tester,
  ) async {
    final container = await pumpApp(tester);
    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(amountFieldKey), '50');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear cuenta'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Crear cuenta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(AppInput).first, 'Efectivo');
    await tester.ensureVisible(find.text('Guardar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Nuevo gasto'), findsOneWidget);
    expect(find.text('50'), findsOneWidget);
    expect(
      container.read(addExpenseProvider).accountId,
      container.read(appDataProvider).accounts.single.id,
    );

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('una categoría sin presupuesto no habla de lo que queda', (
    tester,
  ) async {
    final id = (await db.query('categories', limit: 1)).single['id']! as String;
    await db.update(
      'categories',
      {'budget': 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    await ExpenseRepositoryImpl(db).create(
      date: testNow,
      description: 'Pan',
      categoryId: id,
      accountId: null,
      amount: 20,
    );
    await pumpApp(tester);
    await tester.tap(find.text('Presupuesto'));
    await tester.pumpAndSettle();
    final card = find.byType(BudgetCard).first;
    expect(
      find.descendant(of: card, matching: find.text('Sin presupuesto')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.textContaining('Quedan')),
      findsNothing,
    );
    expect(
      find.descendant(of: card, matching: find.byType(MeterBar)),
      findsNothing,
    );

    appRouter.go(RouteNames.categoryDetailOf(id));
    await tester.pumpAndSettle();
    expect(find.text('Sin presupuesto'), findsOneWidget);

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('la leyenda de categorías aprovecha todo el ancho', (
    tester,
  ) async {
    // La tarjeta solo existe con gasto: sin total, Inicio saca la pantalla
    // vacía.
    final accountId = await AccountRepositoryImpl(db).create(
      name: 'Efectivo',
      kind: 'Dinero en mano',
      iconKey: 'money',
      initialBalance: 1000,
    );
    final categoryId =
        (await db.query('categories', limit: 1)).single['id']! as String;
    await ExpenseRepositoryImpl(db).create(
      date: testNow,
      description: 'Compra',
      categoryId: categoryId,
      accountId: accountId,
      amount: 250,
    );

    // En tableta es donde más ancho se perdía, así que se comprueban las dos.
    for (final size in [const Size(390, 844), const Size(768, 1024)]) {
      final container = await pumpApp(tester, size: size);
      final motivo = '${size.width.toInt()} dp';

      // La dona y la leyenda iban las dos a `flex: 1`: la fila se partía por la
      // mitad y lo que la dona no gastaba se quedaba muerto al final. Se mide
      // por el borde derecho del porcentaje, que va pegado al final de su fila.
      final fila = find
          // El `LayoutBuilder` y no la fila: si los nombres no caben al lado,
          // la leyenda baja y ya no hay fila que medir.
          .ancestor(
            of: find.byType(PieChart),
            matching: find.byType(LayoutBuilder),
          )
          .first;
      expect(
        tester.getRect(find.text('100%')).right,
        closeTo(tester.getRect(fila).right, 0.01),
        reason: 'hueco muerto a la derecha, $motivo',
      );

      // El nombre ocupa lo que pide el más largo, topado a la mitad de lo que
      // comparte con el importe. Se comprueba la invariante y no «Transporte
      // cabe»: aquí no se descarga ninguna tipografía y con la de repuesto los
      // nombres miden otra cosa.
      final nombres = container
          .read(appDataProvider)
          .categories
          .map((c) => c.name)
          .toList();
      var ancho = 0.0;
      for (final nombre in nombres) {
        final finder = find.descendant(
          of: find.byType(HomePage),
          matching: find.text(nombre),
        );
        final caja = tester.getRect(finder).width;
        if (ancho == 0) {
          ancho = caja;
        } else {
          expect(
            caja,
            closeTo(ancho, 0.01),
            reason: 'la columna del nombre no es una, $motivo',
          );
        }
      }

      // Y ninguno se corta salvo que haya topado con la mitad. `takeException`
      // no ve una elisión: hay que preguntarle al párrafo.
      for (final nombre in nombres) {
        final finder = find.descendant(
          of: find.byType(HomePage),
          matching: find.text(nombre),
        );
        final texto = tester.widget<Text>(finder);
        final estilo = DefaultTextStyle.of(
          tester.element(finder),
        ).style.merge(texto.style);
        expect(
          estilo.fontFamily,
          isNotNull,
          reason: 'se mide con la del tema, $motivo',
        );
        final pintado = textWidth(
          nombre,
          style: estilo,
          scaler: MediaQuery.textScalerOf(tester.element(finder)),
          direction: TextDirection.ltr,
        );
        if (pintado <= ancho) {
          expect(
            tester.renderObject<RenderParagraph>(finder).didExceedMaxLines,
            isFalse,
            reason: '«$nombre» se corta cabiendo, $motivo',
          );
        }
      }
    }
  });

  testWidgets('las muestras de color caben en el formulario', (tester) async {
    // La matriz de `responsive_test.dart` no vale para esto: `takeException()`
    // ve un `RenderFlex` desbordado, pero el selector es un `Wrap` y un punto
    // que no cabe se va a la fila siguiente o se sale sin quejarse.
    await pumpApp(tester, size: const Size(320, 568));

    await tester.tap(find.text('Presupuesto'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(BudgetsPage),
        matching: find.byIcon(AppIcons.plusCircle),
      ),
    );
    await tester.pumpAndSettle();

    final swatches = find.descendant(
      of: find.byType(CategoryForm),
      matching: find.byWidgetPredicate(_colorSwatch),
    );
    expect(swatches, findsNWidgets(AppColors.categoryPalette.length));

    // Ninguna se sale del formulario por la derecha, que es por donde el `Wrap`
    // desborda cuando el punto es demasiado grande para el ancho disponible.
    final form = tester.getRect(find.byType(CategoryForm));
    for (var i = 0; i < swatches.evaluate().length; i++) {
      expect(
        tester.getRect(swatches.at(i)).right,
        lessThanOrEqualTo(form.right),
        reason: 'muestra $i',
      );
    }

    // El anillo es casi blanco: pegado a una muestra clara no se vería. Tiene
    // que quedar hueco.
    final last = swatches.at(AppColors.categoryPalette.length - 1);
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    await tester.tap(last);
    await tester.pumpAndSettle();

    final ring = find
        .ancestor(of: last, matching: find.byType(Container))
        .first;
    final decoration =
        tester.widget<Container>(ring).decoration! as BoxDecoration;
    final stroke = (decoration.border! as Border).top;
    expect(stroke.color, AppColors.text);
    // Y el anillo sobresale más que su propio grosor: la diferencia de más es
    // el hueco, y sin él el anillo casi blanco se fundiría con la muestra.
    final margen =
        (tester.getRect(ring).width - tester.getRect(last).width) / 2;
    expect(margen, greaterThan(stroke.width));

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('un color de fuera de la paleta se conserva y se ofrece', (
    tester,
  ) async {
    await db.update(
      'categories',
      {'color': 0xFFFFFFFF},
      where: 'name = ?',
      whereArgs: ['Hogar'],
    );
    await pumpApp(tester);
    await tester.tap(find.text('Presupuesto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hogar'));
    await tester.pumpAndSettle();

    final swatches = find.descendant(
      of: find.byType(CategoryForm),
      matching: find.byWidgetPredicate(_colorSwatch),
    );
    // Sigue ahí después de probar otro: se puede volver atrás.
    expect(swatches, findsNWidgets(AppColors.categoryPalette.length + 1));
    await tester.ensureVisible(swatches.first);
    await tester.pumpAndSettle();
    await tester.tap(swatches.first);
    await tester.pumpAndSettle();
    expect(swatches, findsNWidgets(AppColors.categoryPalette.length + 1));

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('el Historial sin ningún gasto lleva a registrar el primero', (
    tester,
  ) async {
    await pumpApp(tester);
    appRouter.go(RouteNames.history);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Registrar el primero'));
    await tester.pumpAndSettle();
    expect(find.text('Nuevo gasto'), findsOneWidget);

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });

  testWidgets('de Presupuesto al detalle, y del detalle a editar', (
    tester,
  ) async {
    await pumpApp(tester, size: const Size(320, 568));
    await tester.tap(find.text('Presupuesto'));
    await tester.pumpAndSettle();
    final card = find.widgetWithText(BudgetCard, 'Compras');
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver gastos'));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryDetailPage), findsOneWidget);

    // Volver lleva a la lista de la que se salió, no a Inicio.
    await tester.tap(find.byTooltip('Volver'));
    await tester.pumpAndSettle();
    expect(find.byType(BudgetsPage), findsOneWidget);

    // Desde el detalle de Inicio, «Editar» abre el formulario y a la vista.
    final id =
        (await db.query(
              'categories',
              where: 'name = ?',
              whereArgs: ['Salud'],
            )).single['id']!
            as String;
    for (final route in [
      RouteNames.categoryDetailOf(id),
      RouteNames.budgetDetailOf(id),
    ]) {
      appRouter.go(route);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      expect(find.byType(BudgetsPage), findsOneWidget, reason: route);
      final form = tester.getRect(find.byType(CategoryForm));
      expect(form.top, inInclusiveRange(0, 400), reason: route);
      expect(find.widgetWithText(AppInput, 'Salud'), findsOneWidget);
      await tester.ensureVisible(find.text('Cancelar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
    }

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });
}

/// Una muestra de color del selector: el único círculo **relleno** que hay
/// dentro del formulario de categoría. Los chips de icono son píldoras, y el
/// anillo de selección es otro círculo, pero sin color.
bool _colorSwatch(Widget w) =>
    w is Container &&
    w.decoration is BoxDecoration &&
    (w.decoration! as BoxDecoration).shape == BoxShape.circle &&
    (w.decoration! as BoxDecoration).color != null;

/// El recuadro que agrupa la categoría en edición con su formulario, que es el
/// único con el borde en acento.
bool _accentFramed(Widget w) =>
    w is Container &&
    w.decoration is BoxDecoration &&
    ((w.decoration! as BoxDecoration).border as Border?)?.top.color ==
        AppColors.accent400;
