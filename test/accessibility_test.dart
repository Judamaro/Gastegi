import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastegi/app/app.dart';
import 'package:gastegi/app/router/app_router.dart';
import 'package:gastegi/app/router/route_names.dart';
import 'package:gastegi/app/state/app_data_notifier.dart';
import 'package:gastegi/app/theme/app_colors.dart';
import 'package:gastegi/features/accounts/data/repositories/account_repository_impl.dart';
import 'package:gastegi/features/expenses/data/repositories/expense_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/test_db.dart';

/// Lo que nota quien usa un lector de pantalla o no acierta a la primera.
///
/// Nada de esto falla al compilar ni se ve en una captura: un botón sin nombre
/// se pinta igual que uno que lo tiene.
void main() {
  setUpAll(initTestLocale);

  late Database db;
  setUp(() async => db = await openTestDb());
  tearDown(() async => db.close());

  Future<ProviderContainer> pumpApp(WidgetTester tester, Size size) async {
    final accounts = AccountRepositoryImpl(db);
    late String account;
    for (final name in ['Efectivo', 'Visa', 'Vieja']) {
      account = await accounts.create(
        name: name,
        kind: 'Cuenta',
        iconKey: 'money',
        initialBalance: 100,
      );
    }
    await accounts.setArchived(account, true);
    final category =
        (await db.query(
              'categories',
              where: 'name = ?',
              whereArgs: ['Ocio'],
            )).single['id']!
            as String;
    for (final (date, amount) in [
      (testNow, 190.0),
      (DateTime(2026, 8, 3), 20.0),
      (DateTime(2026, 7, 5), 50.0),
    ]) {
      await ExpenseRepositoryImpl(db).create(
        date: date,
        description: 'Plan',
        categoryId: category,
        accountId: account,
        amount: amount,
      );
    }
    tester.view.physicalSize = size * 3;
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
    await tester.pumpAndSettle();
    return container;
  }

  for (final size in const [Size(390, 844), Size(320, 568), Size(1280, 800)]) {
    testWidgets('todo se puede tocar y tiene nombre, $size', (tester) async {
      final handle = tester.ensureSemantics();
      final container = await pumpApp(tester, size);

      Future<void> check(String screen) async {
        await tester.pumpAndSettle();
        for (final guideline in [
          androidTapTargetGuideline,
          labeledTapTargetGuideline,
        ]) {
          final result = await guideline.evaluate(tester);
          expect(result.passed, isTrue, reason: '$screen: ${result.reason}');
        }
      }

      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await check('Inicio');
      await tester.drag(
        find.byType(SingleChildScrollView).last,
        const Offset(0, -400),
      );
      await check('Inicio, más abajo');

      appRouter.go(RouteNames.history);
      await check('Historial');
      await tap(find.text('Plan').first);
      await check('Gasto abierto');

      appRouter.go(RouteNames.accounts);
      await check('Cuentas');
      await tap(find.text('Archivadas (1)'));
      await check('Archivadas');
      await tap(find.text('Transferir entre cuentas'));
      await check('Transferencia');
      await tap(find.text('Efectivo').first);
      await check('Editar cuenta');

      appRouter.go(RouteNames.budgets);
      await check('Presupuestos');
      await tester.tap(find.text('Ocio').first);
      await check('Editar categoría');
      await tester.tap(find.byTooltip('Nueva categoría'));
      await check('Nueva categoría');

      final ocio = container
          .read(appDataProvider)
          .categories
          .firstWhere((c) => c.name == 'Ocio');
      appRouter.go(RouteNames.categoryDetailOf(ocio.id));
      await check('Detalle');

      await tester.tap(find.text('Agregar'));
      await check('Nuevo gasto');

      appRouter.go(RouteNames.home);
      await tester.pumpAndSettle();
      handle.dispose();
    });
  }

  testWidgets('se anuncia lo elegido, los campos y las gráficas', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester, const Size(390, 844));

    expect(
      find.bySemanticsLabel(
        RegExp('El día de más gasto fue el 12 de agosto: 190,00'),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('Julio: 50,00.*Agosto: 210,00')),
      findsOneWidget,
    );

    appRouter.go(RouteNames.history);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text('Todas')),
      isSemantics(label: 'Todas', isButton: true, isSelected: true),
    );
    expect(
      tester.getSemantics(find.text('Ocio').first),
      isSemantics(label: 'Ocio', isButton: true, isSelected: false),
    );

    appRouter.go(RouteNames.accounts);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Efectivo'));
    await tester.pumpAndSettle();
    // El campo dice su rótulo, también al enfocarlo.
    final campo = find.byType(EditableText).first;
    expect(tester.getSemantics(campo).label, contains('Nombre'));
    await tester.tap(campo);
    await tester.pumpAndSettle();
    expect(tester.getSemantics(campo).label, contains('Nombre'));

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
    handle.dispose();
  });

  test('los grises de texto llegan a 4,5:1', () {
    double ratio(Color a, Color b) =>
        (a.computeLuminance() + 0.05) / (b.computeLuminance() + 0.05);
    for (final background in [AppColors.bg, AppColors.surface]) {
      for (final text in [
        AppColors.neutral400,
        AppColors.neutral500,
        AppColors.accent,
        AppColors.warning,
        AppColors.danger,
      ]) {
        expect(ratio(text, background), greaterThanOrEqualTo(4.5));
      }
    }
  });
}
