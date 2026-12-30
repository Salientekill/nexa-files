import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/arrival.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../browser/entry_actions.dart';
import '../browser/entry_more_actions.dart' show copyToFlow;
import '../tools/downloader_page.dart' show downloadDir;
import '../widgets/common.dart';
import '../widgets/line_icon.dart';

/// "há 2 min", "há 3 h"; depois de um dia, a data.
String agoText(AppLocalizations l, DateTime d) {
  final m = DateTime.now().difference(d).inMinutes;
  if (m < 60) return l.homeMinutesAgo(m < 1 ? 1 : m);
  if (m < 60 * 24) return l.homeHoursAgo(m ~/ 60);
  return formatRelativeDate(d);
}

/// "Acabou de chegar": o último arquivo baixado, por um dia, com o que se faz com ele.
class ArrivalCard extends StatefulWidget {
  const ArrivalCard({super.key, @visibleForTesting this.dir});
  final String? dir;

  @override
  State<ArrivalCard> createState() => _ArrivalCardState();
}

class _ArrivalCardState extends State<ArrivalCard> {
  FsEntry? _file;
  late final AppLifecycleListener _life;
  bool? _onScreen;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onResume: _look); // voltou do navegador ou do WhatsApp
    StorageIndexService.instance.addListener(_look);
  }

  /// Voltou para o Início: o arquivo pode ter chegado, saído ou sido apagado em outra tela.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final now = TickerMode.valuesOf(context).enabled;
    if (now && _onScreen != true) _look();
    _onScreen = now;
  }

  @override
  void dispose() {
    _life.dispose();
    StorageIndexService.instance.removeListener(_look);
    super.dispose();
  }

  Future<void> _look() async {
    final found = await latestArrival(widget.dir ?? downloadDir(), hidden: AppState.instance.hiddenPaths);
    if (!mounted || found == _file || (found != null && _file != null && arrivalKey(found) == arrivalKey(_file!))) {
      return;
    }
    setState(() => _file = found);
  }

  @override
  Widget build(BuildContext context) {
    final e = _file, app = AppState.instance;
    if (e == null || app.arrivalSeen == arrivalKey(e)) return const SizedBox.shrink();
    final l = context.l10n, scheme = Theme.of(context).colorScheme, ink = scheme.onSurface;
    Widget action(IconData icon, String label, VoidCallback onTap) => ActionChip(
      avatar: LineIcon(icon, size: 16, color: scheme.primary),
      label: Text(
        label,
        style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600),
      ),
      color: WidgetStatePropertyAll(Color.alphaBlend(scheme.primary.withValues(alpha: .16), scheme.primaryContainer)),
      side: BorderSide.none,
      onPressed: onTap,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l.arrivalTitle,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: scheme.primary),
                    ),
                  ),
                  Transform.translate(
                    offset: const Offset(14, 0),
                    child: IconButton(
                      tooltip: l.arrivalDismiss,
                      icon: LineIcon(Icons.close_rounded, size: 18, color: ink),
                      onPressed: () => setState(() => app.dismissArrival(arrivalKey(e))),
                    ),
                  ),
                ],
              ),
              InkWell(
                onTap: () => openEntry(context, e),
                child: Row(
                  spacing: 12,
                  children: [
                    FileIcon(path: e.path, isDir: false, size: 40),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.w600, color: ink),
                          ),
                          Text(
                            [
                              app.displayName(parentOf(e.path)),
                              formatBytes(e.size),
                              agoText(l, e.modified),
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: ink.withValues(alpha: .8)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  action(Icons.visibility_rounded, l.open, () => openEntry(context, e)),
                  action(Icons.share_rounded, l.arrivalSend, () => shareEntries([e], context: context)),
                  action(
                    Icons.folder_rounded,
                    l.arrivalMove,
                    () => copyToFlow(context, [e.path], move: true, onFinished: _look),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
