import 'package:fvp/mdk.dart' as fvp;
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/audio_filter.dart';
import '../../l10n/l10n.dart';
import 'video_controls.dart' show formatClock;
import '../widgets/line_icon.dart';

// Diálogos do menu "Mais" do player de vídeo (recursos do MX Player).

String formatDelay(Duration d) {
  final s = d.inMilliseconds / 1000;
  final n = s.toStringAsFixed(1);
  return '${s > 0 ? '+' : ''}${isPortuguese ? n.replaceAll('.', ',') : n} s';
}

/// Ajusta um atraso com botões de ±0,1 s e ±1 s. [onChange] aplica na hora, para ouvir/ver o efeito.
Future<void> showDelayDialog(
  BuildContext context, {
  required String title,
  required String hint,
  required Duration initial,
  required ValueChanged<Duration> onChange,
  bool allowNegative = true,
}) => showDialog<void>(
  context: context,
  builder: (ctx) {
    var value = initial;
    return StatefulBuilder(
      builder: (ctx, setState) {
        void add(int ms) {
          var next = value + Duration(milliseconds: ms);
          if (!allowNegative && next.isNegative) next = Duration.zero;
          if (next.inSeconds.abs() > 30) return;
          setState(() => value = next);
          onChange(next);
        }

        Widget step(String label, int ms) => OutlinedButton(onPressed: () => add(ms), child: Text(label));
        return AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(formatDelay(value), style: Theme.of(ctx).textTheme.headlineMedium),
              const SizedBox(height: 4),
              Text(hint, textAlign: TextAlign.center, style: Theme.of(ctx).textTheme.bodySmall),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  step('-1 s', -1000),
                  for (final ms in const [-100, 100]) step(formatDelay(Duration(milliseconds: ms)), ms),
                  step('+1 s', 1000),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                setState(() => value = Duration.zero);
                onChange(Duration.zero);
              },
              child: Text(ctx.l10n.viewerReset),
            ),
            FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.l10n.ok)),
          ],
        );
      },
    );
  },
);

const subtitleColors = [0xFFFFFFFF, 0xFFFFEB3B, 0xFF80DEEA, 0xFFA5D6A7, 0xFFFFAB91];

/// Tamanho, cor e fundo das legendas; salvo nas configurações (vale para todos os vídeos).
Future<void> showSubtitleStyleSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  builder: (ctx) => ListenableBuilder(
    listenable: AppState.instance,
    builder: (ctx, _) {
      final app = AppState.instance;
      final s = app.settings;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ctx.l10n.viewerSubtitleStyle, style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                color: Colors.black,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    color: s.subtitleBox ? Colors.black54 : null,
                    child: Text(
                      ctx.l10n.viewerSubtitleSample,
                      style: TextStyle(color: Color(s.subtitleColor), fontSize: 18 * s.subtitleScale),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(ctx.l10n.viewerSizePercent((s.subtitleScale * 100).round())),
              Slider(
                value: s.subtitleScale,
                min: .6,
                max: 2.2,
                divisions: 16,
                onChanged: (v) => app.updateSettings(s.copyWith(subtitleScale: v)),
              ),
              Row(
                children: [
                  for (final c in subtitleColors)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => app.updateSettings(s.copyWith(subtitleColor: c)),
                        child: CircleAvatar(
                          radius: 18,
                          backgroundColor: Color(c),
                          child: c == s.subtitleColor ? const LineIcon(Icons.check_rounded, color: Colors.black) : null,
                        ),
                      ),
                    ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(ctx.l10n.viewerSubtitleBox),
                value: s.subtitleBox,
                onChanged: (v) => app.updateSettings(s.copyWith(subtitleBox: v)),
              ),
            ],
          ),
        ),
      );
    },
  ),
);

/// Equalizador (predefinições) e reforço de volume até 200%.
Future<void> showAudioSheet(
  BuildContext context, {
  required int preset,
  required double boost,
  required void Function(int preset, double boost) onChange,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  builder: (ctx) {
    var p = preset;
    var b = boost;
    return StatefulBuilder(
      builder: (ctx, setState) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ctx.l10n.viewerEqualizer, style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (i, e) in eqPresets.indexed)
                    ChoiceChip(
                      label: Text(e.name),
                      selected: i == p,
                      onSelected: (_) {
                        setState(() => p = i);
                        onChange(p, b);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                b > 1
                    ? ctx.l10n.viewerVolumeBoosted((b * 100).round())
                    : ctx.l10n.viewerVolumePercent((b * 100).round()),
              ),
              Slider(
                value: b,
                min: .5,
                max: 2,
                divisions: 15,
                onChanged: (v) {
                  setState(() => b = v);
                  onChange(p, b);
                },
              ),
            ],
          ),
        ),
      ),
    );
  },
);

/// Brilho, contraste e saturação da imagem (-1..1, 0 = original).
Future<void> showColorSheet(
  BuildContext context, {
  required (double, double, double) initial,
  required void Function(double brightness, double contrast, double saturation) onChange,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  builder: (ctx) {
    var (br, co, sa) = initial;
    return StatefulBuilder(
      builder: (ctx, setState) {
        Widget slider(String label, double v, ValueChanged<double> set) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$label: ${(v * 100).round()}'),
            Slider(
              value: v,
              min: -1,
              max: 1,
              divisions: 40,
              onChanged: (x) {
                setState(() => set(x));
                onChange(br, co, sa);
              },
            ),
          ],
        );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ctx.l10n.viewerVideoColors, style: Theme.of(ctx).textTheme.titleLarge),
                slider(ctx.l10n.viewerBrightness, br, (x) => br = x),
                slider(ctx.l10n.viewerContrast, co, (x) => co = x),
                slider(ctx.l10n.viewerSaturation, sa, (x) => sa = x),
                TextButton(
                  onPressed: () {
                    setState(() => br = co = sa = 0);
                    onChange(0, 0, 0);
                  },
                  child: Text(ctx.l10n.viewerRestore),
                ),
              ],
            ),
          ),
        );
      },
    );
  },
);

/// Timer para parar: minutos, -1 = no fim do vídeo (ou da faixa, com [endLabel]), 0 = desligar.
Future<int?> pickSleepTimer(BuildContext context, {required bool active, String? endLabel}) =>
    showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final m in [15, 30, 45, 60, 90])
              ListTile(title: Text(ctx.l10n.viewerNMinutes(m)), onTap: () => Navigator.pop(ctx, m)),
            ListTile(title: Text(endLabel ?? ctx.l10n.viewerSleepEndOfThisVideo), onTap: () => Navigator.pop(ctx, -1)),
            if (active)
              ListTile(
                leading: const LineIcon(Icons.timer_off_rounded),
                title: Text(ctx.l10n.viewerSleepTurnOff),
                onTap: () => Navigator.pop(ctx, 0),
              ),
          ],
        ),
      ),
    );

/// Informações técnicas do arquivo (formato, codecs, resolução, faixas), como no MX Player.
String? _formatName(String? format, String name) {
  if (format == null || !format.contains(',')) return format?.toUpperCase();
  final dot = name.lastIndexOf('.');
  return dot < 0 ? format.split(',').first.toUpperCase() : name.substring(dot + 1).toUpperCase();
}

Future<void> showMediaInfoSheet(BuildContext context, fvp.MediaInfo? info, String name) {
  final l = context.l10n;
  String? lang(Map<String, String> m) => m['language'] ?? m['LANGUAGE'];
  String kbps(int b) => b > 0 ? '${(b / 1000).round()} kbps' : '';
  String join(List<String?> parts) => parts.where((p) => p != null && p.isNotEmpty).join(' · ');
  final rows = <(String, String)>[
    (l.viewerInfoFile, name),
    if (info != null) ...[
      (
        l.viewerInfoFormat,
        // O ffmpeg dá a família inteira ("mov,mp4,m4a,…"): mostra a extensão. A taxa total do libmdk vem errada.
        join([_formatName(info.format, name), formatClock(Duration(milliseconds: info.duration))]),
      ),
      for (final v in info.video ?? const <fvp.VideoStreamInfo>[])
        (
          l.viewerInfoVideo,
          join([
            v.codec.codec.toUpperCase(),
            '${v.codec.width}×${v.codec.height}',
            if (v.codec.frameRate > 0) '${v.codec.frameRate.toStringAsFixed(v.codec.frameRate % 1 == 0 ? 0 : 2)} fps',
            kbps(v.codec.bitRate),
          ]),
        ),
      for (final a in info.audio ?? const <fvp.AudioStreamInfo>[])
        (
          l.viewerInfoAudio,
          join([
            a.codec.codec.toUpperCase(),
            if (a.codec.channels > 0) '${a.codec.channels} ch',
            if (a.codec.sampleRate > 0) '${a.codec.sampleRate} Hz',
            kbps(a.codec.bitRate),
            lang(a.metadata),
          ]),
        ),
      for (final t in info.subtitle ?? const <fvp.SubtitleStreamInfo>[])
        (l.viewerInfoSubtitle, join([t.codec.codec.toUpperCase(), lang(t.metadata), t.metadata['title']])),
    ],
  ];
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(l.viewerMediaInfo, style: Theme.of(ctx).textTheme.titleLarge)),
            for (final (k, v) in rows) ListTile(dense: true, title: Text(k), subtitle: SelectableText(v)),
          ],
        ),
      ),
    ),
  );
}
