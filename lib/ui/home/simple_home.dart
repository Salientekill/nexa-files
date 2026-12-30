import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/format.dart';
import '../../core/insights_service.dart';
import '../../core/storage_index.dart';
import '../../core/storage_index_service.dart';
import '../../core/whatsapp.dart';
import '../../l10n/l10n.dart';
import '../analysis/analysis_page.dart';
import '../analysis/items_page.dart';
import '../settings_page.dart';
import '../widgets/common.dart';
import '../widgets/line_icon.dart';
import 'hub_tools.dart' show primaryRoot;

typedef _Counts = ({int photos, int videos, int documents, int whatsApp});

// Nível superior: a closure vai para o isolate do índice.
_Counts Function(StorageIndex) _counts(String root, bool skipNomedia, bool noStickers) =>
    (i) => (
      photos: i.filesOfKind(root, FileKind.image, skipNomedia: skipNomedia, skipStickers: noStickers).length,
      videos: i.filesOfKind(root, FileKind.video, skipNomedia: skipNomedia).length,
      documents: i.filesOfKind(root, FileKind.document).length,
      whatsApp: waReceived(i, root).length,
    );

/// O início do modo simples: poucos botões, grandes, com o que se usa todo dia.
class SimpleHome extends StatefulWidget {
  const SimpleHome({super.key});

  @override
  State<SimpleHome> createState() => _SimpleHomeState();
}

class _SimpleHomeState extends State<SimpleHome> {
  final _index = StorageIndexService.instance;
  _Counts? _counted;
  IndexInfo? _seen;
  String? _asked;

  @override
  void initState() {
    super.initState();
    _index.addListener(_changed);
    AppState.instance.addListener(_volumes);
    _volumes();
  }

  @override
  void dispose() {
    _index.removeListener(_changed);
    AppState.instance.removeListener(_volumes);
    super.dispose();
  }

  /// O armazenamento só é conhecido depois da permissão.
  void _volumes() {
    final root = primaryRoot();
    if (root == _asked) return;
    _asked = root;
    _index.ensureLoaded(root).then((_) => _changed(), onError: (Object e) => debugPrint('Modo simples: $e'));
  }

  Future<void> _changed() async {
    final root = primaryRoot(), now = _index.indexFor(root);
    if (!mounted || now == null || identical(now, _seen)) return;
    _seen = now;
    final s = AppState.instance.settings;
    try {
      final all = await _index.query(root, _counts(root, s.respectNomedia, s.hideStickers));
      if (mounted) setState(() => _counted = all);
    } on Object catch (e) {
      debugPrint('Modo simples: $e'); // os botões funcionam sem os números
    }
  }

  void _open(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Future<void> _more() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const LineIcon(Icons.grid_view_rounded),
            title: Text(ctx.l10n.simpleLeave),
            subtitle: Text(ctx.l10n.simpleLeaveHint),
            onTap: () {
              Navigator.pop(ctx);
              final app = AppState.instance;
              app.updateSettings(app.settings.copyWith(simple: false));
            },
          ),
          ListTile(
            leading: const LineIcon(Icons.settings_rounded),
            title: Text(ctx.l10n.settings),
            onTap: () {
              Navigator.pop(ctx);
              _open(const SettingsPage());
            },
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, root = primaryRoot(), n = _counted;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final cards = [
      _BigButton(
        icon: Icons.photo_rounded,
        color: FileKind.image.accent,
        title: l.homeLibPhotos,
        text: n == null ? null : l.simplePhotos(n.photos, formatCount(n.photos)),
        onTap: () => _open(ItemsPage.kind(root, FileKind.image)),
      ),
      _BigButton(
        icon: Icons.videocam_rounded,
        color: FileKind.video.accent,
        title: l.homeLibVideos,
        text: n == null ? null : l.simpleVideos(n.videos, formatCount(n.videos)),
        onTap: () => _open(ItemsPage.kind(root, FileKind.video)),
      ),
      _BigButton(
        icon: Icons.description_rounded,
        color: FileKind.document.accent,
        title: l.homeLibDocuments,
        text: n == null ? null : l.simpleFiles(n.documents, formatCount(n.documents)),
        onTap: () => _open(ItemsPage.kind(root, FileKind.document)),
      ),
      if (Platform.isAndroid && (n == null || n.whatsApp > 0))
        _BigButton(
          icon: Icons.chat_rounded,
          color: const Color(0xFF22C55E),
          title: 'WhatsApp',
          text: l.simpleWhatsApp,
          onTap: () => _open(ItemsPage.whatsAppReceived(root)),
        ),
      ListenableBuilder(
        listenable: Listenable.merge([_index, InsightsService.instance]),
        builder: (context, _) {
          final insights = InsightsService.instance, idx = _index.indexFor(root);
          if (idx != null && TickerMode.valuesOf(context).enabled) insights.update(root, idx);
          final free = idx != null && insights.ready ? insights.freeable : 0;
          return _BigButton(
            icon: Icons.cleaning_services_rounded,
            color: const Color(0xFFF97316),
            title: l.simpleClean,
            text: free > 0 ? l.simpleCanFree(formatBytes(free)) : l.simpleCleanHint,
            onTap: () => _open(AnalysisPage(root: root)),
          );
        },
      ),
    ];
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Nexa Files', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  ),
                  IconButton(
                    tooltip: l.settings,
                    icon: const LineIcon(Icons.settings_rounded, size: 26),
                    onPressed: _more,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (wide)
                for (var i = 0; i < cards.length; i += 2)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(
                      spacing: 14,
                      children: [
                        Expanded(child: cards[i]),
                        Expanded(child: i + 1 < cards.length ? cards[i + 1] : const SizedBox.shrink()),
                      ],
                    ),
                  )
              else
                for (final c in cards) Padding(padding: const EdgeInsets.only(bottom: 14), child: c),
            ],
          ),
        ),
      ),
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({required this.icon, required this.color, required this.title, this.text, required this.onTap});
  final IconData icon;
  final Color color;
  final String title;
  final String? text; // null: ainda contando
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 104),
        padding: const EdgeInsets.all(20),
        child: Row(
          spacing: 18,
          children: [
            IconBadge(icon, color, size: 64),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  Text(
                    text ?? '…',
                    style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant),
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
