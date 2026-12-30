import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/bad_photos.dart';
import '../../core/format.dart';
import '../../core/jobs.dart';
import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../browser/entry_actions.dart' show deleteFlow;
import '../media/media_parts.dart' show MediaButton;
import '../viewers/image_viewer.dart';
import '../widgets/common.dart';
import '../widgets/drag_select.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';
import 'photo_parts.dart';

/// Fotos que parecem tremidas, escuras ou com o dedo na lente. Nada vem marcado.
class BadPhotosPage extends StatefulWidget {
  const BadPhotosPage({super.key, required this.root});
  final String root;

  @override
  State<BadPhotosPage> createState() => _BadPhotosPageState();
}

class _BadPhotosPageState extends State<BadPhotosPage> {
  late final Job<List<BadFound>> _job;
  List<BadFound>? _found;
  String? _error;
  int _done = 0, _total = 0;
  var _kind = BadPhoto.shaky;
  final _marked = <String>{};

  @override
  void initState() {
    super.initState();
    final service = StorageIndexService.instance;
    var last = DateTime(0);
    _job = badPhotosJob(
      service.query(widget.root, cameraPhotosQuery(widget.root, AppState.instance.hiddenPaths)),
      memoDir: service.storeDir,
      onProgress: (done, total) {
        final now = DateTime.now();
        if (!mounted || done < total && now.difference(last).inMilliseconds < 150) return;
        last = now;
        setState(() {
          _done = done;
          _total = total;
        });
      },
    );
    _job.result.then(
      (found) {
        if (!mounted) return;
        setState(() {
          _found = found;
          // Abre no primeiro grupo que tem algo.
          _kind = BadPhoto.values.firstWhere((k) => found.any((f) => f.problem == k), orElse: () => BadPhoto.shaky);
        });
      },
      onError: (Object e) {
        if (mounted && e is! JobCancelled) setState(() => _error = describeError(e));
      },
    );
  }

  @override
  void dispose() {
    _job.cancel();
    super.dispose();
  }

  List<BadFound> _of(BadPhoto k) => [
    for (final f in _found!)
      if (f.problem == k) f,
  ];

  Future<void> _delete() async {
    final gone = await deleteFlow(context, _marked.toList());
    if (!mounted || gone.isEmpty) return;
    setState(() {
      _found!.removeWhere((f) => gone.contains(f.item.path));
      _marked.removeAll(gone);
    });
  }

  void _toggle(String path) => setState(() => _marked.remove(path) || _marked.add(path));

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, found = _found;
    return Scaffold(
      appBar: AppBar(title: Text(l.badTitle)),
      body: _error != null
          ? EmptyState(icon: Icons.error_outline_rounded, title: l.analysisFailedTitle, message: _error)
          : found == null
          ? EmptyState(
              icon: Icons.blur_on_rounded,
              title: l.badLooking,
              message: _total == 0 ? null : l.badProgress(formatCount(_done), formatCount(_total)),
              action: SizedBox(width: 200, child: LinearProgressIndicator(value: _total == 0 ? null : _done / _total)),
            )
          : found.isEmpty
          ? EmptyState(icon: Icons.verified_rounded, title: l.badNone, message: l.badNoneHint)
          : SafeArea(child: _results(l)),
    );
  }

  Widget _results(AppLocalizations l) {
    final scheme = Theme.of(context).colorScheme, shown = _of(_kind);
    final bytes = _found!.where((f) => _marked.contains(f.item.path)).fold(0, (s, f) => s + f.item.size);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            spacing: 8,
            children: [
              for (final (k, name) in [
                (BadPhoto.shaky, l.badShaky),
                (BadPhoto.dark, l.badDark),
                (BadPhoto.finger, l.badFinger),
              ])
                ChoiceChip(
                  label: Text('$name ${formatCount(_of(k).length)}'),
                  selected: k == _kind,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _kind = k),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
          child: Text(l.badHint, style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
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
                childAspectRatio: .74,
              ),
              itemCount: shown.length,
              itemBuilder: (context, i) =>
                  DragSelectItem(index: i, builder: (context, hold) => _tile(shown, i, hold, scheme)),
            ),
          ),
        ),
        MediaButton(
          icon: Icons.delete_outline_rounded,
          label: _marked.isEmpty ? l.delete : l.badDelete(_marked.length, formatBytes(bytes)),
          onTap: _marked.isEmpty ? null : _delete,
        ),
      ],
    );
  }

  Widget _tile(List<BadFound> shown, int i, VoidCallback hold, ColorScheme scheme) {
    final path = shown[i].item.path, on = _marked.contains(path);
    return Semantics(
      selected: on,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PhotoTile(path: path, radius: 8, onTap: () => _toggle(path), onLongPress: hold),
          if (on)
            IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: scheme.primary, width: 2),
                ),
                alignment: Alignment.topRight,
                padding: const EdgeInsets.all(5),
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(8)),
                  child: LineIcon(Icons.check_rounded, size: 16, color: scheme.onPrimary),
                ),
              ),
            ),
          // Ver grande antes de decidir.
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
              iconSize: 18,
              icon: const LineIcon(Icons.visibility_rounded, size: 18, color: Colors.white),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ImageViewer(paths: [for (final f in shown) f.item.path], initial: path),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
