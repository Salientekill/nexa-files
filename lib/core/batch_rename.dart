import 'dart:io';

import 'fs.dart';
import '../l10n/l10n.dart';

/// Como gerar os novos nomes. A extensão é preservada, salvo em [TemplateRule.newExt].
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

enum NameCase {
  keep,
  lower,
  upper,
  title;

  String get label => switch (this) {
    keep => currentL10n.coreCaseKeep,
    lower => currentL10n.coreCaseLower,
    upper => currentL10n.coreCaseUpper,
    title => currentL10n.coreCaseTitle,
  };

  String apply(String s) => switch (this) {
    keep => s,
    lower => s.toLowerCase(),
    upper => s.toUpperCase(),
    title => s.toLowerCase().replaceAllMapped(
      RegExp(r'(^|[\s_\-.])(\p{L})', unicode: true),
      (m) => '${m[1]}${m[2]!.toUpperCase()}',
    ),
  };
}

/// Modelo com marcadores (como o renomear em lote do ES): `{nome}` nome original sem extensão,
/// `{n}` contador, `{data}` data de modificação (AAAA-MM-DD), `{ext}` extensão original sem ponto.
/// [pad]: dígitos do contador (0 = conforme a quantidade). [newExt]: null mantém a extensão; '' tira.
class TemplateRule extends RenameRule {
  const TemplateRule(this.template, {this.start = 1, this.pad = 0, this.nameCase = NameCase.keep, this.newExt});
  final String template;
  final int start, pad;
  final NameCase nameCase;
  final String? newExt;
}

String _date(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

(String, String) _split(String name) {
  final dot = name.lastIndexOf('.');
  return dot > 0 ? (name.substring(0, dot), name.substring(dot)) : (name, '');
}

/// Novos nomes para [names] (mesma ordem). Erro por item: nome inválido ou repetido no resultado.
/// [dates]: data de modificação de cada item, para `{data}` (sem ela, a data de hoje).
List<(String newName, String? error)> planRename(List<String> names, RenameRule rule, {List<DateTime>? dates}) {
  final start = switch (rule) {
    NumberRule(:final start) || TemplateRule(:final start) => start,
    _ => 0,
  };
  final autoWidth = '${names.length + start}'.length.clamp(2, 6);
  final width = rule is TemplateRule && rule.pad > 0 ? rule.pad.clamp(1, 9) : autoWidth;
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
      TemplateRule(:final template, :final start, :final nameCase) =>
        nameCase
            .apply(
              template.replaceAllMapped(RegExp(r'\{(nome|n|data|ext)\}', caseSensitive: false), (m) {
                return switch (m[1]!.toLowerCase()) {
                  'nome' => stem,
                  'n' => '${start + i}'.padLeft(width, '0'),
                  'data' => _date(dates != null && i < dates.length ? dates[i] : DateTime.now()),
                  _ => ext.isEmpty ? '' : ext.substring(1),
                };
              }),
            )
            .trim(),
    };
    final newExt = switch (rule) {
      TemplateRule(newExt: final e?) => e.trim().isEmpty ? '' : '.${e.trim().replaceFirst(RegExp(r'^\.+'), '')}',
      _ => ext,
    };
    final name = '$newStem$newExt';
    out.add((name, validateName(name)));
  }
  // Dois itens com o mesmo nome final sobrescreveriam um ao outro.
  final counts = <String, int>{};
  for (final (n, _) in out) {
    counts[n.toLowerCase()] = (counts[n.toLowerCase()] ?? 0) + 1;
  }
  return [for (final (n, e) in out) (n, e ?? (counts[n.toLowerCase()]! > 1 ? currentL10n.coreRenameDuplicate : null))];
}

/// Aplica a renomeação na pasta [dir]. Passa por nomes temporários para permitir trocas (A→B, B→A)
/// e não sobrescreve arquivos de fora da seleção. Retorna quantos foram renomeados.
Future<int> applyRename(String dir, List<String> oldNames, List<String> newNames) async {
  final changes = [
    for (var i = 0; i < oldNames.length; i++)
      if (oldNames[i] != newNames[i]) (oldNames[i], newNames[i]),
  ];
  for (final (_, to) in changes) {
    if (!await _freedBySelection(dir, to, oldNames)) throw FileSystemException(currentL10n.coreRenameExists(to));
  }
  final temps = <(String, String)>[];
  var done = 0;
  try {
    for (var i = 0; i < changes.length; i++) {
      final tmp = '.nexa-ren-$i-${DateTime.now().microsecondsSinceEpoch}';
      await _move(joinPath(dir, changes[i].$1), joinPath(dir, tmp));
      temps.add((tmp, changes[i].$2));
    }
    for (final (tmp, to) in temps) {
      await _move(joinPath(dir, tmp), joinPath(dir, to));
      done++;
    }
  } on FileSystemException {
    // Falhou no meio: desfaz tudo. Primeiro os já renomeados voltam ao temporário; numa troca (A→B, B→A) o
    // novo "B" ocuparia o lugar do B original e seria sobrescrito.
    for (var i = 0; i < done; i++) {
      await _move(joinPath(dir, temps[i].$2), joinPath(dir, temps[i].$1)).catchError((_) {});
    }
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

/// true se [to] está livre em [dir] ou é ocupado por um dos itens renomeados (que sai do lugar antes).
/// Só pelas maiúsculas não basta: no Linux (e em cartões ext4) "Foto.jpg" e "foto.jpg" são dois arquivos, e
/// renomear o selecionado "Foto.jpg" para "foto.jpg" apagaria o outro. Conta se for o mesmo item no disco.
Future<bool> _freedBySelection(String dir, String to, List<String> oldNames) async {
  final target = joinPath(dir, to);
  if (await FileSystemEntity.type(target, followLinks: false) == FileSystemEntityType.notFound) return true;
  if (oldNames.contains(to)) return true;
  for (final o in oldNames) {
    if (o.toLowerCase() != to.toLowerCase()) continue;
    try {
      if (await FileSystemEntity.identical(joinPath(dir, o), target)) return true;
    } on FileSystemException {
      // link quebrado ou sumiu: trata como ocupado
    }
  }
  return false;
}

Future<void> _move(String from, String to) async {
  final isDir = await FileSystemEntity.isDirectory(from);
  await (isDir ? Directory(from).rename(to) : File(from).rename(to));
}
