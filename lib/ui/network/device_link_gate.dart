import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/notifications.dart';
import '../../core/platform_bridge.dart';
import '../../l10n/l10n.dart';
import '../../network/device_link.dart';
import '../../network/ftp_server.dart';
import '../../network/nearby_share.dart';
import '../../network/remote_fs.dart';
import '../widgets/common.dart';
import '../widgets/folder_picker_page.dart';
import 'remote_browser_page.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';

/// Quem está com acesso a este aparelho agora (null = ninguém).
final linkGuests = ValueNotifier<List<LinkRequest>>(const []);

LinkHost? _host;

Future<void> stopLinkSharing([LinkRequest? guest]) async => _host?.stopSharing(guest);

/// Com o app aberto, deixa este aparelho aparecer na busca dos outros e pergunta antes de liberar.
class DeviceLinkGate extends StatefulWidget {
  const DeviceLinkGate({super.key, required this.child});
  final Widget child;

  @override
  State<DeviceLinkGate> createState() => _DeviceLinkGateState();
}

class _DeviceLinkGateState extends State<DeviceLinkGate> with WidgetsBindingObserver {
  final _noticeId = Notifications.newId();
  bool _foreground = true, _listening = false;
  String? _chosenName;
  Future<void> _queue = Future.value(); // liga e desliga em ordem, mesmo com trocas rápidas de app

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppState.instance.addListener(_sync);
    _sync();
  }

  @override
  void dispose() {
    AppState.instance.removeListener(_sync);
    WidgetsBinding.instance.removeObserver(this);
    _foreground = false;
    _sync();
    stopLinkSharing();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!Platform.isAndroid) return; // no PC, minimizado continua visível
    if (state == AppLifecycleState.resumed) _foreground = true;
    if (state == AppLifecycleState.paused) _foreground = false;
    _sync();
  }

  bool get _wanted => _foreground && AppState.instance.settings.linkVisible;

  void _sync() {
    final chosen = AppState.instance.settings.shownName;
    if (chosen != _chosenName) {
      _chosenName = chosen;
      AppState.instance.shownName().then((n) => _host?.name = n);
    }
    if (_wanted == _listening) return;
    _listening = _wanted;
    final on = _listening;
    _queue = _queue.then((_) async {
      try {
        if (!on) return await _host?.hide();
        final host = _host ??= LinkHost(name: await AppState.instance.shownName(), ask: _ask, onChanged: _changed);
        await host.start();
      } on Object catch (e) {
        // Sem rede ou com a porta ocupada: o app segue normal, só não aparece na busca.
        debugPrint('Conectar a um aparelho: $e');
      }
    });
  }

  void _changed() {
    final guests = linkGuests.value = _host?.guests ?? const [];
    if (guests.isEmpty) return unawaited(Notifications.cancel(_noticeId));
    Notifications.askOnce();
    Notifications.show(
      _noticeId,
      title: currentL10n.linkSharingWith(guests.map((g) => g.name).join(', ')),
      ongoing: true,
      server: true,
      action: currentL10n.netStop,
      onAction: stopLinkSharing,
    );
  }

  Future<LinkPermit?> _ask(LinkRequest request, Future<void> expired) async {
    if (!mounted) return null;
    bringToFront();
    final answer = await showDialog<(LinkPermit, bool)>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _PermitDialog(request: request, expired: expired),
    );
    final (permit, askBack) = answer ?? (null, false);
    final peer = request.peer;
    if (askBack && peer != null) {
      // Depois que o outro lado receber o acesso e abrir os arquivos: aí a pergunta aparece por cima, lá.
      unawaited(
        Future<void>.delayed(const Duration(seconds: 2), () {
          if (mounted) connectToPeer(context, peer);
        }),
      );
    }
    return permit;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _PermitDialog extends StatefulWidget {
  const _PermitDialog({required this.request, required this.expired});
  final LinkRequest request;
  final Future<void> expired;

  @override
  State<_PermitDialog> createState() => _PermitDialogState();
}

class _PermitDialogState extends State<_PermitDialog> {
  late String _root = configuredDir(AppState.instance.settings.ftpRoot, AppState.instance.home);
  bool _canWrite = false, _askBack = false;

  @override
  void initState() {
    super.initState();
    widget.expired.then((_) {
      if (!mounted) return;
      // Pode haver o seletor de pasta por cima: tira só este diálogo.
      final route = ModalRoute.of(context);
      if (route != null && route.isActive) Navigator.of(context).removeRoute(route);
    });
  }

  Future<void> _pick() async {
    final l10n = context.l10n;
    final dir = await pickFolder(context, title: l10n.linkFolder, start: _root, ok: l10n.netUseThisFolder);
    if (dir == null || !mounted) return;
    final app = AppState.instance;
    app.updateSettings(app.settings.copyWith(ftpRoot: dir));
    setState(() => _root = dir);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      icon: const LineIcon(Icons.phonelink_rounded),
      title: Text(l10n.linkAskTitle),
      contentPadding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(l10n.linkAskBody(widget.request.name, widget.request.host)),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              title: Text(l10n.linkFolder),
              subtitle: Text(_root, maxLines: 2, overflow: TextOverflow.ellipsis),
              trailing: const LineIcon(Icons.folder_open_rounded),
              onTap: _pick,
            ),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              title: Text(l10n.linkCanWrite),
              subtitle: Text(l10n.linkCanWriteHint),
              value: _canWrite,
              onChanged: (v) => setState(() => _canWrite = v),
            ),
            if (widget.request.peer != null)
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                title: Text(l10n.linkAskBack(widget.request.name)),
                subtitle: Text(l10n.linkAskBackHint),
                value: _askBack,
                onChanged: (v) => setState(() => _askBack = v),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.linkDeny)),
        FilledButton(
          onPressed: () => Navigator.pop(context, (LinkPermit(_root, canWrite: _canWrite), _askBack)),
          child: Text(l10n.linkAllow),
        ),
      ],
    );
  }
}

/// Acessos já recebidos, por aparelho. Valem até o dono parar de compartilhar; ficam só na memória.
final _granted = <String, LinkAccess>{};

/// Abre os arquivos de [peer]. Se ele já permitiu e continua compartilhando, entra direto; senão, pede e espera.
Future<void> connectToPeer(BuildContext context, NearbyPeer peer) async {
  final navigator = Navigator.of(context);
  final client = HttpClient();
  var cancelled = false;
  final waiting = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 20),
            Expanded(child: Text('${ctx.l10n.linkWaiting(peer.name)} (${peer.host})')),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              cancelled = true;
              client.close(force: true);
            },
            child: Text(ctx.l10n.cancel),
          ),
        ],
      ),
    ),
  );
  unawaited(navigator.push(waiting));
  try {
    RemoteServer serverOf(LinkAccess a) =>
        RemoteServer(kind: RemoteKind.ftp, host: peer.host, port: a.port, user: FtpServer.user, label: peer.name);
    Future<RemoteFs> open(LinkAccess a) => RemoteFs.connect(serverOf(a), a.password, checkHostKey: (_) async => false);

    final key = '${peer.host}|${peer.name}';
    var access = _granted[key];
    RemoteFs? fs;
    if (access != null) {
      try {
        fs = await open(access).timeout(const Duration(seconds: 5));
      } on Object {
        _granted.remove(key); // o dono parou de compartilhar: pede de novo
      }
      if (cancelled) return await fs?.close();
    }
    if (fs == null || access == null) {
      access = await requestAccess(
        peer,
        myName: await AppState.instance.shownName(),
        client: client,
        myPort: _host?.port,
      );
      fs = await open(access);
      _granted[key] = access;
    }
    final LinkAccess(:password) = access;
    final server = serverOf(access), opened = fs;
    if (cancelled || !navigator.mounted) return await opened.close();
    navigator.removeRoute(waiting);
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => RemoteBrowserPage(server: server, fs: opened, password: password),
      ),
    );
  } on Object catch (e) {
    if (cancelled || !context.mounted) return;
    showSnack(context, e is NearbyRejected ? e.message : context.l10n.netConnectFailed(describeError(e)));
  } finally {
    client.close(force: true);
    if (waiting.isActive) navigator.removeRoute(waiting);
  }
}
