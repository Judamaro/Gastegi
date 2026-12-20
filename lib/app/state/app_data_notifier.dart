import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gastegi/app/state/app_data.dart';
import 'package:gastegi/core/utils/clock.dart';
import 'package:gastegi/core/utils/date_utils.dart';
import 'package:gastegi/features/accounts/data/repositories/account_repository_impl.dart';
import 'package:gastegi/features/categories/data/repositories/category_repository_impl.dart';
import 'package:gastegi/features/expenses/data/repositories/expense_repository_impl.dart';
import 'package:meta/meta.dart';

/// Los datos de la app y el **único** punto de escritura.
///
/// Toda escritura recarga la foto entera. Con estos volúmenes cuesta
/// microsegundos y elimina una clase completa de bugs: `Account.balance` es
/// una columna derivada que cambia al crear un gasto, así que refrescar solo
/// "lo que has tocado" dejaría saldos viejos en pantalla **sin lanzar ningún
/// error**.
class AppDataNotifier extends Notifier<AppData> {
  bool _busy = false;

  @override
  AppData build() => AppData.empty(ref.read(clockProvider)());

  /// Repuebla desde la BD. Es también lo que habrá que llamar al terminar un
  /// pull cuando exista sincronización con la nube.
  Future<void> load() async {
    final now = ref.read(clockProvider)();
    final today = dateOnly(now);
    final monthAnchor = monthStart(now);
    final windowStart = earliest(
      monthAnchor,
      daysBefore(today, AppData.windowPadDays),
    );

    final categoryRepo = ref.read(categoryRepositoryProvider);
    final accountRepo = ref.read(accountRepositoryProvider);
    final expenseRepo = ref.read(expenseRepositoryProvider);

    final accounts = await accountRepo.all(includeArchived: true);

    state = AppData(
      categories: await categoryRepo.all(),
      accounts: [
        for (final a in accounts)
          if (!a.archived) a,
      ],
      archivedAccounts: [
        for (final a in accounts)
          if (a.archived) a,
      ],
      window: await expenseRepo.since(windowStart),
      monthlySums: await expenseRepo.monthlyTotalsByCategory(
        from: addMonths(monthAnchor, -AppData.monthsBack),
      ),
      prevTotal: await expenseRepo.totalBetween(
        addMonths(monthAnchor, -1),
        sameDayPrevMonth(today),
      ),
      expenseCount: await expenseRepo.count(),
      firstExpenseDate: await expenseRepo.firstDate(),
      lastAccountId: await expenseRepo.lastAccountId(),
      today: today,
      monthAnchor: monthAnchor,
    );
  }

  /// Ejecuta [op] y recarga. Devuelve `false` —sin tocar nada— si ya había
  /// otra escritura en curso.
  ///
  /// El cerrojo es de toda la aplicación y tiene que seguir siéndolo: es lo
  /// que evita que un doble toque en "Guardar" cree dos filas. Si cada
  /// funcionalidad tuviera el suyo, el bug volvería.
  ///
  /// El retorno es de mirada obligatoria, y por eso lleva `@useResult`. Un
  /// `op` que no llega a correr deja intactas las variables que iba a
  /// rellenar: un `failure` que se queda a `null` **no** significa "ha ido
  /// bien", significa "no ha pasado nada". Darlo por bueno cierra el
  /// formulario descartando lo tecleado sin haber guardado, y nada falla.
  @useResult
  Future<bool> write(Future<void> Function() op) async {
    if (_busy) return false;
    _busy = true;
    try {
      await op();
      await load();
      return true;
    } finally {
      _busy = false;
    }
  }
}

final appDataProvider = NotifierProvider<AppDataNotifier, AppData>(
  AppDataNotifier.new,
);
