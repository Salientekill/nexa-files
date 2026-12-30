import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/old_prints.dart';
import '../../core/storage_index_service.dart';
import '../../core/tags.dart';
import '../../l10n/l10n.dart';
import '../browser/entry_actions.dart' show deleteFlow;
import '../media/media_parts.dart' show MediaButton, MediaTag;
import '../photos/photo_parts.dart' show PhotoTile;
import '../viewers/image_viewer.dart';
import '../widgets/common.dart';
import '../widgets/drag_select.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';

/// Capturas de tela esquecidas, por idade. Nada vem marcado.
class OldPrintsPage extends StatefulWidget {
  const OldPrintsPage({super.key, required this.root});
  final String root;

  @override
  State<OldPrintsPage> createState() => _OldPrintsPageState();
}

class _OldPrintsPageState extends State<OldPrintsPage> {
  List<OldPrint>? _prints;
  String? _error;
  int _age = printAges.first;
  final _marked = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = AppState.instance;
    try {
      final list = await StorageIndexService.instance.query(
        widget.root,
        oldPrintsQuery(widget.root, DateTime.now(), {
          ...app.favoritePhotos,
          ...Tags.instance.items.keys,
        }, app.hiddenPaths),
      );
      if (mounted) setState(() => _prints = list);
    } on Object catch (e) {
      if (mounted) setState(() => _error = describeError(e));
    }
  }

  List<OldPrint> get _shown {
    final limit = DateTime.now().subtract(Duration(days: _age));
    return [
      for (final p in _prints!)
        if (p.day.isBefore(limit)) p,
    ];
  }

  void _pickAge(int age) => setState(() {
    _age = age;
    // Marca que saiu da vista não pode ser apagada sem ninguém ver.
    final seen = {for (final p in _shown) p.item.path};
    _marked.removeWhere((p) => !seen.contains(p));
  });

  Future<void> _delete() async {
    final gone = await deleteFlow(context, _marked.toList());
    if (!mounted || gone.isEmpty) return;
    setState(() {
      _prints = [
        for (final p in _prints!)
          if (!gone.contains(p.item.path)) p,
      ];
      _marked.removeAll(gone);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, prints = _prints, shown = prints == null ? const <OldPrint>[] : _shown;
    final all = shown.isNotEmpty && shown.every((p) => _marked.contains(p.item.path));
    return Scaffold(
      appBar: AppBar(
        title: Text(l.printsTitle),
        actions: [
          if (shown.isNotEmpty)
            IconButton(
              tooltip: all ? l.analysisClearSelection : l.analysisSelectAll,
              icon: LineIcon(all ? Icons.deselect_rounded : Icons.select_all_rounded),
              onPressed: () =>
                  setState(() => all ? _marked.clear() : _marked.addAll([for (final p in shown) p.item.path])),
            ),
        ],
      ),
      body: _error != null
          ? EmptyState(icon: Icons.error_outline_rounded, title: l.analysisFailedTitle, message: _error)
          : prints == null
          ? const Center(child: CircularProgressIndicator())
          : prints.isEmpty
          ? EmptyState(icon: Icons.verified_rounded, title: l.printsNone, message: l.printsNoneHint)
          : SafeArea(child: _results(l, shown)),
    );
  }

  Widget _results(AppLocalizations l, List<OldPrint> shown) {
    final scheme = Theme.of(context).colorScheme;
    final bytes = shown.fold(0, (s, p) => s + p.item.size);
    final marked = shown.where((p) => _marked.contains(p.item.path)).fold(0, (s, p) => s + p.item.size);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            spacing: 8,
            children: [
              for (final (age, name) in [
                (printAges[0], l.prints30),
                (printAges[1], l.prints6m),
                (printAges[2], l.prints1y),
              ])
                ChoiceChip(
                  label: Text(name),
                  selected: age == _age,
                  showCheckmark: false,
                  onSelected: (_) => _pickAge(age),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
          child: Text(
            '${l.printsCount(shown.length)} · ${formatBytes(bytes)}',
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
        ),
        Expanded(
          child: DragSelect<String>(
            selected: _marked,
            keyAt: (i) => i < shown.length ? shown[i].item.path : null,
            onChanged: (next) => setState(
              () => _marked
                ..clear()
                ..addAll(next),
            ),
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 150,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: .56,
              ),
              itemCount: shown.length,
              itemBuilder: (context, i) =>
                  DragSelectItem(index: i, builder: (context, hold) => _tile(shown, i, hold, scheme)),
            ),
          ),
        ),
        MediaButton(
          icon: Icons.delete_outline_rounded,
          label: _marked.isEmpty ? l.delete : l.badDelete(_marked.length, formatBytes(marked)),
          onTap: _marked.isEmpty ? null : _delete,
        ),
      ],
    );
  }

  Widget _tile(List<OldPrint> shown, int i, VoidCallback hold, ColorScheme scheme) {
    final p = shown[i], path = p.item.path, on = _marked.contains(path);
    final locale = Localizations.localeOf(context).toString();
    final date = p.day.year == DateTime.now().year
        ? DateFormat.Md(locale).format(p.day)
        : DateFormat.yMd(locale)
              .format(p.day)
              .replaceFirst('${p.day.year}', '${p.day.year}'.substring(2)); // cabe ao lado do olho
    return Semantics(
      selected: on,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PhotoTile(
            path: path,
            radius: 12,
            onTap: () => setState(() => _marked.remove(path) || _marked.add(path)),
            onLongPress: hold,
          ),
          if (on)
            IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: scheme.primary, width: 2),
                ),
                alignment: Alignment.topRight,
                padding: const EdgeInsets.all(6),
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(8)),
                  child: LineIcon(Icons.check_rounded, size: 16, color: scheme.onPrimary),
                ),
              ),
            ),
          Positioned(left: 7, bottom: 7, child: IgnorePointer(child: MediaTag(date))),
          Positioned(
            right: 0,
            bottom: 0,
            child: IconButton(
              tooltip: context.l10n.photoSee,
              style: IconButton.styleFrom(
                backgroundColor: Colors.black45,
                minimumSize: const Size.square(32),
                padding: EdgeInsets.zero,
              ),
              icon: const LineIcon(Icons.visibility_rounded, size: 18, color: Colors.white),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ImageViewer(paths: [for (final x in shown) x.item.path], initial: path),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
