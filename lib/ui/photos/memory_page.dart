import 'dart:io' show Platform;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/analysis.dart';
import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../../core/memories.dart';
import '../../core/photo_android.dart';
import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../browser/entry_actions.dart' show shareEntries, shareFileLimit;
import '../media/media_parts.dart' show MediaButton;
import '../viewers/image_viewer.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';
import 'collage_page.dart';
import 'photo_parts.dart';

Future<List<Memory>> loadMemories(String root) =>
    StorageIndexService.instance.query(root, memoriesQuery(root, DateTime.now(), AppState.instance.hiddenPaths));

/// As fotos deste dia em outros anos.
class MemoryPage extends StatefulWidget {
  const MemoryPage({super.key, required this.root});
  final String root;

  @override
  State<MemoryPage> createState() => _MemoryPageState();
}

class _MemoryPageState extends State<MemoryPage> {
  late final Future<List<Memory>> _memories = loadMemories(widget.root);

  Future<void> _toggleNotice() async {
    final app = AppState.instance, on = !app.settings.memoryNotice, l = context.l10n;
    if (on && !await Permission.notification.request().isGranted) {
      if (mounted) showSnack(context, l.memoryNeedsNotice);
      return;
    }
    app.updateSettings(app.settings.copyWith(memoryNotice: on));
    await PhotoWidget.dayNotice(on: on);
    if (mounted) showSnack(context, on ? l.memoryNoticeOn : l.memoryNoticeOff);
  }

  /// Manda as fotos ou uma montagem com elas.
  Future<void> _share(List<Memory> memories) async {
    final all = [for (final m in memories) ...m.photos], l = context.l10n;
    final collage = [
      for (final p in all)
        if (collageExts.contains(extensionOf(p.path))) p.path,
    ];
    if (all.length == 1) return _send(all);
    final choice = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (collage.length > 1)
              ListTile(
                leading: const LineIcon(Icons.auto_awesome_mosaic_rounded),
                title: Text(l.memoryAsCollage),
                subtitle: collage.length > 9 ? Text(l.memoryCollageSome(9)) : null,
                onTap: () => Navigator.pop(ctx, true),
              ),
            ListTile(
              leading: const LineIcon(Icons.photo_rounded),
              title: Text(l.memoryAsPhotos(all.length)),
              onTap: () => Navigator.pop(ctx, false),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (!choice) return _send(all);
    // Uma de cada ano por vez, para a montagem passear pelos anos.
    final picked = <String>[];
    for (var i = 0; picked.length < 9 && i < all.length; i++) {
      for (final m in memories) {
        if (i >= m.photos.length || picked.length >= 9) continue;
        final path = m.photos[i].path;
        if (collage.contains(path)) picked.add(path);
      }
    }
    await openCollage(context, picked);
  }

  Future<void> _send(List<AnalysisItem> photos) => shareEntries([
    for (final p in photos.take(shareFileLimit))
      FsEntry(path: p.path, isDir: false, size: p.size, modified: p.modified ?? DateTime.now()),
  ], context: context);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme;
    return FutureBuilder(
      future: _memories,
      builder: (context, snap) {
        final list = snap.data ?? const <Memory>[];
        return Scaffold(
          appBar: AppBar(
            title: Text(l.memoryTitle),
            actions: [
              if (Platform.isAndroid)
                PopupMenuButton<void>(
                  itemBuilder: (_) => [
                    CheckedPopupMenuItem(
                      checked: AppState.instance.settings.memoryNotice,
                      onTap: _toggleNotice,
                      child: Text(l.memoryNotice),
                    ),
                    PopupMenuItem(onTap: PhotoWidget.pin, child: Text(l.memoryWidget)),
                  ],
                ),
            ],
          ),
          body: !snap.hasData && !snap.hasError
              ? const Center(child: CircularProgressIndicator())
              : list.isEmpty
              ? EmptyState(icon: Icons.photo_rounded, title: l.memoryNone, message: l.memoryNoneHint)
              : SafeArea(
                  child: Column(
                    children: [
                      Expanded(
                        child: CustomScrollView(
                          slivers: [
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
                              sliver: SliverToBoxAdapter(
                                child: Text(
                                  DateFormat.MMMMd(Localizations.localeOf(context).toString()).format(DateTime.now()),
                                  style: TextStyle(color: scheme.onSurfaceVariant),
                                ),
                              ),
                            ),
                            for (final m in list) ...[
                              SliverPadding(
                                padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                                sliver: SliverToBoxAdapter(
                                  child: Text(
                                    '${l.memoryYearsAgo(m.years)} · ${m.year}',
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                              SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 16), sliver: _grid(m)),
                            ],
                            const SliverToBoxAdapter(child: SizedBox(height: 16)),
                          ],
                        ),
                      ),
                      MediaButton(icon: Icons.share_rounded, label: l.memoryShare, onTap: () => _share(list)),
                    ],
                  ),
                ),
        );
      },
    );
  }

  Widget _grid(Memory m) => SliverLayoutBuilder(
    builder: (context, box) {
      final normal = (box.crossAxisExtent / 150).ceil().clamp(3, 8);
      return SliverGrid.builder(
        // Uma ou duas fotos ocupam a linha toda.
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: m.photos.length < 3 ? m.photos.length : normal,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          mainAxisExtent: 132,
        ),
        itemCount: m.photos.length,
        itemBuilder: (context, i) => PhotoTile(
          path: m.photos[i].path,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ImageViewer(paths: [for (final p in m.photos) p.path], initial: m.photos[i].path),
            ),
          ),
        ),
      );
    },
  );
}

/// Convite para as lembranças, no alto de Fotos. Só aparece quando há alguma.
class MemoryCard extends StatefulWidget {
  const MemoryCard({super.key, required this.root});
  final String root;

  @override
  State<MemoryCard> createState() => _MemoryCardState();
}

class _MemoryCardState extends State<MemoryCard> {
  final _index = StorageIndexService.instance;
  late IndexInfo? _seen = _index.indexFor(widget.root);
  late Future<List<Memory>> _memories = loadMemories(widget.root);

  @override
  void initState() {
    super.initState();
    _index.addListener(_onIndex);
  }

  @override
  void dispose() {
    _index.removeListener(_onIndex);
    super.dispose();
  }

  /// Chegou ou saiu alguma foto. O cartão de antes fica até o novo ficar pronto.
  void _onIndex() {
    final now = _index.indexFor(widget.root);
    if (now == null || identical(now, _seen)) return;
    _seen = now;
    setState(() {
      _memories = loadMemories(widget.root);
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _memories,
    builder: (context, snap) {
      final list = snap.data ?? const <Memory>[];
      if (list.isEmpty) return const SizedBox.shrink();
      final l = context.l10n, scheme = Theme.of(context).colorScheme;
      final photos = list.fold(0, (n, m) => n + m.photos.length);
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Material(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () =>
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => MemoryPage(root: widget.root))),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                spacing: 14,
                children: [
                  FileIcon(path: list.first.photos.first.path, isDir: false, size: 56),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.memoryTitle, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        Text(
                          '${l.memoryYearsAgo(list.first.years)} · ${l.nPhotos(photos)}',
                          style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  LineIcon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
