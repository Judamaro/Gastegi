import 'package:flutter_test/flutter_test.dart';
import 'package:gastegi/core/utils/date_utils.dart';

import '../../helpers/test_db.dart';

void main() {
  setUpAll(initTestLocale);

  test('dayKey y monthKey usan el formato de la BD', () {
    expect(dayKey(DateTime(2026, 8, 12)), '2026-08-12');
    expect(monthKey(DateTime(2026, 8, 12)), '2026-08');
  });

  test('sameDayPrevMonth compara tramos equivalentes', () {
    expect(sameDayPrevMonth(DateTime(2026, 8, 12)), DateTime(2026, 7, 12));
    expect(sameDayPrevMonth(DateTime(2026, 1, 5)), DateTime(2025, 12, 5));
    // El 30 de marzo no existe en febrero.
    expect(sameDayPrevMonth(DateTime(2026, 3, 30)), DateTime(2026, 2, 28));
    // Fin de mes contra fin de mes, aunque el otro sea más largo.
    expect(sameDayPrevMonth(DateTime(2026, 2, 28)), DateTime(2026, 1, 31));
  });

  test('daysInMonth acierta en meses cortos y en febrero bisiesto', () {
    expect(daysInMonth(DateTime(2026, 2)), 28);
    expect(daysInMonth(DateTime(2024, 2)), 29);
    expect(daysInMonth(DateTime(2026, 4)), 30);
    expect(daysInMonth(DateTime(2026, 8)), 31);
  });

  test('addMonths cruza el fin de año en los dos sentidos', () {
    expect(addMonths(DateTime(2026), -1), DateTime(2025, 12));
    expect(addMonths(DateTime(2026, 12), 1), DateTime(2027));
    expect(addMonths(DateTime(2026, 8), -5), DateTime(2026, 3));
  });

  test('daysBefore no se desplaza al cambiar de mes', () {
    expect(daysBefore(DateTime(2026, 8, 3), 6), DateTime(2026, 7, 28));
  });
}
