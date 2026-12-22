import 'fs.dart';

/// Onde [path] ficou depois de [moves] (antigo -> novo). Vale também para o que está dentro de uma pasta movida.
String movedPath(String path, Map<String, String> moves) {
  for (var p = path; ;) {
    if (moves[p] case final to?) return to + path.substring(p.length);
    final up = parentOf(p);
    if (up == p || up.length >= p.length) return path;
    p = up;
  }
}

/// [paths] com os endereços novos, sem repetir e na mesma ordem. A própria lista, se nada mudou.
List<String> movedPaths(List<String> paths, Map<String, String> moves) {
  var changed = false;
  final out = <String>{};
  for (final p in paths) {
    final to = movedPath(p, moves);
    changed = changed || to != p;
    out.add(to);
  }
  return changed ? List.unmodifiable(out) : paths;
}

/// Um mapa por caminho (posição de vídeo, faixa escolhida) com os endereços novos; null se nada mudou.
Map<String, V>? movedKeys<V>(Map<String, V> map, Map<String, String> moves) {
  if (!map.keys.any((k) => movedPath(k, moves) != k)) return null;
  return {for (final e in map.entries) movedPath(e.key, moves): e.value};
}
