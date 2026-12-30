import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../../core/heic.dart';
import '../../core/storage_index_service.dart';
import '../../l10n/l10n.dart';
import '../media/media_parts.dart' show MediaProgress, MediaTag;
import '../pdf/pdf_save_sheet.dart' show announceChange, savePlaceFor;
import '../photo_location_ui.dart' show withoutLocation;
import '../shrink/shrink_parts.dart' show ShrinkButtons;
import '../widgets/common.dart';
import '../widgets/error_text.dart';
import 'photo_parts.dart';

/// Converte fotos HEIC em JPG, ao lado das originais.
class HeicPage extends StatefulWidget {
  const HeicPage({super.key, required this.paths});
  final List<String> paths;

  @override
  State<HeicPage> createState() => _HeicPageState();
}

class _HeicPageState extends State<HeicPage> with PhotoWork {
  var _quality = HeicQuality.high;
  bool _trash = false;
  int _done = 0;

  int get _count => widget.paths.length;

  /// Converte tudo; [place] diz onde fica cada uma. Devolve (original, JPG) das que deram certo.
  Future<List<(String, String)>> _convert(Future<String> Function(int i, String path) place) async {
    final out = <int, String>{};
    Object? error;
    var next = 0;
    setState(() => _done = 0);
    // Duas de cada vez; o nome é escolhido em fila, para duas iguais não pegarem o mesmo.
    var naming = Future<void>.value();
    Future<void> worker() async {
      while (next < _count && !stopped) {
        final i = next++, path = widget.paths[i];
        try {
          late final String to;
          final turn = naming = naming.catchError((_) {}).then((_) async {
            to = await place(i, path);
            await File(to).create(recursive: true);
          });
          await turn;
          try {
            await heicToJpeg(path, to, _quality);
          } on Object {
            await File(to).delete().then<void>((_) {}, onError: (_) {});
            rethrow;
          }
          out[i] = to;
        } on Object catch (e) {
          debugPrint('HEIC: $e');
          error = e;
        }
        if (mounted) setState(() => _done++);
      }
    }

    await Future.wait([for (var i = 0; i < min(2, _count); i++) worker()]);
    if (out.isEmpty && error != null) throw error!;
    return [
      for (var i = 0; i < _count; i++)
        if (out[i] case final to?) (widget.paths[i], to),
    ];
  }

  Future<void> _save() async {
    final l = context.l10n;
    final made = await doing(() => _convert((_, p) => jpegBeside(p, savePlaceFor(p))));
    if (made == null || made.isEmpty) return;
    var failed = _count - made.length, trashed = 0;
    String? error;
    if (_trash && !stopped) {
      for (final (heic, _) in made) {
        try {
          await AppState.instance.trash.moveToTrash(heic);
          trashed++;
        } on FileSystemException catch (e) {
          error = describeError(e);
        }
      }
    }
    StorageIndexService.instance.markDirty([
      for (final (a, b) in made) ...[a, b],
    ]);
    announceChange(made.last.$2);
    if (!mounted) return;
    if (stopped) failed = 0; // parou porque quis
    showSnack(
      context,
      [
        l.heicDone(made.length, AppState.instance.friendlyPath(parentOf(made.last.$2))),
        if (trashed > 0) l.heicTrashed(trashed),
        if (failed > 0) l.heicFailed(failed),
        ?error,
      ].join(' '),
    );
    if (failed == 0) Navigator.pop(context);
  }

  Future<void> _share() async {
    final made = await doing(() async {
      final dir = (await work).path;
      return _convert((i, p) async => jpegBeside(p, joinPath(dir, '$i')));
    });
    if (made == null || made.isEmpty || stopped || !mounted) return;
    final ready = await withoutLocation(context, [for (final (_, to) in made) to]);
    if (ready != null) await shareFiles(ready);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(l.heicTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              children: [
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                        sliver: SliverToBoxAdapter(
                          child: Text(l.heicCount(_count), style: TextStyle(color: scheme.onSurfaceVariant)),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverGrid.builder(
                          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 150,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                          ),
                          itemCount: _count,
                          itemBuilder: (_, i) => Semantics(
                            label: baseName(widget.paths[i]),
                            image: true,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                LayoutBuilder(
                                  builder: (_, box) =>
                                      FileIcon(path: widget.paths[i], isDir: false, size: box.maxWidth),
                                ),
                                Positioned(
                                  left: 7,
                                  bottom: 7,
                                  child: ExcludeSemantics(child: MediaTag(extensionOf(widget.paths[i]).toUpperCase())),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                        sliver: SliverList.list(
                          children: [
                            PhotoSection(
                              l.videoQuality,
                              child: PhotoSegments<HeicQuality>(
                                values: {
                                  HeicQuality.best: l.heicBest,
                                  HeicQuality.high: l.videoHigh,
                                  HeicQuality.small: l.heicSmall,
                                },
                                value: _quality,
                                onChanged: busy ? null : (v) => setState(() => _quality = v),
                              ),
                            ),
                            const SizedBox(height: 10),
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text(l.heicTrash),
                              value: _trash,
                              onChanged: busy ? null : (v) => setState(() => _trash = v!),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (busy)
                  MediaProgress(
                    label: l.heicWorking,
                    value: _done / _count,
                    onStop: () => stopped = true, // termina a que está no meio e para
                  )
                else
                  ShrinkButtons(onShare: _share, onSave: _save, saveLabel: l.heicConvert(_count)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
