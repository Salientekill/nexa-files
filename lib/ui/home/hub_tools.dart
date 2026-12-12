import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../analysis/cleaner_page.dart';
import '../analysis/items_page.dart';
import '../analysis/treemap_page.dart';
import '../apps/apps_page.dart';
import '../network/ftp_server_page.dart';
import '../network/wifi_share_page.dart';
import '../settings_page.dart';
import '../shell.dart';
import '../tools/downloader_page.dart';
import '../trash_page.dart';
import '../vault/vault_page.dart';
import '../viewers/text_editor.dart';
import '../viewers/video_page.dart';
import '../widgets/common.dart';

class HubTool {
  const HubTool(this.icon, this.label, this.color, this.open, {this.featured = true});
  final IconData icon;
  final String label;
  final Color color;
  final void Function(BuildContext context) open;
  final bool featured; // aparece na grade do início (as demais só em "Todas as ferramentas")
}

String primaryRoot() {
  final app = AppState.instance;
  return app.volumes.isNotEmpty ? app.volumes.first.path : app.home;
}

void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

/// Nova nota em Documentos, aberta direto no editor (como o "Editor de texto" do ES).
Future<void> _newNote(BuildContext context) async {
  final dir = joinPath(primaryRoot(), Platform.isWindows ? 'Documents' : 'Documents');
  final now = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  try {
    await Directory(dir).create(recursive: true);
    final path = await uniquePath(
      dir,
      'Nota ${now.year}-${two(now.month)}-${two(now.day)} ${two(now.hour)}h${two(now.minute)}.txt',
    );
    await File(path).create();
    if (context.mounted) _push(context, TextEditor(path: path));
  } on FileSystemException catch (e) {
    if (context.mounted) showSnack(context, 'Não foi possível criar a nota: ${e.message}');
  }
}

List<HubTool> hubTools() => [
  HubTool(
    Icons.cleaning_services_rounded,
    'Limpeza',
    const Color(0xFFB07A52),
    (c) => _push(c, CleanerPage(root: primaryRoot())),
  ),
  HubTool(Icons.cloud_rounded, 'Nuvem', const Color(0xFF1BAF7A), (_) => Nav.instance.value = Nav.network),
  HubTool(
    Icons.folder_zip_rounded,
    'ZIP',
    const Color(0xFF2A78D6),
    (c) => _push(c, ItemsPage.kind(primaryRoot(), FileKind.archive)),
  ),
  HubTool(
    Icons.send_to_mobile_rounded,
    'Enviar',
    const Color(0xFF34A853),
    (c) => _push(c, WifiSharePage(root: primaryRoot())),
  ),
  HubTool(Icons.edit_note_rounded, 'Editor', const Color(0xFF3D8BFD), _newNote),
  HubTool(Icons.delete_outline_rounded, 'Lixeira', const Color(0xFF7A7FB0), (c) => _push(c, const TrashPage())),
  HubTool(Icons.download_rounded, 'Downloader', const Color(0xFF5B6BE8), (c) => _push(c, const DownloaderPage())),
  HubTool(
    Icons.computer_rounded,
    'Ver no PC',
    const Color(0xFF26A69A),
    (c) => _push(c, FtpServerPage(root: primaryRoot())),
  ),
  HubTool(Icons.lock_rounded, 'Cofre', const Color(0xFF8E6CEF), (c) => _push(c, const VaultPage())),
  HubTool(
    Icons.dashboard_rounded,
    'Mapa',
    const Color(0xFFE87BA4),
    (c) => _push(c, TreemapPage(root: primaryRoot())),
    featured: false,
  ),
  if (Platform.isAndroid)
    HubTool(Icons.live_tv_rounded, 'Stream', const Color(0xFFE0533D), openStreamFlow, featured: false),
  if (Platform.isAndroid)
    HubTool(Icons.apps_rounded, 'Apps', const Color(0xFF00A86B), (c) => _push(c, const AppsPage()), featured: false),
  HubTool(
    Icons.file_copy_rounded,
    'Duplicados',
    const Color(0xFFEB6834),
    (c) => _push(c, ItemsPage.duplicates(primaryRoot())),
    featured: false,
  ),
  HubTool(
    Icons.sd_card_alert_rounded,
    'Arquivos grandes',
    const Color(0xFFD55181),
    (c) => _push(c, ItemsPage.large(primaryRoot())),
    featured: false,
  ),
  HubTool(
    Icons.history_rounded,
    'Recentes',
    const Color(0xFF6250D6),
    (c) => _push(c, ItemsPage.recent(primaryRoot())),
    featured: false,
  ),
  HubTool(
    Icons.settings_rounded,
    'Configurações',
    const Color(0xFF7A8699),
    (c) => _push(c, const SettingsPage()),
    featured: false,
  ),
];

class ToolTile extends StatelessWidget {
  const ToolTile(this.tool, {super.key});
  final HubTool tool;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: () => tool.open(context),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color.lerp(tool.color, Colors.white, .18)!, tool.color],
              ),
            ),
            child: Icon(tool.icon, color: Colors.white, size: 26),
          ),
          const SizedBox(height: 8),
          Text(
            tool.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    ),
  );
}

class AllToolsPage extends StatelessWidget {
  const AllToolsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Todas as ferramentas')),
    body: GridView.count(
      padding: const EdgeInsets.all(16),
      crossAxisCount: MediaQuery.sizeOf(context).width > 600 ? 6 : 4,
      childAspectRatio: .9,
      children: [for (final t in hubTools()) ToolTile(t)],
    ),
  );
}
