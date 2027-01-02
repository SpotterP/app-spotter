// Fechas en español de los grupos. Sin intl para no depender de inicializar el idioma
const _weekdays = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];
const _months = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

// "jueves 7 de enero"
String longDay(DateTime date) => '${_weekdays[date.weekday - 1]} ${date.day} de ${_months[date.month - 1]}';

// "jue 7", para las píldoras
String shortDay(DateTime date) => '${_weekdays[date.weekday - 1].substring(0, 3)} ${date.day}';

String capitalized(String text) => text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';
