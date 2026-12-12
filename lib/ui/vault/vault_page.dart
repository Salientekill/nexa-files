import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/job_builders.dart';
import '../../core/platform_bridge.dart';
import '../../core/vault.dart';
import '../browser/browser_controller.dart';
import '../browser/entry_actions.dart';
import '../home/hub_tools.dart';
import '../widgets/common.dart';
import 'vault_biometric.dart';

/// Chave do cofre só em memória. Tranca ao sair do app (ir para segundo plano).
class VaultSession {
  static Uint8List? _key;
  static AppLifecycleListener? _listener;
  static final changes = ValueNotifier<int>(0);

  static Uint8List? get key => _key;
  static String get dir => joinPath(primaryRoot(), vaultFolderName);

  static void _unlocked(Uint8List k) {
    _key = k;
    _listener ??= AppLifecycleListener(onHide: lock);
    changes.value++;
  }

  static void lock() {
    _key = null;
    _clearOpened(); // cópias decifradas não sobrevivem ao cofre trancado
    _listener?.dispose();
    _listener = null;
    changes.value++;
  }
}

/// Pasta temporária dos arquivos abertos do cofre; limpa ao abrir e ao sair do cofre.
Future<Directory> _openedDir() async => Directory(joinPath((await getTemporaryDirectory()).path, 'vault_open'));

Future<void> _clearOpened() async {
  final d = await _openedDir();
  if (await d.exists()) await d.delete(recursive: true).catchError((_) => d);
}

// Quem copiar o vault.json pode testar senhas offline à vontade: senha curta cai em minutos.
String? _passwordRule(String p) => p.length < 8 ? 'Use pelo menos 8 caracteres (não há como recuperar)' : null;

/// Garante o cofre criado e destrancado (pedindo a senha). Retorna a chave, ou null se cancelou.
Future<Uint8List?> ensureVaultUnlocked(BuildContext context) async {
  if (VaultSession.key != null) return VaultSession.key;
  final dir = VaultSession.dir;
  final creating = !vaultExists(dir);
  if (!creating && await VaultBiometric.enabled()) {
    final key = await VaultBiometric.unlock(dir);
    if (key != null) {
      VaultSession._unlocked(key);
      await _clearOpened();
      return key;
    }
    if (!context.mounted) return null; // cancelou a digital: segue para a senha
  }
  if (!context.mounted) return null;
  final password = await promptText(
    context,
    creating ? 'Criar senha do cofre' : 'Senha do cofre',
    label: 'Senha',
    ok: creating ? 'Continuar' : 'Abrir',
    obscure: true,
    validate: creating ? _passwordRule : null,
  );
  if (password == null || !context.mounted) return null;
  if (creating) {
    final again = await promptText(
      context,
      'Repita a senha',
      label: 'Senha',
      ok: 'Criar cofre',
      obscure: true,
      validate: (p) => p == password ? null : 'As senhas não coincidem',
    );
    if (again == null || !context.mounted) return null;
  }
  final job = creating ? createVaultJob(dir, password) : unlockVaultJob(dir, password);
  final ok = await runJobDialog(
    context,
    creating ? 'Criando cofre…' : 'Abrindo cofre…',
    job,
    onError: (e) => context.mounted ? showSnack(context, '$e') : null,
  );
  if (!ok) return null;
  final key = await job.result;
  VaultSession._unlocked(key);
  await _clearOpened();
  if (context.mounted && await VaultBiometric.available() && !await VaultBiometric.enabled() && context.mounted) {
    final use = await confirm(
      context,
      'Usar digital?',
      'Destrancar o cofre com a digital nas próximas vezes. A senha continua valendo.',
      ok: 'Usar digital',
      cancel: 'Agora não',
    );
    if (use) await VaultBiometric.enable(dir, key);
  }
  return key;
}

/// "Mover para o cofre" a partir da seleção do navegador.
Future<void> hideFlow(BuildContext context, List<String> paths) async {
  final key = await ensureVaultUnlocked(context);
  if (key == null || !context.mounted) return;
  final what = paths.length == 1 ? '"${baseName(paths.first)}"' : '${formatCount(paths.length)} itens';
  final go = await confirm(
    context,
    'Mover para o cofre?',
    paths.length == 1
        ? '$what será criptografado (AES-256) e removido daqui. Só volta com a senha do cofre.'
        : '$what serão criptografados (AES-256) e removidos daqui. Só voltam com a senha do cofre.',
    ok: 'Mover',
  );
  if (!go || !context.mounted) return;
  var removed = <String>[];
  final job = hideJob(key, paths, VaultSession.dir, (_) {});
  final ok = await runJobDialog(context, 'Criptografando…', job);
  if (ok) removed = await job.result;
  await scanMedia(paths); // some da galeria (inclui o que entrou antes de um erro)
  BrowserController.instance
    ..clearSelection()
    ..refresh();
  if (context.mounted && ok) showSnack(context, '${plural(removed.length, 'arquivo', 'arquivos')} no cofre');
}

class VaultPage extends StatefulWidget {
  const VaultPage({super.key});

  @override
  State<VaultPage> createState() => _VaultPageState();
}

class _VaultPageState extends State<VaultPage> {
  List<VaultItem>? _items;

  @override
  void initState() {
    super.initState();
    VaultSession.changes.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    VaultSession.changes.removeListener(_reload);
    _clearOpened(); // não deixa cópias decifradas no cache
    super.dispose();
  }

  Future<void> _reload() async {
    final key = VaultSession.key;
    if (key == null) {
      if (mounted) setState(() => _items = null);
      return;
    }
    final items = await listVaultJob(key, VaultSession.dir).result;
    if (mounted) setState(() => _items = items);
  }

  Future<void> _open(VaultItem item) async {
    final key = VaultSession.key;
    if (key == null) return;
    final dir = await _openedDir();
    await dir.create(recursive: true);
    final out = joinPath(dir.path, item.name);
    if (!mounted) return;
    final ok = await runJobDialog(context, 'Abrindo…', decryptJob(key, item.path, out));
    if (ok && mounted) {
      await openEntry(context, FsEntry(path: out, isDir: false, size: item.size, modified: item.modified));
    }
  }

  Future<void> _restore(VaultItem item) async {
    final key = VaultSession.key;
    if (key == null) return;
    final job = restoreJob(key, [item.path], null);
    if (await runJobDialog(context, 'Restaurando…', job)) {
      final paths = await job.result;
      await scanMedia(paths);
      if (mounted) showSnack(context, 'Restaurado em ${parentOf(paths.first)}');
    }
    await _reload();
  }

  Future<void> _delete(VaultItem item) async {
    final ok = await confirm(
      context,
      'Apagar do cofre?',
      '"${item.name}" será apagado para sempre.',
      ok: 'Apagar',
      destructive: true,
    );
    if (!ok) return;
    await File(item.path).delete().catchError((_) => File(item.path));
    await _reload();
  }

  void _menu(VaultItem item) => showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          ListTile(
            leading: const Icon(Icons.lock_open_rounded),
            title: const Text('Restaurar ao local original'),
            subtitle: Text(parentOf(item.origin), maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () {
              Navigator.pop(ctx);
              _restore(item);
            },
          ),
          ListTile(
            leading: Icon(Icons.delete_forever_rounded, color: Theme.of(context).colorScheme.error),
            title: const Text('Apagar do cofre'),
            onTap: () {
              Navigator.pop(ctx);
              _delete(item);
            },
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final locked = VaultSession.key == null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cofre'),
        actions: [
          if (!locked) _BiometricToggle(),
          IconButton(tooltip: 'Trancar', icon: const Icon(Icons.lock_rounded), onPressed: VaultSession.lock),
        ],
      ),
      body: locked ? _lockedView() : _listView(),
    );
  }

  Widget _lockedView() {
    final exists = vaultExists(VaultSession.dir);
    return EmptyState(
      icon: Icons.lock_rounded,
      title: exists ? 'Cofre trancado' : 'Cofre criptografado',
      message: exists
          ? 'Digite a senha para ver seus arquivos protegidos.'
          : 'Guarde fotos e documentos com criptografia AES-256. '
                'Atenção: se esquecer a senha, não há como recuperar os arquivos.',
      action: FilledButton.icon(
        onPressed: () => ensureVaultUnlocked(context),
        icon: Icon(exists ? Icons.lock_open_rounded : Icons.add_moderator_rounded),
        label: Text(exists ? 'Destrancar' : 'Criar cofre'),
      ),
    );
  }

  Widget _listView() {
    final items = _items;
    if (items == null) return const Center(child: CircularProgressIndicator());
    if (items.isEmpty) {
      return const EmptyState(
        icon: Icons.shield_rounded,
        title: 'Cofre vazio',
        message: 'Em Arquivos, selecione itens e toque em Mais › Mover para o cofre.',
      );
    }
    final b = Theme.of(context).brightness;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
      itemCount: items.length,
      itemBuilder: (ctx, i) {
        final it = items[i];
        final kind = FileKind.of(it.name);
        return ListTile(
          leading: IconBadge(kind.icon, kind.color(b)),
          title: Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text('${formatBytes(it.size)} • ${formatDate(it.modified)}'),
          onTap: () => _open(it),
          trailing: IconButton(icon: const Icon(Icons.more_vert_rounded), onPressed: () => _menu(it)),
        );
      },
    );
  }
}

/// Liga/desliga destrancar com digital (só aparece se o aparelho tiver biometria).
class _BiometricToggle extends StatefulWidget {
  @override
  State<_BiometricToggle> createState() => _BiometricToggleState();
}

class _BiometricToggleState extends State<_BiometricToggle> {
  bool? _available, _enabled;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final available = await VaultBiometric.available();
    final enabled = await VaultBiometric.enabled();
    if (!mounted) return;
    setState(() {
      _available = available;
      _enabled = enabled;
    });
  }

  Future<void> _toggle() async {
    final key = VaultSession.key;
    if (key == null) return;
    if (_enabled == true) {
      await VaultBiometric.disable();
    } else {
      await VaultBiometric.enable(VaultSession.dir, key);
    }
    await _refresh();
    if (mounted) showSnack(context, _enabled == true ? 'Digital ativada para o cofre' : 'Digital desativada');
  }

  @override
  Widget build(BuildContext context) {
    if (_available != true) return const SizedBox.shrink();
    return IconButton(
      tooltip: _enabled == true ? 'Desativar digital' : 'Destrancar com digital',
      icon: Icon(_enabled == true ? Icons.fingerprint_rounded : Icons.fingerprint_outlined),
      isSelected: _enabled == true,
      onPressed: _toggle,
    );
  }
}
