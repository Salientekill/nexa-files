import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/folder_compare.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/jobs.dart';
import '../../l10n/l10n.dart';
import '../shell.dart' show Nav;
import '../widgets/common.dart';
import '../widgets/folder_picker_page.dart';
import '../widgets/line_icon.dart';

/// "Comparar com…": escolhe a segunda pasta (se não veio) e abre a comparação.
Future<void> compareFoldersFlow(BuildContext context, String a, [String? b]) async {
  b ??= await pickFolder(
    context,
    title: context.l10n.comparePickTitle,
    start: parentOf(a),
    ok: context.l10n.compareTitle,
  );
  if (b == null || !context.mounted) return;
  // Uma dentro da outra: a de fora "contém" a de dentro e o resultado não diz nada (e copiar entraria em laço).
  if (isWithin(a, b) || isWithin(b, a)) {
    showSnack(context, context.l10n.compareNested);
    return;
  }
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => FolderComparePage(a: a, b: b!),
    ),
  );
}

/// O que só existe em cada pasta, o que mudou e o que está igual; copia o que falta para um dos lados.
class FolderComparePage extends StatefulWidget {
  const FolderComparePage({super.key, required this.a, required this.b});
  final String a, b;

  @override
  State<FolderComparePage> createState() => _FolderComparePageState();
}

class _FolderComparePageState extends State<FolderComparePage> {
  Job<FolderComparison>? _job;
  FolderComparison? _result;
  String? _error;
  int _scanned = 0;
  bool _deep = false;
  bool _copying = false; // duas cópias para o mesmo lugar ao mesmo tempo gravariam o mesmo arquivo

  String get _nameA => _label(widget.a);
  String get _nameB => _label(widget.b);

  /// Nome curto da pasta; se as duas têm o mesmo nome ("DCIM" e "DCIM"), o volume diferencia.
  String _label(String path) {
    final name = AppState.instance.friendlyPath(path).split(RegExp(r'[\\/]')).last;
    if (baseName(widget.a).toLowerCase() != baseName(widget.b).toLowerCase()) return name;
    final volume = AppState.instance.volumeOf(path)?.label;
    return volume == null ? AppState.instance.friendlyPath(path) : '$name ($volume)';
  }

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _job?.cancel();
    super.dispose();
  }

  Future<void> _run({bool deep = false}) async {
    _job?.cancel();
    final job = _job = compareFoldersJob(
      widget.a,
      widget.b,
      deep: deep,
      onProgress: (n) {
        if (mounted) setState(() => _scanned = n);
      },
    );
    setState(() {
      _deep = deep;
      _scanned = 0;
      _error = null;
    });
    FolderComparison? result;
    String? error;
    try {
      result = await job.result;
    } on JobCancelled {
      return;
    } on Object catch (e) {
      error = '$e';
    }
    if (!mounted || _job != job) return; // outra comparação começou depois
    setState(() {
      _job = null;
      _result = result ?? _result;
      _error = error;
    });
  }

  Future<void> _copy(List<OnlyItem> items, String from, String to, Map<String, String> toDirs, String toName) async {
    final l10n = context.l10n;
    final bytes = FolderComparison.bytesOf(items), files = FolderComparison.filesOf(items);
    final free = AppState.instance.volumeOf(to)?.free;
    if (free != null && bytes > free) {
      showSnack(context, l10n.compareNoSpace(formatBytes(bytes), formatBytes(free)));
      return;
    }
    final ok = await confirm(
      context,
      l10n.compareCopyConfirmTitle,
      l10n.compareCopyConfirm(files, formatBytes(bytes), toName),
      ok: l10n.copy,
    );
    if (!ok || !mounted) return;
    final task = CopyMissingTask(copyPlan(items, from, to, toDirs), to: to);
    void done() {
      if (!task.finished) return;
      task.removeListener(done);
      if (!mounted) return;
      setState(() => _copying = false);
      _run(deep: _deep);
    }

    task.addListener(done);
    setState(() => _copying = true);
    AppState.instance.startTask(task);
    showSnack(context, l10n.compareCopyStarted);
  }

  void _reveal(String root, String rel, {required bool dir}) {
    final path = rel.split('/').fold(root, joinPath);
    final target = dir ? path : parentOf(path);
    if (!Directory(target).existsSync()) return showSnack(context, context.l10n.netFolderGone);
    Navigator.of(context).popUntil((r) => r.isFirst);
    Nav.instance.openFolder(target);
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    final busy = _job != null;
    final content = contentProgress(_scanned);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.compareTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _folderTile(context, widget.a, _nameA, 'A'),
          _folderTile(context, widget.b, _nameB, 'B'),
          const SizedBox(height: 8),
          if (busy) ...[
            LinearProgressIndicator(value: content == null ? null : content.done / content.total),
            const SizedBox(height: 8),
            Text(
              content != null
                  ? context.l10n.compareCheckingContentCount(content.done, content.total)
                  : _deep && _scanned == 0
                  ? context.l10n.compareCheckingContent
                  : context.l10n.compareReading(_scanned),
            ),
          ] else if (_error != null)
            WarningText(context.l10n.compareFailed(_error!))
          else if (r != null)
            ..._results(context, r),
        ],
      ),
    );
  }

  String _sizeOrFolder(TreeFile? f) => f == null ? context.l10n.compareIsFolder : formatBytes(f.size);

  Widget _folderTile(BuildContext context, String path, String name, String letter) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: CircleAvatar(child: Text(letter)),
    title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text(AppState.instance.friendlyPath(path), maxLines: 2, overflow: TextOverflow.ellipsis),
  );

  List<Widget> _results(BuildContext context, FolderComparison r) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(color: scheme.onSurfaceVariant);
    final canCheck = !r.contentChecked && r.same > 0;
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  LineIcon(
                    r.identical ? Icons.check_circle_rounded : Icons.difference_rounded,
                    color: r.identical ? const Color(0xFF17A34A) : scheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      r.identical ? l10n.compareIdentical : l10n.compareSame(r.same, formatBytes(r.sameBytes)),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(r.contentChecked ? l10n.compareByContent : l10n.compareBySize, style: muted),
              if (canCheck) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _run(deep: true),
                  icon: const LineIcon(Icons.fact_check_rounded),
                  label: Text(l10n.compareCheckContent),
                ),
              ],
            ],
          ),
        ),
      ),
      if (r.onlyA.isNotEmpty) ..._onlySection(context, r.onlyA, widget.a, _nameA, widget.b, _nameB, r.dirsB),
      if (r.onlyB.isNotEmpty) ..._onlySection(context, r.onlyB, widget.b, _nameB, widget.a, _nameA, r.dirsA),
      if (r.different.isNotEmpty) ...[
        SectionHeader('${l10n.compareDifferent} (${r.different.length})'),
        Text(l10n.compareDifferentHint, style: muted),
        for (final d in r.different)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const LineIcon(Icons.insert_drive_file_outlined),
            title: Text(d.rel, maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              '$_nameA: ${_sizeOrFolder(d.a)} · $_nameB: ${_sizeOrFolder(d.b)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => _reveal(widget.a, d.rel, dir: false),
          ),
      ],
    ];
  }

  List<Widget> _onlySection(
    BuildContext context,
    List<OnlyItem> items,
    String from,
    String fromName,
    String to,
    String toName,
    Map<String, String> toDirs,
  ) {
    final l10n = context.l10n;
    final files = FolderComparison.filesOf(items), bytes = FolderComparison.bytesOf(items);
    return [
      SectionHeader('${l10n.compareOnlyIn(fromName)} (${l10n.nFiles(files)}, ${formatBytes(bytes)})'),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: FilledButton.tonalIcon(
          onPressed: _copying ? null : () => _copy(items, from, to, toDirs, toName),
          icon: const LineIcon(Icons.file_copy_rounded),
          label: Text(l10n.compareCopyTo(toName), maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
      for (final o in items)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: LineIcon(o.dir ? Icons.folder_rounded : Icons.insert_drive_file_outlined),
          title: Text(o.rel, maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text(o.dir ? '${l10n.nFiles(o.files)} · ${formatBytes(o.bytes)}' : formatBytes(o.bytes)),
          onTap: () => _reveal(from, o.rel, dir: o.dir),
        ),
    ];
  }
}
