import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:pro_video_editor/pro_video_editor.dart';

import '../../../core/file_kinds.dart';
import '../../../core/fs.dart';
import '../../../core/timeline.dart';
import '../../../l10n/l10n.dart';
import '../../widgets/common.dart';
import '../../widgets/file_picker_page.dart';
import '../../widgets/line_icon.dart';

const _green = ChromaKey.greenScreen(), _blue = ChromaKey.blueScreen();

ChromaKey chromaKeyOf(GreenScreen g) =>
    ChromaKey(color: g.key, similarity: g.similarity, smoothness: _green.smoothness, spill: _green.spill);

/// O que fica atrás da pessoa.
class GreenBackdrop extends StatelessWidget {
  const GreenBackdrop(this.green, {super.key});
  final GreenScreen green;

  @override
  Widget build(BuildContext context) {
    if (green.still case final still?) return Image.memory(still, fit: BoxFit.cover, gaplessPlayback: true);
    if (green.backdrop case final path?) {
      return Image.file(File(path), fit: BoxFit.cover, cacheWidth: 1080, gaplessPlayback: true);
    }
    return ColoredBox(color: green.fill);
  }
}

/// Recorta a cor do fundo de [child] na tela. Onde o aparelho não tem suporte, mostra sem recortar.
class GreenKeyed extends StatefulWidget {
  const GreenKeyed({super.key, required this.green, required this.child});
  final GreenScreen green;
  final Widget child;

  @override
  State<GreenKeyed> createState() => _GreenKeyedState();
}

class _GreenKeyedState extends State<GreenKeyed> {
  static final _program = ui.FragmentProgram.fromAsset('shaders/chroma_key.frag');
  ui.FragmentShader? _shader;

  @override
  void initState() {
    super.initState();
    if (!ui.ImageFilter.isShaderFilterSupported) return;
    _program.then(
      (p) {
        if (mounted) setState(() => _shader = p.fragmentShader());
      },
      onError: (Object e) => debugPrint('prévia do fundo verde: $e'), // só visual: a exportação recorta igual
    );
  }

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader;
    if (shader == null) return widget.child;
    final k = chromaKeyOf(widget.green);
    // 0 e 1 são o tamanho, preenchido pelo Flutter.
    for (final (i, v) in [k.color.r, k.color.g, k.color.b, k.similarity, k.smoothness, k.spill].indexed) {
      shader.setFloat(i + 2, v);
    }
    return ImageFiltered(imageFilter: ui.ImageFilter.shader(shader), child: widget.child);
  }
}

/// Ajusta o fundo verde de um trecho. (null,) = tirar; null = cancelou.
Future<(GreenScreen?,)?> pickGreenScreen(
  BuildContext context, {
  required TimelineClip clip,
  required Widget frame,
  required double aspect,
}) => showModalBottomSheet<(GreenScreen?,)>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _GreenSheet(clip: clip, frame: frame, aspect: aspect),
);

class _GreenSheet extends StatefulWidget {
  const _GreenSheet({required this.clip, required this.frame, required this.aspect});
  final TimelineClip clip;
  final Widget frame;
  final double aspect;

  @override
  State<_GreenSheet> createState() => _GreenSheetState();
}

class _GreenSheetState extends State<_GreenSheet> {
  late GreenScreen _g = widget.clip.green ?? GreenScreen(key: _green.color, similarity: _green.similarity);
  ChromaKeyDetection? _found;
  late bool _measuring = widget.clip.green == null;
  bool _notFound = false;

  @override
  void initState() {
    super.initState();
    if (_measuring) _measure();
  }

  Future<void> _measure() async {
    final c = widget.clip;
    try {
      final used = c.end - c.start;
      final found = await ChromaKey.detect(
        EditorVideo.file(File(c.path)),
        timestamps: [
          for (final f in const [.2, .5, .8]) c.start + used * f,
        ],
      );
      if (!mounted) return;
      _found = found;
      _g = _g.copyWith(key: found.color, similarity: found.similarity);
    } on Object catch (e) {
      debugPrint('cor do fundo: $e');
      _notFound = true;
    }
    if (mounted) setState(() => _measuring = false);
  }

  Future<void> _pickBackdrop(FileKind kind) async {
    final picked = await pickFiles(context, kind);
    if (picked == null || picked.isEmpty || !mounted) return;
    final path = picked.first;
    if (kind == FileKind.image) return setState(() => _g = _g.withBackdrop(path));
    final video = EditorVideo.file(File(path));
    try {
      final meta = await ProVideoEditor.instance.getMetadata(video);
      // Mais curto que isso, um trecho longo viraria milhares de repetições.
      if (meta.duration < const Duration(seconds: 1)) throw const FormatException();
      final stills = await ProVideoEditor.instance.getThumbnails(
        ThumbnailConfigs(
          video: video,
          outputSize: const Size.square(720),
          boxFit: ThumbnailBoxFit.contain,
          timestamps: const [Duration.zero],
          outputFormat: ThumbnailFormat.jpeg,
        ),
      );
      if (mounted) setState(() => _g = _g.withBackdrop(path, length: meta.duration, still: stills.first));
    } on Object {
      if (mounted) showSnack(context, context.l10n.timelineOpenFailed(baseName(path)));
    }
  }

  Widget _chip(String label, bool selected, VoidCallback onTap, {Color? dot, IconData? icon}) => ChoiceChip(
    showCheckmark: false,
    avatar: icon != null
        ? LineIcon(icon, size: 18)
        : dot != null
        ? CircleAvatar(backgroundColor: dot)
        : null,
    label: Text(label),
    selected: selected,
    onSelected: (_) => onTap(),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, text = Theme.of(context).textTheme;
    void key(Color c, double s) => setState(() => _g = _g.copyWith(key: c, similarity: s));
    final found = _found;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.greenTitle, style: text.titleLarge),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .32),
              child: Center(
                child: AspectRatio(
                  aspectRatio: widget.aspect,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        GreenBackdrop(_g),
                        GreenKeyed(green: _g, child: widget.frame),
                        if (_measuring) const Center(child: CircularProgressIndicator()),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_notFound) ...[const SizedBox(height: 8), Text(l.greenNotFound, style: text.bodySmall)],
            const SizedBox(height: 16),
            Text(l.greenColor),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (found != null)
                  _chip(
                    l.greenDetected,
                    _g.key == found.color,
                    () => key(found.color, found.similarity),
                    dot: found.color,
                  ),
                _chip(
                  l.greenGreen,
                  _g.key == _green.color,
                  () => key(_green.color, _green.similarity),
                  dot: _green.color,
                ),
                _chip(l.greenBlue, _g.key == _blue.color, () => key(_blue.color, _blue.similarity), dot: _blue.color),
              ],
            ),
            const SizedBox(height: 12),
            Text(l.greenStrength),
            Slider(
              value: _g.similarity.clamp(.04, .45),
              min: .04,
              max: .45,
              semanticFormatterCallback: (v) => '${(v / .45 * 100).round()}%',
              onChanged: (v) => setState(() => _g = _g.copyWith(similarity: v)),
            ),
            Text(l.greenStrengthHint, style: text.bodySmall),
            const SizedBox(height: 16),
            Text(l.greenBackdrop),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (name, color) in [
                  (l.greenBlack, const Color(0xFF000000)),
                  (l.greenWhite, const Color(0xFFFFFFFF)),
                  (l.greenGray, const Color(0xFF3A3F4B)),
                ])
                  _chip(
                    name,
                    _g.backdrop == null && _g.fill == color,
                    () => setState(() => _g = _g.withFill(color)),
                    dot: color,
                  ),
                _chip(
                  l.greenPhoto,
                  _g.backdrop != null && _g.still == null,
                  () => _pickBackdrop(FileKind.image),
                  icon: Icons.image_rounded,
                ),
                _chip(l.greenVideo, _g.still != null, () => _pickBackdrop(FileKind.video), icon: Icons.movie_rounded),
              ],
            ),
            if (_g.still != null) ...[const SizedBox(height: 8), Text(l.greenVideoHint, style: text.bodySmall)],
            const SizedBox(height: 16),
            Row(
              children: [
                if (widget.clip.green != null) ...[
                  Expanded(
                    child: OutlinedButton(onPressed: () => Navigator.pop(context, (null,)), child: Text(l.greenRemove)),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: FilledButton(
                    onPressed: _measuring ? null : () => Navigator.pop(context, (_g,)),
                    child: Text(l.ok),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
