import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_state.dart';
import '../../core/fs.dart';
import '../../core/pdf_sign.dart';
import '../../core/platform_bridge.dart';
import '../../core/saf.dart';
import '../../core/saved_inks.dart';
import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../browser/browser_controller.dart';
import '../home/hub_tools.dart' show primaryRoot;
import '../widgets/common.dart';
import '../widgets/error_text.dart';
import '../widgets/folder_picker_page.dart';
import '../widgets/line_icon.dart';
import 'ink_view.dart';
import 'sign_page.dart';

sealed class SignPick {}

class SignPickInk extends SignPick {
  SignPickInk(this.saved);
  final SavedInk saved;
}

class SignPickNew extends SignPick {}

class SignPickDate extends SignPick {}

class SignPickText extends SignPick {}

/// "Colocar no PDF": as guardadas, uma nova, data ou texto.
Future<SignPick?> showSignSheet(BuildContext context, {required String today}) => showModalBottomSheet<SignPick>(
  context: context,
  isScrollControlled: true,
  builder: (ctx) {
    final l = ctx.l10n;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l.signPutTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            ListenableBuilder(
              listenable: SavedInks.instance,
              builder: (_, _) => SizedBox(
                height: SavedInks.instance.items.isEmpty ? 0 : 108,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: SavedInks.instance.items.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, i) => _SavedCard(SavedInks.instance.items[i]),
                ),
              ),
            ),
            const SizedBox(height: 8),
            LineRow(
              height: 56,
              icon: const IconBadge(Icons.add_rounded, Color(0xFF0D9488), size: 40),
              title: l.signNewEither,
              onTap: () => Navigator.pop(ctx, SignPickNew()),
            ),
            LineRow(
              height: 56,
              icon: const IconBadge(Icons.calendar_today_rounded, Color(0xFF3B82F6), size: 40),
              title: l.signToday,
              subtitle: today,
              onTap: () => Navigator.pop(ctx, SignPickDate()),
            ),
            LineRow(
              height: 56,
              icon: const IconBadge(Icons.title_rounded, Color(0xFF9085E9), size: 40),
              title: l.signText,
              subtitle: l.signTextHint,
              onTap: () => Navigator.pop(ctx, SignPickText()),
            ),
          ],
        ),
      ),
    );
  },
);

class _SavedCard extends StatelessWidget {
  const _SavedCard(this.saved);
  final SavedInk saved;

  Future<void> _remove(BuildContext context) async {
    final l = context.l10n;
    if (!await confirm(context, l.signForgetTitle, l.signForgetMessage, ok: l.delete, destructive: true)) return;
    try {
      await SavedInks.instance.remove(saved);
    } on Object catch (e) {
      if (context.mounted) showSnack(context, describeError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, name = saved.initials ? l.signInitials : l.signSignature;
    return SizedBox(
      width: 158,
      child: Material(
        color: Colors.white, // papel: a tinta é escura também no tema escuro
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: Semantics(
                button: true,
                label: name,
                child: InkWell(
                  onTap: () => Navigator.pop(context, SignPickInk(saved)),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 34),
                    child: Center(
                      child: InkView(ink: saved.ink, color: saved.color),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 12,
              bottom: 8,
              child: ExcludeSemantics(
                child: Text(
                  name,
                  style: const TextStyle(color: Color(0xFF666666), fontSize: 11, fontWeight: FontWeight.w500),
                ),
              ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: IconButton(
                tooltip: l.delete,
                iconSize: 16,
                onPressed: () => _remove(context),
                icon: const LineIcon(Icons.delete_outline_rounded, size: 16, color: Color(0xFF666666)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Em quais páginas repetir [mark], no mesmo lugar. Páginas a partir de 0; null = desistiu.
Future<Set<int>?> showRepeatSheet(BuildContext context, PdfDocument doc, SignMark mark) =>
    showModalBottomSheet<Set<int>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _RepeatSheet(doc: doc, mark: mark),
    );

class _RepeatSheet extends StatefulWidget {
  const _RepeatSheet({required this.doc, required this.mark});
  final PdfDocument doc;
  final SignMark mark;

  @override
  State<_RepeatSheet> createState() => _RepeatSheetState();
}

class _RepeatSheetState extends State<_RepeatSheet> {
  late final _all = {for (var i = 0; i < widget.doc.pages.length; i++) i};
  late Set<int> _pages = _all;
  int _mode = 1; // 0 só esta, 1 todas, 2 escolher

  void _toggle(int page) => setState(() {
    _mode = 2;
    _pages = _pages.contains(page) && page != widget.mark.page ? ({..._pages}..remove(page)) : {..._pages, page};
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme, m = widget.mark;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l.signRepeatTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(l.signRepeatHint, style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
            const SizedBox(height: 14),
            SizedBox(
              height: 176,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _all.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final p = widget.doc.pages[i], on = _pages.contains(i);
                  return Semantics(
                    button: true,
                    selected: on,
                    label: l.viewerPageOf(i + 1, _all.length),
                    excludeSemantics: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _toggle(i),
                      child: Container(
                        width: 102,
                        padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: on ? scheme.primary : scheme.outlineVariant, width: 2),
                        ),
                        child: Column(
                          children: [
                            Expanded(
                              child: Center(
                                child: AspectRatio(
                                  aspectRatio: p.width / p.height,
                                  child: LayoutBuilder(
                                    builder: (_, box) => Stack(
                                      children: [
                                        Positioned.fill(
                                          child: PdfPageView(
                                            document: widget.doc,
                                            pageNumber: i + 1,
                                            decoration: const BoxDecoration(color: Colors.white),
                                          ),
                                        ),
                                        if (on)
                                          Positioned(
                                            left: m.x * box.maxWidth,
                                            top: m.y * box.maxHeight,
                                            width: m.width * box.maxWidth,
                                            height: m.width * box.maxWidth * m.aspect,
                                            child: MarkView(m),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              height: 28,
                              child: Center(
                                child: Text(
                                  '${i + 1}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: on ? scheme.primary : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 0, label: Text(l.signOnlyThis)),
                ButtonSegment(value: 1, label: Text(l.signAllPages)),
                ButtonSegment(value: 2, label: Text(l.signPickPages)),
              ],
              selected: {_mode},
              onSelectionChanged: (v) => setState(() {
                _mode = v.first;
                _pages = _mode == 1 ? _all : {m.page};
              }),
            ),
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: () => Navigator.pop(context, _pages),
              child: Text(l.signApply(_pages.length)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Salva ou compartilha o PDF que [sign] monta. Devolve o caminho salvo.
Future<String?> showSaveSignedSheet(
  BuildContext context, {
  required String path,
  required Uint8List original,
  required Future<Uint8List> Function() sign,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _SaveSheet(path: path, original: original, sign: sign),
);

class _SaveSheet extends StatefulWidget {
  const _SaveSheet({required this.path, required this.original, required this.sign});
  final String path;
  final Uint8List original;
  final Future<Uint8List> Function() sign;

  @override
  State<_SaveSheet> createState() => _SaveSheetState();
}

class _SaveSheetState extends State<_SaveSheet> {
  late final _name = TextEditingController(
    text: context.l10n.signFileName(baseName(widget.path).replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '')),
  );
  bool _replace = false, _busy = false;
  String? _error;

  /// O arquivo veio de outro app (cópia temporária) ou de uma pasta protegida: salva em Documentos.
  late final bool _ownPlace =
      AppState.instance.volumes.any((v) => isWithin(v.path, widget.path)) && safDocId(widget.path) == null ||
      !Platform.isAndroid;
  late String _dir = _ownPlace ? parentOf(widget.path) : joinPath(primaryRoot(), 'Documents');

  // No Windows o leitor segura o arquivo aberto e não deixa trocar.
  bool get _canReplace => _ownPlace && !Platform.isWindows;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String get _stem => _name.text.trim().replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '');

  Future<void> _go({required bool share}) async {
    if (_busy) return;
    final error = _replace && !share ? null : validateName(_stem);
    setState(() {
      _error = error;
      _busy = error == null;
    });
    if (error != null) return;
    final l = context.l10n, nav = Navigator.of(context), messenger = ScaffoldMessenger.of(context);
    try {
      final signed = await widget.sign();
      if (share) {
        final dir = Directory(joinPath((await appTempDir()).path, 'assinados'));
        if (await dir.exists()) await dir.delete(recursive: true);
        await dir.create(recursive: true);
        final file = joinPath(dir.path, '$_stem.pdf');
        await File(file).writeAsBytes(signed);
        await SharePlus.instance.share(ShareParams(files: [XFile(file)]));
        if (mounted) setState(() => _busy = false);
        return;
      }
      final String out;
      if (_replace) {
        out = widget.path;
      } else {
        await Directory(_dir).create(recursive: true);
        out = await uniquePath(_dir, '$_stem.pdf');
      }
      await writeAtomic(out, signed);
      _changed(out);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(_replace ? l.signReplaced : l.scanSavedTo(AppState.instance.friendlyPath(out))),
            duration: const Duration(seconds: 7),
            persist: false,
            action: !_replace
                ? null
                : SnackBarAction(
                    label: l.viewerUndo,
                    onPressed: () async {
                      await writeAtomic(out, widget.original);
                      _changed(out);
                      restoredPdf.value = (out, DateTime.now());
                    },
                  ),
          ),
        );
      nav.pop(out);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e is PdfSignException ? (e.password ? l.signWrongPassword : l.signCannot) : describeError(e);
      });
    }
  }

  void _changed(String path) {
    BrowserController.instance.refresh();
    StorageIndexService.instance.markDirty([path]);
    unawaited(scanMedia([path]));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme;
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
                Text(l.signSaveTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                TextField(
                  controller: _name,
                  enabled: !_busy && !_replace,
                  decoration: InputDecoration(labelText: l.name),
                ),
                const SizedBox(height: 12),
                if (_canReplace) ...[
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(value: false, label: Text(l.signCopy)),
                      ButtonSegment(value: true, label: Text(l.signReplace)),
                    ],
                    selected: {_replace},
                    onSelectionChanged: _busy ? null : (v) => setState(() => _replace = v.first),
                  ),
                  const SizedBox(height: 4),
                ],
                if (!_replace)
                  LineRow(
                    height: 60,
                    icon: const IconBadge(Icons.folder_rounded, Color(0xFF1E4F8A), size: 40),
                    title: AppState.instance.displayName(_dir),
                    subtitle: AppState.instance.friendlyPath(_dir),
                    trailing: LineIcon(Icons.chevron_right_rounded, size: 18, color: scheme.onSurfaceVariant),
                    onTap: () async {
                      if (_busy) return;
                      final picked = await pickFolder(context, title: l.scanSaveWhere, start: _dir);
                      if (picked != null && mounted) setState(() => _dir = picked);
                    },
                  ),
                if (_error != null) ...[const SizedBox(height: 4), WarningText(_error!)],
                const SizedBox(height: 8),
                Text(
                  l.signNotCertificate,
                  style: TextStyle(fontSize: 12, height: 1.45, color: scheme.onSurfaceVariant),
                ),
                if (_busy) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
                const SizedBox(height: 16),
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

/// PDF que voltou a ser o original pelo "Desfazer": o leitor aberto nele recarrega.
final restoredPdf = ValueNotifier<(String, DateTime)?>(null);
