/// O que dá para usar com um toque num texto lido de uma foto.
enum FindKind { boleto, phone, link, email }

typedef TextFind = ({FindKind kind, String shown, String value});

final _email = RegExp(r'[\w.+-]+@[\w-]+(?:\.[\w-]+)+');
final _link = RegExp(r'(?:https?://|www\.)[^\s"<>()]+', caseSensitive: false);
// Com DDD: sem ele, qualquer número de 8 algarismos pareceria telefone.
final _phone = RegExp(
  r'(?<![\d.,/-])(?:\+55\s?)?(?:\(0?\d{2}\)\s?|0?\d{2}\s)(?:9\s?\d{4}|[2-5]\d{3})[\s.-]?\d{4}(?![\d.,/-]*\d)',
);
final _tollFree = RegExp(r'(?<![\d.,/-])0800[\s.-]?\d{3}[\s.-]?\d{3,4}(?![\d.,/-]*\d)');
final _digits = RegExp(r'\d[\d\s.\-]{45,}\d');

/// Boleto primeiro: é o que a pessoa mais quer copiar. Sem repetidos.
List<TextFind> findInText(String text) {
  final out = <TextFind>[], seen = <String>{};
  void add(FindKind kind, String shown, String value) {
    if (seen.add('${kind.name}$value')) out.add((kind: kind, shown: shown, value: value));
  }

  for (final code in _boletos(text)) {
    add(FindKind.boleto, code, code);
  }
  for (final m in [..._phone.allMatches(text), ..._tollFree.allMatches(text)]) {
    add(FindKind.phone, m[0]!.trim(), m[0]!.replaceAll(RegExp(r'[^\d+]'), ''));
  }
  for (final m in _link.allMatches(text)) {
    final shown = m[0]!.replaceFirst(RegExp(r'[.,;:!?]+$'), '');
    add(FindKind.link, shown, shown.toLowerCase().startsWith('http') ? shown : 'https://$shown');
  }
  for (final m in _email.allMatches(text)) {
    add(FindKind.email, m[0]!, m[0]!);
  }
  return out;
}

/// Linhas digitáveis em que os dígitos verificadores conferem: um algarismo lido errado não passa. O código pode
/// estar partido em duas linhas ou colado a outro número.
Iterable<String> _boletos(String text) sync* {
  for (final m in _digits.allMatches(text)) {
    final d = m[0]!.replaceAll(RegExp(r'\D'), '');
    for (var i = 0; i + 47 <= d.length; i++) {
      final bill = i + 48 <= d.length ? d.substring(i, i + 48) : '';
      if (bill.isNotEmpty && isBillCode(bill)) {
        yield bill;
        i += 47;
      } else if (isBankSlip(d.substring(i, i + 47))) {
        yield d.substring(i, i + 47);
        i += 46;
      }
    }
  }
}

/// Boleto bancário (47 algarismos): um dígito em cada um dos três campos e um geral.
bool isBankSlip(String d) {
  if (d.length != 47 || d[3] != '9') return false; // 9 = real
  bool field(int from, int to) => _mod10(d.substring(from, to)) == int.parse(d[to]);
  if (!field(0, 9) || !field(10, 20) || !field(21, 31)) return false;
  final rest =
      11 -
      _sum11('${d.substring(0, 4)}${d.substring(33)}${d.substring(4, 9)}${d.substring(10, 20)}${d.substring(21, 31)}') %
          11;
  return int.parse(d[32]) == (rest > 9 || rest == 0 ? 1 : rest);
}

/// Conta de água, luz, imposto (48 algarismos): começa com 8, e cada bloco de 12 tem o seu dígito.
bool isBillCode(String d) {
  if (d.length != 48 || d[0] != '8') return false;
  final ten = '67'.contains(d[2]);
  if (!ten && !'89'.contains(d[2])) return false;
  for (var i = 0; i < 48; i += 12) {
    final block = d.substring(i, i + 11), check = int.parse(d[i + 11]);
    final rest = _sum11(block) % 11;
    if (check != (ten ? _mod10(block) : (rest < 2 ? 0 : 11 - rest))) return false;
  }
  return true;
}

int _mod10(String d) {
  var sum = 0;
  for (var i = 0; i < d.length; i++) {
    final n = int.parse(d[d.length - 1 - i]) * (i.isEven ? 2 : 1);
    sum += n > 9 ? n - 9 : n;
  }
  return (10 - sum % 10) % 10;
}

/// Soma com pesos de 2 a 9, da direita para a esquerda.
int _sum11(String d) {
  var sum = 0;
  for (var i = 0; i < d.length; i++) {
    sum += int.parse(d[d.length - 1 - i]) * (2 + i % 8);
  }
  return sum;
}
