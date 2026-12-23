import 'dart:async';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/scan/scan_session.dart';
import '../../core/scan/sheet_detect.dart';
import '../../l10n/l10n.dart';
import '../widgets/common.dart';
import '../widgets/error_text.dart';
import '../widgets/line_icon.dart';
import 'corners_page.dart';
import 'scan_flow.dart';
import 'scan_pages_page.dart';

/// Decide a hora da foto automática: folha parada por um tempo, e uma foto só por folha.
class AutoShutter {
  static const _still = .02, _frames = 6, _moved = .12;

  Quad? _last, _taken;
  int _steady = 0, _missing = 0;

  /// Quadro novo da câmera. Verdadeiro = fotografar agora.
  bool onFrame(Quad? q) {
    if (q == null) {
      _last = null;
      _steady = 0;
      if (++_missing >= 3) _taken = null; // trocaram a folha
      return false;
    }
    _missing = 0;
    if (_taken case final t? when quadShift(t, q) > _moved) _taken = null;
    final last = _last;
    _last = q;
    _steady = last != null && quadShift(last, q) < _still ? _steady + 1 : 0;
    if (_taken != null || _steady < _frames) return false;
    taken();
    return true;
  }

  /// A folha atual já foi fotografada (também pelo botão).
  void taken() {
    _taken = _last;
    _steady = 0;
  }

  bool get waiting => _taken == null && _last != null;
}

class ScanCameraPage extends StatefulWidget {
  const ScanCameraPage({super.key, required this.session, required this.dir});
  final ScanSession session;
  final String dir;

  @override
  State<ScanCameraPage> createState() => _ScanCameraPageState();
}

class _ScanCameraPageState extends State<ScanCameraPage> with WidgetsBindingObserver {
  static const _blue = Color(0xFF6CB4FF);

  PermissionStatus? _permission;
  MethodChannel? _camera;
  String? _error;
  bool _torch = false, _hasTorch = false, _auto = true, _busy = false, _flash = false;
  Quad? _quad;
  final _shutter = AutoShutter();

  ScanSession get _session => widget.session;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
    _ask();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setPreferredOrientations(const []);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Voltou das configurações do Android, onde pode ter liberado a câmera.
    if (state == AppLifecycleState.resumed && _permission != null && !_permission!.isGranted) {
      // Só interessa se liberou: aqui o Android não diz mais que foi negada de vez, e o botão deixaria de funcionar.
      Permission.camera.status.then((s) => mounted && s.isGranted ? setState(() => _permission = s) : null);
    }
  }

  Future<void> _ask() async {
    final s = await Permission.camera.request();
    if (mounted) setState(() => _permission = s);
  }

  void _created(int id) {
    final channel = _camera = MethodChannel('nexa/scan_camera_$id');
    channel.setMethodCallHandler((call) async {
      if (!mounted) return;
      switch (call.method) {
        case 'ready':
          setState(() {
            _error = null;
            _hasTorch = (call.arguments as Map)['torch'] == true;
          });
        case 'error':
          setState(() => _error = '${call.arguments}');
        case 'frame':
          await _frame(call.arguments as Map);
      }
    });
  }

  /// O próximo quadro só vem quando este termina.
  Future<void> _frame(Map<Object?, Object?> f) async {
    if (_busy || !(ModalRoute.of(context)?.isCurrent ?? false)) {
      return Future.delayed(const Duration(milliseconds: 200));
    }
    final y = f['y']! as Uint8List, w = f['w']! as int, h = f['h']! as int, turns = f['turns']! as int;
    final q = await _detectFrame(y, w, h, turns);
    if (!mounted || _busy) return;
    setState(() => _quad = q);
    if (_shutter.onFrame(q) && _auto) unawaited(_take());
  }

  static Future<Quad?> _detectFrame(Uint8List y, int w, int h, int turns) =>
      Isolate.run(() => detectSheet(shrinkLuma(y, w, h, w, turns: turns)));

  Future<void> _take() async {
    final camera = _camera;
    if (_busy || camera == null || _error != null) return;
    _shutter.taken();
    setState(() {
      _busy = true;
      _flash = true;
    });
    unawaited(HapticFeedback.mediumImpact());
    Timer(const Duration(milliseconds: 120), () => mounted ? setState(() => _flash = false) : null);
    final retaking = _session.retake != null;
    try {
      final path = _session.nextPhoto();
      await camera.invokeMethod<void>('take', {'path': path});
      final page = await _session.add(path);
      if (!mounted) return;
      if (page.found == null) await editCorners(context, _session, page);
      if (retaking && mounted) await _openPages();
    } on Object catch (e) {
      if (mounted) showSnack(context, context.l10n.scanPhotoFailed(describeError(e)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _gallery() async {
    if (await addScanPhotos(context, _session) && mounted) await _openPages();
  }

  Future<void> _openPages() async {
    if (_torch) _setTorch(false);
    _session.retake = null; // saiu sem refazer: a próxima foto é página nova
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ScanPagesPage(session: _session, dir: widget.dir, camera: true),
      ),
    );
    if (!mounted) return;
    if (saved == true) return Navigator.of(context).pop();
    setState(() => _quad = null);
  }

  void _setTorch(bool on) {
    setState(() => _torch = on);
    _camera?.invokeMethod<void>('torch', on);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await confirmDiscardScan(context, _session)) nav.pop();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
            child: IconTheme(
              data: const IconThemeData(color: Colors.white),
              child: Column(
                children: [
                  _topBar(l),
                  Expanded(child: _body(l)),
                  _bottomBar(l),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar(AppLocalizations l) => SizedBox(
    height: 56,
    child: Row(
      children: [
        const SizedBox(width: 4),
        IconButton(
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const LineIcon(Icons.close_rounded),
        ),
        const Spacer(),
        if (_hasTorch)
          IconButton(
            tooltip: l.scanTorch,
            isSelected: _torch,
            onPressed: () => _setTorch(!_torch),
            icon: LineIcon(Icons.bolt_rounded, color: _torch ? _blue : Colors.white),
          ),
        Semantics(
          toggled: _auto,
          child: TextButton(
            style: TextButton.styleFrom(
              backgroundColor: _auto ? const Color(0xFF12263D) : const Color(0xFF151515),
              foregroundColor: _auto ? _blue : const Color(0xFFA3A3A3),
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            onPressed: () => setState(() => _auto = !_auto),
            child: Text(_auto ? l.scanAuto : l.scanManual),
          ),
        ),
        const SizedBox(width: 12),
      ],
    ),
  );

  Widget _body(AppLocalizations l) {
    final permission = _permission;
    if (permission == null) return const SizedBox.shrink();
    if (!permission.isGranted) {
      return _dark(
        EmptyState(
          icon: Icons.photo_camera_rounded,
          title: l.scanPermissionTitle,
          message: l.scanPermissionMessage,
          action: FilledButton(
            onPressed: permission.isPermanentlyDenied ? openAppSettings : _ask,
            child: Text(l.scanPermissionAllow),
          ),
        ),
      );
    }
    if (_error != null) {
      return _dark(
        EmptyState(
          icon: Icons.photo_camera_rounded,
          title: l.scanNoCamera,
          message: l.scanNoCameraHint,
          action: FilledButton(onPressed: _gallery, child: Text(l.scanPickPhotos)),
        ),
      );
    }
    final text = switch (_quad) {
      _ when _busy => null,
      null => l.scanLooking,
      _ when _auto && _shutter.waiting => l.scanHold,
      _ => null,
    };
    return Stack(
      alignment: Alignment.center,
      children: [
        AspectRatio(
          aspectRatio: 3 / 4,
          child: LayoutBuilder(
            builder: (_, box) => GestureDetector(
              onTapUp: (d) => _camera?.invokeMethod<void>('focus', {
                'x': d.localPosition.dx / box.maxWidth,
                'y': d.localPosition.dy / box.maxHeight,
              }),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AndroidView(viewType: 'nexa/scan_camera', onPlatformViewCreated: _created),
                  IgnorePointer(child: _Outline(quad: _quad)),
                  if (_flash) const ColoredBox(color: Colors.white54),
                  Positioned(bottom: 16, left: 16, right: 16, child: Center(child: _hint(text))),
                ],
              ),
            ),
          ),
        ),
        if (_busy) const CircularProgressIndicator(color: _blue),
      ],
    );
  }

  Widget _hint(String? text) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 150),
    child: text == null
        ? const SizedBox.shrink()
        : Container(
            key: ValueKey(text),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(20)),
            child: Text(
              text,
              style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
  );

  /// A câmera é sempre preta, também no tema claro.
  Widget _dark(Widget child) => Theme(
    data: Theme.of(context).copyWith(
      textTheme: Theme.of(context).textTheme.apply(bodyColor: Colors.white, displayColor: Colors.white),
      colorScheme: const ColorScheme.dark(
        primary: _blue,
        onPrimary: Color(0xFF04111F),
        surfaceContainerHigh: Color(0xFF151515),
        onSurfaceVariant: Color(0xFFA3A3A3),
      ),
    ),
    child: DefaultTextStyle.merge(
      style: const TextStyle(color: Colors.white),
      child: child,
    ),
  );

  Widget _bottomBar(AppLocalizations l) => Padding(
    padding: const EdgeInsets.fromLTRB(28, 12, 28, 20),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        SizedBox.square(
          dimension: 56,
          child: IconButton(
            tooltip: l.scanPickPhotos,
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFF151515),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Color(0xFF262626)),
              ),
            ),
            onPressed: _busy ? null : _gallery,
            icon: const LineIcon(Icons.image_rounded, color: Colors.white),
          ),
        ),
        Semantics(
          button: true,
          label: l.scanTake,
          child: GestureDetector(
            onTap: _take,
            child: Container(
              width: 74,
              height: 74,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(shape: BoxShape.circle, color: _busy ? Colors.white38 : Colors.white),
              ),
            ),
          ),
        ),
        SizedBox(
          width: 56,
          height: 64,
          child: ListenableBuilder(
            listenable: _session,
            builder: (context, _) {
              if (_session.pages.isEmpty) return const SizedBox.shrink();
              final preview = _session.pages.last.preview, n = _session.pages.length;
              return Semantics(
                button: true,
                label: l.scanPagesCount(n),
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: _busy ? null : _openPages,
                  child: Badge(
                    label: Text('$n'),
                    largeSize: 24,
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    backgroundColor: _blue,
                    textColor: const Color(0xFF04111F),
                    textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    child: Container(
                      width: 48,
                      height: 62,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: const Color(0xFF262626),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: preview == null ? null : Image.memory(preview, fit: BoxFit.cover, cacheWidth: 160),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

/// Contorno azul da folha, deslizando de um quadro para o outro.
class _Outline extends ImplicitlyAnimatedWidget {
  const _Outline({required this.quad}) : super(duration: const Duration(milliseconds: 120));
  final Quad? quad;

  @override
  AnimatedWidgetBaseState<_Outline> createState() => _OutlineState();
}

class _QuadTween extends Tween<List<Offset>> {
  _QuadTween({super.begin});

  @override
  List<Offset> lerp(double t) => [for (var i = 0; i < 4; i++) Offset.lerp(begin![i], end![i], t)!];
}

class _OutlineState extends AnimatedWidgetBaseState<_Outline> {
  _QuadTween? _tween;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    final q = widget.quad;
    if (q == null) {
      _tween = null;
      return;
    }
    final to = [for (final p in q) Offset(p.x, p.y)];
    _tween = visitor(_tween, to, (v) => _QuadTween(begin: v as List<Offset>)) as _QuadTween?;
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.quad == null ? null : _tween?.evaluate(animation);
    return CustomPaint(painter: q == null ? null : _OutlinePainter(q));
  }
}

class _OutlinePainter extends CustomPainter {
  const _OutlinePainter(this.quad);
  final List<Offset> quad;

  @override
  void paint(Canvas canvas, Size size) {
    const blue = Color(0xFF6CB4FF);
    final pts = [for (final p in quad) Offset(p.dx * size.width, p.dy * size.height)];
    final path = Path()..addPolygon(pts, true);
    canvas
      ..drawPath(path, Paint()..color = blue.withValues(alpha: .18))
      ..drawPath(
        path,
        Paint()
          ..color = blue
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 3,
      );
    for (final p in pts) {
      canvas.drawCircle(p, 6, Paint()..color = blue);
    }
  }

  @override
  bool shouldRepaint(_OutlinePainter old) => old.quad != quad;
}
