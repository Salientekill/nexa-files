import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/fs.dart';
import '../../core/notifications.dart';
import '../../core/play_queue.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';

/// Playlists salvas, "Adicionar à playlist" e "Definir como toque" (player e menu do arquivo).
Future<PlaylistStore> playlistStore() async =>
    PlaylistStore(joinPath((await getApplicationSupportDirectory()).path, 'playlists.json'));

String? _validName(String v) => v.trim().isEmpty ? currentL10n.viewerEnterName : null;

/// Escolhe uma playlist existente ou cria uma nova e acrescenta [paths].
Future<void> addToPlaylist(BuildContext context, List<String> paths) async {
  final store = await playlistStore();
  final lists = await store.load();
  if (!context.mounted) return;
  const newOne = '\u0000nova';
  final pick = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            title: Text(ctx.l10n.viewerAddToPlaylist, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          ListTile(
            leading: const LineIcon(Icons.playlist_add_rounded),
            title: Text(ctx.l10n.viewerNewPlaylistItem),
            onTap: () => Navigator.pop(ctx, newOne),
          ),
          for (final p in lists)
            ListTile(
              leading: const LineIcon(Icons.queue_music_rounded),
              title: Text(p.name),
              subtitle: Text(ctx.l10n.nTracks(p.paths.length)),
              onTap: () => Navigator.pop(ctx, p.name),
            ),
        ],
      ),
    ),
  );
  if (pick == null || !context.mounted) return;
  final name = pick == newOne ? await promptText(context, context.l10n.viewerNewPlaylist, validate: _validName) : pick;
  if (name == null || name.trim().isEmpty || !context.mounted) return;
  try {
    await store.addTo(name.trim(), paths);
    if (context.mounted) showSnack(context, context.l10n.viewerAddedTo(name.trim()));
  } on Object catch (e) {
    if (context.mounted) showSnack(context, context.l10n.viewerPlaylistSaveError(describeError(e)));
  }
}

/// Lista as playlists: tocar, renomear e excluir. Retorna a escolhida para tocar.
Future<Playlist?> pickPlaylist(BuildContext context) async {
  final store = await playlistStore();
  var lists = await store.load();
  if (!context.mounted) return null;
  return showModalBottomSheet<Playlist>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          children: [
            ListTile(
              title: Text(ctx.l10n.viewerPlaylists, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            if (lists.isEmpty)
              ListTile(title: Text(ctx.l10n.viewerNoPlaylists), subtitle: Text(ctx.l10n.viewerNoPlaylistsHint)),
            for (final p in lists)
              ListTile(
                leading: const LineIcon(Icons.queue_music_rounded),
                title: Text(p.name),
                subtitle: Text(ctx.l10n.nTracks(p.paths.length)),
                onTap: () => Navigator.pop(ctx, p),
                trailing: PopupMenuButton<String>(
                  tooltip: ctx.l10n.viewerOptions,
                  onSelected: (action) async {
                    if (action == 'rename') {
                      final to = await promptText(
                        ctx,
                        ctx.l10n.viewerRenamePlaylist,
                        initial: p.name,
                        validate: _validName,
                      );
                      if (to == null || to.trim().isEmpty) return;
                      lists = await store.rename(p.name, to.trim());
                    } else {
                      if (!ctx.mounted) return;
                      final ok = await confirm(
                        ctx,
                        ctx.l10n.viewerDeleteNamed(p.name),
                        ctx.l10n.viewerSongsStay,
                        ok: ctx.l10n.delete,
                        destructive: true,
                      );
                      if (!ok) return;
                      lists = await store.delete(p.name);
                    }
                    setSheet(() {});
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'rename', child: Text(ctx.l10n.rename)),
                    PopupMenuItem(value: 'delete', child: Text(ctx.l10n.delete)),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Define [path] como toque, notificação ou alarme. Sem "Modificar configurações do sistema",
/// explica e abre a tela do Android; nunca falha calado.
Future<void> setAsRingtone(BuildContext context, String path) async {
  if (!Platform.isAndroid) return showSnack(context, context.l10n.viewerAndroidOnly);
  final type = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(ctx.l10n.viewerSetNamedAs(baseName(path)), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          for (final (id, icon, label) in [
            ('ringtone', Icons.ring_volume_rounded, ctx.l10n.viewerRingtonePhone),
            ('notification', Icons.notifications_rounded, ctx.l10n.viewerRingtoneNotification),
            ('alarm', Icons.alarm_rounded, ctx.l10n.viewerRingtoneAlarm),
          ])
            ListTile(leading: LineIcon(icon), title: Text(label), onTap: () => Navigator.pop(ctx, id)),
        ],
      ),
    ),
  );
  if (type == null || !context.mounted) return;
  try {
    final r = await Notifications.setRingtone(path, type);
    if (!context.mounted) return;
    if (r == 'permission') {
      final go = await confirm(
        context,
        context.l10n.viewerRingtonePermTitle,
        context.l10n.viewerRingtonePermBody,
        ok: context.l10n.viewerOpenSettings,
      );
      if (go) await Notifications.openWriteSettings();
      return;
    }
    showSnack(context, switch (type) {
      'notification' => context.l10n.viewerRingtoneSetNotification,
      'alarm' => context.l10n.viewerRingtoneSetAlarm,
      _ => context.l10n.viewerRingtoneSetPhone,
    });
  } on Object catch (e) {
    if (context.mounted) showSnack(context, context.l10n.viewerSetError(describeError(e)));
  }
}
