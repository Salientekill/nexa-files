import 'package:material_ui/material_ui.dart';

import '../../core/tags.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';

Color tagColor(int rgb) => Color(0xFF000000 | rgb);

class TagDot extends StatelessWidget {
  const TagDot(this.color, {super.key, this.size = 10});
  final int color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: tagColor(color), shape: BoxShape.circle),
  );
}

/// As bolinhas das etiquetas de [path], ao lado do nome. Atualiza sozinha; sem etiqueta não ocupa espaço.
class TagDots extends StatelessWidget {
  const TagDots(this.path, {super.key, this.padding = const EdgeInsets.only(left: 6)});
  final String path;
  final EdgeInsets padding;

  static const _max = 4; // mais do que isto tomaria o lugar do nome

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Tags.instance,
    builder: (context, _) {
      final tags = Tags.instance.of(path);
      if (tags.isEmpty) return const SizedBox.shrink();
      return Semantics(
        label: context.l10n.tagsNames(tags.map((t) => t.name).join(', ')),
        child: Padding(
          padding: padding,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [for (final t in tags.take(_max)) TagDot(t.color)],
          ),
        ),
      );
    },
  );
}

final _pill = FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), shape: const StadiumBorder());

Widget _title(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
  child: Semantics(
    header: true,
    child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
  ),
);

/// "Etiquetas de N itens": marca e desmarca etiquetas em [paths]. Devolve true se a pessoa tocou em "Pronto".
Future<bool> showTagSheet(BuildContext context, List<String> paths) async =>
    await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (_) => _TagSheet(paths)) ??
    false;

class _TagSheet extends StatefulWidget {
  const _TagSheet(this.paths);
  final List<String> paths;

  @override
  State<_TagSheet> createState() => _TagSheetState();
}

class _TagSheetState extends State<_TagSheet> {
  final _changes = <int, bool>{}; // só o que foi tocado: o resto fica como está em cada item
  bool _saving = false;

  /// true = todos têm; null = só alguns; false = nenhum.
  bool? _state(int id) {
    if (_changes[id] case final chosen?) return chosen;
    final items = Tags.instance.items;
    final with_ = widget.paths.where((p) => items[p]?.tags.contains(id) ?? false).length;
    return with_ == 0 ? false : (with_ == widget.paths.length ? true : null);
  }

  void _toggle(int id) => setState(() => _changes[id] = _state(id) != true);

  Future<void> _new() async {
    final tag = await showTagEditor(context);
    if (tag != null && mounted) setState(() => _changes[tag.id] = true); // criou para usar aqui
  }

  Future<void> _done() async {
    setState(() => _saving = true);
    await Tags.instance.apply(widget.paths, _changes);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _title(context, l.tagsOfItems(widget.paths.length)),
            Flexible(
              child: ListenableBuilder(
                listenable: Tags.instance,
                builder: (context, _) => ListView(
                  shrinkWrap: true,
                  children: [
                    for (final t in Tags.instance.all)
                      CheckboxListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                        secondary: TagDot(t.color, size: 26),
                        title: Text(
                          t.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                        ),
                        subtitle: Text(l.nItems(Tags.instance.count(t.id)), style: const TextStyle(fontSize: 12.5)),
                        visualDensity: VisualDensity.compact,
                        tristate: true,
                        // O traço mais apagado que o visto: "só alguns" não é "todos".
                        fillColor: _state(t.id) == null
                            ? WidgetStatePropertyAll(scheme.primary.withValues(alpha: .4))
                            : null,
                        checkColor: _state(t.id) == null ? scheme.onSurface : null,
                        value: _state(t.id),
                        onChanged: (_) => _toggle(t.id),
                      ),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                      visualDensity: VisualDensity.compact,
                      leading: SizedBox(
                        width: 26,
                        child: Center(child: LineIcon(Icons.add_rounded, color: scheme.primary)),
                      ),
                      title: Text(
                        l.tagNew,
                        style: TextStyle(fontSize: 15, color: scheme.primary, fontWeight: FontWeight.w600),
                      ),
                      onTap: _new,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: FilledButton.icon(
                style: _pill,
                onPressed: _saving ? null : _done,
                icon: const LineIcon(Icons.check_rounded, size: 20),
                label: Text(l.tagsDone),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Nova etiqueta" ou, com [tag], "Editar etiqueta". Devolve a etiqueta salva, ou null.
Future<Tag?> showTagEditor(BuildContext context, {Tag? tag}) =>
    showModalBottomSheet<Tag>(context: context, isScrollControlled: true, builder: (_) => _TagEditor(tag));

class _TagEditor extends StatefulWidget {
  const _TagEditor(this.tag);
  final Tag? tag;

  @override
  State<_TagEditor> createState() => _TagEditorState();
}

class _TagEditorState extends State<_TagEditor> {
  late final _name = TextEditingController(text: widget.tag?.name);
  late int _color = widget.tag?.color ?? _freeColor();
  String? _error;

  /// A primeira cor que nenhuma etiqueta usa ainda.
  static int _freeColor() {
    final used = {for (final t in Tags.instance.all) t.color};
    return tagColors.firstWhere((c) => !used.contains(c), orElse: () => tagColors.first);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final tags = Tags.instance, old = widget.tag;
    final problem = tags.problem(_name.text, except: old?.id);
    if (problem != null) return setState(() => _error = problem);
    if (old == null) return Navigator.pop(context, tags.create(_name.text, _color));
    tags.edit(old.id, _name.text, _color);
    Navigator.pop(context, tags.byId(old.id));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme;
    final names = [
      l.tagColorRed,
      l.tagColorOrange,
      l.tagColorYellow,
      l.tagColorGreen,
      l.tagColorTeal,
      l.tagColorBlue,
      l.tagColorPurple,
      l.tagColorGray,
    ];
    Widget swatch(int i) {
      final color = tagColors[i], on = color == _color;
      return Expanded(
        child: Center(
          child: Semantics(
            button: true,
            selected: on,
            label: names[i],
            child: InkResponse(
              radius: 32,
              onTap: () => setState(() => _color = color),
              child: Container(
                width: 56,
                height: 56,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: on ? scheme.primary : Colors.transparent, width: 3),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(color: tagColor(color), shape: BoxShape.circle),
                  child: on ? const Center(child: LineIcon(Icons.check_rounded, color: Colors.white)) : null,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom), // o teclado não cobre os botões
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _title(context, widget.tag == null ? l.tagNew : l.tagEdit),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  controller: _name,
                  autofocus: widget.tag == null,
                  maxLength: tagNameMax,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: l.tagName,
                    errorText: _error,
                    counterText: '',
                    fillColor: scheme.surface,
                    // Sem contorno o rótulo fica dentro do campo, como no desenho.
                    border: UnderlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    suffixIcon: Padding(padding: const EdgeInsets.all(18), child: TagDot(_color, size: 12)),
                    suffixIconConstraints: const BoxConstraints(),
                  ),
                  onChanged: (_) => _error == null ? null : setState(() => _error = null),
                  onSubmitted: (_) => _save(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                child: Text(l.tagColor, style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
              ),
              for (final row in const [0, 4])
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  child: Row(children: [for (var i = row; i < row + 4; i++) swatch(i)]),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                child: Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          shape: const StadiumBorder(),
                          foregroundColor: scheme.onSurface,
                          side: BorderSide(color: scheme.outlineVariant),
                        ),
                        onPressed: () => Navigator.pop(context),
                        child: Text(l.cancel),
                      ),
                    ),
                    Expanded(
                      child: FilledButton(style: _pill, onPressed: _save, child: Text(l.save)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Exclui [tag] (os arquivos ficam), com "Desfazer". Só pergunta se ela marca alguma coisa.
Future<bool> deleteTagFlow(BuildContext context, Tag tag) async {
  final l = context.l10n, count = Tags.instance.pathsOf(tag.id).length;
  if (count > 0) {
    final ok = await confirm(
      context,
      l.tagDeleteTitle(tag.name),
      l.tagDeleteMessage(count),
      ok: l.delete,
      destructive: true,
    );
    if (!ok || !context.mounted) return false;
  }
  final undo = Tags.instance.remove(tag.id);
  showSnack(context, l.tagDeleted(tag.name), action: (l.tagUndo, undo));
  return true;
}
