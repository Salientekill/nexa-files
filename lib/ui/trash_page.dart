import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/insights_service.dart';
import '../core/storage_index_service.dart';
import '../core/trash.dart';
import '../l10n/l10n.dart';
import 'browser/browser_controller.dart';
import 'widgets/common.dart';
import 'widgets/error_text.dart';
import 'widgets/line_icon.dart';

class TrashPage extends StatefulWidget {
  const TrashPage({super.key});

  @override
  State<TrashPage> createState() => _TrashPageState();
}

class _TrashPageState extends State<TrashPage> {
  final _trash = AppState.instance.trash;
  List<TrashItem>? _items;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await _trash.list();
    if (mounted) setState(() => _items = items);
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) showSnack(context, done);
    } on Object catch (e) {
      if (mounted) showSnack(context, context.l10n.uiErrorWith(describeError(e)));
    }
    BrowserController.instance.refresh();
    InsightsService.instance.trashChanged().ignore();
    if (mounted) setState(() => _busy = false);
    await _load();
  }

  Future<void> _emptyAll() async {
    final l = context.l10n;
    final items = _items ?? const [];
    final ok = await confirm(
      context,
      l.uiTrashEmptyTitle,
      l.uiTrashEmptyBody(items.length),
      ok: l.uiTrashEmptyAction,
      destructive: true,
    );
    if (!ok) return;
    await _run(() async {
      for (final i in items) {
        await _trash.deleteForever(i);
      }
    }, l.uiTrashEmptied);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final items = _items;
    final total = items?.fold<int>(0, (s, i) => s + i.size) ?? 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.uiTrash),
        actions: [
          if (items != null && items.isNotEmpty)
            TextButton.icon(
              onPressed: _busy ? null : _emptyAll,
              icon: const LineIcon(Icons.delete_forever_rounded),
              label: Text(l.uiTrashEmptyAction),
            ),
        ],
      ),
      body: items == null
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
          ? EmptyState(icon: Icons.delete_outline_rounded, title: l.uiTrashIsEmpty, message: l.uiTrashIsEmptyHint)
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: items.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: Text(
                      '${l.nItems(items.length)} · ${formatBytes(total)}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  );
                }
                final it = items[i - 1];
                return ListTile(
                  leading: FileIcon(path: it.name, isDir: it.isDir, local: false),
                  title: Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    '${l.uiTrashDeletedAt(formatRelativeDate(it.deletedAt), formatBytes(it.size))}\n${it.originalPath}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  isThreeLine: true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: l.settingsRestore,
                        icon: const LineIcon(Icons.restore_rounded),
                        onPressed: _busy
                            ? null
                            : () => _run(
                                () async => StorageIndexService.instance.markDirty([await _trash.restore(it)]),
                                l.uiTrashRestored,
                              ),
                      ),
                      IconButton(
                        tooltip: l.uiTrashDeleteForever,
                        icon: const LineIcon(Icons.delete_forever_rounded),
                        onPressed: _busy
                            ? null
                            : () async {
                                if (await confirm(
                                  context,
                                  l.uiTrashDeleteForeverTitle,
                                  it.name,
                                  ok: l.uiTrashDeleteAction,
                                  destructive: true,
                                )) {
                                  await _run(() => _trash.deleteForever(it), l.uiTrashDeleted);
                                }
                              },
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
