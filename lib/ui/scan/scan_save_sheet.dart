import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_state.dart';
import '../../core/format.dart';
import '../../core/fs.dart';
import '../../core/pdf_tools.dart';
import '../../core/platform_bridge.dart';
import '../../core/scan/scan_session.dart';
import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../browser/browser_controller.dart';
import '../viewers/image_viewer.dart';
import '../viewers/pdf_viewer_page.dart';
import '../widgets/common.dart';
import '../widgets/error_text.dart';
import '../widgets/folder_picker_page.dart';
import '../widgets/line_icon.dart';
import 'scan_flow.dart';

/// Nome, formato, pasta e qualidade. Devolve true quando salvou.
Future<bool> showScanSaveSheet(BuildContext context, ScanSession session, String dir) async {
  final nav = Navigator.of(context), messenger = ScaffoldMessenger.of(context), l = context.l10n;
  final saved = await showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SaveSheet(session: session, dir: dir),
  );
  if (saved == null) return false;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(l.scanSavedTo(friendlyScanDir(saved.length == 1 ? saved.first : parentOf(saved.first)))),
        duration: const Duration(seconds: 7),
        persist: false,
        action: SnackBarAction(
          label: l.open,
          onPressed: () => nav.push(
            MaterialPageRoute<void>(
              builder: (_) => saved.first.endsWith('.pdf')
                  ? PdfViewerPage(path: saved.first)
                  : ImageViewer(paths: saved, initial: saved.first),
            ),
          ),
        ),
      ),
    );
  return true;
}

class _SaveSheet extends StatefulWidget {
  const _SaveSheet({required this.session, required this.dir});
  final ScanSession session;
  final String dir;

  @override
  State<_SaveSheet> createState() => _SaveSheetState();
}

class _SaveSheetState extends State<_SaveSheet> {
  late final _name = TextEditingController(text: scanFileName(context.l10n));
  late String _dir = widget.dir;
  bool _pdf = true, _busy = false;
  ScanQuality _quality = ScanQuality.high;
  String? _nameError;

  /// Páginas já no tamanho escolhido: dizem o tamanho certo do arquivo e servem para salvar.
  late Future<List<PreparedImage>> _images;
  int? _size;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  void _prepare() {
    final work = _images = widget.session.export(_quality);
    work.then((r) {
      if (mounted && identical(_images, work)) setState(() => _size = r.fold(0, (s, p) => s! + p.$1.length));
    }, onError: (Object _) {}); // o erro aparece ao salvar
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _setQuality(ScanQuality q) => setState(() {
    _quality = q;
    _size = null;
    _prepare();
  });

  /// Grava em [dir] e devolve os arquivos criados.
  Future<List<String>> _write(String dir) async {
    final images = await _images;
    final stem = _name.text.trim().replaceAll(RegExp(r'\.(pdf|jpe?g)$', caseSensitive: false), '');
    await Directory(dir).create(recursive: true);
    if (_pdf) {
      final out = await uniquePath(dir, '$stem.pdf');
      await imagesToPdf(images, out);
      return [out];
    }
    final out = <String>[];
    for (final (i, (jpeg, _, _)) in images.indexed) {
      final path = await uniquePath(dir, images.length == 1 ? '$stem.jpg' : '$stem - ${i + 1}.jpg');
      await writeAtomic(path, jpeg);
      out.add(path);
    }
    return out;
  }

  Future<void> _go({required bool share}) async {
    final error = validateName(_name.text.trim());
    setState(() => _nameError = error);
    if (error != null || _busy) return;
    setState(() => _busy = true);
    try {
      final files = await _write(share ? await widget.session.shareDir() : _dir);
      if (share) {
        await SharePlus.instance.share(ShareParams(files: [for (final f in files) XFile(f)]));
      } else {
        BrowserController.instance.refresh();
        StorageIndexService.instance.markDirty(files); // Recentes, busca e Análise
        unawaited(scanMedia(files));
        if (mounted) return Navigator.pop(context, files);
      }
    } on Object catch (e) {
      if (mounted) setState(() => _nameError = context.l10n.scanSaveFailed(describeError(e)));
    }
    if (mounted) setState(() => _busy = false);
  }

  String _qualityLabel(AppLocalizations l, ScanQuality q) => switch (q) {
    ScanQuality.high => l.scanQualityHigh,
    ScanQuality.medium => l.scanQualityMedium,
    ScanQuality.small => l.scanQualitySmall,
  };

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);
    return PopScope(
      canPop: !_busy,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l.scanSaveTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                TextField(
                  controller: _name,
                  enabled: !_busy,
                  decoration: InputDecoration(labelText: l.name, errorText: _nameError, errorMaxLines: 3),
                ),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    const ButtonSegment(value: true, label: Text('PDF')),
                    ButtonSegment(value: false, label: Text(l.scanFormatJpg)),
                  ],
                  selected: {_pdf},
                  onSelectionChanged: _busy ? null : (v) => setState(() => _pdf = v.first),
                ),
                const SizedBox(height: 8),
                LineRow(
                  height: 60,
                  icon: const IconBadge(Icons.folder_rounded, Color(0xFF1E4F8A), size: 40),
                  title: AppState.instance.displayName(_dir),
                  subtitle: friendlyScanDir(_dir),
                  trailing: LineIcon(Icons.chevron_right_rounded, size: 18, color: scheme.onSurfaceVariant),
                  onTap: () async {
                    if (_busy) return;
                    final picked = await pickFolder(context, title: l.scanSaveWhere, start: _dir);
                    if (picked != null && mounted) setState(() => _dir = picked);
                  },
                ),
                PopupMenuButton<ScanQuality>(
                  enabled: !_busy,
                  tooltip: '',
                  initialValue: _quality,
                  onSelected: _setQuality,
                  itemBuilder: (_) => [
                    for (final q in ScanQuality.values) PopupMenuItem(value: q, child: Text(_qualityLabel(l, q))),
                  ],
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 60),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l.scanQuality, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
                              Text(
                                _size == null
                                    ? l.scanSizeWorking(_qualityLabel(l, _quality))
                                    : l.scanSize(_qualityLabel(l, _quality), formatBytes(_size!)),
                                style: muted,
                              ),
                            ],
                          ),
                        ),
                        LineIcon(Icons.chevron_right_rounded, size: 18, color: scheme.onSurfaceVariant),
                      ],
                    ),
                  ),
                ),
                if (_busy) const Padding(padding: EdgeInsets.only(top: 4), child: LinearProgressIndicator()),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 52),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: _busy ? null : () => _go(share: true),
                        child: Text(l.share),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                        onPressed: _busy ? null : () => _go(share: false),
                        child: Text(l.save),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
