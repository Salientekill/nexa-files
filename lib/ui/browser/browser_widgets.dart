import 'dart:io';

import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/collage.dart' show collageMax, collageMin;
import '../../core/fs.dart';
import '../../core/heic.dart';
import '../../core/platform_bridge.dart';
import '../../core/shrink.dart' show shrinkableExts;
import '../../core/storage_index.dart';
import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../editors/timeline/timeline_page.dart';
import '../editors/video_editor_page.dart';
import '../photos/collage_page.dart';
import '../photos/heic_page.dart';
import '../tags/tag_widgets.dart';
import '../tools/batch_rename_page.dart';
import '../tools/folder_compare_page.dart';
import '../tools/pdf_flows.dart';
import '../vault/vault_page.dart';
import '../viewers/media_player.dart';
import '../viewers/video_page.dart';
import '../widgets/common.dart';
import '../floating_nav_bar.dart';
import '../widgets/line_icon.dart';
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
    final crumbs = <(String, String)>[(vol == null ? base : BrowserController.shortVolume(vol.label), base)];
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
          padding: const EdgeInsets.only(left: 8, right: 4),
          itemCount: crumbs.length,
          itemBuilder: (_, ri) {
            final i = crumbs.length - 1 - ri;
            final (label, p) = crumbs[i];
            final last = i == crumbs.length - 1;
            return Row(
              children: [
                if (i > 0)
                  ExcludeSemantics(
                    child: Text('›', style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant)),
                  ),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: last ? null : () => onTap(p),
                  child: Container(
                    height: 40,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: last ? scheme.onSurface : scheme.onSurfaceVariant,
                        fontWeight: last ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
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
    final l = context.l10n;
    final ink = Theme.of(context).colorScheme.onSurface;
    final history = app.clipHistory.length > 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
          child: LayoutBuilder(
            builder: (context, box) {
              // No celular, com o histórico junto, não cabe tudo: sai o ícone e "Cancelar" vira um X.
              final tight = history && box.maxWidth < 420;
              return Row(
                children: [
                  if (!tight) ...[
                    LineIcon(clip.cut ? Icons.content_cut_rounded : Icons.copy_rounded, color: ink),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(
                      clip.cut ? l.browserPasteToMove(clip.paths.length) : l.browserPasteToCopy(clip.paths.length),
                      style: TextStyle(color: ink, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (history)
                    IconButton(
                      tooltip: l.browserClipboard,
                      icon: LineIcon(Icons.history_rounded, color: ink),
                      onPressed: () => showClipboardSheet(context, targetDir),
                    ),
                  if (tight)
                    IconButton(
                      tooltip: l.cancel,
                      icon: LineIcon(Icons.close_rounded, color: ink),
                      onPressed: app.clearClipboard,
                    )
                  else
                    TextButton(onPressed: app.clearClipboard, child: Text(l.cancel)),
                  FilledButton(onPressed: () => pasteFlow(context, targetDir), child: Text(l.browserPasteHere)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// "10 itens · Nome ↑": mostra quantos são e a ordem; tocar troca a ordem.
class SortButton extends StatelessWidget {
  const SortButton({super.key, required this.settings, required this.count});
  final Settings settings;
  final int? count; // null: ainda lendo a pasta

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
      child: Container(
        height: 40,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(left: 8, right: 12),
        child: Text(
          [
            if (count case final n?) context.l10n.nItems(n),
            '${_label(context.l10n, settings.sortBy)} ${settings.sortDesc ? '↓' : '↑'}',
          ].join(' · '),
          style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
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
    final scheme = Theme.of(context).colorScheme;
    Widget action(IconData icon, String label, VoidCallback onTap, {Color? color}) => Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            LineIcon(
              icon,
              size: 20,
              stroke: icon == Icons.more_horiz_rounded ? 3 : 1.8,
              color: color ?? scheme.onSurface.withValues(alpha: .87),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.2,
                  fontWeight: FontWeight.w500,
                  color: color ?? scheme.onSurface.withValues(alpha: .87),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final outer = Navigator.of(context).context;
    void clip({required bool cut}) {
      app.setClipboard(paths, cut: cut);
      controller.clearSelection();
    }

    return FloatingBar(
      children: [
        action(Icons.copy_rounded, context.l10n.copy, () => clip(cut: false)),
        action(Icons.drive_file_move_rounded, context.l10n.browserMove, () => clip(cut: true)),
        action(Icons.delete_outline_rounded, context.l10n.delete, () => deleteFlow(outer, paths), color: scheme.error),
        action(Icons.drive_file_rename_outline_rounded, context.l10n.rename, () {
          if (entries.length == 1) {
            controller.clearSelection();
            renameFlow(outer, entries.single);
          } else {
            _batchRename(outer, entries, dir);
          }
        }),
        action(Icons.more_horiz_rounded, context.l10n.browserMore, () => _more(context, entries, dir)),
      ],
    );
  }

  void _batchRename(BuildContext context, List<FsEntry> entries, String dir) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => BatchRenamePage(dir: dir, names: [for (final e in entries) e.name]),
    ),
  );

  /// Folha "Mais". [basics]: inclui copiar, recortar e renomear, que na barra dos dois painéis não têm botão.
  Future<void> showMore(BuildContext context, {bool basics = false}) =>
      _more(context, controller.selectedEntries, controller.tab.path, basics: basics);

  Future<void> _more(BuildContext context, List<FsEntry> entries, String dir, {bool basics = false}) async {
    // Limpar a seleção tira esta barra da tela; as ações usam o contexto do navegador, que continua montado.
    final outer = Navigator.of(context).context;
    final paths = [for (final e in entries) e.path];
    final app = AppState.instance;
    final pinned = paths.every(app.isPinned);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (basics) ...[
                for (final cut in const [false, true])
                  ListTile(
                    leading: LineIcon(cut ? Icons.content_cut_rounded : Icons.copy_rounded),
                    title: Text(cut ? context.l10n.browserCut : context.l10n.copy),
                    onTap: () {
                      Navigator.pop(ctx);
                      app.setClipboard(paths, cut: cut);
                      controller.clearSelection();
                    },
                  ),
                ListTile(
                  leading: const LineIcon(Icons.drive_file_rename_outline_rounded),
                  title: Text(context.l10n.rename),
                  onTap: () {
                    Navigator.pop(ctx);
                    if (entries.length > 1) return _batchRename(outer, entries, dir);
                    controller.clearSelection();
                    renameFlow(outer, entries.single);
                  },
                ),
              ],
              if (entries.length > 1 &&
                  (entries.every((e) => !e.isDir && e.kind == FileKind.video) ||
                      entries.every((e) => !e.isDir && e.kind == FileKind.audio)))
                ListTile(
                  leading: const LineIcon(Icons.playlist_play_rounded),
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
              ListTile(
                leading: const LineIcon(Icons.push_pin_rounded),
                title: Text(pinned ? context.l10n.browserUnpinFromTop : context.l10n.browserPinToTop),
                onTap: () {
                  Navigator.pop(ctx);
                  app.setPinned(paths, pinned: !pinned);
                  controller.clearSelection();
                  controller.refresh(quiet: true);
                },
              ),
              ListTile(
                leading: const LineIcon(Icons.sell_rounded),
                title: Text(context.l10n.tags),
                onTap: () async {
                  Navigator.pop(ctx);
                  if (await showTagSheet(outer, paths)) controller.clearSelection();
                },
              ),
              if (entries.length >= collageMin &&
                  entries.length <= collageMax &&
                  entries.every((e) => !e.isDir && collageExts.contains(e.ext)))
                ListTile(
                  leading: const LineIcon(Icons.auto_awesome_mosaic_rounded),
                  title: Text(context.l10n.collageTool),
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.clearSelection();
                    openCollage(outer, paths);
                  },
                ),
              if (heicSupported && entries.every((e) => !e.isDir && heicExts.contains(e.ext)))
                ListTile(
                  leading: const LineIcon(Icons.swap_horiz_rounded),
                  title: Text(context.l10n.heicTitle),
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.clearSelection();
                    Navigator.of(outer).push(MaterialPageRoute<void>(builder: (_) => HeicPage(paths: paths)));
                  },
                ),
              if (entries.every((e) => !e.isDir && shrinkableExts.contains(e.ext)))
                ListTile(
                  leading: const LineIcon(Icons.compress_rounded),
                  title: Text(context.l10n.shrinkPhotosTool),
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.clearSelection();
                    shrinkFlow(outer, paths);
                  },
                ),
              ListTile(
                leading: const LineIcon(Icons.share_rounded),
                title: Text(context.l10n.browserSend),
                onTap: () {
                  Navigator.pop(ctx);
                  shareEntries(entries, context: outer);
                },
              ),
              if (controller.canSelectRange)
                ListTile(
                  leading: const LineIcon(Icons.linear_scale_rounded),
                  title: Text(context.l10n.browserSelectRange),
                  subtitle: Text(context.l10n.browserSelectRangeHint),
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.selectRange();
                  },
                ),
              ListTile(
                leading: const LineIcon(Icons.drive_file_move_rounded),
                title: Text(context.l10n.moveTo),
                onTap: () {
                  Navigator.pop(ctx);
                  copyToFlow(outer, paths, move: true);
                },
              ),
              ListTile(
                leading: const LineIcon(Icons.file_copy_rounded),
                title: Text(context.l10n.copyTo),
                onTap: () {
                  Navigator.pop(ctx);
                  copyToFlow(outer, paths, move: false);
                },
              ),
              if (entries.length == 2 && entries.every((e) => e.isDir))
                ListTile(
                  leading: const LineIcon(Icons.difference_rounded),
                  title: Text(context.l10n.compareTitle),
                  subtitle: Text(context.l10n.compareWithHint),
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.clearSelection();
                    compareFoldersFlow(outer, paths[0], paths[1]);
                  },
                ),
              ListTile(
                leading: const LineIcon(Icons.send_to_mobile_rounded),
                title: Text(context.l10n.browserSendToDevice),
                onTap: () {
                  Navigator.pop(ctx);
                  controller.clearSelection();
                  Navigator.of(outer).push(MaterialPageRoute<void>(builder: (_) => NearbyPage(paths: paths)));
                },
              ),
              ListTile(
                leading: const LineIcon(Icons.folder_zip_rounded),
                title: Text(context.l10n.browserCompressZip7z),
                onTap: () {
                  Navigator.pop(ctx);
                  controller.clearSelection();
                  compressFlow(outer, entries, dir);
                },
              ),
              if (entries.length > 1 && entries.every((e) => e.ext == 'pdf'))
                ListTile(
                  leading: const LineIcon(Icons.merge_rounded),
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
                  leading: const LineIcon(Icons.movie_filter_rounded),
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
                  leading: const LineIcon(Icons.video_library_rounded),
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
                  leading: const LineIcon(Icons.picture_as_pdf_rounded),
                  title: Text(context.l10n.browserImagesToPdf),
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.clearSelection();
                    imagesToPdfFlow(outer, [for (final e in entries) e.path], dir);
                  },
                ),
              ListTile(
                leading: const LineIcon(Icons.lock_rounded),
                title: Text(context.l10n.browserMoveToVault),
                onTap: () {
                  Navigator.pop(ctx);
                  hideFlow(outer, [for (final e in entries) e.path]);
                },
              ),
              ListTile(
                leading: const LineIcon(Icons.visibility_off_rounded),
                title: Text(context.l10n.browserHideFromList),
                subtitle: Text(context.l10n.browserHideFromListHint),
                onTap: () {
                  Navigator.pop(ctx);
                  hideFromListFlow(outer, paths);
                },
              ),
              ListTile(
                leading: const LineIcon(Icons.info_outline_rounded),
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
    this.place,
  });

  final FsEntry entry;
  final String? place; // pasta em que está, nas listas que juntam vários lugares
  final bool selected;
  final bool selecting;
  final bool compact; // linha baixa, ícone menor, nome e detalhes na mesma linha
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final meta = TextStyle(color: scheme.onSurfaceVariant, fontSize: 12);
    final box = compact ? 32.0 : 40.0;
    return Material(
      color: selected ? scheme.secondaryContainer.withValues(alpha: .5) : Colors.transparent,
      // A marca de seleção é só desenho: o leitor de tela precisa ouvir "selecionado" e saber o que o toque longo faz.
      child: Semantics(
        selected: selected,
        onLongPressHint: context.l10n.browserSelectHint,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          onSecondaryTap: onMenu,
          child: Container(
            margin: const EdgeInsets.only(left: 12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: scheme.outlineVariant.withValues(alpha: .55))),
            ),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: box,
                  child: Center(
                    child: FileIcon(
                      path: entry.path,
                      isDir: entry.isDir,
                      size: entry.isDir ? box * .9 : box,
                      modified: entry.modified,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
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
                              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14.5, height: 1.25),
                            ),
                          ),
                          if (AppState.instance.isPinned(entry.path))
                            Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: LineIcon(
                                Icons.push_pin_rounded,
                                size: 14,
                                color: scheme.primary,
                                semanticLabel: context.l10n.browserPinned,
                              ),
                            ),
                          TagDots(entry.path),
                        ],
                      ),
                      if (!compact) ...[
                        const SizedBox(height: 2),
                        if (place case final place?)
                          entry.isDir
                              ? FolderCountText(entry, meta, place: place)
                              : Text(
                                  '$place · ${formatBytes(entry.size)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: meta,
                                )
                        else if (entry.ext == 'apk' && Platform.isAndroid)
                          apkSubtitle(entry.path, meta, fallback: entrySubtitle(entry))
                        else if (entry.isDir)
                          FolderCountText(entry, meta)
                        else
                          Text(entrySubtitle(entry), maxLines: 1, overflow: TextOverflow.ellipsis, style: meta),
                      ],
                    ],
                  ),
                ),
                // A mesma largura nos dois casos: marcar um arquivo não mexe no nome.
                SizedBox(
                  width: 48,
                  child: selecting
                      ? Center(child: _CheckBox(selected))
                      : IconButton(
                          tooltip: context.l10n.browserOptions,
                          icon: LineIcon(Icons.more_vert_rounded, size: 20, color: scheme.onSurfaceVariant),
                          onPressed: onMenu,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckBox extends StatelessWidget {
  const _CheckBox(this.on);
  final bool on;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: on ? scheme.primary : null,
        borderRadius: BorderRadius.circular(7),
        border: on ? null : Border.all(color: scheme.onSurfaceVariant.withValues(alpha: .5), width: 2),
      ),
      child: on ? Center(child: LineIcon(Icons.check_rounded, size: 14, stroke: 3, color: scheme.onPrimary)) : null,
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
                            child: LineIcon(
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
                              child: LineIcon(Icons.check_rounded, size: 16, color: scheme.onPrimary),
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
                TagDots(entry.path, padding: const EdgeInsets.only(top: 4)),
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

/// "12 itens · 1,3 GB". O tamanho vem da análise já feita: abrir a pasta não varre nada. A data entra quando não há
/// tamanho ou quando a lista está em ordem de data.
class FolderCountText extends StatelessWidget {
  const FolderCountText(this.entry, this.style, {super.key, this.place});
  final String? place; // com ele: "Documentos · 9 itens"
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
            ?place,
            if (snap.data case final n?) context.l10n.nItems(n),
            if (size > 0 && place == null) formatBytes(size),
            if (place == null && size == 0 || place == null && AppState.instance.settings.sortBy == SortBy.date)
              formatRelativeDate(entry.modified),
          ].join(' · '),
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

/// "3 selecionados" e, à direita, "1,2 GB": pastas entram com o tamanho da análise, quando já existe.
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
      return Row(
        children: [
          Expanded(
            child: Text(
              context.l10n.nSelected(entries.length),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18),
            ),
          ),
          if (bytes > 0)
            Text(
              formatBytes(bytes),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      );
    },
  );
}
