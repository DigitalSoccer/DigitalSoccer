/// Fechas cortas como las del mockup: "Sáb 24 oct" (Inicio y el detalle del
/// partido) y "15 mar 2019" (Reglamento).
const _weekdays = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
const _months = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun',
  'jul', 'ago', 'sept', 'oct', 'nov', 'dic',
];

/// "Sáb 24 oct".
String shortDate(DateTime d) =>
    '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';

/// Meses de [dayMonthYear], como el mockup "Reglamento" ("12 sep 2019"):
/// septiembre va como "sep", no "sept" como en [shortDate].
const _monthsWithYear = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun',
  'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
];

/// "15 mar 2019" (fecha de actualización de un documento del reglamento).
String dayMonthYear(DateTime d) =>
    '${d.day} ${_monthsWithYear[d.month - 1]} ${d.year}';
