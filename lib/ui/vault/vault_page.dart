import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/job_builders.dart';
import '../../core/photo_index.dart';
import '../../core/platform_bridge.dart';
import '../../core/vault.dart';
import '../../core/vault_attempts.dart';
import '../../l10n/l10n.dart';
import '../browser/browser_controller.dart';
import '../browser/entry_actions.dart';
import '../home/hub_tools.dart';
import '../widgets/common.dart';
import 'vault_attempts_card.dart';
import 'vault_biometric.dart';
import 'vault_open.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';

/// Chave do cofre só em memória. Tranca ao sair do app (ir para segundo plano).
class VaultSession {
  static Uint8List? _key;
  static AppLifecycleListener? _listener;
  static final changes = ValueNotifier<int>(0);
  static Object? saveError; // edição que não coube no cofre ao trancar: avisa quando a pessoa voltar

  static Uint8List? get key => _key;
  static String get dir => joinPath(primaryRoot(), vaultFolderName);

  static void _unlocked(Uint8List k) {
    _key = k;
    _listener ??= AppLifecycleListener(onHide: lock);
    changes.value++;
  }

  static void lock() {
    _key = null;
    // Guarda as edições e apaga as cópias decifradas; antes do aviso abaixo, que fecha o que está aberto.
    VaultOpen.finish().then(
      (_) {},
      onError: (Object e) {
        saveError = e;
      },
    );
    _listener?.dispose();
    _listener = null;
    changes.value++;
  }
}

/// Guarda as edições pendentes e apaga as cópias; avisa se alguma não pôde ser guardada.
Future<bool> _finishOpened(BuildContext? context) async {
  try {
    await VaultOpen.finish();
    return true;
  } on Object catch (e) {
    if (context != null && context.mounted) showSnack(context, context.l10n.vaultEditNotSaved(describeError(e)));
    return false;
  }
}

String? _passwordRule(String p) => p.length < 8
    ? currentL10n.vaultPasswordTooShort
    : isWeakVaultPassword(p)
    ? currentL10n.vaultPasswordWeak
    : null;

/// Anota a hora de uma senha errada, e só dela: cofre danificado ou sem espaço não é tentativa de ninguém.
void _noteWrong(Object error) {
  if ('$error' == currentL10n.coreVaultWrongPassword) VaultAttempts.failed().ignore();
}

/// Senha nova, digitada duas vezes. null = cancelou.
Future<String?> _askNewPassword(BuildContext context, String ok) async {
  final l10n = context.l10n;
  final password = await promptText(
    context,
    l10n.vaultCreatePasswordTitle,
    label: l10n.vaultPasswordLabel,
    ok: l10n.vaultContinue,
    obscure: true,
    warning: l10n.vaultForgetWarning,
    validate: _passwordRule,
  );
  if (password == null || !context.mounted) return null;
  return promptText(
    context,
    l10n.vaultRepeatPassword,
    label: l10n.vaultPasswordLabel,
    ok: ok,
    obscure: true,
    validate: (p) => p == password ? null : l10n.vaultPasswordsDontMatch,
  );
}

/// Garante o cofre criado e destrancado (pedindo a senha). Retorna a chave, ou null se cancelou.
Future<Uint8List?> ensureVaultUnlocked(BuildContext context) async {
  if (VaultSession.key != null) return VaultSession.key;
  final dir = VaultSession.dir;
  final creating = !vaultExists(dir);
  if (!creating && await VaultBiometric.enabled()) {
    final key = await VaultBiometric.unlock(dir);
    if (key != null) {
      await VaultAttempts.opened();
      await _finishOpened(null); // edições pendentes entram antes de a lista aparecer
      VaultSession._unlocked(key);
      return key;
    }
    if (!context.mounted) return null; // cancelou a digital: segue para a senha
  }
  if (!context.mounted) return null;
  final l10n = context.l10n;
  final password = creating
      ? await _askNewPassword(context, l10n.vaultCreateVault)
      : await promptText(
          context,
          l10n.vaultPasswordTitle,
          label: l10n.vaultPasswordLabel,
          ok: l10n.open,
          obscure: true,
        );
  if (password == null || !context.mounted) return null;
  final job = creating ? createVaultJob(dir, password) : unlockVaultJob(dir, password);
  final ok = await runJobDialog(
    context,
    creating ? l10n.vaultCreating : l10n.vaultOpening,
    job,
    onError: (e) {
      _noteWrong(e);
      if (context.mounted) showSnack(context, '$e');
    },
  );
  if (!ok) return null;
  final key = await job.result;
  if (!creating) await VaultAttempts.opened();
  await VaultBiometric.forgetOld().catchError((Object e) => debugPrint('Chave antiga da digital não apagada: $e'));
  await _finishOpened(null); // edições pendentes entram antes de a lista aparecer
  VaultSession._unlocked(key);
  if (context.mounted && await VaultBiometric.available() && !await VaultBiometric.enabled() && context.mounted) {
    final use = await confirm(
      context,
      l10n.vaultUseFingerprintTitle,
      l10n.vaultUseFingerprintMessage,
      ok: l10n.vaultUseFingerprint,
      cancel: l10n.vaultNotNow,
    );
    if (use && await VaultBiometric.enable(dir, key)) VaultSession.changes.value++;
  }
  return key;
}

/// "Mover para o cofre" a partir da seleção do navegador.
Future<void> hideFlow(BuildContext context, List<String> paths) async {
  final key = await ensureVaultUnlocked(context);
  if (key == null || !context.mounted) return;
  final l10n = context.l10n;
  final go = await confirm(
    context,
    l10n.vaultMoveTitle,
    paths.length == 1 ? l10n.vaultMoveOneMessage(baseName(paths.first)) : l10n.vaultMoveManyMessage(paths.length),
    ok: l10n.vaultMove,
  );
  if (!go || !context.mounted) return;
  var removed = <String>[];
  final job = hideJob(key, paths, VaultSession.dir, (_) {});
  final ok = await runJobDialog(context, l10n.vaultEncrypting, job);
  if (ok) removed = await job.result;
  await PhotoIndex.forgetGone(paths).catchError((Object e) => debugPrint('Texto das fotos: $e'));
  await scanMedia(paths); // some da galeria (inclui o que entrou antes de um erro)
  BrowserController.instance
    ..clearSelection()
    ..refresh();
  if (context.mounted && ok) showSnack(context, l10n.vaultFilesInVault(removed.length));
}

class VaultPage extends StatefulWidget {
  const VaultPage({super.key});

  @override
  State<VaultPage> createState() => _VaultPageState();
}

class _VaultPageState extends State<VaultPage> {
  List<VaultItem>? _items;
  ModalRoute<Object?>? _route;
  bool _viewing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void initState() {
    super.initState();
    secureScreen(true);
    VaultSession.changes.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    VaultSession.changes.removeListener(_reload);
    secureScreen(false);
    _finishOpened(null); // não deixa cópias decifradas no cache
    super.dispose();
  }

  Future<void> _reload() async {
    final key = VaultSession.key;
    if (!mounted) return;
    if (VaultSession.saveError case final e? when key != null) {
      VaultSession.saveError = null;
      showSnack(context, context.l10n.vaultEditNotSaved(describeError(e)));
    }
    if (key == null) {
      // Trancou com um arquivo aberto: ele fecha junto, senão ficaria à vista de quem voltar ao app.
      if (_viewing) Navigator.of(context).popUntil((r) => r == _route);
      setState(() => _items = null);
      return;
    }
    final items = await listVaultJob(key, VaultSession.dir).result;
    if (mounted) setState(() => _items = items);
  }

  Future<void> _open(VaultItem item) async {
    final key = VaultSession.key;
    if (key == null) return;
    final String out;
    try {
      out = joinPath(await VaultOpen.prepare(), item.name);
    } on Object catch (e) {
      if (mounted) showSnack(context, context.l10n.vaultEditNotSaved(describeError(e)));
      return;
    }
    if (!mounted) return;
    final ok = await runJobDialog(context, context.l10n.vaultOpeningFile, decryptJob(key, item.path, out));
    if (VaultSession.key == null) {
      await _finishOpened(null); // trancou enquanto decifrava
      return;
    }
    if (!ok || !mounted) return;
    VaultOpen.opened(key, VaultSession.dir, item.path, out);
    _viewing = true;
    await openEntry(context, FsEntry(path: out, isDir: false, size: item.size, modified: item.modified));
    _viewing = false;
    if (!VaultOpen.edited) return;
    if (mounted) await _finishOpened(context);
    await _reload();
  }

  /// Apaga a cópia aberta antes de mexer no item. false: ele mudou (a edição entrou no lugar) e a lista foi refeita.
  Future<bool> _closeCopies(VaultItem item) async {
    if (!await _finishOpened(context)) return false;
    if (File(item.path).existsSync()) return true;
    await _reload();
    return false;
  }

  Future<void> _restore(VaultItem item) async {
    final key = VaultSession.key;
    if (key == null || !await _closeCopies(item) || !mounted) return;
    final job = restoreJob(key, [item.path], null);
    if (await runJobDialog(context, context.l10n.vaultRestoring, job)) {
      final paths = await job.result;
      await scanMedia(paths);
      if (mounted) showSnack(context, context.l10n.vaultRestoredIn(parentOf(paths.first)));
    }
    await _reload();
  }

  Future<void> _delete(VaultItem item) async {
    final ok = await confirm(
      context,
      context.l10n.vaultDeleteTitle,
      context.l10n.vaultDeleteMessage(item.name),
      ok: context.l10n.vaultDeleteAction,
      destructive: true,
    );
    if (!ok || !mounted || !await _closeCopies(item)) return;
    await File(item.path).delete().catchError((_) => File(item.path));
    await _reload();
  }

  Future<void> _changePassword() async {
    final l10n = context.l10n;
    final old = await promptText(
      context,
      l10n.vaultCurrentPassword,
      label: l10n.vaultPasswordLabel,
      ok: l10n.vaultContinue,
      obscure: true,
    );
    if (old == null || !mounted) return;
    final password = await _askNewPassword(context, l10n.vaultChangePassword);
    if (password == null || !mounted) return;
    final job = changeVaultPasswordJob(VaultSession.dir, old, password);
    final ok = await runJobDialog(
      context,
      l10n.vaultChangePassword,
      job,
      onError: (e) {
        _noteWrong(e);
        if (mounted) showSnack(context, '$e');
      },
    );
    if (!ok) return;
    await VaultAttempts.opened();
    final hadBiometric = await VaultBiometric.enabled();
    if (hadBiometric) await VaultBiometric.disable();
    if (mounted) showSnack(context, hadBiometric ? l10n.vaultPasswordChangedFingerprint : l10n.vaultPasswordChanged);
    VaultSession.changes.value++;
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
            leading: const LineIcon(Icons.lock_open_rounded),
            title: Text(context.l10n.vaultRestoreOriginal),
            subtitle: Text(parentOf(item.origin), maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () {
              Navigator.pop(ctx);
              _restore(item);
            },
          ),
          ListTile(
            leading: LineIcon(Icons.delete_forever_rounded, color: Theme.of(context).colorScheme.error),
            title: Text(context.l10n.vaultDeleteFromVault),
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
        title: Text(context.l10n.vaultTitle),
        actions: [
          if (!locked) ...[
            _BiometricToggle(key: ValueKey(VaultSession.changes.value)),
            IconButton(
              tooltip: context.l10n.vaultChangePassword,
              icon: const LineIcon(Icons.password_rounded),
              onPressed: _changePassword,
            ),
          ],
          IconButton(
            tooltip: context.l10n.vaultLock,
            icon: const LineIcon(Icons.lock_rounded),
            onPressed: VaultSession.lock,
          ),
        ],
      ),
      body: locked
          ? _lockedView()
          : Column(
              children: [
                const VaultAttemptsCard(),
                Expanded(child: _listView()),
              ],
            ),
    );
  }

  Widget _lockedView() {
    final exists = vaultExists(VaultSession.dir);
    return EmptyState(
      icon: Icons.lock_rounded,
      title: exists ? context.l10n.vaultLocked : context.l10n.vaultEncrypted,
      message: exists ? context.l10n.vaultLockedMessage : context.l10n.vaultIntroMessage,
      warning: exists ? null : context.l10n.vaultForgetWarning,
      action: FilledButton.icon(
        onPressed: () => ensureVaultUnlocked(context),
        icon: LineIcon(exists ? Icons.lock_open_rounded : Icons.add_moderator_rounded),
        label: Text(exists ? context.l10n.vaultUnlock : context.l10n.vaultCreateVault),
      ),
    );
  }

  Widget _listView() {
    final items = _items;
    if (items == null) return const Center(child: CircularProgressIndicator());
    if (items.isEmpty) {
      return EmptyState(
        icon: Icons.shield_rounded,
        title: context.l10n.vaultEmpty,
        message: context.l10n.vaultEmptyMessage,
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
          subtitle: Text('${formatBytes(it.size)} · ${formatDate(it.modified)}'),
          onTap: () => _open(it),
          trailing: IconButton(
            tooltip: context.l10n.browserOptions,
            icon: const LineIcon(Icons.more_vert_rounded),
            onPressed: () => _menu(it),
          ),
        );
      },
    );
  }
}

/// Liga/desliga destrancar com digital (só aparece se o aparelho tiver biometria).
class _BiometricToggle extends StatefulWidget {
  const _BiometricToggle({super.key});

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
    if (!mounted) return;
    showSnack(context, _enabled == true ? context.l10n.vaultFingerprintOn : context.l10n.vaultFingerprintOff);
  }

  @override
  Widget build(BuildContext context) {
    if (_available != true) return const SizedBox.shrink();
    return IconButton(
      tooltip: _enabled == true ? context.l10n.vaultDisableFingerprint : context.l10n.vaultUnlockWithFingerprint,
      icon: LineIcon(_enabled == true ? Icons.fingerprint_rounded : Icons.fingerprint_outlined),
      isSelected: _enabled == true,
      onPressed: _toggle,
    );
  }
}
