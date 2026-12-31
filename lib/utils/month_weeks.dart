// Las semanas del calendario del historial: un mes cada vez, de lunes a domingo

const monthNames = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
  'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];

const weekdayShort = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];

const weekdayNames = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

// Cómo se nombra un día visto desde hoy: "Hoy", "Ayer", "El martes 29" o "El 9 de noviembre"
String dayName(DateTime date, DateTime now) {
  final days = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(date.year, date.month, date.day)).inDays;
  if (days == 0) return 'Hoy';
  if (days == 1) return 'Ayer';
  if (days > 1 && days < 7) return 'El ${weekdayNames[date.weekday - 1]} ${date.day}';
  final year = date.year == now.year ? '' : ' de ${date.year}';
  return 'El ${date.day} de ${monthNames[date.month - 1]}$year';
}

// "el 28 de diciembre", con el año si no es el de ahora
String longDate(DateTime date, DateTime now) =>
    'el ${date.day} de ${monthNames[date.month - 1]}${date.year == now.year ? '' : ' de ${date.year}'}';

String shortMonth(int month) => monthNames[month - 1].substring(0, 3);

// El lunes de la semana de esa fecha, sin hora. Se construye con año, mes y día para no
// descuadrarse con los cambios de hora
DateTime mondayOf(DateTime date) => DateTime(date.year, date.month, date.day - (date.weekday - 1));

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

// Los lunes de todas las semanas que tocan el mes
List<DateTime> weeksOfMonth(DateTime month) {
  final last = DateTime(month.year, month.month + 1, 0);
  final weeks = <DateTime>[];
  for (var monday = mondayOf(DateTime(month.year, month.month)); !monday.isAfter(last); monday = DateTime(monday.year, monday.month, monday.day + 7)) {
    weeks.add(monday);
  }
  return weeks;
}

// "Del 7 al 13 de diciembre" o "Del 28 de diciembre al 3 de enero"
String weekRange(DateTime monday) {
  final sunday = DateTime(monday.year, monday.month, monday.day + 6);
  final from = monday.month == sunday.month ? '' : ' de ${monthNames[monday.month - 1]}';
  return 'Del ${monday.day}$from al ${sunday.day} de ${monthNames[sunday.month - 1]}';
}
