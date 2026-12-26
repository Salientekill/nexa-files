import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Atalhos de teclado do navegador, no padrão do Explorador do Windows e dos gerenciadores do Linux.
enum BrowserKey {
  back,
  forward,
  up,
  open,
  refresh,
  selectAll,
  escape,
  copy,
  cut,
  paste,
  delete,
  deletePermanently,
  rename,
  search,
  newTab,
  closeTab,
  nextTab,
  previousTab,
  newFolder,
  toggleHidden,
  otherPane,
}

/// Qual atalho [key] aciona, com os modificadores dados; null = não é atalho do navegador.
/// Ctrl e Meta (Command) valem igual.
BrowserKey? browserKeyFor(LogicalKeyboardKey key, {bool ctrl = false, bool shift = false, bool alt = false}) {
  if (alt) {
    if (ctrl || shift) return null;
    if (key == LogicalKeyboardKey.arrowLeft) return BrowserKey.back;
    if (key == LogicalKeyboardKey.arrowRight) return BrowserKey.forward;
    if (key == LogicalKeyboardKey.arrowUp) return BrowserKey.up;
    return null;
  }
  if (ctrl) {
    if (key == LogicalKeyboardKey.tab) return shift ? BrowserKey.previousTab : BrowserKey.nextTab;
    if (shift) return key == LogicalKeyboardKey.keyN ? BrowserKey.newFolder : null;
    if (key == LogicalKeyboardKey.keyA) return BrowserKey.selectAll;
    if (key == LogicalKeyboardKey.keyC) return BrowserKey.copy;
    if (key == LogicalKeyboardKey.keyX) return BrowserKey.cut;
    if (key == LogicalKeyboardKey.keyV) return BrowserKey.paste;
    if (key == LogicalKeyboardKey.keyF) return BrowserKey.search;
    if (key == LogicalKeyboardKey.keyT) return BrowserKey.newTab;
    if (key == LogicalKeyboardKey.keyW) return BrowserKey.closeTab;
    if (key == LogicalKeyboardKey.keyH) return BrowserKey.toggleHidden;
    if (key == LogicalKeyboardKey.keyR) return BrowserKey.refresh;
    return null;
  }
  if (key == LogicalKeyboardKey.delete) return shift ? BrowserKey.deletePermanently : BrowserKey.delete;
  if (shift) return null;
  if (key == LogicalKeyboardKey.backspace) return BrowserKey.back;
  if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) return BrowserKey.open;
  if (key == LogicalKeyboardKey.f2) return BrowserKey.rename;
  if (key == LogicalKeyboardKey.f5) return BrowserKey.refresh;
  if (key == LogicalKeyboardKey.f6) return BrowserKey.otherPane;
  if (key == LogicalKeyboardKey.escape) return BrowserKey.escape;
  if (key == LogicalKeyboardKey.browserBack) return BrowserKey.back;
  if (key == LogicalKeyboardKey.browserForward) return BrowserKey.forward;
  return null;
}

/// O foco está num campo de texto: as teclas são dele (Backspace apaga letra, Ctrl+A seleciona o texto).
bool typingInTextField() {
  final ctx = FocusManager.instance.primaryFocus?.context;
  if (ctx == null) return false;
  return ctx.widget is EditableText || ctx.findAncestorWidgetOfExactType<EditableText>() != null;
}
