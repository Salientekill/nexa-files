// Filtro de áudio do FFmpeg aplicado pelo player (propriedade "audio.avfilter" do MDK):
// equalizador, volume acima de 100% e atraso do áudio, como no MX Player.

const eqBands = [60, 230, 910, 3600, 14000]; // Hz

class EqPreset {
  const EqPreset(this.name, this.gains);
  final String name;
  final List<int> gains; // dB por banda de [eqBands]
}

const eqPresets = [
  EqPreset('Normal', [0, 0, 0, 0, 0]),
  EqPreset('Graves', [6, 4, 0, 0, 0]),
  EqPreset('Vocal', [-2, 0, 4, 3, 0]),
  EqPreset('Agudos', [0, 0, 0, 4, 6]),
  EqPreset('Rock', [5, 3, -2, 3, 5]),
  EqPreset('Pop', [-1, 2, 4, 2, -1]),
  EqPreset('Clássico', [4, 2, -1, 2, 4]),
  EqPreset('Noite (menos graves)', [-6, -3, 0, 1, 0]),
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
