import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/organize.dart';
import '../../core/platform_bridge.dart' show scanMedia;
import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../browser/browser_controller.dart';
import '../media/media_parts.dart' show MediaButton;
import '../photos/photo_parts.dart' show PhotoSegments;
import '../widgets/common.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';

String organizeFolder(AppLocalizations l, OrganizeGroup g) => switch (g) {
  OrganizeGroup.documents => l.orgDocuments,
  OrganizeGroup.images => l.orgImages,
  OrganizeGroup.installers => l.orgInstallers,
  OrganizeGroup.videos => l.orgVideos,
  OrganizeGroup.music => l.orgMusic,
  OrganizeGroup.archives => l.orgArchives,
  OrganizeGroup.others => l.orgOthers,
};

/// Mostra para onde vai cada arquivo solto da pasta de downloads e só então move.
class OrganizePage extends StatefulWidget {
  const OrganizePage({super.key, required this.dir});
  final String dir;

  @override
  State<OrganizePage> createState() => _OrganizePageState();
}

class _OrganizePageState extends State<OrganizePage> {
  List<LooseFile>? _files;
  List<OrganizePart> _parts = const [];
  Map<String, String> _last = const {}; // a organização anterior, que ainda dá para desfazer
  final _off = <String>{}; // o que a pessoa tirou da lista
  var _by = OrganizeBy.type;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final files = await looseFiles(widget.dir, hidden: AppState.instance.hiddenPaths);
      final last = await OrganizeLog.load();
      if (!mounted) return;
      setState(() {
        _files = files;
        _last = last;
        _error = null;
      });
      _split();
    } on Object catch (e) {
      if (mounted) setState(() => _error = describeError(e));
    }
  }

  void _split() => setState(() {
    _parts = organizeParts(_files!, _by);
    _off.clear();
    for (final p in _parts) {
      if (!p.wanted) _off.addAll([for (final f in p.files) f.path]);
    }
  });

  List<LooseFile> get _picked => [
    for (final f in _files ?? const <LooseFile>[])
      if (!_off.contains(f.path)) f,
  ];

  /// Os favoritos, as etiquetas e as listas do app seguem os arquivos para o lugar novo.
  Future<void> _moved(Map<String, String> moves) async {
    AppState.instance.pathsMoved(moves);
    StorageIndexService.instance.markDirty([...moves.keys, ...moves.values]);
    BrowserController.instance.refresh();
    await scanMedia([...moves.keys, ...moves.values]);
  }

  Future<void> _organize() async {
    final l = context.l10n, picked = _picked;
    setState(() => _busy = true);
    try {
      final done = await organizeFiles(organizeTargets(widget.dir, picked, _by, (g) => organizeFolder(l, g)));
      if (done.moves.isNotEmpty) await OrganizeLog.save(done.moves);
      await _moved(done.moves);
      if (!mounted) return;
      showSnack(
        context,
        [l.orgDone(done.moves.length), if (done.failed > 0) l.orgFailed(done.failed)].join(' '),
        action: (l.viewerUndo, _undo),
      );
      await _load();
    } on Object catch (e) {
      if (mounted) showSnack(context, describeError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _undo() async {
    final moves = await OrganizeLog.load();
    if (moves.isEmpty) return;
    if (mounted) setState(() => _busy = true);
    final done = await undoOrganize(moves);
    await OrganizeLog.save(const {});
    await _moved(done.moves);
    if (!mounted) return;
    final l = context.l10n;
    setState(() => _busy = false);
    showSnack(context, [l.orgUndone(done.moves.length), if (done.failed > 0) l.orgGone(done.failed)].join(' '));
    await _load();
  }

  void _toggle(OrganizePart p) => setState(() {
    final paths = [for (final f in p.files) f.path];
    paths.any((f) => !_off.contains(f)) ? _off.addAll(paths) : _off.removeAll(paths);
  });

  /// Os arquivos do grupo, para tirar um ou outro.
  Future<void> _review(OrganizePart p, String title) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(title, style: Theme.of(ctx).textTheme.titleLarge),
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: p.files.length,
                  itemBuilder: (_, i) {
                    final f = p.files[i];
                    return CheckboxListTile(
                      value: !_off.contains(f.path),
                      onChanged: (on) {
                        setState(() => on! ? _off.remove(f.path) : _off.add(f.path));
                        set(() {});
                      },
                      secondary: FileIcon(path: f.path, isDir: false),
                      title: Text(baseName(f.path), maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${formatBytes(f.size)} · ${formatRelativeDate(f.modified)}'),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  (IconData, Color, String, String) _look(OrganizePart p, AppLocalizations l) {
    final n = p.files.length, b = Theme.of(context).brightness;
    if (p.month case final m?) {
      final name = DateFormat.yMMMM(Localizations.localeOf(context).toString()).format(m);
      return (
        Icons.event_rounded,
        const Color(0xFF6366F1),
        toBeginningOfSentenceCase(name),
        '${l.nFiles(n)} · ${formatBytes(p.size)}',
      );
    }
    final g = p.group!;
    final off = p.files.every((f) => _off.contains(f.path));
    final (icon, color) = switch (g) {
      OrganizeGroup.documents => (FileKind.document.icon, FileKind.document.color(b)),
      OrganizeGroup.images => (FileKind.image.icon, FileKind.image.color(b)),
      OrganizeGroup.installers => (Icons.apps_rounded, const Color(0xFF10B981)),
      OrganizeGroup.videos => (FileKind.video.icon, FileKind.video.color(b)),
      OrganizeGroup.music => (FileKind.audio.icon, FileKind.audio.color(b)),
      OrganizeGroup.archives => (FileKind.archive.icon, FileKind.archive.color(b)),
      OrganizeGroup.others => (Icons.folder_rounded, const Color(0xFF64748B)),
    };
    return (icon, color, organizeFolder(l, g), off ? l.orgStay(n) : '${l.nFiles(n)} · ${formatBytes(p.size)}');
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, files = _files;
    return Scaffold(
      appBar: AppBar(title: Text(l.orgTitle)),
      body: _error != null
          ? EmptyState(icon: Icons.error_outline_rounded, title: l.orgCannotRead, message: _error)
          : files == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: files.isEmpty ? _empty(l) : _plan(l, files),
                ),
              ),
            ),
    );
  }

  Widget _undoRow(AppLocalizations l) => ListTile(
    leading: const LineIcon(Icons.undo_rounded),
    title: Text(l.orgUndoLast),
    subtitle: Text(l.nFiles(_last.length)),
    onTap: _busy ? null : _undo,
  );

  Widget _empty(AppLocalizations l) => Column(
    children: [
      Expanded(
        child: EmptyState(icon: Icons.verified_rounded, title: l.orgNothing, message: l.orgNothingHint),
      ),
      if (_last.isNotEmpty) _undoRow(l),
    ],
  );

  Widget _plan(AppLocalizations l, List<LooseFile> files) {
    final scheme = Theme.of(context).colorScheme, n = _picked.length;
    final quiet = TextStyle(fontSize: 13, color: scheme.onSurfaceVariant);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 12),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                child: Text(
                  '${l.orgLoose(files.length)} · ${formatBytes(files.fold<int>(0, (s, f) => s + f.size))}',
                  style: quiet,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: PhotoSegments<OrganizeBy>(
                  values: {OrganizeBy.type: l.orgByType, OrganizeBy.month: l.orgByMonth, OrganizeBy.both: l.orgByBoth},
                  value: _by,
                  onChanged: _busy
                      ? null
                      : (v) {
                          _by = v;
                          _split();
                        },
                ),
              ),
              for (final p in _parts)
                if (_look(p, l) case (final icon, final color, final title, final text)) ...[
                  Divider(height: 1, color: scheme.outlineVariant),
                  ListTile(
                    leading: IconBadge(icon, color),
                    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(text),
                    onTap: _busy ? null : () => _review(p, title),
                    trailing: Checkbox(
                      semanticLabel: title,
                      tristate: true,
                      value: p.files.every((f) => !_off.contains(f.path))
                          ? true
                          : p.files.every((f) => _off.contains(f.path))
                          ? false
                          : null,
                      onChanged: _busy ? null : (_) => _toggle(p),
                    ),
                  ),
                ],
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                child: Text('${_by == OrganizeBy.both ? l.orgHintBoth : l.orgHint} ${l.orgTapHint}', style: quiet),
              ),
              if (_last.isNotEmpty) _undoRow(l),
            ],
          ),
        ),
        MediaButton(
          icon: Icons.check_rounded,
          label: n == 0 ? l.orgPick : l.orgRun(n),
          onTap: n == 0 || _busy ? null : _organize,
        ),
      ],
    );
  }
}
