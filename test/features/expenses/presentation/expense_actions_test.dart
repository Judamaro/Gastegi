import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastegi/app/app.dart';
import 'package:gastegi/app/router/app_router.dart';
import 'package:gastegi/app/router/route_names.dart';
import 'package:gastegi/app/state/app_data_notifier.dart';
import 'package:gastegi/app/state/expense_actions_notifier.dart';
import 'package:gastegi/app/widgets/expense_row.dart';
import 'package:gastegi/features/accounts/data/repositories/account_repository_impl.dart';
import 'package:gastegi/features/expenses/data/repositories/expense_repository_impl.dart';
import 'package:gastegi/features/expenses/presentation/providers/add_expense_notifier.dart';
import 'package:gastegi/features/expenses/presentation/widgets/amount_field.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../helpers/test_db.dart';

/// Corregir, eliminar y deshacer un gasto, por la pantalla y con SQLite real.
void main() {
  setUpAll(initTestLocale);

  late Database db;
  late ExpenseRepositoryImpl expenses;
  late AccountRepositoryImpl accounts;
  late String cash;
  late String card;
  late Map<String, String> categories;

  setUp(() async {
    db = await openTestDb();
    expenses = ExpenseRepositoryImpl(db);
    accounts = AccountRepositoryImpl(db);
    cash = await accounts.create(
      name: 'Efectivo',
      kind: '',
      iconKey: 'money',
      initialBalance: 100,
    );
    card = await accounts.create(
      name: 'Visa',
      kind: '',
      iconKey: 'creditCard',
      initialBalance: 100,
    );
    categories = {
      for (final r in await db.query('categories'))
        r['name']! as String: r['id']! as String,
    };
  });
  tearDown(() async => db.close());

  Future<String> add(String desc, double amount, {String? account}) =>
      expenses.create(
        date: testNow,
        description: desc,
        categoryId: categories['Comida']!,
        accountId: account ?? cash,
        amount: amount,
      );

  Future<Map<String, double>> balances() async => {
    for (final a in await accounts.all(includeArchived: true))
      a.name: a.balance,
  };

  Future<ProviderContainer> pumpHistory(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = const [Locale('es')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final container = await buildLoadedContainer(db);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const GastegiApp(),
      ),
    );
    appRouter.go(RouteNames.history);
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> leave(WidgetTester tester) async {
    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  }

  test('corregir mueve el saldo de una cuenta a la otra', () async {
    final id = await add('Pan', 30);
    await expenses.update(
      id,
      date: DateTime(2026, 7),
      description: 'Pan',
      categoryId: categories['Ocio']!,
      accountId: card,
      amount: 10,
    );
    expect(await balances(), {'Efectivo': 100, 'Visa': 90});
  });

  test('eliminar y deshacer deja el saldo y el gasto como estaban', () async {
    final id = await add('Pan', 30);
    await expenses.softDelete(id);
    expect(await balances(), {'Efectivo': 100, 'Visa': 100});
    expect(await expenses.count(), 0);

    await expenses.restore(id);
    expect(await balances(), {'Efectivo': 70, 'Visa': 100});
    expect((await expenses.since(testNow)).single.id, id);
  });

  testWidgets('editar rellena el formulario, guarda y vuelve', (tester) async {
    await add('Pan', 30);
    final container = await pumpHistory(tester);
    // Un gasto nuevo a medias: corregir otro no lo puede pisar.
    container.read(addExpenseProvider.notifier).setAmount('7');

    await tap(tester, 'Pan');
    await tap(tester, 'Editar');
    expect(find.text('Editar gasto'), findsOneWidget);
    expect(find.text('30,00'), findsOneWidget);

    await tester.enterText(find.byKey(amountFieldKey), '12,5');
    await tap(tester, 'Transporte');
    await tap(tester, 'Guardar cambios');

    expect(find.text('Buscar gasto…'), findsOneWidget);
    expect(find.text('Transporte · Efectivo'), findsOneWidget);
    expect(await balances(), {'Efectivo': 87.5, 'Visa': 100});
    expect(await expenses.count(), 1);
    expect(container.read(addExpenseProvider).amount, '7');
    await leave(tester);
  });

  testWidgets('cerrar la edición descarta lo tecleado', (tester) async {
    await add('Pan', 30);
    await pumpHistory(tester);
    await tap(tester, 'Pan');
    await tap(tester, 'Editar');
    await tester.enterText(find.byKey(amountFieldKey), '99');
    await tester.pumpAndSettle();
    appRouter.pop();
    await tester.pumpAndSettle();

    await tap(tester, 'Pan');
    await tap(tester, 'Editar');
    expect(find.text('30,00'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('el nombre por defecto sigue a la categoría nueva', (
    tester,
  ) async {
    await add('Comida', 30);
    await pumpHistory(tester);
    await tester.tap(find.byType(ExpenseRow));
    await tester.pumpAndSettle();
    await tap(tester, 'Editar');
    await tap(tester, 'Transporte');
    await tap(tester, 'Guardar cambios');
    expect((await expenses.since(testNow)).single.desc, 'Transporte');
    await leave(tester);
  });

  testWidgets('corregir conserva la cuenta archivada', (tester) async {
    await add('Pan', 30, account: card);
    await accounts.setArchived(card, true);
    await pumpHistory(tester);
    await tap(tester, 'Pan');
    await tap(tester, 'Editar');
    expect(find.text('Visa (inactiva)'), findsOneWidget);

    await tester.enterText(find.byKey(amountFieldKey), '20');
    await tap(tester, 'Guardar cambios');
    expect((await expenses.since(testNow)).single.accountId, card);
    expect((await balances())['Visa'], 80);
    await leave(tester);
  });

  testWidgets('el aviso de deshacer queda en el sitio de la fila', (
    tester,
  ) async {
    for (final d in ['Uno', 'Dos', 'Tres']) {
      await add(d, 10);
    }
    // Fijadas: creadas seguidas, caerían en el mismo milisegundo.
    for (final (i, d) in ['Uno', 'Dos', 'Tres'].indexed) {
      await db.update(
        'expenses',
        {'created_at': i},
        where: 'description = ?',
        whereArgs: [d],
      );
    }
    final container = await pumpHistory(tester);
    await tap(tester, 'Dos');
    await tap(tester, 'Eliminar');

    expect(find.text('Dos'), findsNothing);
    expect(container.read(appDataProvider).total, 20);
    final aviso = tester.getCenter(find.text('Gasto eliminado')).dy;
    expect(aviso, greaterThan(tester.getCenter(find.text('Tres')).dy));
    expect(aviso, lessThan(tester.getCenter(find.text('Uno')).dy));

    await tap(tester, 'Deshacer');
    expect(find.text('Dos'), findsOneWidget);
    expect(find.text('Gasto eliminado'), findsNothing);
    expect(await balances(), {'Efectivo': 70, 'Visa': 100});
    await leave(tester);
  });

  testWidgets('salir de la pestaña retira el deshacer', (tester) async {
    await add('Pan', 30);
    await pumpHistory(tester);
    await tap(tester, 'Pan');
    await tap(tester, 'Eliminar');
    await tap(tester, 'Cuentas');
    await tap(tester, 'Historial');
    expect(find.text('Deshacer'), findsNothing);
    expect(await expenses.count(), 0);
    await leave(tester);
  });

  testWidgets('la fila que se abre queda entera a la vista', (tester) async {
    for (var d = 1; d <= 12; d++) {
      await expenses.create(
        date: DateTime(2026, 8, d),
        description: 'Gasto $d',
        categoryId: categories['Comida']!,
        accountId: cash,
        amount: 1,
      );
    }
    await pumpHistory(tester);
    final lista = tester.getRect(find.byType(CustomScrollView));

    // El último que se ve, pegado a la barra de pestañas.
    final visibles = [
      for (var d = 12; d > 0; d--)
        if (find.text('Gasto $d').hitTestable().evaluate().isNotEmpty) d,
    ];
    await tap(tester, 'Gasto ${visibles.last}');
    final editar = tester.getRect(find.text('Editar'));
    expect(editar.bottom, lessThanOrEqualTo(lista.bottom));

    // Y el primero, tras eliminar uno que queda justo encima.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -120));
    await tester.pumpAndSettle();
    final arriba = [
      for (var d = 12; d > 0; d--)
        if (find.text('Gasto $d').hitTestable().evaluate().isNotEmpty) d,
    ];
    await tap(tester, 'Gasto ${arriba.first}');
    await tap(tester, 'Eliminar');
    await tap(tester, 'Gasto ${arriba[1]}');
    expect(
      tester.getRect(find.text('Gasto ${arriba[1]}')).top,
      greaterThanOrEqualTo(lista.top),
    );
    expect(find.text('Editar').hitTestable(), findsOneWidget);
    await leave(tester);
  });

  testWidgets('las flechas recorren los meses hasta el primer gasto', (
    tester,
  ) async {
    await add('Pan', 30);
    await expenses.create(
      date: DateTime(2026, 6, 10),
      description: 'Viejo',
      categoryId: categories['Comida']!,
      accountId: cash,
      amount: 12,
    );
    await pumpHistory(tester);
    expect(find.text('Agosto 2026'), findsOneWidget);
    expect(find.text('1 gasto'), findsOneWidget);

    final atras = find.bySemanticsLabel('Mes anterior');
    await tester.tap(atras);
    await tester.pumpAndSettle();
    expect(find.text('Julio 2026'), findsOneWidget);
    expect(find.text('Aún no has registrado gastos en julio.'), findsOneWidget);
    expect(find.text('Últimos 7 días'), findsNothing);

    await tester.tap(atras);
    await tester.pumpAndSettle();
    expect(find.text('Viejo'), findsOneWidget);

    // Es el primero: de aquí no se pasa.
    await tester.tap(atras);
    await tester.pumpAndSettle();
    expect(find.text('Junio 2026'), findsOneWidget);

    // Un gasto de un mes cerrado se elimina y se recupera igual.
    await tap(tester, 'Viejo');
    await tap(tester, 'Eliminar');
    expect(find.text('Gasto eliminado'), findsOneWidget);
    expect(find.text('Viejo'), findsNothing);
    await tap(tester, 'Deshacer');
    expect(find.text('Viejo'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Mes siguiente'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Mes siguiente'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Mes siguiente'));
    await tester.pumpAndSettle();
    expect(find.text('Agosto 2026'), findsOneWidget);
    expect(find.text('Pan'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('la ruta de edición sin gasto no revienta', (tester) async {
    await pumpHistory(tester);
    appRouter.go(RouteNames.editExpense);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Nuevo gasto'), findsOneWidget);
    await leave(tester);
  });

  test('otra escritura retira el deshacer', () async {
    // Si no, se podría borrar la categoría ya vacía y luego devolverle un
    // gasto que ninguna pantalla sabría pintar.
    await add('Pan', 30);
    final container = await buildLoadedContainer(db);
    final provider = expenseActionsProvider(historyScope);
    container.listen(provider, (_, _) {});
    final pan = container.read(appDataProvider).window.single;
    await container.read(provider.notifier).delete(pan);
    expect(container.read(provider).deleted, pan);

    expect(
      await container.read(appDataProvider.notifier).write(() async {}),
      isTrue,
    );
    expect(container.read(provider).deleted, isNull);
  });

  testWidgets('también desde el detalle de la categoría', (tester) async {
    await add('Pan', 30);
    await pumpHistory(tester);
    appRouter.go(RouteNames.categoryDetailOf(categories['Comida']!));
    await tester.pumpAndSettle();
    await tap(tester, 'Pan');
    await tap(tester, 'Eliminar');
    expect(find.text('Gasto eliminado'), findsOneWidget);
    await tap(tester, 'Deshacer');
    expect(find.text('Pan'), findsOneWidget);
    await leave(tester);
  });
}
