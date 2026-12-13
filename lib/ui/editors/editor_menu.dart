import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import '../../l10n/l10n.dart';

/// Menu de recortar/copiar/colar ao selecionar texto no editor (o re_editor não traz um pronto).
class EditorMenu implements SelectionToolbarController {
  const EditorMenu({required this.readOnly});
  final bool readOnly;

  @override
  void hide(BuildContext context) {}

  @override
  void show({
    required BuildContext context,
    required CodeLineEditingController controller,
    required TextSelectionToolbarAnchors anchors,
    Rect? renderRect,
    required LayerLink layerLink,
    required ValueNotifier<bool> visibility,
  }) {
    final l10n = context.l10n;
    PopupMenuItem<void> item(String text, VoidCallback onTap) => PopupMenuItem<void>(onTap: onTap, child: Text(text));
    showMenu<void>(
      context: context,
      position: RelativeRect.fromSize(
        anchors.primaryAnchor & const Size(160, double.infinity),
        MediaQuery.sizeOf(context),
      ),
      items: [
        if (!readOnly) item(l10n.editorCut, controller.cut),
        item(l10n.copy, controller.copy),
        if (!readOnly) item(l10n.editorPaste, controller.paste),
        item(l10n.editorSelectAll, controller.selectAll),
      ],
    );
  }
}
