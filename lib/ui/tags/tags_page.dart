import 'package:material_ui/material_ui.dart';

import '../../core/tags.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';
import 'tag_widgets.dart';

/// "Editar" do menu lateral: criar, renomear, mudar a cor, ordenar e excluir etiquetas.
class TagsPage extends StatelessWidget {
  const TagsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.tags)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showTagEditor(context),
        icon: const LineIcon(Icons.add_rounded),
        label: Text(l.tagNew),
      ),
      body: ListenableBuilder(
        listenable: Tags.instance,
        builder: (context, _) {
          final tags = Tags.instance.all;
          if (tags.isEmpty) {
            return EmptyState(icon: Icons.sell_rounded, title: l.tagsNone, message: l.tagsNoneHint);
          }
          return ReorderableListView.builder(
            padding: const EdgeInsets.only(bottom: 96),
            buildDefaultDragHandles: false,
            itemCount: tags.length,
            onReorderItem: Tags.instance.reorder,
            itemBuilder: (context, i) {
              final t = tags[i];
              return ListTile(
                key: ValueKey(t.id),
                contentPadding: const EdgeInsets.only(left: 20, right: 8),
                leading: TagDot(t.color, size: 26),
                title: Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(l.nItems(Tags.instance.count(t.id))),
                onTap: () => showTagEditor(context, tag: t),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: l.tagDelete,
                      icon: const LineIcon(Icons.delete_outline_rounded),
                      onPressed: () => deleteTagFlow(context, t),
                    ),
                    ReorderableDragStartListener(
                      index: i,
                      child: const Padding(padding: EdgeInsets.all(12), child: LineIcon(Icons.drag_handle_rounded)),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
