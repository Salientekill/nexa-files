import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../l10n/l10n.dart';
import '../home/hub_tools.dart';
import '../widgets/common.dart';
import 'entry_actions.dart';
import '../widgets/line_icon.dart';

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
            ListTile(
              title: Text(ctx.l10n.browserClipboard, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(ctx.l10n.browserClipboardHint),
            ),
            for (final c in app.clipHistory)
              ListTile(
                leading: IconBadge(
                  c.cut ? Icons.content_cut_rounded : Icons.copy_rounded,
                  toolColor(c.cut ? 'clean' : 'zip'),
                ),
                title: Text(
                  c.paths.length == 1 ? baseName(c.paths.first) : ctx.l10n.nItems(c.paths.length),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${c.cut ? ctx.l10n.browserClipCut : ctx.l10n.browserClipCopied}${c.time == null ? '' : ' • ${formatRelativeDate(c.time!)}'}'
                  ' • ${app.friendlyPath(parentOf(c.paths.first))}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: identical(c, app.clipboard) ? const LineIcon(Icons.push_pin_rounded, size: 18) : null,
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
  if (alive.isEmpty) return showSnack(context, context.l10n.browserClipGone);
  if (alive.any((p) => isWithin(p, targetDir))) {
    return showSnack(context, context.l10n.browserPasteIntoItself);
  }
  final started = await transferFlow(context, alive, targetDir, move: picked.cut);
  if (started && identical(picked, app.clipboard)) app.clearClipboard();
}
