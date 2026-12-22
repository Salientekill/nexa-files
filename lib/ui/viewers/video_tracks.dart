import 'package:fvp/mdk.dart' as fvp;
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../widgets/line_icon.dart';

/// Legenda escolhida: desligada, arquivo .srt/.vtt ao lado do vídeo ou uma faixa embutida (índice >= 0).
const subtitleOff = -2;
const subtitleExternal = -1;

/// Valor devolvido pela folha quando o usuário toca em "Importar legenda…".
const subtitleImport = -3;

final _languages = <String, String Function(AppLocalizations)>{
  'por': (l) => l.viewerLangPortuguese,
  'pt': (l) => l.viewerLangPortuguese,
  'eng': (l) => l.viewerLangEnglish,
  'en': (l) => l.viewerLangEnglish,
  'spa': (l) => l.viewerLangSpanish,
  'es': (l) => l.viewerLangSpanish,
  'fre': (l) => l.viewerLangFrench,
  'fra': (l) => l.viewerLangFrench,
  'ger': (l) => l.viewerLangGerman,
  'deu': (l) => l.viewerLangGerman,
  'ita': (l) => l.viewerLangItalian,
  'jpn': (l) => l.viewerLangJapanese,
  'kor': (l) => l.viewerLangKorean,
  'chi': (l) => l.viewerLangChinese,
  'zho': (l) => l.viewerLangChinese,
  'rus': (l) => l.viewerLangRussian,
};

/// "Português · AC3 5.1" a partir dos metadados da faixa (título, idioma, codec, canais).
String trackLabel(fvp.StreamInfo s, int i, {String? codec, int channels = 0}) {
  final l = currentL10n;
  final title = s.metadata['title']?.trim();
  final lang = s.metadata['language']?.trim().toLowerCase();
  final name = (title != null && title.isNotEmpty)
      ? title
      : (_languages[lang]?.call(l) ?? (lang?.toUpperCase() ?? l.viewerTrackN(i + 1)));
  final details = [
    // Sem repetir o codec quando o título já o cita ("English AC3 · AC3").
    if (codec != null && codec.isNotEmpty && !name.toUpperCase().contains(codec.toUpperCase())) codec.toUpperCase(),
    if (channels == 1) l.viewerMono else if (channels == 2) l.viewerStereo else if (channels > 2) '${channels - 1}.1',
  ];
  return details.isEmpty ? name : '$name · ${details.join(' ')}';
}

/// Faixas disponíveis no arquivo aberto (só com o fvp; o player padrão não informa faixas).
class MediaTracks {
  const MediaTracks({this.audio = const [], this.subtitles = const []});
  final List<String> audio;
  final List<String> subtitles;

  static MediaTracks of(fvp.MediaInfo? info) {
    if (info == null) return const MediaTracks();
    final audio = info.audio ?? const [];
    final subs = info.subtitle ?? const [];
    return MediaTracks(
      audio: [
        for (var i = 0; i < audio.length; i++)
          trackLabel(audio[i], i, codec: audio[i].codec.codec, channels: audio[i].codec.channels),
      ],
      subtitles: [for (var i = 0; i < subs.length; i++) trackLabel(subs[i], i)],
    );
  }

  /// Faixa preferida: a primeira em português, senão a primeira.
  static int preferred(List<String> labels) {
    // Nome do idioma traduzido pelo app, ou 'Português' vindo do título da própria faixa.
    final pt = currentL10n.viewerLangPortuguese;
    final i = labels.indexWhere((l) => l.startsWith(pt) || l.startsWith('Português'));
    return i < 0 ? 0 : i;
  }

  /// Escolha (áudio, legenda) salva para o vídeo, se as faixas ainda existirem; senão null.
  (int, int)? saved(List<int>? s, {required bool hasExternal}) {
    if (s == null || s.length != 2) return null;
    final [a, sub] = s;
    final audioOk = a >= 0 && a < (audio.isEmpty ? 1 : audio.length);
    final subOk =
        sub == subtitleOff || (sub == subtitleExternal && hasExternal) || (sub >= 0 && sub < subtitles.length);
    return audioOk && subOk ? (a, sub) : null;
  }
}

/// Folha "Áudio e legendas". Devolve (áudio, legenda) escolhidos, ou null se fechou.
Future<(int, int)?> showTracksSheet(
  BuildContext context, {
  required MediaTracks tracks,
  required int audio,
  required int subtitle,
  required String? externalName,
}) {
  return showModalBottomSheet<(int, int)>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      Widget option(String label, bool selected, (int, int) value, {IconData? icon}) => ListTile(
        leading: LineIcon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded),
        title: Text(label),
        trailing: icon == null ? null : LineIcon(icon, size: 18),
        selected: selected,
        onTap: () => Navigator.pop(ctx, value),
      );
      final header = Theme.of(ctx).textTheme.titleSmall;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .8),
          child: ListView(
            shrinkWrap: true,
            children: [
              if (tracks.audio.length > 1) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                  child: Text(ctx.l10n.viewerAudio, style: header),
                ),
                for (var i = 0; i < tracks.audio.length; i++) option(tracks.audio[i], i == audio, (i, subtitle)),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Text(ctx.l10n.viewerSubtitles, style: header),
              ),
              option(ctx.l10n.viewerSubtitlesOff, subtitle == subtitleOff, (audio, subtitleOff)),
              if (externalName != null)
                option(externalName, subtitle == subtitleExternal, (
                  audio,
                  subtitleExternal,
                ), icon: Icons.description_rounded),
              for (var i = 0; i < tracks.subtitles.length; i++) option(tracks.subtitles[i], i == subtitle, (audio, i)),
              ListTile(
                leading: const LineIcon(Icons.file_open_rounded),
                title: Text(ctx.l10n.viewerImportSubtitleItem),
                subtitle: Text(ctx.l10n.viewerImportSubtitleHint),
                onTap: () => Navigator.pop(ctx, (audio, subtitleImport)),
              ),
            ],
          ),
        ),
      );
    },
  );
}

final _assEvent = RegExp(r'^\d+,-?\d+,[^,]*,[^,]*,-?\d+,-?\d+,-?\d+,[^,]*,');
final _assTags = RegExp(r'\{[^}]*\}');

/// Texto de legenda embutida pronto para exibir. Legendas em MKV chegam no formato de evento ASS
/// ("ordem,camada,estilo,nome,margens…,efeito,texto"), com tags {\i1} e quebras \N.
String cleanSubtitleLine(String line) => line
    .replaceFirst(_assEvent, '')
    .replaceAll(_assTags, '')
    .replaceAll(r'\N', '\n')
    .replaceAll(r'\n', '\n')
    .replaceAll(r'\h', ' ')
    .trim();
