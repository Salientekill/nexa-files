import 'dart:io';

import 'fs.dart';

/// Como gerar os novos nomes. A extensão é sempre preservada.
sealed class RenameRule {
  const RenameRule();
}

/// Troca [find] por [replace] no nome (sem a extensão). Vazio em [replace] apaga o trecho.
class ReplaceRule extends RenameRule {
  const ReplaceRule(this.find, this.replace, {this.ignoreCase = true});
  final String find, replace;
  final bool ignoreCase;
}

/// "Viagem 01", "Viagem 02"… na ordem da lista; zeros à esquerda conforme a quantidade.
class NumberRule extends RenameRule {
  const NumberRule(this.base, {this.start = 1});
  final String base;
  final int start;
}

(String, String) _split(String name) {
  final dot = name.lastIndexOf('.');
  return dot > 0 ? (name.substring(0, dot), name.substring(dot)) : (name, '');
}

/// Novos nomes para [names] (mesma ordem). Erro por item: nome inválido ou repetido no resultado.
List<(String newName, String? error)> planRename(List<String> names, RenameRule rule) {
  final width = '${names.length + (rule is NumberRule ? rule.start : 0)}'.length.clamp(2, 6);
  final out = <(String, String?)>[];
  for (var i = 0; i < names.length; i++) {
    final (stem, ext) = _split(names[i]);
    final newStem = switch (rule) {
      ReplaceRule(:final find, :final replace, :final ignoreCase) when find.isNotEmpty => stem.replaceAll(
        RegExp(RegExp.escape(find), caseSensitive: !ignoreCase),
        replace,
      ),
      ReplaceRule() => stem,
      NumberRule(:final base, :final start) => '${base.trim()} ${'${start + i}'.padLeft(width, '0')}'.trim(),
    };
    final name = '$newStem$ext';
    out.add((name, validateName(name)));
  }
  // Dois itens com o mesmo nome final sobrescreveriam um ao outro.
  final counts = <String, int>{};
  for (final (n, _) in out) {
    counts[n.toLowerCase()] = (counts[n.toLowerCase()] ?? 0) + 1;
  }
  return [for (final (n, e) in out) (n, e ?? (counts[n.toLowerCase()]! > 1 ? 'Nome repetido' : null))];
}

/// Aplica a renomeação na pasta [dir]. Passa por nomes temporários para permitir trocas (A→B, B→A)
/// e não sobrescreve arquivos de fora da seleção. Retorna quantos foram renomeados.
Future<int> applyRename(String dir, List<String> oldNames, List<String> newNames) async {
  final changes = [
    for (var i = 0; i < oldNames.length; i++)
      if (oldNames[i] != newNames[i]) (oldNames[i], newNames[i]),
  ];
  final selected = {for (final n in oldNames) n.toLowerCase()};
  for (final (_, to) in changes) {
    final exists = await FileSystemEntity.type(joinPath(dir, to)) != FileSystemEntityType.notFound;
    if (exists && !selected.contains(to.toLowerCase())) throw FileSystemException('Já existe "$to" na pasta');
  }
  final temps = <(String, String)>[];
  try {
    for (var i = 0; i < changes.length; i++) {
      final tmp = '.nexa-ren-$i-${DateTime.now().microsecondsSinceEpoch}';
      await _move(joinPath(dir, changes[i].$1), joinPath(dir, tmp));
      temps.add((tmp, changes[i].$2));
    }
    for (final (tmp, to) in temps) {
      await _move(joinPath(dir, tmp), joinPath(dir, to));
    }
  } on FileSystemException {
    // Falhou no meio: devolve o que ainda está com nome temporário ao nome original.
    for (var i = 0; i < temps.length; i++) {
      final tmp = joinPath(dir, temps[i].$1);
      if (await FileSystemEntity.type(tmp) != FileSystemEntityType.notFound) {
        await _move(tmp, joinPath(dir, changes[i].$1)).catchError((_) {});
      }
    }
    rethrow;
  }
  return changes.length;
}

Future<void> _move(String from, String to) async {
  final isDir = await FileSystemEntity.isDirectory(from);
  await (isDir ? Directory(from).rename(to) : File(from).rename(to));
}
