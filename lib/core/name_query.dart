/// O que foi digitado numa busca por nome: cada palavra precisa aparecer, em qualquer ordem, sem diferenciar
/// maiúsculas nem acentos ("ferias praia" acha "Praia - Férias.jpg"). Vazia combina com tudo.
class NameQuery {
  NameQuery(String text) : _phrase = foldName(text.trim()) {
    _words = _phrase.split(_spaces)..removeWhere((w) => w.isEmpty);
  }

  static final _spaces = RegExp(r'\s+');
  final String _phrase;
  late final List<String> _words;

  bool matches(String name) {
    final n = foldName(name);
    for (final w in _words) {
      if (!n.contains(w)) return false;
    }
    return true;
  }

  /// [items] com os que começam pelo texto digitado na frente; no resto, a mesma ordem.
  List<T> rank<T>(List<T> items, String Function(T) name) {
    if (_phrase.isEmpty) return items;
    final first = <T>[], rest = <T>[];
    for (final i in items) {
      (foldName(name(i)).startsWith(_phrase) ? first : rest).add(i);
    }
    return first..addAll(rest);
  }
}

const _from = 'àáâãäåçèéêëìíîïñòóôõöøùúûüýÿ';
const _to = 'aaaaaaceeeeiiiinoooooouuuuyy';
final _plain = {for (var i = 0; i < _from.length; i++) _from.codeUnitAt(i): _to.codeUnitAt(i)};

/// Minúsculas e sem acento, venha ele junto da letra ou como sinal solto (nomes criados no Mac).
String foldName(String name) {
  final s = name.toLowerCase();
  var i = 0;
  while (i < s.length && s.codeUnitAt(i) < 0x80) {
    i++;
  }
  if (i == s.length) return s; // quase todos os nomes: nada a trocar
  final out = StringBuffer(s.substring(0, i));
  for (; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    if (c >= 0x300 && c <= 0x36f) continue;
    out.writeCharCode(_plain[c] ?? c);
  }
  return out.toString();
}
