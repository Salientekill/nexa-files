import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/jobs.dart';
import '../../core/notifications.dart';
import '../../core/fs.dart';
import '../../core/platform_bridge.dart';
import '../../network/nearby_share.dart';
import '../../network/transfer_history.dart';
import '../browser/browser_controller.dart';
import '../shell.dart';
import '../widgets/common.dart';
import '../widgets/file_picker_page.dart';
import 'transfer_history_page.dart';
import 'wifi_share_page.dart';

/// Remetente: envia/recebe arquivos entre aparelhos com o Nexa na mesma rede Wi-Fi.
class NearbyPage extends StatelessWidget {
  const NearbyPage({super.key, this.paths = const []});
  final List<String> paths; // já escolhidos (ex.: "Enviar para aparelho" na seleção)

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    initialIndex: paths.isEmpty ? 1 : 0,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Enviar para aparelho'),
        actions: [
          if (Platform.isAndroid)
            IconButton(
              tooltip: 'Compartilhar o Nexa',
              icon: const Icon(Icons.qr_code_2_rounded),
              onPressed: () =>
                  Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => const WifiSharePage(root: '', shareApp: true))),
            ),
          IconButton(
            tooltip: 'Histórico',
            icon: const Icon(Icons.history_rounded),
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const TransferHistoryPage())),
          ),
        ],
        bottom: const TabBar(
          tabs: [
            Tab(icon: Icon(Icons.upload_rounded), text: 'Enviar'),
            Tab(icon: Icon(Icons.download_rounded), text: 'Receber'),
          ],
        ),
      ),
      body: TabBarView(
        children: [
          _SendTab(initial: paths),
          const _ReceiveTab(),
        ],
      ),
    ),
  );
}

String nearbySaveDir() {
  final app = AppState.instance;
  return configuredDir(app.settings.receiveDir, joinPath(joinPath(app.home, 'Download'), 'Nexa Recebidos'));
}

class _SendTab extends StatefulWidget {
  const _SendTab({required this.initial});
  final List<String> initial;

  @override
  State<_SendTab> createState() => _SendTabState();
}

class _SendTabState extends State<_SendTab> with AutomaticKeepAliveClientMixin {
  late final List<String> _paths = [...widget.initial];
  List<NearbyPeer>? _peers;
  bool _searching = false;
  double? _progress;
  String? _status;

  @override
  bool get wantKeepAlive => true;

  Future<void> _add(FileKind kind) async {
    final picked = await pickFiles(context, kind, multiple: true);
    if (picked != null) setState(() => _paths.addAll(picked.where((p) => !_paths.contains(p))));
  }

  Future<void> _search() async {
    setState(() {
      _searching = true;
      _peers = null;
    });
    await setMulticastLock(true);
    try {
      final peers = await discoverPeers();
      if (mounted) setState(() => _peers = peers);
    } on Object catch (e) {
      if (mounted) showSnack(context, 'Falha ao procurar: $e');
    } finally {
      await setMulticastLock(false);
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _send(NearbyPeer peer) async {
    setState(() {
      _progress = 0;
      _status = 'Aguardando ${peer.name} aceitar…';
    });
    var cancelled = false;
    final notice = TaskNotice('Enviando para ${peer.name}', onCancel: () => cancelled = true);
    var bytes = 0;
    try {
      await sendToPeer(
        peer,
        _paths,
        senderName: await deviceName(),
        onProgress: (sent, total, name) {
          if (cancelled) throw const JobCancelled(); // aborta o envio no próximo bloco
          bytes = total;
          notice.progress(
            '$name • ${formatBytes(sent)} de ${formatBytes(total)}',
            fraction: total == 0 ? 1 : sent / total,
          );
          if (mounted) {
            setState(() {
              _progress = total == 0 ? 1 : sent / total;
              _status = '$name • ${formatBytes(sent)} de ${formatBytes(total)}';
            });
          }
        },
      );
      notice.finish(ok: true, text: plural(_paths.length, 'item', 'itens'));
      await TransferHistory.add(
        TransferRecord(
          sent: true,
          peer: peer.name,
          count: _paths.length,
          bytes: bytes,
          at: DateTime.now(),
          folder: parentOf(_paths.first),
        ),
      );
      if (mounted) setState(() => _status = 'Enviado para ${peer.name}');
    } on JobCancelled {
      notice.finish(ok: null);
      if (mounted) setState(() => _status = 'Envio cancelado');
    } on Object catch (e) {
      notice.finish(ok: false, text: e is NearbyRejected ? e.message : '$e');
      if (mounted) setState(() => _status = e is NearbyRejected ? e.message : 'Falha no envio: $e');
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final scheme = Theme.of(context).colorScheme;
    final peers = _peers;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Text(
          'O outro aparelho precisa abrir o Nexa em Enviar para aparelho → Receber, na mesma rede Wi-Fi.',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final k in [FileKind.image, FileKind.video, FileKind.audio, FileKind.document, FileKind.apk])
              ActionChip(avatar: Icon(k.icon, size: 18), label: Text(k.label), onPressed: () => _add(k)),
          ],
        ),
        const SizedBox(height: 8),
        if (_paths.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline_rounded),
              title: Text('Nenhum arquivo escolhido'),
              subtitle: Text('Toque nos tipos acima ou selecione itens em Arquivos e use Mais → Enviar para aparelho.'),
            ),
          )
        else
          Card(
            child: Column(
              children: [
                ListTile(
                  title: Text(plural(_paths.length, 'item', 'itens')),
                  trailing: TextButton(onPressed: () => setState(_paths.clear), child: const Text('Limpar')),
                ),
                for (final p in _paths.take(6))
                  ListTile(
                    dense: true,
                    leading: FileIcon(path: p, isDir: false, size: 32),
                    title: Text(baseName(p), maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => setState(() => _paths.remove(p)),
                    ),
                  ),
                if (_paths.length > 6) ListTile(dense: true, title: Text('e mais ${_paths.length - 6}…')),
              ],
            ),
          ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _searching || _paths.isEmpty || _progress != null ? null : _search,
          icon: _searching
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.radar_rounded),
          label: Text(_searching ? 'Procurando…' : 'Procurar aparelhos'),
        ),
        if (peers != null && peers.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Nenhum aparelho encontrado. Confira se o outro está em Receber e na mesma rede.'),
          ),
        for (final p in peers ?? const <NearbyPeer>[])
          Card(
            child: ListTile(
              leading: const Icon(Icons.smartphone_rounded),
              title: Text(p.name),
              subtitle: Text(p.host),
              trailing: const Icon(Icons.send_rounded),
              enabled: _progress == null,
              onTap: () => _send(p),
            ),
          ),
        if (_status != null) ...[
          const SizedBox(height: 16),
          if (_progress != null) LinearProgressIndicator(value: _progress),
          const SizedBox(height: 8),
          Text(_status!),
        ],
      ],
    );
  }
}

class _ReceiveTab extends StatefulWidget {
  const _ReceiveTab();

  @override
  State<_ReceiveTab> createState() => _ReceiveTabState();
}

class _ReceiveTabState extends State<_ReceiveTab> with AutomaticKeepAliveClientMixin {
  NearbyReceiver? _receiver;
  String? _name, _error, _status;
  double? _progress;
  List<String> _saved = const [];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _receiver?.stop();
    setMulticastLock(false);
    super.dispose();
  }

  TaskNotice? _notice;
  bool _cancelReceive = false;

  Future<void> _start() async {
    NearbyReceiver? r;
    try {
      final name = await deviceName();
      await setMulticastLock(true);
      r = NearbyReceiver(name: name, saveDir: nearbySaveDir(), accept: _ask)
        ..onProgress = (got, total, file) {
          final n = _notice ??= TaskNotice('Recebendo arquivos', onCancel: () => _cancelReceive = true);
          if (_cancelReceive) {
            _cancelReceive = false;
            _notice = null;
            n.finish(ok: null);
            throw const JobCancelled(); // derruba o arquivo atual; o remetente vê a falha
          }
          n.progress('$file • ${formatBytes(got)} de ${formatBytes(total)}', fraction: total == 0 ? 1 : got / total);
          if (mounted) {
            setState(() {
              _progress = total == 0 ? 1 : got / total;
              _status = '$file • ${formatBytes(got)} de ${formatBytes(total)}';
            });
          }
        }
        ..onDone = (offer, saved) {
          _notice?.finish(ok: true, text: 'Recebidos ${formatCount(saved.length)} de ${offer.sender}');
          _notice = null;
          TransferHistory.add(
            TransferRecord(
              sent: false,
              peer: offer.sender,
              count: saved.length,
              bytes: offer.totalSize,
              at: DateTime.now(),
              folder: nearbySaveDir(),
            ),
          );
          if (!mounted) return;
          setState(() {
            _progress = null;
            _saved = saved;
            _status = 'Recebidos ${formatCount(saved.length)} de ${offer.sender}';
          });
          scanMedia(saved);
        };
      await r.start();
      if (!mounted) return await r.stop();
      setState(() {
        _receiver = r;
        _name = name;
      });
    } on Object catch (e) {
      await r?.stop(); // o servidor HTTP pode ter subido antes da falha (ex.: porta UDP ocupada)
      if (mounted) setState(() => _error = 'Não foi possível ficar visível na rede: $e');
    }
  }

  Future<bool> _ask(NearbyOffer offer) async {
    if (!mounted) return false;
    final ok = await confirm(
      context,
      'Receber de ${offer.sender}?',
      '${plural(offer.files.length, 'arquivo', 'arquivos')}, ${formatBytes(offer.totalSize)}.\n'
          '${offer.files.take(5).map((f) => '• ${f.name}').join('\n')}'
          '${offer.files.length > 5 ? '\n…' : ''}',
      ok: 'Aceitar',
      cancel: 'Recusar',
    );
    if (ok && mounted) setState(() => _status = 'Recebendo de ${offer.sender}…');
    return ok;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final scheme = Theme.of(context).colorScheme;
    if (_error != null) return EmptyState(icon: Icons.wifi_off_rounded, title: _error!);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Icon(Icons.wifi_tethering_rounded, size: 72, color: scheme.primary),
        const SizedBox(height: 12),
        Text(
          _receiver == null ? 'Preparando…' : 'Visível como "$_name"',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(
          'Mantenha esta tela aberta. Você confirma cada envio antes de receber.\n'
          'Os arquivos vão para ${AppState.instance.friendlyPath(nearbySaveDir())}.',
          textAlign: TextAlign.center,
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        if (_status != null) ...[
          const SizedBox(height: 24),
          if (_progress != null) LinearProgressIndicator(value: _progress),
          const SizedBox(height: 8),
          Text(_status!, textAlign: TextAlign.center),
        ],
        if (_saved.isNotEmpty) ...[
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: () {
              Navigator.of(context).popUntil((r) => r.isFirst);
              Nav.instance.value = Nav.files;
              BrowserController.instance.open(nearbySaveDir());
            },
            icon: const Icon(Icons.folder_open_rounded),
            label: const Text('Abrir a pasta'),
          ),
        ],
      ],
    );
  }
}
