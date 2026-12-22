import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/job_builders.dart';
import '../../core/jobs.dart';
import '../../core/notifications.dart';
import '../../core/platform_bridge.dart';
import '../../l10n/l10n.dart';
import '../../network/remote_fs.dart' show partSuffix;
import '../../network/transfer_history.dart';
import '../../network/wormhole.dart';
import '../../network/wormhole_job.dart';
import '../shell.dart';
import '../widgets/common.dart';
import 'nearby_page.dart' show nearbySaveDir;
import '../widgets/line_icon.dart';

/// Enviar ([paths] preenchido) ou receber por código curto, sem estar na mesma rede.
class WormholePage extends StatefulWidget {
  const WormholePage({super.key, this.paths = const []});
  final List<String> paths;

  @override
  State<WormholePage> createState() => _WormholePageState();
}

class _WormholePageState extends State<WormholePage> {
  final _typed = TextEditingController();
  WormholeJob? _job;
  Job<Object?>? _preparing;
  TaskNotice? _notice;
  Directory? _temp;
  String? _code, _status;
  double? _progress;
  bool _running = false, _received = false, _cancelled = false;

  bool get _sending => widget.paths.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (_sending) WidgetsBinding.instance.addPostFrameCallback((_) => _run(_send));
  }

  @override
  void dispose() {
    _cancel();
    _typed.dispose();
    super.dispose();
  }

  void _cancel() {
    _cancelled = true;
    _preparing?.cancel();
    _job?.cancel();
  }

  void _show(String status, [double? progress]) {
    if (!mounted) return;
    setState(() {
      _status = status;
      _progress = progress;
    });
  }

  Future<void> _run(Future<void> Function(AppLocalizations l10n) body) async {
    if (_running || !mounted) return;
    final l10n = context.l10n;
    final notice = _notice = TaskNotice(_sending ? l10n.wormSendTitle : l10n.wormReceiveTitle, onCancel: _cancel);
    _cancelled = false;
    setState(() => _running = true);
    try {
      await body(l10n);
      notice.finish(ok: true, text: _status ?? '');
    } on JobCancelled {
      notice.finish(ok: null);
      _show(l10n.netSendCancelled);
    } on Object catch (e) {
      final text = _cancelled ? l10n.netSendCancelled : _errorText(l10n, e);
      notice.finish(ok: _cancelled ? null : false, text: text);
      _show(text);
    } finally {
      _job = null;
      _preparing = null;
      await _temp?.delete(recursive: true).catchError((_) => _temp!);
      _temp = null;
      if (mounted) {
        setState(() {
          _running = false;
          _code = null;
          _progress = null;
        });
      }
    }
  }

  static String _errorText(AppLocalizations l10n, Object e) => switch (e) {
    WormholeException(error: WormholeError.wrongCode) => l10n.wormWrongCode,
    WormholeException(error: WormholeError.notFound) => l10n.wormNotFound,
    WormholeException(error: WormholeError.declined) => l10n.wormDeclined,
    WormholeException(error: WormholeError.unreachable) => l10n.wormUnreachable,
    WormholeException(error: WormholeError.service) => l10n.wormService,
    WormholeException() => l10n.wormInterrupted,
    FileSystemException(:final message) => message,
    _ => '$e',
  };

  Future<T> _prepare<T>(Job<T> job) {
    _preparing = job;
    return job.result;
  }

  /// O protocolo leva um arquivo por código: pasta ou vários arquivos vão num zip, aberto do outro lado.
  Future<(String, WormholeOffer)> _pack(AppLocalizations l10n) async {
    final paths = widget.paths, first = paths.first;
    final folder = paths.length == 1 && await FileSystemEntity.isDirectory(first);
    if (paths.length == 1 && !folder) return (first, WormholeOffer(baseName(first), await File(first).length()));
    _show(l10n.netPreparing);
    final sources = folder ? [await for (final e in Directory(first).list()) e.path] : paths;
    if (sources.isEmpty) throw FileSystemException(l10n.commonEmptyFolder);
    final (bytes, files, _) = await _prepare(treeStatsJob(sources));
    final temp = _temp = await (await appTempDir()).createTemp('codigo');
    final zip = await _prepare(zipJob(sources, joinPath(temp.path, 'envio.zip')));
    final name = folder ? baseName(first) : 'Nexa Files';
    return (zip, WormholeOffer(name, await File(zip).length(), isFolder: true, files: files, unpacked: bytes));
  }

  void _transferred(AppLocalizations l10n, String name, int done, int total) {
    final text = l10n.netTransferProgress(name, formatBytes(done), formatBytes(total));
    final fraction = total == 0 ? 1.0 : done / total;
    _notice?.progress(text, fraction: fraction);
    _show(text, fraction);
  }

  Future<void> _remember(WormholeOffer offer, String folder) => TransferHistory.add(
    TransferRecord(
      sent: _sending,
      peer: currentL10n.wormByCode,
      count: offer.files,
      bytes: offer.size,
      at: DateTime.now(),
      folder: folder,
    ),
  );

  Future<void> _send(AppLocalizations l10n) async {
    final (path, offer) = await _pack(l10n);
    if (_cancelled || !mounted) throw const JobCancelled();
    if (await isMeteredNetwork()) {
      if (!mounted) throw const JobCancelled();
      final go = await confirm(context, l10n.netStreamMeteredTitle, l10n.wormMetered(formatBytes(offer.size)));
      if (!go) throw const JobCancelled();
    }
    _show(l10n.wormGettingCode);
    final job = _job = WormholeJob(
      WormholeSend(path, offer),
      onCode: (code) {
        if (mounted) setState(() => _code = code);
        _show(l10n.wormWaiting);
        _notice?.progress('${l10n.wormWaiting} $code');
      },
      onPeer: () => _show(l10n.wormConnected),
      onProgress: (done, total) => _transferred(l10n, offer.name, done, total),
    );
    if (_cancelled) job.cancel();
    await job.result;
    await _remember(offer, parentOf(widget.paths.first));
    _show(l10n.wormSent);
  }

  static String _safeName(String name) {
    final last = name.split(RegExp(r'[/\\]')).last.trim();
    return validateName(last) == null ? last : 'arquivo';
  }

  Future<void> _receive(AppLocalizations l10n) async {
    final code = normalizeWormholeCode(_typed.text);
    if (!isWormholeCode(code)) throw const WormholeException(WormholeError.notFound);
    final dir = nearbySaveDir();
    String? target;
    _show(l10n.netConnecting);
    final job = _job = WormholeJob(
      WormholeReceive(code),
      accept: (offer) async {
        if (!mounted) return null;
        final name = _safeName(offer.name);
        final ok = await confirm(
          context,
          l10n.wormReceiveAsk,
          '${offer.isFolder ? '$name (${l10n.nFiles(offer.files)})' : name}\n${formatBytes(offer.isFolder ? max(offer.unpacked, offer.size) : offer.size)}',
          ok: l10n.netAccept,
          cancel: l10n.netDecline,
        );
        if (!ok) return null;
        await Directory(dir).create(recursive: true);
        target = await uniquePath(dir, name);
        _show(l10n.wormConnected);
        return '$target$partSuffix';
      },
      onProgress: (done, total) => _transferred(l10n, target == null ? '' : baseName(target!), done, total),
    );
    final offer = (await job.result)!;
    final part = File('$target$partSuffix');
    if (offer.isFolder) {
      _show(l10n.netPreparing);
      // O .part não tem a extensão que o descompactador espera.
      final zip = await part.rename('$target$partSuffix.zip');
      try {
        await _prepare(unzipJob(zip.path, target!, maxBytes: max(offer.unpacked, 1 << 20) + (1 << 20)));
      } finally {
        await zip.delete().catchError((_) => zip);
      }
    } else {
      await part.rename(target!);
    }
    await _remember(offer, dir);
    _received = true;
    _typed.clear();
    _show(l10n.wormReceived(baseName(target!)));
  }

  Future<bool> _mayLeave() async =>
      !_running || await confirm(context, context.l10n.wormLeaveTitle, context.l10n.wormLeaveBody);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme, scheme = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_running,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !await _mayLeave() || !context.mounted) return;
        _cancel();
        Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_sending ? l10n.wormSendTitle : l10n.wormReceiveTitle)),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (_code case final code?) ...[
              Text(l10n.wormTellCode, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: SelectableText(
                  code,
                  style: text.displayMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    icon: const LineIcon(Icons.copy_rounded),
                    label: Text(l10n.copy),
                    onPressed: () => Clipboard.setData(ClipboardData(text: code)),
                  ),
                  FilledButton.tonalIcon(
                    icon: const LineIcon(Icons.share_rounded),
                    label: Text(l10n.share),
                    onPressed: () => SharePlus.instance.share(ShareParams(text: l10n.wormShareText(code))),
                  ),
                ],
              ),
            ],
            if (!_sending && !_running) ...[
              TextField(
                controller: _typed,
                autofocus: !_received,
                autocorrect: false,
                enableSuggestions: false,
                textAlign: TextAlign.center,
                style: text.headlineSmall,
                decoration: InputDecoration(labelText: l10n.wormCodeLabel, hintText: '7-123-456'),
                onSubmitted: (_) => _run(_receive),
              ),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => _run(_receive), child: Text(l10n.netReceive)),
            ],
            if (_status case final status?) ...[
              const SizedBox(height: 24),
              if (_running) LinearProgressIndicator(value: _progress),
              const SizedBox(height: 8),
              Semantics(liveRegion: true, child: Text(status, textAlign: TextAlign.center)),
            ],
            if (_sending && !_running && _status != null) ...[
              const SizedBox(height: 12),
              FilledButton.tonal(onPressed: () => _run(_send), child: Text(l10n.wormNewCode)),
            ],
            if (_received && !_running) ...[
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                icon: const LineIcon(Icons.folder_open_rounded),
                label: Text(l10n.openFolder),
                onPressed: () {
                  Navigator.of(context).popUntil((r) => r.isFirst);
                  Nav.instance.openFolder(nearbySaveDir());
                },
              ),
            ],
            const SizedBox(height: 32),
            Text(
              l10n.wormPrivacy,
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
