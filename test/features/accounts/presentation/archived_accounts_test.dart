import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gastegi/app/app.dart';
import 'package:gastegi/app/router/app_router.dart';
import 'package:gastegi/app/router/route_names.dart';
import 'package:gastegi/core/utils/screen.dart';
import 'package:gastegi/core/widgets/secondary_button.dart';
import 'package:gastegi/features/accounts/data/repositories/account_repository_impl.dart';

import '../../../helpers/test_db.dart';

void main() {
  setUpAll(initTestLocale);

  testWidgets('las archivadas salen plegadas y se restauran', (tester) async {
    final db = await openTestDb();
    addTearDown(db.close);
    final repo = AccountRepositoryImpl(db);
    final id = await repo.create(
      name: 'Visa',
      kind: '',
      iconKey: 'creditCard',
      initialBalance: 50,
    );
    await repo.setArchived(id, true);
    // El peor caso: pantalla pequeña y el texto al máximo.
    tester.view.physicalSize = const Size(320, 568) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.localesTestValue = const [Locale('es')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final container = await buildLoadedContainer(db);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const GastegiApp(),
      ),
    );
    appRouter.go(RouteNames.accounts);
    await tester.pumpAndSettle();

    expect(find.text('Visa'), findsNothing);
    await tester.ensureVisible(find.text('Archivadas (1)'));
    await tester.tap(find.text('Archivadas (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Visa'), findsOneWidget);
    final boton = find.widgetWithText(SecondaryButton, 'Restaurar');
    expect(tester.getSize(boton).height, greaterThanOrEqualTo(kMinTouchTarget));

    await tester.ensureVisible(boton);
    await tester.tap(boton);
    await tester.pumpAndSettle();
    expect(find.textContaining('Archivadas'), findsNothing);
    expect(find.text('Visa'), findsOneWidget);
    expect(tester.takeException(), isNull);

    appRouter.go(RouteNames.home);
    await tester.pumpAndSettle();
  });
}
