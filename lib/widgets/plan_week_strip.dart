// La semana de Plan en dos ayudas que también usa el calendario de Progreso

// La inicial de cada día de la semana, de lunes a domingo (la X es el miércoles)
const dayLetters = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

// La fecha en el formato de la API (AAAA-MM-DD)
String dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
