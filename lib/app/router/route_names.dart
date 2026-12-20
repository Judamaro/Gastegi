/// Rutas de la aplicación, en un solo sitio para no repetir cadenas sueltas.
abstract final class RouteNames {
  static const String home = '/home';
  static const String history = '/history';
  static const String accounts = '/accounts';

  /// Marca de que a [accounts] se ha llegado desde «Nuevo gasto» por no tener
  /// ninguna cuenta: al crear la primera se vuelve al gasto a medias.
  static const String returnToExpense = 'expense';
  static const String accountsForExpense = '$accounts?$returnToExpense=1';

  static const String budgets = '/budgets';

  /// Nuevo gasto. Vive fuera del shell: es la única pantalla que oculta la
  /// barra de pestañas.
  static const String addExpense = '/add';

  /// Corregir un gasto. El gasto viaja en `extra`: puede ser de un mes que no
  /// está en memoria, y volver a buscarlo por id sería leerlo dos veces.
  static const String editExpense = '/edit';

  /// El segmento, una sola vez: escrito en los dos sitios, cambiar uno deja
  /// el otro apuntando a una ruta que no existe **sin error de compilación**.
  static const String _categories = 'categories';

  /// Detalle de una categoría, anidado bajo [home] y bajo [budgets].
  static const String categoryDetail = '$_categories/:id';

  /// Ruta al detalle de la categoría [id].
  ///
  /// Por id y no por nombre: el nombre lo escribe el usuario, se puede
  /// renombrar desde Presupuestos, y una ruta abierta en la otra rama del
  /// shell se quedaría apuntando a algo que ya no existe. El id además es un
  /// UUID, así que no hace falta escaparlo.
  static String categoryDetailOf(String id) => '$home/$_categories/$id';

  /// El mismo detalle, abierto desde Presupuestos: la pestaña sigue encendida y
  /// volver lleva a la lista de la que se salió.
  static String budgetDetailOf(String id) => '$budgets/$_categories/$id';
}
