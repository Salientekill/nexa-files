import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../../core/heic.dart';
import '../../core/shrink.dart' show shrinkableExts;
import '../../core/song_tags.dart' show taggableExts;
import '../../core/video_turn.dart' show turnableExts;
import '../analysis/cleaner_page.dart';
import '../analysis/items_page.dart';
import '../analysis/analysis_page.dart';
import '../analysis/folder_sizes_page.dart';
import '../apps/apps_page.dart';
import '../browser/entry_actions.dart' show shrinkFlow;
import '../browser/windows_page.dart';
import '../clean/old_prints_page.dart';
import '../clean/organize_page.dart';
import '../editors/image_editor_page.dart';
import '../editors/photo_ai_page.dart';
import '../editors/timeline/timeline_page.dart';
import '../editors/video_editor_page.dart';
import '../media/ringtone_page.dart';
import '../media/shrink_video_page.dart';
import '../media/song_tags_page.dart';
import '../media/sound_page.dart';
import '../media/split_video_page.dart';
import '../media/turn_video_page.dart';
import '../network/auto_backup_page.dart';
import '../network/cast_page.dart';
import '../network/ftp_server_page.dart';
import '../network/lan_scan_page.dart';
import '../network/nearby_page.dart';
import '../network/wifi_share_page.dart';
import '../photos/bad_photos_page.dart';
import '../print/print_page.dart';
import '../recorder/recorder_page.dart';
import '../photos/collage_page.dart';
import '../photos/heic_page.dart';
import '../photos/hide_faces_page.dart';
import '../photos/id_photo_page.dart';
import '../photos/memory_page.dart';
import '../photos/photo_map_page.dart';
import '../photos/qr_page.dart';
import '../scan/scan_flow.dart';
import '../settings_page.dart';
import '../shell.dart';
import '../tools/downloader_page.dart';
import '../tools/pdf_flows.dart';
import '../tools/video_gif_flow.dart';
import '../trash_page.dart';
import '../vault/vault_page.dart';
import '../viewers/pdf_viewer_page.dart';
import '../viewers/text_editor.dart';
import '../viewers/video_page.dart';
import '../speech/speech_page.dart';
import '../whatsapp/status_page.dart';
import '../whatsapp/sticker_page.dart';
import '../whatsapp/whatsapp_clean_page.dart';
import '../widgets/common.dart';
import '../widgets/file_picker_page.dart';
import '../../l10n/l10n.dart';
import '../widgets/line_icon.dart';

/// Seções da Caixa de ferramentas (como no ES).
enum ToolCategory {
  files,
  clean,
  network,
  transfer,
  media,
  docs,
  system;

  String label(AppLocalizations l) => switch (this) {
    files => l.homeCategoryFiles,
    clean => l.homeCategoryClean,
    network => l.homeCategoryNetwork,
    transfer => l.homeCategoryTransfer,
    media => l.homeCategoryMedia,
    docs => l.homeCategoryDocs,
    system => l.homeCategorySystem,
  };
}

class HubTool {
  const HubTool(this.id, this.icon, this.label, this.color, this.category, this.open);
  final String id; // fixo: é o que fica salvo em "Minhas ferramentas"
  final IconData icon;
  final String label;
  final Color color;
  final ToolCategory category;
  final void Function(BuildContext context) open;
}

/// Ferramentas que aparecem no início até a pessoa editar.
/// No celular, o status do WhatsApp entra no lugar do ZIP (que segue em "Todas"): duas linhas certas.
final defaultHomeTools = [
  'clean',
  Platform.isAndroid ? 'status' : 'zip',
  'cloud',
  'send',
  'editor',
  'trash',
  'docscan',
  'pc',
  'vault',
];

String primaryRoot() {
  final app = AppState.instance;
  return app.volumes.isNotEmpty ? app.volumes.first.path : app.home;
}

void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

/// Nova nota em Documentos, aberta direto no editor (como o "Editor de texto" do ES).
Future<void> _newNote(BuildContext context) async {
  final dir = joinPath(primaryRoot(), 'Documents');
  final now = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  final name = context.l10n.homeNoteFileName(
    '${now.year}-${two(now.month)}-${two(now.day)} ${two(now.hour)}h${two(now.minute)}',
  );
  try {
    await Directory(dir).create(recursive: true);
    final path = await uniquePath(dir, name);
    await File(path).create();
    if (context.mounted) _push(context, TextEditor(path: path));
  } on FileSystemException catch (e) {
    if (context.mounted) showSnack(context, context.l10n.homeNoteCreateFailed(e.message));
  }
}

/// Escolhe arquivos e roda [then] com eles (ferramentas que precisam de entrada).
void Function(BuildContext) _withFiles(
  FileKind kind,
  void Function(BuildContext, List<String>) then, {
  bool multiple = false,
  Set<String>? exts,
  String? title,
}) => (context) async {
  final picked = await pickFiles(context, kind, multiple: multiple, exts: exts, title: title);
  if (picked != null && picked.isNotEmpty && context.mounted) then(context, picked);
};

/// Sem BuildContext (toolColor é chamado de qualquer lugar): rótulos no idioma atual.
List<HubTool> hubTools() {
  final android = Platform.isAndroid;
  final l = currentL10n;
  return [
    // Gerenciar arquivos
    HubTool(
      'zip',
      Icons.folder_zip_rounded,
      'ZIP/RAR',
      const Color(0xFF6366F1),
      ToolCategory.files,
      (c) => _push(c, ItemsPage.kind(primaryRoot(), FileKind.archive)),
    ),
    HubTool(
      'recent',
      Icons.history_rounded,
      l.homeToolRecent,
      const Color(0xFF6250D6),
      ToolCategory.files,
      (c) => _push(c, ItemsPage.recent(primaryRoot())),
    ),
    HubTool(
      'trash',
      Icons.delete_outline_rounded,
      l.homeToolTrash,
      const Color(0xFF94A3B8),
      ToolCategory.files,
      (c) => _push(c, const TrashPage()),
    ),
    HubTool(
      'vault',
      Icons.lock_rounded,
      l.homeToolVault,
      const Color(0xFFA855F7),
      ToolCategory.files,
      (c) => _push(c, const VaultPage()),
    ),
    HubTool('editor', Icons.edit_note_rounded, l.homeToolEditor, const Color(0xFF3B82F6), ToolCategory.files, _newNote),
    HubTool(
      'downloader',
      Icons.download_rounded,
      'Downloader',
      const Color(0xFF8B5CF6),
      ToolCategory.files,
      (c) => _push(c, const DownloaderPage()),
    ),
    HubTool(
      'windows',
      Icons.grid_view_rounded,
      l.homeToolWindows,
      const Color(0xFF4F8A8B),
      ToolCategory.files,
      (c) => _push(c, const WindowsPage()),
    ),
    // Limpeza e análise
    HubTool(
      'clean',
      Icons.cleaning_services_rounded,
      l.homeToolClean,
      const Color(0xFFF97316),
      ToolCategory.clean,
      (c) => _push(c, CleanerPage(root: primaryRoot())),
    ),
    if (android) ...[
      HubTool(
        'status',
        Icons.motion_photos_on_rounded,
        l.statusTool,
        const Color(0xFF22C55E),
        ToolCategory.media,
        (c) => _push(c, const StatusPage()),
      ),
      HubTool(
        'sticker',
        Icons.emoji_emotions_rounded,
        l.stickerTool,
        const Color(0xFFF59E0B),
        ToolCategory.media,
        stickerFlow,
      ),
      HubTool(
        'speech',
        Icons.subtitles_rounded,
        l.speechTitle,
        const Color(0xFF0EA5E9),
        ToolCategory.media,
        speechFlow,
      ),
      HubTool(
        'recorder',
        Icons.mic_rounded,
        l.recTool,
        const Color(0xFFF43F5E),
        ToolCategory.media,
        (c) => _push(c, const RecorderPage()),
      ),
      HubTool('print', Icons.print_rounded, l.printTool, const Color(0xFF3B82F6), ToolCategory.media, printPhotosFlow),
      HubTool(
        'whatsapp',
        Icons.forum_rounded,
        l.waCleanTitle,
        const Color(0xFF16A34A),
        ToolCategory.clean,
        (c) => _push(c, const WhatsAppCleanPage()),
      ),
    ],
    HubTool(
      'report',
      Icons.donut_large_rounded,
      l.homeToolReport,
      const Color(0xFF00897B),
      ToolCategory.clean,
      (c) => _push(c, AnalysisPage(root: primaryRoot())),
    ),
    HubTool(
      'map',
      Icons.folder_copy_rounded,
      l.analysisAllFiles,
      const Color(0xFFE87BA4),
      ToolCategory.clean,
      (c) => _push(c, FolderSizesPage(root: primaryRoot())),
    ),
    HubTool(
      'dupes',
      Icons.file_copy_rounded,
      l.homeToolDupes,
      const Color(0xFFEB6834),
      ToolCategory.clean,
      (c) => _push(c, ItemsPage.duplicates(primaryRoot())),
    ),
    HubTool(
      'organize',
      Icons.drive_file_move_rounded,
      l.orgTitle,
      const Color(0xFF8B5CF6),
      ToolCategory.clean,
      (c) => _push(c, OrganizePage(dir: downloadDir())),
    ),
    HubTool(
      'oldprints',
      Icons.screenshot_monitor_rounded,
      l.printsTitle,
      const Color(0xFF0EA5E9),
      ToolCategory.clean,
      (c) => _push(c, OldPrintsPage(root: primaryRoot())),
    ),
    if (android)
      HubTool(
        'unused',
        Icons.hourglass_empty_rounded,
        l.appsUnusedTool,
        const Color(0xFF64748B),
        ToolCategory.clean,
        (c) => _push(c, const AppsPage(show: AppsView.unused)),
      ),
    HubTool(
      'badphotos',
      Icons.blur_on_rounded,
      l.badTool,
      const Color(0xFF0891B2),
      ToolCategory.clean,
      (c) => _push(c, BadPhotosPage(root: primaryRoot())),
    ),
    HubTool(
      'large',
      Icons.sd_card_alert_rounded,
      l.homeToolLarge,
      const Color(0xFFD55181),
      ToolCategory.clean,
      (c) => _push(c, ItemsPage.large(primaryRoot())),
    ),
    if (android)
      HubTool(
        'apps',
        Icons.apps_rounded,
        'Apps',
        const Color(0xFF10B981),
        ToolCategory.clean,
        (c) => _push(c, const AppsPage()),
      ),
    // Rede e nuvem
    HubTool(
      'cloud',
      Icons.cloud_rounded,
      l.homeToolCloud,
      const Color(0xFF0EA5E9),
      ToolCategory.network,
      (_) => Nav.instance.value = Nav.network,
    ),
    HubTool(
      'backup',
      Icons.cloud_upload_rounded,
      'Backup',
      const Color(0xFF2E7D32),
      ToolCategory.network,
      (c) => _push(c, const AutoBackupPage()),
    ),
    HubTool(
      'scan',
      Icons.radar_rounded,
      l.homeToolScan,
      const Color(0xFF0277BD),
      ToolCategory.network,
      (c) => _push(c, const LanScanPage()),
    ),
    if (android)
      HubTool('stream', Icons.live_tv_rounded, 'Stream', const Color(0xFFE0533D), ToolCategory.network, openStreamFlow),
    // Transferência
    HubTool(
      'cast',
      Icons.cast_rounded,
      l.homeToolCast,
      const Color(0xFFEF6C00),
      ToolCategory.transfer,
      _withFiles(FileKind.video, (c, p) => _push(c, CastPage(path: p.first)), title: l.homePickVideoForTv),
    ),
    HubTool(
      'send',
      Icons.send_to_mobile_rounded,
      l.homeToolSend,
      const Color(0xFF22C55E),
      ToolCategory.transfer,
      (c) => _push(c, const NearbyPage()),
    ),
    HubTool(
      'pc',
      Icons.computer_rounded,
      l.homeToolPc,
      const Color(0xFF14B8A6),
      ToolCategory.transfer,
      (c) => _push(c, FtpServerPage(root: primaryRoot())),
    ),
    HubTool(
      'wifi',
      Icons.wifi_rounded,
      'Wi-Fi',
      const Color(0xFF7E57C2),
      ToolCategory.transfer,
      (c) => _push(c, WifiSharePage(root: primaryRoot())),
    ),
    // Mídia e documentos
    if (android) ...[
      HubTool(
        'gif',
        Icons.gif_box_rounded,
        l.homeToolGif,
        const Color(0xFFD81B60),
        ToolCategory.media,
        _withFiles(FileKind.video, (c, p) => videoToGifFlow(c, p.first), title: l.homePickVideoForGif),
      ),
      HubTool(
        'timeline',
        Icons.movie_filter_rounded,
        l.timelineTool,
        const Color(0xFF3949AB),
        ToolCategory.media,
        _withFiles(
          FileKind.video,
          (c, p) => _push(c, TimelinePage(paths: p)),
          multiple: true,
          title: l.homePickVideosInOrder,
        ),
      ),
      HubTool(
        'merge',
        Icons.video_library_rounded,
        l.homeToolMergeVideos,
        const Color(0xFF8E24AA),
        ToolCategory.media,
        _withFiles(
          FileKind.video,
          (c, p) => mergeVideosFlow(c, p, parentOf(p.first)),
          multiple: true,
          title: l.homePickVideosInOrder,
        ),
      ),
      HubTool(
        'vedit',
        Icons.movie_edit,
        l.homeToolEditVideo,
        const Color(0xFF5E35B1),
        ToolCategory.media,
        _withFiles(FileKind.video, (c, p) => editVideoFlow(c, p.first)),
      ),
      HubTool(
        'shrinkvideo',
        Icons.compress_rounded,
        l.videoShrinkTool,
        const Color(0xFFDC2626),
        ToolCategory.media,
        _withFiles(FileKind.video, (c, p) => _push(c, ShrinkVideoPage(path: p.first)), title: l.videoShrinkTool),
      ),
      HubTool(
        'splitvideo',
        Icons.splitscreen_rounded,
        l.splitTool,
        const Color(0xFF7C3AED),
        ToolCategory.media,
        _withFiles(FileKind.video, (c, p) => _push(c, SplitVideoPage(path: p.first)), title: l.splitTool),
      ),
      HubTool(
        'sound',
        Icons.music_note_rounded,
        l.soundTool,
        const Color(0xFFDB2777),
        ToolCategory.media,
        _withFiles(FileKind.video, (c, p) => _push(c, SoundPage(path: p.first)), title: l.soundTool),
      ),
      HubTool(
        'ringtone',
        Icons.content_cut_rounded,
        l.ringtoneTool,
        const Color(0xFF0891B2),
        ToolCategory.media,
        _withFiles(FileKind.audio, (c, p) => _push(c, RingtonePage(path: p.first)), title: l.ringtoneTool),
      ),
    ],
    HubTool(
      'turnvideo',
      Icons.rotate_right_rounded,
      l.turnTool,
      const Color(0xFF2563EB),
      ToolCategory.media,
      _withFiles(
        FileKind.video,
        (c, p) => _push(c, TurnVideoPage(path: p.first)),
        exts: android ? null : turnableExts,
        title: l.turnTool,
      ),
    ),
    HubTool(
      'songtags',
      Icons.edit_rounded,
      l.songTool,
      const Color(0xFF059669),
      ToolCategory.media,
      _withFiles(
        FileKind.audio,
        (c, p) => _push(c, SongTagsPage(path: p.first)),
        exts: taggableExts,
        title: l.songTool,
      ),
    ),
    HubTool(
      'iedit',
      Icons.auto_fix_high_rounded,
      l.homeToolEditImage,
      const Color(0xFFF4511E),
      ToolCategory.media,
      _withFiles(FileKind.image, (c, p) => editImageFlow(c, p.first), exts: editableImageExts),
    ),
    HubTool(
      'photoai',
      Icons.auto_awesome_rounded,
      l.photoAiTitle,
      const Color(0xFF8E24AA),
      ToolCategory.media,
      _withFiles(FileKind.image, (c, p) => _push(c, PhotoAiPage(path: p.first)), exts: editableImageExts),
    ),
    HubTool(
      'collage',
      Icons.auto_awesome_mosaic_rounded,
      l.collageTitle,
      const Color(0xFFEC4899),
      ToolCategory.media,
      collageFlow,
    ),
    HubTool(
      'idphoto',
      Icons.badge_rounded,
      l.idTitle,
      const Color(0xFF0369A1),
      ToolCategory.media,
      _withFiles(
        FileKind.image,
        (c, p) => _push(c, IdPhotoPage(path: p.first)),
        exts: collageExts,
        title: l.idTitle,
      ),
    ),
    HubTool(
      'hidefaces',
      Icons.face_retouching_off_rounded,
      l.facesTitle,
      const Color(0xFF7C3AED),
      ToolCategory.media,
      _withFiles(
        FileKind.image,
        (c, p) => _push(c, HideFacesPage(path: p.first)),
        exts: collageExts,
        title: l.facesTitle,
      ),
    ),
    HubTool('qr', Icons.qr_code_scanner_rounded, l.qrTool, const Color(0xFF334155), ToolCategory.media, qrFlow),
    if (heicSupported)
      HubTool(
        'heic',
        Icons.swap_horiz_rounded,
        l.heicTool,
        const Color(0xFF0D9488),
        ToolCategory.media,
        _withFiles(
          FileKind.image,
          (c, p) => _push(c, HeicPage(paths: p)),
          multiple: true,
          exts: heicExts,
          title: l.heicTool,
        ),
      ),
    HubTool(
      'memories',
      Icons.event_rounded,
      l.memoryTitle,
      const Color(0xFFF59E0B),
      ToolCategory.media,
      (c) => _push(c, MemoryPage(root: primaryRoot())),
    ),
    HubTool(
      'photomap',
      Icons.map_rounded,
      l.mapTitle,
      const Color(0xFF16A34A),
      ToolCategory.media,
      (c) => photoMapFlow(c, primaryRoot()),
    ),
    HubTool(
      'docscan',
      Icons.document_scanner_rounded,
      l.scanTool,
      const Color(0xFF0D9488),
      ToolCategory.docs,
      scanFlow,
    ),
    HubTool(
      'img2pdf',
      Icons.picture_as_pdf_rounded,
      l.homeToolImagesToPdf,
      const Color(0xFFE53935),
      ToolCategory.docs,
      _withFiles(
        FileKind.image,
        (c, p) => imagesToPdfFlow(c, p, parentOf(p.first)),
        multiple: true,
        title: l.homePickImagesInOrder,
      ),
    ),
    HubTool(
      'signpdf',
      Icons.edit_rounded,
      l.signTool,
      const Color(0xFF1B6FD0),
      ToolCategory.docs,
      _withFiles(FileKind.document, (c, p) => signAndOpenPdf(c, p.first), exts: const {'pdf'}, title: l.signTool),
    ),
    HubTool(
      'pdfpages',
      Icons.grid_view_rounded,
      l.pdfPagesTool,
      const Color(0xFFF43F5E),
      ToolCategory.docs,
      _withFiles(
        FileKind.document,
        (c, p) => organizeAndOpenPdf(c, p.first),
        exts: const {'pdf'},
        title: l.pdfPagesTool,
      ),
    ),
    HubTool(
      'shrinkpdf',
      Icons.compress_rounded,
      l.shrinkPdfTool,
      const Color(0xFFEA580C),
      ToolCategory.docs,
      _withFiles(FileKind.document, shrinkFlow, exts: const {'pdf'}, title: l.shrinkPdfTool),
    ),
    HubTool(
      'shrinkphotos',
      Icons.compress_rounded,
      l.shrinkPhotosTool,
      const Color(0xFFF59E0B),
      ToolCategory.media,
      _withFiles(FileKind.image, shrinkFlow, multiple: true, exts: shrinkableExts, title: l.shrinkPhotosTool),
    ),
    HubTool(
      'pdfmerge',
      Icons.merge_type_rounded,
      l.homeToolMergePdfs,
      const Color(0xFFC62828),
      ToolCategory.docs,
      _withFiles(
        FileKind.document,
        (c, p) => mergePdfsFlow(c, p, parentOf(p.first)),
        multiple: true,
        exts: const {'pdf'},
        title: l.homePickPdfsInOrder,
      ),
    ),
    // Sistema
    HubTool(
      'settings',
      Icons.settings_rounded,
      l.settings,
      const Color(0xFF64748B),
      ToolCategory.system,
      (c) => _push(c, const SettingsPage()),
    ),
  ];
}

/// "Minhas ferramentas" na ordem escolhida (ignora as que não existem nesta plataforma).
List<HubTool> homeTools() {
  final all = {for (final t in hubTools()) t.id: t};
  return [for (final id in AppState.instance.homeTools ?? defaultHomeTools) ?all[id]];
}

class ToolTile extends StatelessWidget {
  const ToolTile(this.tool, {super.key, this.badge, this.onTap, this.labelLines = 1});
  final HubTool tool;
  final Widget? badge; // "+"/"−" no modo de edição
  final VoidCallback? onTap;
  final int labelLines;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: onTap ?? () => tool.open(context),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconBadge(tool.icon, tool.color, size: 44),
              if (badge != null) Positioned(top: -6, right: -6, child: badge!),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            tool.label,
            maxLines: labelLines,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, height: 1.2),
          ),
        ],
      ),
    ),
  );
}

/// Caixa de ferramentas: todas por categoria e "Minhas ferramentas" (as do início), editáveis.
class AllToolsPage extends StatefulWidget {
  const AllToolsPage({super.key});

  @override
  State<AllToolsPage> createState() => _AllToolsPageState();
}

class _AllToolsPageState extends State<AllToolsPage> {
  bool _editing = false;

  List<String> get _mine => [for (final t in homeTools()) t.id];

  void _toggle(HubTool t) {
    final mine = _mine;
    AppState.instance.setHomeTools(mine.contains(t.id) ? [...mine.where((i) => i != t.id)] : [...mine, t.id]);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final all = hubTools();
    final mine = homeTools();
    final columns = iconColumns(context, MediaQuery.sizeOf(context).width > 600 ? 6 : 4);
    Widget grid(List<HubTool> tools, {required bool inMine}) => GridView(
      // Altura fixa = ícone + rótulo: sem a sobra embaixo que a proporção .9 deixava.
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisExtent: 64 + MediaQuery.textScalerOf(context).scale(11) * 1.3,
      ),
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 8),
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (final t in tools)
          ToolTile(
            t,
            onTap: _editing ? () => _toggle(t) : null,
            badge: !_editing
                ? null
                : CircleAvatar(
                    radius: 10,
                    backgroundColor: inMine || mine.any((m) => m.id == t.id) ? scheme.error : scheme.primary,
                    child: LineIcon(
                      inMine || mine.any((m) => m.id == t.id) ? Icons.remove_rounded : Icons.add_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
          ),
      ],
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.homeToolbox),
        actions: [
          if (_editing)
            TextButton(
              onPressed: () {
                AppState.instance.setHomeTools(defaultHomeTools);
                setState(() {});
              },
              child: Text(l10n.homeToolsDefault),
            ),
          TextButton(
            onPressed: () => setState(() => _editing = !_editing),
            child: Text(_editing ? l10n.homeToolsDone : l10n.homeToolsEdit),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
        children: [
          SectionHeader(_editing ? l10n.homeMyToolsEditing : l10n.homeMyTools),
          Card(child: grid(mine, inMine: true)),
          for (final cat in ToolCategory.values)
            if (all.where((t) => t.category == cat).toList() case final tools when tools.isNotEmpty) ...[
              SectionHeader(cat.label(l10n)),
              Card(child: grid(tools, inMine: false)),
            ],
        ],
      ),
    );
  }
}

/// Cor fixa de um recurso (mesma da tela inicial), para listas e cards de outras telas.
Color toolColor(String id) => hubTools().firstWhere((t) => t.id == id).color;

const receiveColor = Color(0xFF3D8BFF);
