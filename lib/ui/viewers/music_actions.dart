import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/fs.dart';
import '../../core/notifications.dart';
import '../../core/play_queue.dart';
import '../widgets/common.dart';

/// Playlists salvas, "Adicionar à playlist" e "Definir como toque" (player e menu do arquivo).
Future<PlaylistStore> playlistStore() async =>
    PlaylistStore(joinPath((await getApplicationSupportDirectory()).path, 'playlists.json'));

String? _validName(String v) => v.trim().isEmpty ? 'Digite um nome' : null;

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
          const ListTile(
            title: Text('Adicionar à playlist', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          ListTile(
            leading: const Icon(Icons.playlist_add_rounded),
            title: const Text('Nova playlist…'),
            onTap: () => Navigator.pop(ctx, newOne),
          ),
          for (final p in lists)
            ListTile(
              leading: const Icon(Icons.queue_music_rounded),
              title: Text(p.name),
              subtitle: Text(plural(p.paths.length, 'faixa', 'faixas')),
              onTap: () => Navigator.pop(ctx, p.name),
            ),
        ],
      ),
    ),
  );
  if (pick == null || !context.mounted) return;
  final name = pick == newOne ? await promptText(context, 'Nova playlist', validate: _validName) : pick;
  if (name == null || name.trim().isEmpty || !context.mounted) return;
  try {
    await store.addTo(name.trim(), paths);
    if (context.mounted) showSnack(context, 'Adicionado a ${name.trim()}');
  } on Object catch (e) {
    if (context.mounted) showSnack(context, 'Não foi possível salvar a playlist: $e');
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
            const ListTile(
              title: Text('Playlists', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            if (lists.isEmpty)
              const ListTile(
                title: Text('Nenhuma playlist ainda'),
                subtitle: Text('Use "Adicionar à playlist" no menu de uma música ou salve a fila do player.'),
              ),
            for (final p in lists)
              ListTile(
                leading: const Icon(Icons.queue_music_rounded),
                title: Text(p.name),
                subtitle: Text(plural(p.paths.length, 'faixa', 'faixas')),
                onTap: () => Navigator.pop(ctx, p),
                trailing: PopupMenuButton<String>(
                  tooltip: 'Opções',
                  onSelected: (action) async {
                    if (action == 'rename') {
                      final to = await promptText(ctx, 'Renomear playlist', initial: p.name, validate: _validName);
                      if (to == null || to.trim().isEmpty) return;
                      lists = await store.rename(p.name, to.trim());
                    } else {
                      if (!ctx.mounted) return;
                      final ok = await confirm(
                        ctx,
                        'Excluir "${p.name}"?',
                        'As músicas continuam no aparelho.',
                        ok: 'Excluir',
                        destructive: true,
                      );
                      if (!ok) return;
                      lists = await store.delete(p.name);
                    }
                    setSheet(() {});
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'rename', child: Text('Renomear')),
                    PopupMenuItem(value: 'delete', child: Text('Excluir')),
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
  if (!Platform.isAndroid) return showSnack(context, 'Disponível só no Android.');
  final type = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: Text('Definir "${baseName(path)}" como', maxLines: 1, overflow: TextOverflow.ellipsis)),
          for (final (id, icon, label) in const [
            ('ringtone', Icons.ring_volume_rounded, 'Toque do telefone'),
            ('notification', Icons.notifications_rounded, 'Som de notificação'),
            ('alarm', Icons.alarm_rounded, 'Alarme'),
          ])
            ListTile(leading: Icon(icon), title: Text(label), onTap: () => Navigator.pop(ctx, id)),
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
        'Permitir alterar o toque',
        'O Android exige que você libere "Modificar configurações do sistema" para o Nexa Files. '
            'Ative a opção na próxima tela, volte e toque em "Definir como toque" de novo.',
        ok: 'Abrir configurações',
      );
      if (go) await Notifications.openWriteSettings();
      return;
    }
    showSnack(context, switch (type) {
      'notification' => 'Som de notificação definido',
      'alarm' => 'Alarme definido',
      _ => 'Toque do telefone definido',
    });
  } on Object catch (e) {
    if (context.mounted) showSnack(context, 'Não foi possível definir: $e');
  }
}
