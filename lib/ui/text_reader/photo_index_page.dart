import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/photo_index.dart';
import '../../l10n/l10n.dart';
import '../home/hub_tools.dart' show primaryRoot;
import '../widgets/common.dart';
import '../widgets/folder_picker_page.dart';
import '../widgets/line_icon.dart';
import 'reader_common.dart';

/// Configurações > Busca no texto das fotos: ligar, escolher as pastas e acompanhar a leitura.
class PhotoIndexPage extends StatefulWidget {
  const PhotoIndexPage({super.key});

  @override
  State<PhotoIndexPage> createState() => _PhotoIndexPageState();
}

class _PhotoIndexPageState extends State<PhotoIndexPage> {
  PhotoIndexProgress? _progress;
  int _bytes = 0;
  bool _running = false, _asking = false;
  double? _download; // baixando o leitor
  bool _gone = false;
  Timer? _timer;

  PhotoIndexConfig get _config => PhotoIndex.config;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _gone = true;
    _timer?.cancel();
    super.dispose();
  }

  /// Enquanto lê, a contagem anda; parado, não há por que ficar olhando.
  Future<void> _refresh() async {
    _timer?.cancel();
    if (!_config.on) return;
    final running = await PhotoIndex.running(), progress = await PhotoIndex.progress();
    final bytes = await PhotoIndex.usedBytes();
    if (!mounted) return;
    setState(() {
      _running = running;
      _progress = progress;
      _bytes = bytes;
    });
    if (running) _timer = Timer(const Duration(seconds: 2), _refresh);
  }

  Future<void> _save({bool? on, List<String>? dirs}) async {
    await PhotoIndex.save(
      PhotoIndexConfig(on: on ?? _config.on, dirs: dirs ?? _config.dirs, hidden: AppState.instance.hiddenPaths),
    );
    if (mounted) setState(() {});
    await _refresh();
  }

  Future<void> _switch(bool on) async {
    if (_asking) return;
    if (!on) return _save(on: false);
    setState(() => _asking = true);
    try {
      if (!await askTextReader(context)) return;
      if (await TextReader.instance.missing() > 0) {
        if (!mounted) return;
        setState(() => _download = 0);
        await TextReader.instance.download(
          onProgress: (p) {
            if (mounted) setState(() => _download = p);
          },
          cancelled: () => _gone,
        );
      }
      if (_gone) return;
      await _save(on: true, dirs: _config.dirs.isEmpty ? PhotoIndex.suggestedDirs(primaryRoot()) : null);
      await _readNow();
    } on Object catch (e) {
      debugPrint('Busca no texto das fotos: $e');
      if (mounted) showSnack(context, context.l10n.photoAiFailed);
    } finally {
      if (mounted) {
        setState(() {
          _asking = false;
          _download = null;
        });
      }
    }
  }

  Future<void> _readNow() async {
    await PhotoIndex.readNow();
    if (mounted) setState(() => _running = true); // o Android começa em instantes
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 2), _refresh);
  }

  Future<void> _stop() async {
    await PhotoIndex.stop();
    await Future<void>.delayed(const Duration(milliseconds: 600)); // larga a foto atual
    await _refresh();
  }

  Future<void> _addFolder() async {
    final dir = await pickFolder(context, title: context.l10n.photoIndexPick, start: primaryRoot());
    if (dir == null || _config.dirs.contains(dir)) return;
    await _save(dirs: [..._config.dirs, dir]);
    await _readNow();
  }

  Future<void> _forget() async {
    final l = context.l10n;
    if (!await confirm(context, l.photoIndexForget, l.photoIndexForgetBody, ok: l.delete, destructive: true)) return;
    await PhotoIndex.stop();
    await _save(on: false);
    await PhotoIndex.forget();
    if (mounted) setState(() => _bytes = 0);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 13, height: 1.4, color: scheme.onSurfaceVariant);
    Widget card(Widget child) => Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(20),
      ),
      child: child,
    );
    return Scaffold(
      appBar: AppBar(title: Text(l.photoIndexTitle)),
      body: ListView(
        padding: const EdgeInsets.only(top: 6, bottom: 32),
        children: [
          card(
            MergeSemantics(
              child: Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(l.photoIndexOn, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(l.photoIndexOnHint, style: muted),
                      ],
                    ),
                  ),
                  Switch(value: _config.on || _asking, onChanged: _asking ? null : _switch),
                ],
              ),
            ),
          ),
          if (_download case final d?)
            card(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Text(l.photoAiDownloading),
                  LinearProgressIndicator(value: d == 0 ? null : d),
                ],
              ),
            ),
          if (_config.on) ...[
            card(_progressCard(l, muted)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: SectionHeader(l.photoIndexFolders)),
            for (final d in _config.dirs)
              ListTile(
                contentPadding: const EdgeInsets.only(left: 20, right: 8),
                leading: const LineIcon(Icons.folder_rounded),
                title: Text(AppState.instance.displayName(d), maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(
                  AppState.instance.friendlyPath(d),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5),
                ),
                trailing: IconButton(
                  tooltip: l.remove,
                  icon: const LineIcon(Icons.close_rounded, size: 20),
                  onPressed: () => _save(dirs: [..._config.dirs]..remove(d)),
                ),
              ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: LineIcon(Icons.add_rounded, color: scheme.primary),
              title: Text(
                l.photoIndexAddFolder,
                style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600),
              ),
              onTap: _addFolder,
            ),
          ],
          if (_bytes > 0)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              leading: const LineIcon(Icons.delete_outline_rounded),
              title: Text(l.photoIndexForget),
              subtitle: Text(l.photoIndexForgetHint(formatBytes(_bytes)), style: const TextStyle(fontSize: 12.5)),
              onTap: _forget,
            ),
        ],
      ),
    );
  }

  Widget _progressCard(AppLocalizations l, TextStyle muted) {
    final p = _progress;
    if (p == null) return const LinearProgressIndicator();
    final all = p.done >= p.total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                p.total == 0 ? l.photoIndexNoPhotos : l.photoIndexProgress(p.done, p.total),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            if (p.total > 0) Text('${p.done * 100 ~/ p.total}%', style: muted),
          ],
        ),
        if (p.total > 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(
              value: p.done / p.total,
              borderRadius: BorderRadius.circular(3),
              minHeight: 6,
            ),
          ),
        Text(all ? l.photoIndexAllRead : (_running ? l.photoIndexReading : l.photoIndexWhen), style: muted),
        if (!all)
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
            onPressed: _running ? _stop : _readNow,
            child: Text(_running ? l.photoIndexStop : l.photoIndexReadNow),
          ),
      ],
    );
  }
}
