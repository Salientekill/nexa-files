/// Formatação no padrão brasileiro (vírgula decimal, ponto de milhar).
String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB', 'TB', 'PB'];
  var value = bytes / 1024;
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final digits = value >= 100 ? 0 : 1;
  return '${value.toStringAsFixed(digits).replaceAll('.', ',')} ${units[unit]}';
}

String formatCount(int n) {
  final s = n.abs().toString();
  final buf = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return buf.toString();
}

String formatPercent(double fraction) => '${(fraction * 100).toStringAsFixed(1).replaceAll('.', ',')}%';

/// "45 s", "3 min", "2 h 05 min" (tempo restante).
String formatRemaining(Duration d) {
  if (d.inMinutes < 1) return '${d.inSeconds.clamp(1, 59)} s';
  if (d.inHours < 1) return '${d.inMinutes} min';
  return '${d.inHours} h ${_two(d.inMinutes % 60)} min';
}

String _two(int v) => v.toString().padLeft(2, '0');

String formatDate(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year} ${_two(d.hour)}:${_two(d.minute)}';

/// "Hoje 14:32", "Ontem", "12/03/2026".
String formatRelativeDate(DateTime d, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final day = DateTime(d.year, d.month, d.day);
  final diff = DateTime(today.year, today.month, today.day).difference(day).inDays;
  if (diff == 0) return 'Hoje ${_two(d.hour)}:${_two(d.minute)}';
  if (diff == 1) return 'Ontem';
  return '${_two(d.day)}/${_two(d.month)}/${d.year}';
}
