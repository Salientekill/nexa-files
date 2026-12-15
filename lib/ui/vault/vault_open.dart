import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../../core/fs.dart';
import '../../core/job_builders.dart';
import '../../core/platform_bridge.dart';

/// Arquivo do cofre aberto em um visualizador ou editor: uma cópia decifrada na pasta temporária do app. O que a
/// pessoa editar nela volta cifrado para o cofre, e a cópia é apagada ao trancar.
class VaultOpen {
  static String? _dir;
  static Future<void> Function()? _absorb;
  static bool Function()? _edited;
  static Future<void> _last = Future.value(); // um de cada vez: apagar não pode atropelar quem ainda está guardando

  /// Editores com alterações por salvar se registram aqui; trancar o cofre salva antes de fechar a tela.
  static final unsaved = <Future<void> Function()>{};

  static bool contains(String path) => _dir != null && isWithin(_dir!, path);

  /// Algo mudou ou foi criado ao lado desde que o arquivo abriu?
  static bool get edited => _edited?.call() ?? false;

  /// Pasta limpa para decifrar o próximo arquivo.
  static Future<String> prepare() async {
    await finish();
    final dir = _dir!;
    await Directory(dir).create(recursive: true);
    return dir;
  }

  static void opened(Uint8List key, String vaultDir, String item, String path) {
    final dir = _dir!, before = File(path).statSync();
    _edited = () {
      final now = File(path).statSync();
      return now.size != before.size || now.modified != before.modified || Directory(dir).listSync().length > 1;
    };
    _absorb = () => absorbVaultJob(key, vaultDir, item, dir, baseName(path), before.modified, before.size).result;
  }

  /// Salva o que falta, devolve as edições ao cofre e apaga as cópias. Se não der para guardar, lança o erro e as
  /// edições continuam na pasta do app e a próxima chamada (ao destrancar) tenta de novo antes de apagar.
  static Future<void> finish() {
    // Já, antes de qualquer espera: quem chama fecha os editores logo em seguida.
    final saves = Future.wait([
      for (final save in [...unsaved]) save(),
    ])..ignore(); // o erro sai no await
    final absorb = _absorb;
    _absorb = _edited = null;
    final run = _last.then((_) async {
      Object? saveError;
      await saves.then<void>(
        (_) {},
        onError: (Object e) {
          saveError = e;
        },
      );
      // Mesmo que o último texto não tenha sido gravado, o que já estava salvo é guardado.
      try {
        await absorb?.call();
      } on Object {
        _absorb ??= absorb;
        rethrow;
      }
      if (_dir == null && Platform.isWindows) {
        // Até a 1.10 a cópia aberta ficava direto na pasta temporária do sistema: não deixa uma para trás.
        final old = Directory(joinPath((await getTemporaryDirectory()).path, 'vault_open'));
        if (await old.exists()) await old.delete(recursive: true).catchError((_) => old);
      }
      _dir ??= joinPath((await appTempDir()).path, 'vault_open');
      final d = Directory(_dir!);
      if (await d.exists()) await d.delete(recursive: true);
      if (saveError case final e?) throw e;
    });
    _last = run.catchError((_) {});
    return run;
  }
}
