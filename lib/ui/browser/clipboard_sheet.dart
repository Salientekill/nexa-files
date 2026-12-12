import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../home/hub_tools.dart';
import '../widgets/common.dart';
import 'entry_actions.dart';

/// "Área de transferência" (ES Clipboard): os últimos conjuntos copiados/recortados para colar de novo
/// em [targetDir]. O "Colar aqui" da barra continua usando só o mais recente.
Future<void> showClipboardSheet(BuildContext context, String targetDir) async {
  final app = AppState.instance;
  final picked = await showModalBottomSheet<ClipboardData>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .7),
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text('Área de transferência', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('Toque num conjunto para colar nesta pasta'),
            ),
            for (final c in app.clipHistory)
              ListTile(
                leading: IconBadge(
                  c.cut ? Icons.content_cut_rounded : Icons.copy_rounded,
                  toolColor(c.cut ? 'clean' : 'zip'),
                ),
                title: Text(
                  c.paths.length == 1 ? baseName(c.paths.first) : plural(c.paths.length, 'item', 'itens'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${c.cut ? 'Recortado' : 'Copiado'}${c.time == null ? '' : ' • ${formatRelativeDate(c.time!)}'}'
                  ' • ${app.friendlyPath(parentOf(c.paths.first))}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: identical(c, app.clipboard) ? const Icon(Icons.push_pin_rounded, size: 18) : null,
                onTap: () => Navigator.pop(ctx, c),
              ),
          ],
        ),
      ),
    ),
  );
  if (picked == null || !context.mounted) return;
  // Recortados já movidos (ou apagados depois) não existem mais na origem.
  final alive = [
    for (final p in picked.paths)
      if (FileSystemEntity.typeSync(p, followLinks: false) != FileSystemEntityType.notFound) p,
  ];
  if (alive.isEmpty) return showSnack(context, 'Esses itens não existem mais no lugar de origem');
  if (alive.any((p) => isWithin(p, targetDir))) {
    return showSnack(context, 'Não dá para colar uma pasta dentro dela mesma');
  }
  final started = await transferFlow(context, alive, targetDir, move: picked.cut);
  if (started && identical(picked, app.clipboard)) app.clearClipboard();
}
