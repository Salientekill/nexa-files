import 'dart:io';

import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/platform_bridge.dart';
import '../../core/storage_index.dart';
import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../editors/timeline/timeline_page.dart';
import '../editors/video_editor_page.dart';
import '../tools/batch_rename_page.dart';
import '../tools/folder_compare_page.dart';
import '../tools/pdf_flows.dart';
import '../vault/vault_page.dart';
import '../viewers/media_player.dart';
import '../viewers/video_page.dart';
import '../analysis/analysis_page.dart';
import '../widgets/common.dart';
import '../widgets/folder_icon.dart';
import '../network/nearby_page.dart';
import 'entry_more_actions.dart';
import 'browser_controller.dart';
import 'clipboard_sheet.dart';
import 'details_sheet.dart';
import 'entry_actions.dart';

/// Trilha clicável: "Interno › DCIM › Camera". A raiz do volume aparece com o nome amigável.
class Breadcrumbs extends StatelessWidget {
  const Breadcrumbs({super.key, required this.path, required this.volumes, required this.onTap});
  final String path;
  final List<StorageVolume> volumes;
  final void Function(String) onTap;

  List<(String label, String path)> _crumbs() {
    StorageVolume? vol;
    for (final v in volumes) {
      if (isWithin(v.path, path) && (vol == null || v.path.length > vol.path.length)) vol = v;
    }
    final base = vol?.path ?? (path.startsWith('/') ? '/' : path.substring(0, path.indexOf(RegExp(r'[\\/]')) + 1));
    final crumbs = <(String, String)>[(vol?.label ?? base, base)];
    final rest = path.substring(base.length).split(RegExp(r'[\\/]')).where((s) => s.isNotEmpty);
    var acc = base;
    for (final seg in rest) {
      acc = joinPath(acc, seg);
      crumbs.add((seg, acc));
    }
    return crumbs;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final crumbs = _crumbs();
    return SizedBox(
      height: 40,
      // shrinkWrap + Align: caminho curto fica à esquerda; longo rola mantendo a pasta atual visível.
      child: Align(
        alignment: Alignment.centerLeft,
        child: ListView.builder(
          shrinkWrap: true,
          scrollDirection: Axis.horizontal,
          reverse: true,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          itemCount: crumbs.length,
          itemBuilder: (_, ri) {
            final i = crumbs.length - 1 - ri;
            final (label, p) = crumbs[i];
            final last = i == crumbs.length - 1;
            return Row(
              children: [
                if (i > 0) Icon(Icons.chevron_right_rounded, size: 18, color: scheme.outline),
                if (last)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      label,
                      style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700),
                    ),
                  )
                else
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 36),
                      foregroundColor: scheme.onSurfaceVariant,
                    ),
                    onPressed: () => onTap(p),
                    child: Text(label),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class PasteBar extends StatelessWidget {
  const PasteBar({super.key, required this.targetDir});
  final String targetDir;

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    final clip = app.clipboard!;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Material(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
          child: Row(
            children: [
              Icon(clip.cut ? Icons.content_cut_rounded : Icons.copy_rounded, color: scheme.onTertiaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  clip.cut
                      ? context.l10n.browserPasteToMove(clip.paths.length)
                      : context.l10n.browserPasteToCopy(clip.paths.length),
                  style: TextStyle(color: scheme.onTertiaryContainer, fontWeight: FontWeight.w600),
                ),
              ),
              if (app.clipHistory.length > 1)
                IconButton(
                  tooltip: context.l10n.browserClipboard,
                  icon: Icon(Icons.history_rounded, color: scheme.onTertiaryContainer),
                  onPressed: () => showClipboardSheet(context, targetDir),
                ),
              TextButton(onPressed: app.clearClipboard, child: Text(context.l10n.cancel)),
              FilledButton(onPressed: () => pasteFlow(context, targetDir), child: Text(context.l10n.browserPasteHere)),
            ],
          ),
        ),
      ),
    );
  }
}

class SortButton extends StatelessWidget {
  const SortButton({super.key, required this.settings});
  final Settings settings;

  static String _label(AppLocalizations l, SortBy s) => switch (s) {
    SortBy.name => l.name,
    SortBy.size => l.size,
    SortBy.date => l.browserSortDate,
    SortBy.type => l.browserSortType,
  };

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    return PopupMenuButton<Object>(
      tooltip: context.l10n.browserSort,
      icon: const Icon(Icons.sort_rounded),
      onSelected: (v) {
        if (v is SortBy) {
          // Tamanho e data fazem mais sentido do maior/mais novo para o menor/mais antigo.
          app.updateSettings(settings.copyWith(sortBy: v, sortDesc: v == SortBy.size || v == SortBy.date));
        } else {
          app.updateSettings(settings.copyWith(sortDesc: !settings.sortDesc));
        }
      },
      itemBuilder: (_) => [
        for (final v in SortBy.values)
          CheckedPopupMenuItem(value: v, checked: settings.sortBy == v, child: Text(_label(context.l10n, v))),
        const PopupMenuDivider(),
        CheckedPopupMenuItem(
          value: 'desc',
          checked: settings.sortDesc,
          child: Text(context.l10n.browserSortDescending),
        ),
      ],
    );
  }
}

class SelectionActions extends StatelessWidget {
  const SelectionActions({super.key, required this.controller});
  final BrowserController controller;

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    final entries = controller.selectedEntries;
    final paths = [for (final e in entries) e.path];
    final dir = controller.tab.path;
    Widget action(IconData icon, String label, VoidCallback onTap, {Color? color}) => Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: color),
              ),
            ],
          ),
        ),
      ),
    );
    return BottomAppBar(
      height: 76,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          action(Icons.copy_rounded, context.l10n.copy, () {
            app.setClipboard(paths, cut: false);
            controller.clearSelection();
          }),
          action(Icons.content_cut_rounded, context.l10n.browserCut, () {
            app.setClipboard(paths, cut: true);
            controller.clearSelection();
          }),
          action(Icons.share_rounded, context.l10n.browserSend, () => shareEntries(entries, context: context)),
          action(
            Icons.delete_outline_rounded,
            context.l10n.delete,
            () => deleteFlow(Navigator.of(context).context, paths),
            color: Theme.of(context).colorScheme.error,
          ),
          action(Icons.more_horiz_rounded, context.l10n.browserMore, () => _more(context, entries, dir)),
        ],
      ),
    );
  }

  Future<void> _more(BuildContext context, List<FsEntry> entries, String dir) async {
    // Limpar a seleção tira esta barra da tela; as ações usam o contexto do navegador, que continua montado.
    final outer = Navigator.of(context).context;
    final paths = [for (final e in entries) e.path];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (entries.length > 1 &&
                  (entries.every((e) => !e.isDir && e.kind == FileKind.video) ||
                      entries.every((e) => !e.isDir && e.kind == FileKind.audio)))
                ListTile(
                  leading: const Icon(Icons.playlist_play_rounded),
                  title: Text(context.l10n.browserPlayInOrder),
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.clearSelection();
                    Navigator.of(outer).push(
                      MaterialPageRoute<void>(
                        builder: (_) => entries.first.kind == FileKind.video
                            ? VideoPage(path: paths.first, queue: paths)
                            : MediaPlayer(path: paths.first, queue: paths),
                      ),
                    );
                  },
                ),
              if (controller.canSelectRange)
                ListTile(
                  leading: const Icon(Icons.linear_scale_rounded),
                  title: Text(context.l10n.browserSelectRange),
                  subtitle: Text(context.l10n.browserSelectRangeHint),
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.selectRange();
                  },
                ),
              ListTile(
                leading: const Icon(Icons.drive_file_move_rounded),
                title: Text(context.l10n.moveTo),
                onTap: () {
                  Navigator.pop(ctx);
                  copyToFlow(outer, paths, move: true);
                },
              ),
              ListTile(
                leading: const Icon(Icons.file_copy_rounded),
                title: Text(context.l10n.copyTo),
                onTap: () {
                  Navigator.pop(ctx);
                  copyToFlow(outer, paths, move: false);
                },
              ),
              if (entries.length == 2 && entries.every((e) => e.isDir))
                ListTile(
                  leading: const Icon(Icons.difference_rounded),
                  title: Text(context.l10n.compareTitle),
                  subtitle: Text(context.l10n.compareWithHint),
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.clearSelection();
                    compareFoldersFlow(outer, paths[0], paths[1]);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.send_to_mobile_rounded),
                title: Text(context.l10n.browserSendToDevice),
                onTap: () {
                  Navigator.pop(ctx);
                  controller.clearSelection();
                  Navigator.of(outer).push(MaterialPageRoute<void>(builder: (_) => NearbyPage(paths: paths)));
                },
              ),
              if (entries.length == 1)
                ListTile(
                  leading: const Icon(Icons.drive_file_rename_outline_rounded),
                  title: Text(context.l10n.rename),
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.clearSelection();
                    renameFlow(outer, entries.first);
                  },
                ),
              if (entries.length > 1)
                ListTile(
                  leading: const Icon(Icons.drive_file_rename_outline_rounded),
                  title: Text(context.l10n.browserBatchRename),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.of(outer).push(
                      MaterialPageRoute<void>(
                        builder: (_) => BatchRenamePage(dir: dir, names: [for (final e in entries) e.name]),
                      ),
                    );
                  },
                ),
              ListTile(
                leading: const Icon(Icons.folder_zip_rounded),
                title: Text(context.l10n.browserCompressZip7z),
                onTap: () {
                  Navigator.pop(ctx);
                  controller.clearSelection();
                  compressFlow(outer, entries, dir);
                },
              ),
              if (entries.length > 1 && entries.every((e) => e.ext == 'pdf'))
                ListTile(
                  leading: const Icon(Icons.merge_rounded),
                  title: Text(context.l10n.browserMergePdfs),
                  subtitle: Text(context.l10n.browserInListOrder),
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.clearSelection();
                    mergePdfsFlow(outer, [for (final e in entries) e.path], dir);
                  },
                ),
              if (Platform.isAndroid &&
                  entries.every((e) => !e.isDir && (e.kind == FileKind.video || e.kind == FileKind.image)))
                ListTile(
                  leading: const Icon(Icons.movie_filter_rounded),
                  title: Text(context.l10n.timelineTool),
                  subtitle: Text(context.l10n.timelineToolHint),
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.clearSelection();
                    Navigator.of(outer).push(
                      MaterialPageRoute<void>(builder: (_) => TimelinePage(paths: [for (final e in entries) e.path])),
                    );
                  },
                ),
              if (entries.length > 1 && entries.every((e) => e.kind == FileKind.video) && Platform.isAndroid)
                ListTile(
                  leading: const Icon(Icons.video_library_rounded),
                  title: Text(context.l10n.browserMergeVideos),
                  subtitle: Text(context.l10n.browserInListOrder),
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.clearSelection();
                    mergeVideosFlow(outer, [for (final e in entries) e.path], dir);
                  },
                ),
              if (entries.every((e) => !e.isDir && e.kind == FileKind.image))
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf_rounded),
                  title: Text(context.l10n.browserImagesToPdf),
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.clearSelection();
                    imagesToPdfFlow(outer, [for (final e in entries) e.path], dir);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.lock_rounded),
                title: Text(context.l10n.browserMoveToVault),
                onTap: () {
                  Navigator.pop(ctx);
                  hideFlow(outer, [for (final e in entries) e.path]);
                },
              ),
              ListTile(
                leading: const Icon(Icons.visibility_off_rounded),
                title: Text(context.l10n.browserHideFromList),
                subtitle: Text(context.l10n.browserHideFromListHint),
                onTap: () {
                  Navigator.pop(ctx);
                  hideFromListFlow(outer, paths);
                },
              ),
              ListTile(
                leading: const Icon(Icons.info_outline_rounded),
                title: Text(context.l10n.details),
                onTap: () {
                  Navigator.pop(ctx);
                  entries.length == 1 ? showDetails(outer, entries.first) : showMultiDetails(outer, entries);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class EntryListTile extends StatelessWidget {
  const EntryListTile({
    super.key,
    required this.entry,
    required this.selected,
    required this.selecting,
    required this.onTap,
    required this.onLongPress,
    required this.onMenu,
    this.compact = false,
  });

  final FsEntry entry;
  final bool selected;
  final bool selecting;
  final bool compact; // linha baixa, ícone menor, nome e detalhes na mesma linha
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Material(
        color: selected ? scheme.secondaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: // A marca de seleção é só desenho: o leitor de tela precisa ouvir "selecionado" e saber o que o toque longo faz.
        Semantics(
          selected: selected,
          onLongPressHint: context.l10n.browserSelectHint,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            onLongPress: onLongPress,
            onSecondaryTap: onMenu,
            child: Row(
              children: [
                const SizedBox(width: 10),
                Stack(
                  children: [
                    FileIcon(path: entry.path, isDir: entry.isDir, size: compact ? 32 : 44, modified: entry.modified),
                    if (selected)
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(13)),
                          child: Icon(Icons.check_rounded, color: scheme.onPrimary),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              entry.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                            ),
                          ),
                          if (AppState.instance.isPinned(entry.path))
                            Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: Icon(
                                Icons.push_pin_rounded,
                                size: 14,
                                color: scheme.primary,
                                semanticLabel: context.l10n.browserPinned,
                              ),
                            ),
                        ],
                      ),
                      if (!compact) ...[
                        const SizedBox(height: 2),
                        if (entry.ext == 'apk' && Platform.isAndroid)
                          apkSubtitle(
                            entry.path,
                            TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
                            fallback: entrySubtitle(entry),
                          )
                        else
                          entry.isDir
                              ? FolderCountText(entry, TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5))
                              : Text(
                                  entrySubtitle(entry),
                                  style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
                                ),
                      ],
                    ],
                  ),
                ),
                if (!selecting)
                  IconButton(
                    tooltip: context.l10n.browserOptions,
                    icon: const Icon(Icons.more_vert_rounded),
                    onPressed: onMenu,
                  )
                else
                  const SizedBox(width: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class EntryGridTile extends StatelessWidget {
  const EntryGridTile({
    super.key,
    required this.entry,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
    required this.onMenu,
  });

  final FsEntry entry;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.secondaryContainer : scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(20),
      child: // A grade não tem botão de opções: sem a ação abaixo o menu do item só abria com o botão direito do mouse.
      Semantics(
        selected: selected,
        onLongPressHint: context.l10n.browserSelectHint,
        customSemanticsActions: {CustomSemanticsAction(label: context.l10n.browserOptions): onMenu},
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          onLongPress: onLongPress,
          onSecondaryTap: onMenu,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (_, c) => Stack(
                      alignment: Alignment.center,
                      children: [
                        if (!entry.isDir && entry.kind == FileKind.image)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: SizedBox(
                              width: c.maxWidth,
                              height: c.maxHeight,
                              child: FittedBox(
                                fit: BoxFit.cover,
                                clipBehavior: Clip.hardEdge,
                                child: FileIcon(
                                  path: entry.path,
                                  isDir: false,
                                  size: c.maxWidth,
                                  modified: entry.modified,
                                ),
                              ),
                            ),
                          )
                        else
                          FileIcon(
                            path: entry.path,
                            isDir: entry.isDir,
                            size: c.maxHeight.clamp(40, 76),
                            modified: entry.modified,
                          ),
                        if (AppState.instance.isPinned(entry.path))
                          Positioned(
                            top: 0,
                            left: 0,
                            child: Icon(
                              Icons.push_pin_rounded,
                              size: 16,
                              color: scheme.primary,
                              semanticLabel: context.l10n.browserPinned,
                            ),
                          ),
                        if (selected)
                          Positioned(
                            top: 0,
                            right: 0,
                            child: CircleAvatar(
                              radius: 12,
                              backgroundColor: scheme.primary,
                              child: Icon(Icons.check_rounded, size: 16, color: scheme.onPrimary),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  entry.name,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                if (!entry.isDir)
                  Text(formatBytes(entry.size), style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Linha ".." que sobe uma pasta.
class UpListTile extends StatelessWidget {
  const UpListTile({super.key, required this.onTap, this.compact = false, this.info});
  final VoidCallback onTap;
  final bool compact;
  final Widget? info; // "16 itens • 315 MB" da pasta aberta

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Row(
        children: [
          const SizedBox(width: 10),
          FolderIcon(emblem: Icons.arrow_upward_rounded, size: compact ? 32 : 44),
          const SizedBox(width: 14),
          Text('..', semanticsLabel: context.l10n.browserUpFolder, style: Theme.of(context).textTheme.titleMedium),
          if (info case final i?) ...[const SizedBox(width: 16), Expanded(child: i)],
        ],
      ),
    ),
  );
}

class UpGridTile extends StatelessWidget {
  const UpGridTile({super.key, required this.onTap, this.info});
  final VoidCallback onTap;
  final Widget? info;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Flexible(child: FolderIcon(emblem: Icons.arrow_upward_rounded, size: 64)),
          const SizedBox(height: 8),
          Text('..', semanticsLabel: context.l10n.browserUpFolder),
          if (info case final i?) Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: i),
        ],
      ),
    ),
  );
}

/// "16%" com mini pizza ao lado do caminho (como no ES): abre a análise completa do volume.
class UsageChip extends StatelessWidget {
  const UsageChip({super.key, required this.volume});
  final StorageVolume volume;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final used = volume.total <= 0 ? 0.0 : (volume.total - volume.free) / volume.total;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        tooltip: context.l10n.browserFullStorageAnalysis,
        avatar: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            value: used,
            strokeWidth: 9,
            backgroundColor: scheme.surfaceContainerHighest,
            color: used > .9 ? scheme.error : scheme.primary,
          ),
        ),
        label: Text('${(used * 100).round()}%'),
        visualDensity: VisualDensity.compact,
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AnalysisPage(root: volume.path))),
      ),
    );
  }
}

// Contagem de itens por pasta (como no ZArchiver). A chave inclui a data da pasta: ela muda quando
// algo entra ou sai, então a contagem se atualiza sozinha sem reler pastas que não mudaram.
// LRU limitado: o mais antigo sai quando passa de [_maxCounts].
final _counts = <String, Future<int?>>{};
const _maxCounts = 2000;

Future<int?> _countItems(FsEntry e) {
  final hidden = AppState.instance.settings.showHidden;
  final key = '${e.path}|${e.modified.millisecondsSinceEpoch}|$hidden';
  final hit = _counts.remove(key);
  if (hit != null) return _counts[key] = hit;
  final f = countItems(e.path, hidden: hidden).then<int?>((n) => n).catchError((Object err) {
    if (err is! FileSystemException) debugPrint('Falha ao contar itens de ${e.path}: $err');
    return null; // sem permissão (Android/data): só a data
  });
  _counts[key] = f;
  if (_counts.length > _maxCounts) _counts.remove(_counts.keys.first);
  return f;
}

/// "12 itens • 1,3 GB • hoje". O tamanho vem da análise já feita: abrir a pasta não varre nada.
class FolderCountText extends StatelessWidget {
  const FolderCountText(this.entry, this.style, {super.key});
  final FsEntry entry;
  final TextStyle style;

  // Estático: a closure vai para o isolate do índice. Uma consulta por pasta aberta, não por linha.
  static Map<String, int> Function(StorageIndex) sizesIn(String dir) =>
      (i) => {for (final d in i.nodeAt(dir)?.dirs ?? const <IndexDir>[]) joinPath(dir, d.name): d.size};

  @override
  Widget build(BuildContext context) => FutureBuilder<int?>(
    future: AppState.instance.settings.folderCounts ? _countItems(entry) : Future.value(),
    builder: (_, snap) => ListenableBuilder(
      listenable: StorageIndexService.instance,
      builder: (context, _) {
        final dir = parentOf(entry.path);
        final size = StorageIndexService.instance.watch('sizes:$dir', dir, sizesIn(dir))?[entry.path] ?? 0;
        return Text(
          [
            if (snap.data case final n?) context.l10n.nItems(n),
            if (size > 0) formatBytes(size),
            formatRelativeDate(entry.modified),
          ].join(' • '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        );
      },
    ),
  );
}

/// Tamanho de uma pasta segundo a análise já feita (0 se ainda não analisada). Escuta o índice.
int indexedSize(String path) {
  final dir = parentOf(path);
  return StorageIndexService.instance.watch('sizes:$dir', dir, FolderCountText.sizesIn(dir))?[path] ?? 0;
}

/// "16 itens • 315 MB" da pasta aberta; o tamanho só aparece se a análise já passou por ela.
class FolderInfoText extends StatelessWidget {
  const FolderInfoText({super.key, required this.path, required this.count});
  final String path;
  final int count;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: StorageIndexService.instance,
    builder: (context, _) {
      final size = indexedSize(path);
      return Text(
        [context.l10n.nItems(count), if (size > 0) formatBytes(size)].join(' • '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12.5),
      );
    },
  );
}

/// "3 selecionados • 1,2 GB": pastas entram com o tamanho da análise, quando já existe.
class SelectionTitle extends StatelessWidget {
  const SelectionTitle({super.key, required this.entries});
  final List<FsEntry> entries;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: StorageIndexService.instance,
    builder: (context, _) {
      var bytes = 0;
      for (final e in entries) {
        bytes += e.isDir ? indexedSize(e.path) : e.size;
      }
      final n = context.l10n.nSelected(entries.length);
      return Text(bytes > 0 ? '$n • ${formatBytes(bytes)}' : n, maxLines: 1, overflow: TextOverflow.ellipsis);
    },
  );
}
