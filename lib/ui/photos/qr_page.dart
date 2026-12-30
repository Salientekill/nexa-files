import 'dart:io';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/apps.dart' show openUrl;
import '../../core/file_kinds.dart';
import '../../core/fs.dart';
import '../../core/photo_android.dart';
import '../../core/qr_read.dart';
import '../../l10n/l10n.dart';
import '../media/media_parts.dart' show MediaPair;
import '../widgets/common.dart';
import '../widgets/error_text.dart';
import '../widgets/file_picker_page.dart';
import '../widgets/line_icon.dart';

const qrExts = {'jpg', 'jpeg', 'png', 'webp', 'heic', 'heif', 'avif', 'bmp', 'gif'};

Future<void> qrFlow(BuildContext context) async {
  final picked = await pickFiles(context, FileKind.image, exts: qrExts, title: context.l10n.qrTool);
  if (picked == null || picked.isEmpty || !context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => QrPage(path: picked.first)));
}

/// Mostra o que há num QR Code da foto. Nada é aberto sem a pessoa tocar.
class QrPage extends StatefulWidget {
  const QrPage({super.key, required this.path});
  final String path;

  @override
  State<QrPage> createState() => _QrPageState();
}

class _QrPageState extends State<QrPage> {
  late final Future<List<QrFound>> _found = readQrCodes(widget.path);
  var _shown = 0;
  double? _ratio;

  @override
  void initState() {
    super.initState();
    final stream = FileImage(File(widget.path)).resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener((info, _) {
      if (mounted) setState(() => _ratio = info.image.width / info.image.height);
      info.dispose();
      stream.removeListener(listener);
    }, onError: (_, _) => stream.removeListener(listener));
    stream.addListener(listener);
  }

  Future<void> _copy(String text, String done, {bool secret = false}) async {
    secret ? await copySecret(text) : await Clipboard.setData(ClipboardData(text: text));
    if (mounted) showSnack(context, done);
  }

  Future<void> _do(Future<void> Function() work) async {
    try {
      await work();
    } on PlatformException catch (e) {
      debugPrint('QR: $e');
      if (mounted) showSnack(context, context.l10n.browserNoAppToOpen);
    } on Object catch (e) {
      if (mounted) showSnack(context, describeError(e));
    }
  }

  Future<void> _wifi(QrWifi w) => _do(() async {
    final l = context.l10n;
    if (await joinWifi(w)) return;
    // Android antigo: só dá para abrir a tela de Wi-Fi, com a senha pronta para colar.
    if (!w.open) await _copy(w.password, l.qrWifiPaste, secret: true);
  });

  Widget _photo(List<QrFound> found) => Center(
    child: AspectRatio(
      aspectRatio: _ratio ?? 1,
      child: LayoutBuilder(
        builder: (context, box) => GestureDetector(
          onTapUp: (d) {
            final at = Offset(d.localPosition.dx / box.maxWidth, d.localPosition.dy / box.maxHeight);
            final hit = found.indexWhere(
              (f) => f.corners.length == 4 && (Path()..addPolygon(f.corners, true)).contains(at),
            );
            if (hit >= 0) setState(() => _shown = hit);
          },
          child: CustomPaint(
            foregroundPainter: _QrPainter(found, _shown, Theme.of(context).colorScheme.primary),
            child: Image.file(
              File(widget.path),
              fit: BoxFit.contain,
              cacheWidth: (box.maxWidth * MediaQuery.devicePixelRatioOf(context)).round(),
              errorBuilder: (_, _, _) =>
                  const Center(child: LineIcon(Icons.broken_image_rounded, color: Colors.white54, size: 64)),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return FutureBuilder(
      future: _found,
      builder: (context, snap) {
        final found = snap.data ?? const <QrFound>[];
        return Scaffold(
          appBar: AppBar(
            title: Text(baseName(widget.path), style: const TextStyle(fontSize: 16)),
            actions: [
              if (found.isNotEmpty)
                PopupMenuButton<void>(
                  itemBuilder: (_) => [
                    PopupMenuItem(onTap: () => _copy(found[_shown].text, l.qrCopied), child: Text(l.qrCopyAll)),
                    PopupMenuItem(
                      onTap: () => SharePlus.instance.share(ShareParams(text: found[_shown].text)),
                      child: Text(l.share),
                    ),
                  ],
                ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: Padding(padding: const EdgeInsets.all(16), child: _photo(found)),
              ),
              _panel(l, snap, found),
            ],
          ),
        );
      },
    );
  }

  Widget _panel(AppLocalizations l, AsyncSnapshot<List<QrFound>> snap, List<QrFound> found) {
    final scheme = Theme.of(context).colorScheme;
    final Widget inside;
    if (snap.hasError) {
      inside = _message(l.qrCannotOpen);
    } else if (!snap.hasData) {
      inside = Row(
        spacing: 14,
        children: [
          const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
          Expanded(child: Text(l.qrLooking)),
        ],
      );
    } else if (found.isEmpty) {
      inside = _message(l.qrNone);
    } else {
      inside = _QrContentView(
        content: parseQr(found[_shown].text),
        onCopy: _copy,
        onOpen: (url) => _do(() => openUrl(url)),
        onWifi: _wifi,
        onContact: (c) => _do(() => newContact(c)),
      );
    }
    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 620, maxHeight: MediaQuery.sizeOf(context).height * .5),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (found.length > 1)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                      child: Text(
                        l.qrMany(found.length),
                        style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
                      ),
                    ),
                  Semantics(
                    liveRegion: true,
                    child: Padding(padding: const EdgeInsets.fromLTRB(0, 18, 0, 0), child: _pad(inside, found)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pad(Widget w, List<QrFound> found) =>
      found.isEmpty ? Padding(padding: const EdgeInsets.fromLTRB(18, 0, 18, 22), child: w) : w;

  Widget _message(String text) => Row(
    spacing: 14,
    children: [
      const IconBadge(Icons.qr_code_2_rounded, Color(0xFF64748B)),
      Expanded(child: Text(text, style: const TextStyle(height: 1.4))),
    ],
  );
}

class _QrContentView extends StatelessWidget {
  const _QrContentView({
    required this.content,
    required this.onCopy,
    required this.onOpen,
    required this.onWifi,
    required this.onContact,
  });
  final QrContent content;
  final Future<void> Function(String text, String done, {bool secret}) onCopy;
  final void Function(String url) onOpen;
  final void Function(QrWifi) onWifi;
  final void Function(QrContact) onContact;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n, c = content;
    return switch (c) {
      QrWifi() => _view(
        context,
        Icons.wifi_rounded,
        const Color(0xFF0EA5E9),
        l.qrWifi,
        '${c.name} · ${c.open ? l.qrWifiOpen : l.qrWifiSecret}',
        first: c.open
            ? (Icons.copy_rounded, l.qrCopyName, () => onCopy(c.name, l.qrCopied))
            : (Icons.copy_rounded, l.qrCopyPassword, () => onCopy(c.password, l.qrPasswordCopied, secret: true)),
        main: Platform.isAndroid ? (Icons.wifi_rounded, l.connect, () => onWifi(c)) : null,
      ),
      QrPix() => _view(
        context,
        Icons.payments_rounded,
        const Color(0xFF14B8A6),
        l.qrPix(c.name),
        [
          c.amount == null ? l.qrPixAnyAmount : NumberFormat.currency(locale: 'pt_BR', symbol: r'R$').format(c.amount),
          if (c.city.isNotEmpty) c.city,
        ].join(' · '),
        warning: c.valid ? null : l.qrPixBad,
        note: l.qrPixNote,
        main: (Icons.copy_rounded, l.qrPixCopy, () => onCopy(c.raw, l.qrPixCopied)),
      ),
      QrContact() => _view(
        context,
        Icons.person_rounded,
        const Color(0xFF8B5CF6),
        c.name.isEmpty ? l.qrContact : c.name,
        [c.company, ...c.phones, ...c.mails].where((s) => s.isNotEmpty).join('\n'),
        first: c.phones.isEmpty ? null : (Icons.copy_rounded, l.qrCopyPhone, () => onCopy(c.phones.first, l.qrCopied)),
        main: Platform.isAndroid ? (Icons.person_add_rounded, l.qrSaveContact, () => onContact(c)) : null,
      ),
      QrLink() => _view(
        context,
        switch (c.kind) {
          QrLinkKind.web => Icons.language_rounded,
          QrLinkKind.phone => Icons.phone_rounded,
          QrLinkKind.mail => Icons.mail_rounded,
          QrLinkKind.sms => Icons.sms_rounded,
          QrLinkKind.place => Icons.location_on_rounded,
        },
        const Color(0xFF3B82F6),
        c.title,
        c.kind == QrLinkKind.web ? c.raw : '',
        warning: c.suspicious ? l.qrLinkWarning : null,
        first: (Icons.copy_rounded, l.copy, () => onCopy(c.kind == QrLinkKind.web ? c.raw : c.title, l.qrCopied)),
        main: (Icons.open_in_new_rounded, l.qrOpen, () => onOpen(c.raw)),
      ),
      QrText() => _view(
        context,
        Icons.notes_rounded,
        const Color(0xFF64748B),
        l.qrText,
        c.raw,
        main: (Icons.copy_rounded, l.copy, () => onCopy(c.raw, l.qrCopied)),
      ),
    };
  }

  Widget _view(
    BuildContext context,
    IconData icon,
    Color color,
    String title,
    String text, {
    (IconData, String, VoidCallback)? first,
    (IconData, String, VoidCallback)? main,
    String? warning,
    String? note,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final only = main ?? first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            crossAxisAlignment: text.contains('\n') ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            spacing: 14,
            children: [
              IconBadge(icon, color),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    if (text.isNotEmpty) SelectableText(text, style: TextStyle(color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (warning != null) Padding(padding: const EdgeInsets.fromLTRB(18, 12, 18, 0), child: WarningText(warning)),
        if (note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
            child: Text(note, style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant)),
          ),
        const SizedBox(height: 6),
        if (first != null && main != null)
          MediaPair(
            icon: first.$1,
            label: first.$2,
            onTap: first.$3,
            mainIcon: main.$1,
            mainLabel: main.$2,
            onMain: main.$3,
          )
        else if (only != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(double.infinity, 52)),
              onPressed: only.$3,
              icon: LineIcon(only.$1, size: 20),
              label: Text(only.$2),
            ),
          ),
      ],
    );
  }
}

class _QrPainter extends CustomPainter {
  const _QrPainter(this.found, this.shown, this.color);
  final List<QrFound> found;
  final int shown;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, f) in found.indexed) {
      if (f.corners.length != 4) continue;
      final path = Path()..addPolygon([for (final c in f.corners) Offset(c.dx * size.width, c.dy * size.height)], true);
      canvas.drawPath(
        path,
        Paint()
          ..color = i == shown ? color : Colors.white70
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = i == shown ? 4 : 2,
      );
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.found != found || old.shown != shown;
}
