/// Moneda: sol peruano. Para usar otra notación (p. ej. 'S/.') cambia solo esta línea.
const currencySymbol = 'S/';

/// 1900 → 'S/ 19.00'
String formatPrice(int cents) => '$currencySymbol ${(cents / 100).toStringAsFixed(2)}';

String formatDuration(int seconds) {
  final m = seconds ~/ 60;
  final s = seconds % 60;
  if (m == 0) return '${s}s';
  return '$m:${s.toString().padLeft(2, '0')}';
}

String formatTotalDuration(int seconds) {
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  if (h > 0) return '${h}h ${m}min';
  return '${m}min';
}

String formatDate(DateTime d) {
  const months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}
