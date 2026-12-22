import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/apps.dart';
import '../../core/entry_info.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/job_builders.dart';
import '../../core/jobs.dart';
import '../../l10n/l10n.dart';
import '../../network/dlna.dart' show formatHms;
import '../analysis/folder_sizes_page.dart';
import '../home/hub_tools.dart';
import '../widgets/checksum_section.dart';
import '../widgets/common.dart';
import 'entry_more_actions.dart';
import '../widgets/line_icon.dart';

// "Detalhes" (como no ES): caminho, datas, permissões, conteúdo de pastas, EXIF de fotos,
// duração/codecs de mídia e dados de APK. Também a versão para vários itens selecionados.

/// Unix: modo como "rw-rw----". No Windows o modo não diz nada útil.
final _showMode = Platform.isAndroid || Platform.isLinux || Platform.isMacOS;

Future<void> showDetails(BuildContext context, FsEntry e) async {
  final stats = e.isDir ? treeStatsJob([e.path]) : null;
  final stat = FileStat.stat(e.path);
  await _sheet(
    context,
    (ctx) => [
      Row(
        children: [
          FileIcon(path: e.path, isDir: e.isDir, size: 56),
          const SizedBox(width: 16),
          Expanded(child: Text(e.name, style: Theme.of(ctx).textTheme.titleLarge)),
        ],
      ),
      const SizedBox(height: 20),
      _PathRow(e.path),
      _detail(
        ctx,
        ctx.l10n.browserDetailType,
        e.isDir ? ctx.l10n.browserDetailFolder : '${e.kind.label} (.${e.ext.isEmpty ? '—' : e.ext})',
      ),
      if (stats == null)
        _detail(ctx, ctx.l10n.size, '${formatBytes(e.size)} (${formatCount(e.size)} bytes)')
      else
        _JobRows(stats.result, (ctx, s) {
          final (bytes, files, dirs) = s;
          return [
            _detail(ctx, ctx.l10n.size, '${formatBytes(bytes)} (${formatCount(bytes)} bytes)'),
            // treeStats conta a própria pasta: tira 1.
            _detail(
              ctx,
              ctx.l10n.browserDetailContains,
              ctx.l10n.browserAndJoin(ctx.l10n.nFolders(dirs - 1), ctx.l10n.nFiles(files)),
            ),
          ];
        }, labels: [ctx.l10n.size, ctx.l10n.browserDetailContains]),
      _detail(ctx, ctx.l10n.browserDetailModified, formatDate(e.modified)),
      FutureBuilder<FileStat>(
        future: stat,
        builder: (ctx, snap) => snap.data == null ? const SizedBox.shrink() : _StatRows(e, snap.data!),
      ),
      if (e.kind == FileKind.image && !e.isDir) _ImageRows(e),
      if ((e.kind == FileKind.video || e.kind == FileKind.audio) && !e.isDir) _MediaRows(e),
      if (e.ext == 'apk' && Platform.isAndroid) _ApkRows(e.path),
      if (e.isDir)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: FilledButton.tonalIcon(
            icon: const LineIcon(Icons.dashboard_rounded),
            label: Text(ctx.l10n.browserAnalyzeFolder),
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FolderSizesPage(root: e.path)));
            },
          ),
        ),
      if (!e.isDir) ChecksumSection(path: e.path),
    ],
  );
  stats?.cancel(); // fechou antes de terminar de somar uma pasta enorme
}

/// Vários itens selecionados: quantos são, quanto ocupam (somando pastas num isolate) e onde estão.
Future<void> showMultiDetails(BuildContext context, List<FsEntry> entries) async {
  final job = treeStatsJob([for (final e in entries) e.path]);
  final folders = entries.where((e) => e.isDir).length;
  await _sheet(
    context,
    (ctx) => [
      Row(
        children: [
          IconBadge(Icons.library_add_check_rounded, toolColor('report'), size: 56),
          const SizedBox(width: 16),
          Expanded(child: Text(ctx.l10n.nItems(entries.length), style: Theme.of(ctx).textTheme.titleLarge)),
        ],
      ),
      const SizedBox(height: 20),
      _detail(
        ctx,
        ctx.l10n.browserDetailSelected,
        ctx.l10n.browserAndJoin(ctx.l10n.nFiles(entries.length - folders), ctx.l10n.nFolders(folders)),
      ),
      _JobRows(job.result, (ctx, s) {
        final (bytes, files, dirs) = s;
        return [
          _detail(ctx, ctx.l10n.browserDetailTotalSize, '${formatBytes(bytes)} (${formatCount(bytes)} bytes)'),
          if (folders > 0)
            _detail(
              ctx,
              ctx.l10n.browserDetailInTotal,
              ctx.l10n.browserFilesInSubfolders(ctx.l10n.nFiles(files), ctx.l10n.nSubfolders(dirs - folders)),
            ),
        ];
      }, labels: [ctx.l10n.browserDetailTotalSize]),
      _PathRow(commonParent([for (final e in entries) e.path]), label: ctx.l10n.browserDetailFolder),
    ],
  );
  job.cancel();
}

Future<void> _sheet(BuildContext context, List<Widget> Function(BuildContext) children) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (ctx) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .85),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: children(ctx),
        ),
      ),
    ),
  ),
);

Widget _detail(BuildContext context, String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 6),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 110,
        child: Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ),
      Expanded(child: SelectableText(value)),
    ],
  ),
);

Widget _heading(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.only(top: 14, bottom: 2),
  child: Text(text, style: Theme.of(context).textTheme.titleSmall),
);

/// Caminho completo com botão "Copiar".
class _PathRow extends StatelessWidget {
  const _PathRow(this.path, {this.label});
  final String path;
  final String? label;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(child: _detail(context, label ?? context.l10n.browserDetailPath, path)),
      TextButton(onPressed: () => copyPathFlow(context, path), child: Text(context.l10n.copy)),
    ],
  );
}

/// Linhas que dependem de uma soma em segundo plano; mostra "Calculando…" nos [labels] até lá.
class _JobRows extends StatelessWidget {
  const _JobRows(this.future, this.rows, {required this.labels});
  final Future<(int, int, int)> future;
  final List<Widget> Function(BuildContext, (int, int, int)) rows;
  final List<String> labels;

  @override
  Widget build(BuildContext context) => FutureBuilder<(int, int, int)>(
    future: future,
    builder: (ctx, snap) => Column(
      children: snap.hasData
          ? rows(ctx, snap.data!)
          : [
              for (final l in labels)
                _detail(
                  ctx,
                  l,
                  snap.error is JobCancelled || !snap.hasError
                      ? ctx.l10n.browserCalculating
                      : ctx.l10n.browserUnavailable,
                ),
            ],
    ),
  );
}

/// Criado (só Windows informa), último acesso e permissões.
class _StatRows extends StatelessWidget {
  const _StatRows(this.e, this.st);
  final FsEntry e;
  final FileStat st;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      // No Windows "changed" é a data de criação; no Android/Linux é a última mudança de metadados.
      if (Platform.isWindows) _detail(context, context.l10n.browserDetailCreated, formatDate(st.changed)),
      _detail(context, context.l10n.browserDetailAccessed, formatDate(st.accessed)),
      FutureBuilder(
        future: probeAccess(e.path, isDir: e.isDir, stat: st),
        builder: (ctx, snap) {
          final a = snap.data;
          final flags = [
            if (a != null) ...[
              a.read ? ctx.l10n.browserPermRead : ctx.l10n.browserPermNoRead,
              a.write ? ctx.l10n.browserPermWrite : ctx.l10n.browserPermReadOnly,
            ],
            if (e.hidden) ctx.l10n.browserPermHidden,
          ];
          return _detail(
            ctx,
            ctx.l10n.browserDetailPermissions,
            [flags.isEmpty ? ctx.l10n.browserChecking : flags.join(', '), if (_showMode) st.modeString()].join('\n'),
          );
        },
      ),
    ],
  );
}

class _ImageRows extends StatelessWidget {
  const _ImageRows(this.e);
  final FsEntry e;

  @override
  Widget build(BuildContext context) {
    final jpeg = e.ext == 'jpg' || e.ext == 'jpeg';
    return FutureBuilder(
      future: Future.wait<Object?>([imageSize(e.path), if (jpeg) readExif(e.path).catchError((_) => null)]),
      builder: (ctx, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final size = snap.data![0] as (int, int)?;
        final exif = jpeg ? snap.data![1] as ExifSummary? : null;
        if (size == null && exif == null) return const SizedBox.shrink();
        final scheme = Theme.of(ctx).colorScheme;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _heading(ctx, ctx.l10n.browserDetailPhoto),
            if (size != null) _detail(ctx, ctx.l10n.browserDetailResolution, '${size.$1} × ${size.$2}'),
            if (exif?.taken case final t?) _detail(ctx, ctx.l10n.browserDetailPhotoDate, t),
            if (exif?.make case final m?) _detail(ctx, ctx.l10n.browserDetailMake, m),
            if (exif?.model case final m?) _detail(ctx, ctx.l10n.browserDetailModel, m),
            if (exif != null && exif.lat != null && exif.lon != null) ...[
              _detail(
                ctx,
                ctx.l10n.browserDetailLocation,
                '${exif.lat!.toStringAsFixed(6)}, ${exif.lon!.toStringAsFixed(6)}',
              ),
              Row(
                children: [
                  LineIcon(Icons.location_on_rounded, size: 18, color: scheme.error),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      ctx.l10n.browserPhotoLocationWarning,
                      style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _MediaRows extends StatelessWidget {
  const _MediaRows(this.e);
  final FsEntry e;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: readMediaInfo(e.path),
    builder: (ctx, snap) {
      final m = snap.data;
      if (m == null) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading(ctx, e.kind == FileKind.video ? ctx.l10n.browserOpenAsVideo : ctx.l10n.browserOpenAsAudio),
          if (m.duration > Duration.zero) _detail(ctx, ctx.l10n.browserDetailDuration, formatHms(m.duration)),
          if (m.width > 0) _detail(ctx, ctx.l10n.browserDetailResolution, '${m.width} × ${m.height}'),
          if (m.videoCodec case final c?) _detail(ctx, ctx.l10n.browserDetailVideoCodec, c),
          if (m.audioCodec case final c?) _detail(ctx, ctx.l10n.browserDetailAudioCodec, c),
        ],
      );
    },
  );
}

class _ApkRows extends StatelessWidget {
  const _ApkRows(this.path);
  final String path;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: apkInfo(path),
    builder: (ctx, snap) {
      final a = snap.data;
      if (a == null) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading(ctx, ctx.l10n.browserDetailApp),
          if (a.label.isNotEmpty) _detail(ctx, ctx.l10n.name, a.label),
          _detail(ctx, ctx.l10n.browserDetailVersion, a.version.isEmpty ? '—' : a.version),
          _detail(ctx, ctx.l10n.browserDetailPackage, a.package),
          _detail(
            ctx,
            ctx.l10n.browserApkInstalled,
            a.installed == null ? ctx.l10n.no : ctx.l10n.browserDetailYesVersion('${a.installed}'),
          ),
        ],
      );
    },
  );
}
