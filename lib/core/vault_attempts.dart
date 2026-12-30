import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'fs.dart';

const _max = 200;

/// Erros de senha seguidos do acerto em até este tempo são de quem se enganou digitando.
const ownMistake = Duration(seconds: 90);

/// Quando alguém errou a senha do cofre. Fica nos dados do app, sem nada do cofre: só a hora de cada erro. Não há como
/// saber quem foi.
abstract final class VaultAttempts {
  static Future<String> _path() async => joinPath((await getApplicationSupportDirectory()).path, 'cofre_erros.json');

  static Future<({List<DateTime> all, int seen})> _load() async {
    final j = await readJsonOrNull(await _path());
    if (j is! Map) return (all: const <DateTime>[], seen: 0);
    final all = [
      for (final t in j['em'] as List? ?? const [])
        if (t is int) DateTime.fromMillisecondsSinceEpoch(t),
    ];
    return (all: all, seen: ((j['vistos'] as num?)?.toInt() ?? 0).clamp(0, all.length));
  }

  static Future<void> _save(List<DateTime> all, int seen) async {
    final cut = all.length > _max ? all.length - _max : 0;
    await writeJsonAtomic(await _path(), {
      'em': [for (final t in all.skip(cut)) t.millisecondsSinceEpoch],
      'vistos': (seen - cut).clamp(0, all.length),
    });
  }

  static Future<void> failed([DateTime? now]) async {
    try {
      final (:all, :seen) = await _load();
      await _save([...all, now ?? DateTime.now()], seen);
    } on FileSystemException {
      // sem onde gravar: não pode impedir de tentar a senha
    }
  }

  /// Abriu com a senha certa: os erros de agora há pouco eram da própria pessoa.
  static Future<void> opened([DateTime? now]) async {
    try {
      final (:all, :seen) = await _load();
      final from = (now ?? DateTime.now()).subtract(ownMistake);
      final keep = [
        for (final (i, t) in all.indexed)
          if (i < seen || t.isBefore(from)) t,
      ];
      if (keep.length != all.length) await _save(keep, seen);
    } on FileSystemException {
      // idem
    }
  }

  /// Os que a pessoa ainda não viu, e todos, do mais velho ao mais novo.
  static Future<({List<DateTime> fresh, List<DateTime> all})> read() async {
    final (:all, :seen) = await _load();
    return (fresh: all.sublist(seen), all: all);
  }

  static Future<void> markSeen() async {
    final (:all, seen: _) = await _load();
    await _save(all, all.length);
  }
}
