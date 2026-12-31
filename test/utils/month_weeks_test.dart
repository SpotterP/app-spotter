import 'package:app_spotter/utils/month_weeks.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('las semanas de diciembre de 2026 van de lunes a lunes e incluyen los bordes', () {
    final weeks = weeksOfMonth(DateTime(2026, 12));

    expect(weeks.first, DateTime(2026, 11, 30));
    expect(weeks.last, DateTime(2026, 12, 28));
    expect(weeks, hasLength(5));
  });

  test('un mes que empieza en lunes no lleva la semana anterior', () {
    expect(weeksOfMonth(DateTime(2026, 6)).first, DateTime(2026, 6, 1));
  });

  test('el rango de una semana dice los dos meses solo si cambia', () {
    expect(weekRange(DateTime(2026, 12, 7)), 'Del 7 al 13 de diciembre');
    expect(weekRange(DateTime(2026, 12, 28)), 'Del 28 de diciembre al 3 de enero');
  });
}
