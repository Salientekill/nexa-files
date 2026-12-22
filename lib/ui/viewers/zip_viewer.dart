import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/platform_bridge.dart';
import '../../core/app_state.dart';
import '../../core/archive_ops.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/job_builders.dart';
import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../browser/browser_controller.dart';
import '../browser/entry_actions.dart';
import '../widgets/common.dart';
import '../widgets/folder_picker_page.dart';
import '../widgets/line_icon.dart';
import '../widgets/drag_select.dart';

/// Conteúdo de um compactado (ZIP, APK, 7z, RAR, TAR, GZ) sem extrair: navega pelas pastas, abre um
/// item (só ele é extraído, para o cache), seleciona e extrai só o escolhido, ou extrai tudo.
/// [extractTo]: pasta de destino (padrão: ao lado do ZIP; arquivos vindos de outros apps vão para Downloads).
class ZipViewer extends StatefulWidget {
  const ZipViewer({super.key, required this.path, this.extractTo});
  final String path;
  final String? extractTo;

  @override
  State<ZipViewer> createState() => _ZipViewerState();
}

class _ZipViewerState extends State<ZipViewer> {
  late Future<List<ZipEntryInfo>> _entries = listZipJob(widget.path).result;
  String? _password;
  String _dir = ''; // pasta atual dentro do compactado
  final _selected = <String>{};

  Future<void> _unlock() async {
    final password = await promptText(
      context,
      context.l10n.viewerArchiveProtected,
      label: context.l10n.viewerPassword,
      ok: context.l10n.open,
      obscure: true,
    );
    if (password == null) return;
    setState(() {
      _password = password;
      _entries = listZipJob(widget.path, password: password).result;
    });
  }

  /// Extrai [only] em [dest], pedindo a senha se precisar. true = concluiu.
  Future<bool> _extract(Set<String> only, String dest, String title) async {
    while (true) {
      Object? failure;
      final ok = await runJobDialog(
        context,
        title,
        unzipJob(widget.path, dest, password: _password, maxBytes: AppState.instance.volumeOf(dest)?.free, only: only),
        onError: (e) => failure = e,
      );
      if (ok) return true;
      if (!mounted) return false;
      if (failure == null) return false; // cancelado
      if (!isPasswordError(failure!)) {
        showSnack(context, context.l10n.viewerExtractError('$failure'));
        return false;
      }
      final password = await promptText(
        context,
        _password == null ? context.l10n.viewerArchivePasswordProtected : context.l10n.viewerWrongPassword,
        label: context.l10n.viewerPassword,
        ok: context.l10n.viewerExtract,
        obscure: true,
      );
      if (password == null || !mounted) return false;
      _password = password;
    }
  }

  /// Abre um item extraindo só ele para o cache (pasta por compactado, reaproveitada).
  Future<void> _open(ZipEntryInfo e) async {
    final tmp = await appTempDir();
    // Data e tamanho entram na chave: outro compactado no mesmo lugar não mostra o conteúdo do antigo.
    final st = await File(widget.path).stat();
    final key = sha1.convert('${widget.path}|${st.size}|${st.modified}'.codeUnits).toString().substring(0, 12);
    final dest = joinPath(joinPath(tmp.path, 'archive_preview'), key);
    final file = e.name.split('/').where((p) => p.isNotEmpty).fold(dest, joinPath);
    if (!File(file).existsSync() && (!mounted || !await _extract({e.name}, dest, context.l10n.viewerOpening))) return;
    final entry = await statEntry(file);
    if (entry != null && mounted) await openEntry(context, entry);
  }

  /// Extrai para uma pasta oculta dentro do destino e move de lá pelo fluxo de colar, que pergunta
  /// o que fazer com nomes repetidos (manter os dois, substituir, pular). Mesmo volume: mover é renomear.
  Future<void> _extractSelected() async {
    final target = await pickFolder(
      context,
      title: context.l10n.viewerExtractSelectedTitle,
      start: widget.extractTo ?? parentOf(widget.path),
      ok: context.l10n.viewerExtractHere,
    );
    if (target == null || !mounted) return;
    final staging = joinPath(target, '.nexa-extract-${DateTime.now().millisecondsSinceEpoch}');
    void cleanup() {
      try {
        if (Directory(staging).existsSync()) Directory(staging).deleteSync(recursive: true);
      } on FileSystemException {
        // Sobra uma pasta oculta vazia; não impede nada.
      }
    }

    if (!await _extract(Set.of(_selected), staging, context.l10n.viewerExtracting)) return cleanup();
    final sources = [for (final name in _selected) name.split('/').where((p) => p.isNotEmpty).fold(staging, joinPath)]
        .where((p) => FileSystemEntity.typeSync(p) != FileSystemEntityType.notFound)
        .toList();
    if (!mounted) return cleanup();
    final started = await transferFlow(
      context,
      sources,
      target,
      move: true,
      onFinished: () {
        cleanup();
        StorageIndexService.instance.markDirty([target]);
        BrowserController.instance.refresh();
      },
    );
    if (!started) return cleanup();
    if (!mounted) return;
    showSnack(context, context.l10n.viewerExtractingIn(AppState.instance.friendlyPath(target)));
    setState(_selected.clear);
  }

  void _tap(ZipEntryInfo e) {
    if (_selected.isNotEmpty) return _toggle(e);
    if (e.isDir) {
      setState(() => _dir = e.name);
    } else {
      _open(e);
    }
  }

  void _toggle(ZipEntryInfo e) =>
      setState(() => _selected.contains(e.name) ? _selected.remove(e.name) : _selected.add(e.name));

  @override
  Widget build(BuildContext context) {
    final selecting = _selected.isNotEmpty;
    return PopScope(
      // "Voltar" sobe uma pasta dentro do compactado (ou limpa a seleção) antes de fechar a tela.
      canPop: _dir.isEmpty && !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        setState(() => selecting ? _selected.clear() : _dir = parentInArchive(_dir));
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            selecting ? context.l10n.nSelected(_selected.length) : baseName(widget.path),
            style: const TextStyle(fontSize: 18),
          ),
          actions: [
            if (selecting)
              IconButton(
                tooltip: context.l10n.viewerClearSelection,
                icon: const LineIcon(Icons.close_rounded),
                onPressed: () => setState(_selected.clear),
              ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: selecting
              ? _extractSelected
              : () async {
                  await extractFlow(context, widget.path, destDir: widget.extractTo);
                  if (context.mounted) Navigator.pop(context);
                },
          icon: const LineIcon(Icons.unarchive_rounded),
          label: Text(selecting ? context.l10n.viewerExtractSelectedTo : context.l10n.viewerExtractAll),
        ),
        body: FutureBuilder<List<ZipEntryInfo>>(
          future: _entries,
          builder: (context, snap) {
            if (snap.hasError) {
              final locked = isPasswordError(snap.error!);
              return EmptyState(
                icon: locked ? Icons.lock_rounded : Icons.folder_zip_rounded,
                title: locked ? context.l10n.viewerPasswordProtected : context.l10n.viewerArchiveInvalid,
                message: locked
                    ? null
                    : switch (snap.error) {
                        FormatException(:final message) => message,
                        final e => '$e',
                      },
                action: locked
                    ? FilledButton.tonal(onPressed: _unlock, child: Text(context.l10n.viewerEnterPassword))
                    : null,
              );
            }
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            return _list(snap.data!);
          },
        ),
      ),
    );
  }

  // Calculados uma vez por lista/pasta: o build roda a cada toque (selecionar um item) e varria o
  // compactado inteiro de novo (100 mil entradas: centenas de ms de travada por toque).
  List<ZipEntryInfo>? _all;
  (int, int) _summary = (0, 0); // arquivos, bytes
  String? _childrenDir;
  List<ZipEntryInfo> _children = const [];

  Widget _list(List<ZipEntryInfo> all) {
    if (!identical(all, _all)) {
      _all = all;
      _childrenDir = null;
      var n = 0, bytes = 0;
      for (final e in all) {
        if (e.isDir) continue;
        n++;
        bytes += e.size;
      }
      _summary = (n, bytes);
    }
    if (_childrenDir != _dir) {
      _childrenDir = _dir;
      _children = archiveChildren(all, _dir);
    }
    final items = _children;
    final (fileCount, total) = _summary;
    final scheme = Theme.of(context).colorScheme;
    return DragSelect<String>(
      selected: _selected,
      keyAt: (i) => i < items.length ? items[i].name : null,
      onChanged: (next) => setState(
        () => _selected
          ..clear()
          ..addAll(next),
      ),
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 96),
        itemCount: items.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return ListTile(
              leading: _dir.isEmpty
                  ? null
                  : IconButton(
                      tooltip: context.l10n.viewerParentFolder,
                      icon: const LineIcon(Icons.arrow_upward_rounded),
                      onPressed: () => setState(() => _dir = parentInArchive(_dir)),
                    ),
              title: Text(
                _dir.isEmpty
                    ? context.l10n.viewerArchiveSummary(context.l10n.nFiles(fileCount), formatBytes(total))
                    : '/$_dir',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(context.l10n.viewerArchiveHint, style: TextStyle(color: scheme.onSurfaceVariant)),
            );
          }
          final e = items[i - 1];
          final selected = _selected.contains(e.name);
          return DragSelectItem(
            index: i - 1,
            builder: (context, hold) => ListTile(
              selected: selected,
              leading: FileIcon(path: e.name, isDir: e.isDir, size: 40, local: false),
              title: Text(baseName(e.name), maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: selected ? const LineIcon(Icons.check_circle_rounded) : Text(formatBytes(e.size)),
              onTap: () => _tap(e),
              onLongPress: hold,
            ),
          );
        },
      ),
    );
  }
}

/// "a/b/c" -> "a/b"; "a" -> "" (raiz).
String parentInArchive(String dir) {
  final slash = dir.lastIndexOf('/');
  return slash < 0 ? '' : dir.substring(0, slash);
}
