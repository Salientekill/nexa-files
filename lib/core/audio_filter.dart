import 'dart:math' as math;

import '../l10n/l10n.dart';

// Filtro de áudio do FFmpeg aplicado pelo player (propriedade "audio.avfilter" do MDK):
// equalizador, volume acima de 100% e atraso do áudio, como no MX Player.

const eqBands = [60, 230, 910, 3600, 14000]; // Hz

class EqPreset {
  const EqPreset(this.id, this.gains);
  final String id;
  String get name => switch (id) {
    'bass' => currentL10n.coreEqBass,
    'vocal' => currentL10n.coreEqVocal,
    'treble' => currentL10n.coreEqTreble,
    'rock' => currentL10n.coreEqRock,
    'pop' => currentL10n.coreEqPop,
    'classical' => currentL10n.coreEqClassical,
    'night' => currentL10n.coreEqNight,
    _ => currentL10n.coreEqNormal,
  };
  final List<int> gains; // dB por banda de [eqBands]
}

const eqPresets = [
  EqPreset('normal', [0, 0, 0, 0, 0]),
  EqPreset('bass', [6, 4, 0, 0, 0]),
  EqPreset('vocal', [-2, 0, 4, 3, 0]),
  EqPreset('treble', [0, 0, 0, 4, 6]),
  EqPreset('rock', [5, 3, -2, 3, 5]),
  EqPreset('pop', [-1, 2, 4, 2, -1]),
  EqPreset('classical', [4, 2, -1, 2, 4]),
  EqPreset('night', [-6, -3, 0, 1, 0]),
];

/// Grafo de filtros para o MDK; vazio = áudio original.
/// [delayMs] > 0 atrasa o áudio (para quando ele chega antes da imagem).
/// shortcut: só atraso positivo; adiantar o áudio exigiria atrasar o vídeo, o que o MDK não expõe.
String audioFilterGraph({List<int> gains = const [0, 0, 0, 0, 0], double boost = 1, int delayMs = 0}) {
  final parts = <String>[
    if (delayMs > 0) 'adelay=$delayMs:all=1',
    for (var i = 0; i < eqBands.length && i < gains.length; i++)
      if (gains[i] != 0) 'equalizer=f=${eqBands[i]}:t=o:w=1.5:g=${gains[i]}',
    if (boost != 1) 'volume=${boost.toStringAsFixed(2)}',
    // Com reforço, o limitador evita a distorção dos picos.
    if (boost > 1) 'alimiter=limit=0.95',
  ];
  return parts.join(',');
}

/// Fator de volume do ReplayGain da faixa ("-6.5 dB"), para músicas soarem com o mesmo volume.
/// Sem a tag, 1. Limitado a ±15 dB contra tags estragadas.
double replayGainFactor(Map<String, String> tags) {
  final raw = tags['replaygain_track_gain'] ?? tags['r128_track_gain'];
  if (raw == null) return 1;
  final m = RegExp(r'[-+]?\d+(?:[.,]\d+)?').firstMatch(raw);
  if (m == null) return 1;
  var db = double.parse(m.group(0)!.replaceAll(',', '.'));
  if (!tags.containsKey('replaygain_track_gain')) db /= 256; // R128 (Opus): inteiro em 1/256 dB
  return math.pow(10, db.clamp(-15, 15) / 20).toDouble();
}
