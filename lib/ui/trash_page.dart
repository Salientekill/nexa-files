import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/format.dart';
import '../core/trash.dart';
import 'browser/browser_controller.dart';
import 'widgets/common.dart';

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
      if (mounted) showSnack(context, 'Erro: $e');
    }
    BrowserController.instance.refresh();
    if (mounted) setState(() => _busy = false);
    await _load();
  }

  Future<void> _emptyAll() async {
    final items = _items ?? const [];
    final ok = await confirm(
      context,
      'Esvaziar a lixeira?',
      '${plural(items.length, 'item', 'itens')} serão apagados para sempre.',
      ok: 'Esvaziar',
      destructive: true,
    );
    if (!ok) return;
    await _run(() async {
      for (final i in items) {
        await _trash.deleteForever(i);
      }
    }, 'Lixeira esvaziada');
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final total = items?.fold<int>(0, (s, i) => s + i.size) ?? 0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lixeira'),
        actions: [
          if (items != null && items.isNotEmpty)
            TextButton.icon(
              onPressed: _busy ? null : _emptyAll,
              icon: const Icon(Icons.delete_forever_rounded),
              label: const Text('Esvaziar'),
            ),
        ],
      ),
      body: items == null
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
          ? const EmptyState(
              icon: Icons.delete_outline_rounded,
              title: 'Lixeira vazia',
              message: 'Itens excluídos ficam aqui até você restaurar ou esvaziar.',
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: items.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: Text(
                      '${plural(items.length, 'item', 'itens')} • ${formatBytes(total)}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  );
                }
                final it = items[i - 1];
                return ListTile(
                  leading: FileIcon(path: it.name, isDir: it.isDir),
                  title: Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    '${formatBytes(it.size)} • excluído ${formatRelativeDate(it.deletedAt)}\n${it.originalPath}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  isThreeLine: true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Restaurar',
                        icon: const Icon(Icons.restore_rounded),
                        onPressed: _busy ? null : () => _run(() => _trash.restore(it), 'Restaurado'),
                      ),
                      IconButton(
                        tooltip: 'Apagar para sempre',
                        icon: const Icon(Icons.delete_forever_rounded),
                        onPressed: _busy
                            ? null
                            : () async {
                                if (await confirm(
                                  context,
                                  'Apagar para sempre?',
                                  it.name,
                                  ok: 'Apagar',
                                  destructive: true,
                                )) {
                                  await _run(() => _trash.deleteForever(it), 'Apagado');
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
