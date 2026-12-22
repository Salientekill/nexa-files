import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/platform_bridge.dart';
import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/resume_store.dart';
import '../../core/thumbs.dart';
import 'folder_icon.dart';
import 'line_icon.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../l10n/l10n.dart';

/// Ícone de traço branco em quadrado arredondado de cor cheia, a assinatura visual da tela inicial; usado em listas,
/// cards e menus do app inteiro para cada recurso ter sempre a mesma cor.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, this.color, {super.key, this.size = 40});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(size * .29), color: color),
    alignment: Alignment.center,
    child: LineIcon(icon, color: Colors.white, size: size * (size > 48 ? .46 : .5)),
  );
}

/// Anel de uso com a porcentagem no meio (mesma linguagem do card de armazenamento da tela inicial).
class UsageRing extends StatelessWidget {
  const UsageRing(this.fraction, {super.key, this.size = 42, this.stroke = 4.5, this.color});
  final double fraction;
  final double size;
  final double stroke;
  final Color? color; // null = cor de status

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      fit: StackFit.expand,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: fraction),
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          // O traço é desenhado sobre a borda: sem a folga, o anel passa de [size].
          builder: (context, f, _) => Padding(
            padding: EdgeInsets.all(size / 12),
            child: CircularProgressIndicator(
              value: f,
              strokeWidth: stroke,
              strokeCap: StrokeCap.round,
              color: color ?? UsageBar.statusColor(fraction),
              backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
          ),
        ),
        Center(
          child: Text(
            '${(fraction * 100).round()}%',
            textScaler: TextScaler.noScaling, // cabe só dentro do anel
            style: TextStyle(fontSize: size * .23, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

/// Letra do sistema bem maior que o normal: grades com menos colunas, cartões empilhados e nomes em duas linhas.
bool largeText(BuildContext context) => MediaQuery.textScalerOf(context).scale(10) > 13;

/// Colunas de uma grade de ícones com nome embaixo: 5 vira 3 com letra grande, para o nome caber.
int iconColumns(BuildContext context, int normal) => largeText(context) ? (normal * .6).ceil() : normal;

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 18, 0, 8),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Linha das listas de Análise, Rede e Configurações: ícone 40, nome, explicação e um valor ou seta à direita.
class LineRow extends StatelessWidget {
  const LineRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.height = 52,
    required this.onTap,
  });
  final Widget icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final double height; // mínima: cresce com a letra do sistema
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: onTap,
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: largeText(context) ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
                ),
                if (subtitle case final s?)
                  Text(
                    s,
                    maxLines: largeText(context) ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          if (trailing case final t?) ...[const SizedBox(width: 12), t],
        ],
      ),
    ),
  );
}

/// Barra de uso com cor de status (verde / âmbar a partir de 75% / vermelho a partir de 90%).
class UsageBar extends StatelessWidget {
  const UsageBar(this.fraction, {super.key, this.height = 10});
  final double fraction;
  final double height;

  static Color statusColor(double f) => f >= .9
      ? const Color(0xFFE5484D)
      : f >= .75
      ? const Color(0xFFF5A524)
      : const Color(0xFF17A34A);

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height),
    child: LinearProgressIndicator(
      value: fraction.clamp(0, 1),
      minHeight: height,
      color: statusColor(fraction),
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
    ),
  );
}

/// Aviso que a pessoa precisa ler antes de seguir: ícone e negrito, numa linha só dele.
class WarningText extends StatelessWidget {
  const WarningText(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const LineIcon(Icons.warning_amber_rounded, color: Color(0xFFF5A524), size: 22),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          text,
          style: TextStyle(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface),
        ),
      ),
    ],
  );
}

/// Campo de senha com o botão de mostrar o que foi digitado.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    this.error,
    this.autofocus = false,
    this.onSubmitted,
  });
  final TextEditingController controller;
  final String label;
  final String? error;
  final bool autofocus;
  final VoidCallback? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  var _hidden = true;

  @override
  Widget build(BuildContext context) => TextField(
    controller: widget.controller,
    autofocus: widget.autofocus,
    obscureText: _hidden,
    // Visível, o teclado trataria a senha como texto comum: nada de corrigir nem de aprender a palavra.
    autocorrect: false,
    enableSuggestions: false,
    keyboardType: TextInputType.visiblePassword,
    decoration: InputDecoration(
      labelText: widget.label,
      errorText: widget.error,
      suffixIcon: IconButton(
        tooltip: _hidden ? context.l10n.showPassword : context.l10n.hidePassword,
        icon: LineIcon(_hidden ? Icons.visibility_rounded : Icons.visibility_off_rounded),
        onPressed: () => setState(() => _hidden = !_hidden),
      ),
    ),
    onSubmitted: widget.onSubmitted == null ? null : (_) => widget.onSubmitted!(),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.warning, this.action});
  final IconData icon;
  final String title;
  final String? message;
  final String? warning;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      // Rola quando não cabe (tela deitada, letra grande).
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: .85, end: 1),
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 450),
              curve: Curves.easeOutBack,
              builder: (_, k, child) => Transform.scale(scale: k, child: child),
              child: Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(color: scheme.surfaceContainerHigh, shape: BoxShape.circle),
                child: LineIcon(icon, size: 48, color: scheme.primary),
              ),
            ),
            const SizedBox(height: 20),
            Text(title, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ],
            if (warning != null) ...[const SizedBox(height: 16), WarningText(warning!)],
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

/// Cores que as pessoas já ligam a cada tipo de documento.
const _extColors = {
  'pdf': Color(0xFFF43F5E),
  'doc': _word, 'docx': _word, 'odt': _word, 'rtf': _word, //
  'xls': _sheet, 'xlsx': _sheet, 'ods': _sheet, 'csv': _sheet,
  'ppt': _slides, 'pptx': _slides, 'odp': _slides,
  'epub': Color(0xFF7E57C2),
};
const _word = Color(0xFF2F6FDE), _sheet = Color(0xFF1E8E4E), _slides = Color(0xFFC74E17);

/// [FileIcon] de um caminho guardado (favorito, item oculto) sem saber se é pasta: descobre com stat
/// assíncrono. Um isDirectorySync no build travava a interface a cada reconstrução, e por segundos se o
/// caminho estivesse num cartão removido ou num compartilhamento de rede fora do ar.
/// [missingIsDir]: como mostrar enquanto não sabe e se o caminho não existir mais.
class PathIcon extends StatefulWidget {
  const PathIcon({super.key, required this.path, this.size = 44, this.missingIsDir = false});
  final String path;
  final double size;
  final bool missingIsDir;

  @override
  State<PathIcon> createState() => _PathIconState();
}

class _PathIconState extends State<PathIcon> {
  bool? _isDir;

  @override
  void initState() {
    super.initState();
    _probe();
  }

  @override
  void didUpdateWidget(PathIcon old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _probe();
  }

  void _probe() {
    final path = widget.path;
    _isDir = null;
    FileSystemEntity.type(path).then((t) {
      if (!mounted || path != widget.path) return;
      final isDir = switch (t) {
        FileSystemEntityType.directory => true,
        FileSystemEntityType.notFound => null,
        _ => false,
      };
      if (isDir != _isDir) setState(() => _isDir = isDir);
    }, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) =>
      FileIcon(path: widget.path, isDir: _isDir ?? widget.missingIsDir, size: widget.size);
}

/// Ícone do arquivo: miniatura real para imagens, desenho de traço na cor da categoria para o resto.
class FileIcon extends StatelessWidget {
  const FileIcon({
    super.key,
    required this.path,
    required this.isDir,
    this.size = 44,
    this.local = true,
    this.modified,
  });
  final String path;
  final bool isDir;
  final double size;

  /// false: [path] é só um nome (entrada de compactado, item remoto, lixeira, download): mostra o ícone
  /// do tipo sem tentar abrir o arquivo. Antes cada linha tentava decodificar um caminho que não existe
  /// (e, para vídeos, pedia miniatura ao Android), a cada reconstrução.
  final bool local;

  /// Data do arquivo, quando quem desenha já a tem: vídeo que chegou e não foi aberto ganha "NOVO".
  final DateTime? modified;

  @override
  Widget build(BuildContext context) {
    if (isDir) return local ? FolderIcon(path: path, size: size) : FolderIcon(emblem: folderEmblem(path), size: size);
    final kind = FileKind.ofFile(path);
    final pdf = extensionOf(path) == 'pdf';
    final color = _extColors[extensionOf(path)] ?? kind.accent;
    final icon = pdf ? Icons.picture_as_pdf_rounded : kind.icon;
    final radius = BorderRadius.circular(size * .3 > 14 ? 14 : size * .3); // miniaturas grandes: cantos de galeria
    final thumbs = AppState.instance.settings.thumbnails;
    if (thumbs && local && kind == FileKind.image && extensionOf(path) != 'svg' && extensionOf(path) != 'psd') {
      final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
      return ClipRRect(
        borderRadius: radius,
        child: Image.file(
          File(path),
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: px, // decodifica no tamanho da miniatura: rolagem leve mesmo com fotos de 50 MP
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => _tile(color, icon, radius),
        ),
      );
    }
    final tile = _tile(color, icon, radius);
    if (!thumbs || !local || !hasMediaThumb(path)) return tile;
    final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return FutureBuilder<Uint8List?>(
      future: mediaThumb(path, px),
      builder: (context, snap) {
        final bytes = snap.data;
        if (bytes == null) return tile;
        final img = ClipRRect(
          borderRadius: radius,
          child: Image.memory(bytes, width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true),
        );
        if (kind != FileKind.video) return img;
        final watched = ResumeStore.progress(path);
        return Stack(
          alignment: Alignment.center,
          children: [
            img,
            LineIcon(Icons.play_circle_fill_rounded, color: Colors.white.withValues(alpha: .9), size: size * .4),
            if (modified != null && VideoSeen.isNew(path, modified!))
              Positioned(
                left: 2,
                top: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(color: Colors.redAccent, borderRadius: BorderRadius.circular(4)),
                  child: Text(
                    context.l10n.videoNewBadge,
                    style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            if (watched != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ClipRRect(
                  borderRadius: BorderRadius.vertical(bottom: radius.bottomLeft),
                  child: LinearProgressIndicator(
                    value: watched,
                    minHeight: 3,
                    color: Colors.orangeAccent,
                    backgroundColor: Colors.black45,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _tile(Color color, IconData icon, BorderRadius radius) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, borderRadius: radius),
    child: Center(
      child: LineIcon(icon, size: size * .5, color: Colors.white),
    ),
  );
}

String entrySubtitle(FsEntry e) =>
    e.isDir ? formatRelativeDate(e.modified) : '${formatBytes(e.size)} · ${formatRelativeDate(e.modified)}';

/// [action]: botão no aviso (rótulo, ação), como "Desfazer". Com botão o aviso fica alguns segundos a mais e, com
/// leitor de tela, só some quando fechado: dá tempo de chegar até o botão.
void showSnack(BuildContext context, String text, {(String, VoidCallback)? action}) {
  final reader = MediaQuery.maybeAccessibleNavigationOf(context) ?? false;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        action: action == null ? null : SnackBarAction(label: action.$1, onPressed: action.$2),
        duration: action == null ? const Duration(seconds: 4) : const Duration(seconds: 7),
        persist: action != null && reader,
      ),
    );
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String message, {
  String? ok,
  String? cancel,
  bool destructive = false,
}) async {
  final scheme = Theme.of(context).colorScheme;
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: destructive ? WarningText(message) : Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancel ?? context.l10n.cancel)),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError)
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok ?? context.l10n.commonConfirm),
        ),
      ],
    ),
  );
  return r ?? false;
}

Future<String?> promptText(
  BuildContext context,
  String title, {
  String initial = '',
  String? label,
  String? Function(String)? validate,
  String? ok,
  bool obscure = false,
  String? warning,
}) {
  final ctrl = TextEditingController(text: initial);
  final dot = initial.lastIndexOf('.');
  ctrl.selection = TextSelection(baseOffset: 0, extentOffset: dot > 0 ? dot : initial.length);
  String? error;
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        void submit() {
          final err = validate?.call(ctrl.text);
          if (err != null) {
            setState(() => error = err);
          } else {
            Navigator.pop(ctx, ctrl.text.trim());
          }
        }

        return AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (warning != null) ...[WarningText(warning), const SizedBox(height: 16)],
              if (obscure)
                PasswordField(
                  controller: ctrl,
                  autofocus: true,
                  label: label ?? context.l10n.name,
                  error: error,
                  onSubmitted: submit,
                )
              else
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  decoration: InputDecoration(labelText: label ?? context.l10n.name, errorText: error),
                  onSubmitted: (_) => submit(),
                ),
            ],
          ),
          scrollable: true,
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(context.l10n.cancel)),
            FilledButton(onPressed: submit, child: Text(ok ?? context.l10n.ok)),
          ],
        );
      },
    ),
  );
}

IconData volumeIcon(StorageVolume v) => v.removable
    ? Icons.sd_card_rounded
    : Platform.isAndroid
    ? Icons.smartphone_rounded
    : Icons.storage_rounded;
