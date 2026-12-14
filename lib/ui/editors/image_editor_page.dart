import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:pro_image_editor/pro_image_editor.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../../core/platform_bridge.dart';
import '../browser/browser_controller.dart';
import '../widgets/common.dart';
import '../../l10n/l10n.dart';

/// Formatos que o editor consegue abrir e regravar sem perder a extensão.
const editableImageExts = {'jpg', 'jpeg', 'png', 'webp', 'bmp', 'gif'};

/// Abre o editor e, ao concluir, pergunta se salva como cópia ou substitui o original.
Future<void> editImageFlow(BuildContext context, String path) async {
  final bytes = await Navigator.of(context)
      .push<Uint8List>(MaterialPageRoute(builder: (_) => ImageEditorPage(path: path)));
  if (bytes == null || bytes.isEmpty || !context.mounted) return;
  await saveEditedImage(context, path, bytes, png: _isPng(path));
}

bool _isPng(String path) => extensionOf(path) == 'png';

/// Pergunta se substitui o original (só se o formato for o mesmo) ou grava uma cópia ao lado.
/// [copyOnly]: o resultado é menor que o original, que por isso não pode ser trocado.
Future<void> saveEditedImage(
  BuildContext context,
  String path,
  Uint8List bytes, {
  required bool png,
  bool copyOnly = false,
}) async {
  final ext = png ? 'png' : 'jpg';
  final original = extensionOf(path);
  final sameFormat = original == ext || (ext == 'jpg' && original == 'jpeg');
  final l10n = context.l10n;
  final replace =
      sameFormat &&
      !copyOnly &&
      await confirm(
        context,
        l10n.editorSaveEditTitle,
        l10n.editorSaveEditMessage,
        ok: l10n.editorReplaceOriginal,
        cancel: l10n.editorSaveCopy,
        destructive: true,
      );
  final name = baseName(path);
  final dot = name.lastIndexOf('.');
  final stem = dot > 0 ? name.substring(0, dot) : name;
  final target = replace ? path : await uniquePath(parentOf(path), '${l10n.editorEditedImageName(stem)}.$ext');
  try {
    // Grava ao lado e troca: falha no meio não estraga a foto original.
    final tmp = '$target.nexa-tmp';
    await File(tmp).writeAsBytes(bytes, flush: true);
    await File(tmp).rename(target);
    await scanMedia([target]);
    BrowserController.instance.refresh();
    if (context.mounted) showSnack(context, l10n.editorSavedTo(AppState.instance.friendlyPath(target)));
  } on FileSystemException catch (e) {
    if (context.mounted) showSnack(context, l10n.editorSaveFailed(e.message));
  }
}

/// Editor de imagem: cortar/girar/espelhar, ajustes (brilho, contraste, saturação…), filtros,
/// desfoque, desenho, texto e emojis. Fecha devolvendo a imagem editada (ou null se cancelou).
class ImageEditorPage extends StatelessWidget {
  ImageEditorPage({super.key, required this.path});
  final String path;
  // O editor chama onImageEditingComplete e depois onCloseEditor: guarda aqui e fecha uma vez só.
  final _result = <Uint8List>[];

  @override
  Widget build(BuildContext context) {
    return ProImageEditor.file(
      File(path),
      configs: ProImageEditorConfigs(
        i18n: editorI18n,
        imageGeneration: ImageGenerationConfigs(
          outputFormat: _isPng(path) ? OutputFormat.png : OutputFormat.jpg,
          jpegQuality: 95,
        ),
      ),
      callbacks: ProImageEditorCallbacks(
        onImageEditingComplete: (bytes) async => _result.add(bytes),
        onCloseEditor: (_) => Navigator.pop(context, _result.firstOrNull),
      ),
    );
  }
}

/// Textos do editor: português próprio; nos outros idiomas, o inglês padrão do pacote.
I18n get editorI18n => isPortuguese ? editorPtBr : const I18n();

const editorPtBr = I18n(
  cancel: 'Cancelar',
  undo: 'Desfazer',
  redo: 'Refazer',
  done: 'Concluir',
  remove: 'Remover',
  doneLoadingMsg: 'Aplicando alterações',
  importStateHistoryMsg: 'Iniciando editor',
  various: I18nVarious(
    loadingDialogMsg: 'Aguarde…',
    closeEditorWarningTitle: 'Fechar o editor?',
    closeEditorWarningMessage: 'As alterações não salvas serão perdidas.',
    closeEditorWarningConfirmBtn: 'Fechar',
    closeEditorWarningCancelBtn: 'Continuar editando',
  ),
  layerInteraction: I18nLayerInteraction(remove: 'Remover', edit: 'Editar', rotateScale: 'Girar e redimensionar'),
  paintEditor: I18nPaintEditor(
    bottomNavigationBarText: 'Desenhar',
    moveAndZoom: 'Zoom',
    freestyle: 'Livre',
    arrow: 'Seta',
    line: 'Linha',
    rectangle: 'Retângulo',
    circle: 'Círculo',
    dashLine: 'Tracejada',
    blur: 'Desfocar',
    pixelate: 'Pixelar',
    lineWidth: 'Espessura',
    eraser: 'Borracha',
    toggleFill: 'Preencher',
    changeOpacity: 'Opacidade',
    undo: 'Desfazer',
    redo: 'Refazer',
    done: 'Concluir',
    back: 'Voltar',
    smallScreenMoreTooltip: 'Mais',
    opacity: 'Opacidade',
    color: 'Cor',
    strokeWidth: 'Espessura',
    fill: 'Preencher',
    cancel: 'Cancelar',
  ),
  textEditor: I18nTextEditor(
    inputHintText: 'Digite o texto',
    bottomNavigationBarText: 'Texto',
    back: 'Voltar',
    done: 'Concluir',
    textAlign: 'Alinhar',
    fontScale: 'Tamanho',
    backgroundMode: 'Fundo',
    smallScreenMoreTooltip: 'Mais',
  ),
  cropRotateEditor: I18nCropRotateEditor(
    bottomNavigationBarText: 'Cortar/Girar',
    rotate: 'Girar',
    flip: 'Espelhar',
    tilt: 'Inclinar',
    tiltRotate: 'Girar',
    tiltHorizontal: 'Horizontal',
    tiltVertical: 'Vertical',
    ratio: 'Proporção',
    back: 'Voltar',
    done: 'Concluir',
    cancel: 'Cancelar',
    undo: 'Desfazer',
    redo: 'Refazer',
    smallScreenMoreTooltip: 'Mais',
    reset: 'Redefinir',
  ),
  tuneEditor: I18nTuneEditor(
    bottomNavigationBarText: 'Ajustes',
    back: 'Voltar',
    done: 'Concluir',
    brightness: 'Brilho',
    contrast: 'Contraste',
    saturation: 'Saturação',
    exposure: 'Exposição',
    hue: 'Matiz',
    temperature: 'Temperatura',
    fade: 'Desbotar',
    tint: 'Tonalidade',
    undo: 'Desfazer',
    redo: 'Refazer',
  ),
  filterEditor: I18nFilterEditor(bottomNavigationBarText: 'Filtros', back: 'Voltar', done: 'Concluir'),
  blurEditor: I18nBlurEditor(bottomNavigationBarText: 'Desfoque', back: 'Voltar', done: 'Concluir'),
  emojiEditor: I18nEmojiEditor(
    bottomNavigationBarText: 'Emoji',
    search: 'Buscar',
    categoryRecent: 'Recentes',
    categorySmileys: 'Carinhas e pessoas',
    categoryAnimals: 'Animais e natureza',
    categoryFood: 'Comidas e bebidas',
    categoryActivities: 'Atividades',
    categoryTravel: 'Viagens e lugares',
    categoryObjects: 'Objetos',
    categorySymbols: 'Símbolos',
    categoryFlags: 'Bandeiras',
  ),
);
