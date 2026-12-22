import 'package:material_ui/material_ui.dart';

// Ícones de traço da identidade 1.13, numa grade de 24 × 24. As telas continuam pedindo um [IconData]: quem tem
// desenho aqui sai em traço, e quem não tem cai no ícone do Material. Ícone novo entra só nesta lista.

const _photo = 'M4 6h16v12H4zM9 10.5h.01M5 17l5-5 4 4 2-2 3 3';
const _video = 'M4 6h16v12H4zM10 9l5 3-5 3z';
const _document = 'M7 3h7l4 4v14H7zM14 3v4h4M10 12h5M10 16h5';
const _music = 'M15 5v10a3 3 0 1 1-3-3h3M15 5l4 1';
const _apps = 'M5 5h5v5H5zM14 5h5v5h-5zM5 14h5v5H5zM14 14h5v5h-5z';
const _zip = 'M6 3h12v18H6zM11 5h2M11 8h2M11 11h2M10 14h4v3h-4z';
const _trash = 'M5 7h14M9 7V5h6v2M7 7l1 12h8l1-12M10 11v5M14 11v5';
const _download = 'M12 4v11M7 10l5 5 5-5M5 20h14';
const _computer = 'M3 5h18v11H3zM9 20h6M12 16v4';
const _lock = 'M6 10h12v10H6zM9 10V7a3 3 0 0 1 6 0v3M12 14v2';
const _edit = 'M5 19l4-1 10-10-3-3L6 15zM14 6l3 3';
const _signal = 'M5 12a7 7 0 0 1 14 0M8.5 12a3.5 3.5 0 0 1 7 0M12 15v.01';
const _pie = 'M11 4a8 8 0 1 0 9 9h-9zM14 3v7h7a7 7 0 0 0-7-7z';
const _eye = 'M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12M12 9a3 3 0 1 0 0 6a3 3 0 1 0 0-6';
const _clock = 'M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16M12 8v4l3 2';
const _copy = 'M9 9h10v11H9zM15 9V4H5v11h4';
const _wand = 'M5 19L15 9M13 7l4 4M18 3v4M16 5h4M6 5v3M4.5 6.5h3M19 14v3M17.5 15.5h3';

final Map<IconData, String> _paths = {
  // Desenhos do quadro aprovado
  Icons.photo_rounded: _photo,
  Icons.image_rounded: _photo,
  Icons.videocam_rounded: _video,
  Icons.movie_rounded: _video,
  Icons.description_rounded: _document,
  Icons.music_note_rounded: _music,
  Icons.android_rounded: _apps,
  Icons.apps_rounded: _apps,
  Icons.folder_zip_rounded: _zip,
  Icons.cleaning_services_rounded: 'M14 4l-4 8M6 13h10l1 7H5zM9 20v-3M13 20v-3',
  Icons.cloud_rounded: 'M7 18a4 4 0 0 1-.5-8 6 6 0 0 1 11.5 1.5A3.5 3.5 0 0 1 17.5 18z',
  Icons.cloud_upload_rounded:
      'M7 18a4 4 0 0 1-.5-8 6 6 0 0 1 11.5 1.5A3.5 3.5 0 0 1 17.5 18zM12 15v-5M9.5 12.5L12 10l2.5 2.5',
  Icons.send_to_mobile_rounded: 'M4 12l16-8-6 16-3-6zM11 13l9-9',
  Icons.edit_note_rounded: _edit,
  Icons.delete_outline_rounded: _trash,
  Icons.delete_rounded: _trash,
  Icons.download_rounded: _download,
  Icons.computer_rounded: _computer,
  Icons.lock_rounded: _lock,
  Icons.widgets_rounded: 'M5 5h5v5H5zM14 5h5v5h-5zM5 14h5v5H5zM16.5 14v5M14 16.5h5',
  Icons.dns_rounded: 'M4 5h16v6H4zM4 13h16v6H4zM8 8h.01M8 16h.01',
  Icons.wifi_rounded: _signal,
  Icons.translate_rounded: 'M4 5h8M8 3v2M6 5c0 4 3 7 6 8M11 5c0 4-3 7-6 8M13 20l4-9 4 9M14.5 17h5',
  Icons.palette_rounded:
      'M12 3a9 9 0 1 0 0 18c1 0 1.5-.7 1.5-1.5S13 18 13 17s.7-1.5 1.5-1.5H17a4 4 0 0 0 4-4C21 6.6 17 3 12 3'
      'M8 10h.01M12 7h.01M16 10h.01',
  Icons.visibility_rounded: _eye,
  Icons.save_alt_rounded: 'M5 4h11l3 3v13H5zM8 4v5h7V4M8 20v-6h8v6',
  Icons.home_rounded: 'M4 11l8-6 8 6v8H4z',
  Icons.folder_rounded: 'M3 8a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z',
  Icons.pie_chart_rounded: 'M12 4a8 8 0 1 0 8 8h-8z',
  Icons.wifi_tethering_rounded: _signal,
  Icons.menu_rounded: 'M4 7h16M4 12h16M4 17h16',
  Icons.search_rounded: 'M11 5a6 6 0 1 0 0 12a6 6 0 1 0 0-12M16 16l4 4',
  Icons.arrow_back_rounded: 'M15 5l-7 7 7 7',
  Icons.close_rounded: 'M6 6l12 12M18 6L6 18',
  Icons.check_rounded: 'M5 12l5 5 9-10',
  Icons.select_all_rounded: 'M4 4h16v16H4zM8 12l3 3 5-6',
  Icons.copy_rounded: 'M8 8h11v11H8zM5 16V5h11',
  Icons.drive_file_move_rounded:
      'M3 8a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2zM10 13h6M14 11l2 2-2 2',
  Icons.drive_file_rename_outline_rounded: 'M4 20h16M6 16l9-9 3 3-9 9H6z',
  Icons.open_in_new_rounded: 'M14 4h6v6M20 4l-9 9M18 14v6H4V6h6',
  Icons.share_rounded: 'M4 10a2 2 0 1 0 0 4a2 2 0 1 0 0-4M16 4a2 2 0 1 0 0 4a2 2 0 1 0 0-4M16 16a2 2 0 1 0 0 4a2 2 0 1 0 0-4M6 11l8-4M6 13l8 4',
  Icons.info_outline_rounded: 'M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18M12 11v6M12 7.5h.01',
  Icons.add_rounded: 'M12 5v14M5 12h14',
  Icons.refresh_rounded: 'M20 12a8 8 0 0 1-16 0a8 8 0 0 1 13.7-5.6M20 4v4h-4',
  Icons.smartphone_rounded: 'M7 3h10v18H7zM11 18h2',
  Icons.sd_card_rounded: 'M7 3h8l4 4v14H7zM10 6v3M13 6v3',
  Icons.chevron_right_rounded: 'M9 6l6 6-6 6',
  Icons.language_rounded: 'M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18M3 12h18M12 3c3 3 3 15 0 18M12 3c-3 3-3 15 0 18',
  Icons.chat_rounded: 'M5 18l1.5-3.5A7 7 0 1 1 9 18z',
  Icons.info_rounded: 'M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18M12 11v6M12 7.5h.01',
  Icons.play_circle_rounded: _video,
  Icons.shield_rounded: _lock,
  Icons.tune_rounded: 'M12 9a3 3 0 1 0 0 6a3 3 0 1 0 0-6M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9l2.1 2.1M17 17l2.1 2.1M4.9 19.1L7 17M17 7l2.1-2.1',
  // Mesma linguagem, para o que o quadro não mostra
  Icons.more_horiz_rounded: 'M6 12h.01M12 12h.01M18 12h.01',
  Icons.content_cut_rounded:
      'M7 4l8 12M17 4L9 16M8 15a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5M16 15a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5',
  Icons.link_rounded: 'M10 14l4-4M8.5 11.5L6 14a3 3 0 0 0 4 4l2.5-2.5M15.5 12.5L18 10a3 3 0 0 0-4-4l-2.5 2.5',
  Icons.visibility_off_rounded: 'M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12M4 20L20 4',
  Icons.tab_rounded: 'M4 5h16v14H4zM12 5v4h8',
  Icons.create_new_folder_rounded:
      'M3 8a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2zM12 10.5v5M9.5 13h5',
  Icons.note_add_rounded: 'M7 3h7l4 4v14H7zM14 3v4h4M12 10.5v6M9 13.5h6',
  Icons.code_rounded: 'M9 7l-5 5 5 5M15 7l5 5-5 5',
  Icons.insert_drive_file_rounded: 'M7 3h7l4 4v14H7zM14 3v4h4',
  Icons.picture_as_pdf_rounded: _document,
  Icons.history_rounded: _clock,
  Icons.burst_mode_rounded: 'M8 4h12v11H8zM10 13l3-3 2.5 2.5L18 10M16 19H4V8',
  Icons.layers_clear_rounded: 'M12 4l8 4.5-8 4.5-8-4.5zM4 13l8 4.5 8-4.5',
  Icons.delete_sweep_rounded: _trash,
  Icons.view_list_rounded: 'M4 6h16M4 12h16M4 18h16',
  Icons.grid_view_rounded: _apps,
  Icons.donut_large_rounded: _pie,
  Icons.folder_copy_rounded: 'M7 8V6h4l1.5 1.5H20V15h-2M4 9h4l1.5 1.5H17V19H4z',
  Icons.file_copy_rounded: _copy,
  Icons.sd_card_alert_rounded: 'M7 3h7l4 4v14H7zM14 3v4h4M12 10v7M9.5 14.5L12 17l2.5-2.5',
  Icons.radar_rounded: 'M12 4a8 8 0 1 0 8 8M12 8a4 4 0 1 0 4 4M12 12l6-6',
  Icons.live_tv_rounded: 'M4 8h16v11H4zM8 4l4 4 4-4M10.5 11l4 2.5-4 2.5z',
  Icons.cast_rounded: 'M4 9V6h16v12h-6M4 12a6 6 0 0 1 6 6M4 15a3 3 0 0 1 3 3M4 18v.01',
  Icons.gif_box_rounded: 'M4 5h16v14H4zM10 10H7v4h3v-2M13 10v4M19 10h-3v4M16 12h2',
  Icons.movie_filter_rounded: 'M4 8h16v11H4zM4 8l2-4M9 8l2-4M14 8l2-4M19 8l1-2',
  Icons.video_library_rounded: 'M8 4h12v11H8zM12.5 7l4 2.5-4 2.5zM16 19H4V8',
  Icons.movie_edit: 'M20 10V6H4v12h7M10 9l4 2.5-4 2.5zM14 20l1-3 5-5 2 2-5 5z',
  Icons.auto_fix_high_rounded: _wand,
  Icons.auto_awesome_rounded: 'M10 5l1.8 5.2L17 12l-5.2 1.8L10 19l-1.8-5.2L3 12l5.2-1.8zM18 4v4M16 6h4',
  Icons.merge_type_rounded: 'M12 20v-7L6 6M12 13l6-7M6 10V6h4M14 6h4v4',
  Icons.settings_rounded: 'M4 7h9M17 7h3M15 5v4M4 12h3M11 12h9M9 10v4M4 17h9M17 17h3M15 15v4',
  Icons.star_rounded: 'M12 4l2.5 5 5.5.8-4 3.9.9 5.5-4.9-2.6-4.9 2.6.9-5.5-4-3.9 5.5-.8z',
  Icons.lan_rounded: 'M9 4h6v5H9zM4 15h6v5H4zM14 15h6v5h-6zM12 9v3M7 15v-3h10v3',
};

@visibleForTesting
Map<IconData, String> get lineIconPaths => _paths;

/// [icon] em traço de 1,8 (na grade de 24), ou o ícone do Material quando não há desenho.
class LineIcon extends StatelessWidget {
  const LineIcon(this.icon, {super.key, this.size = 24, this.color, this.stroke = 1.8});
  final IconData icon;
  final double size;
  final Color? color;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? IconTheme.of(context).color ?? Theme.of(context).colorScheme.onSurface;
    final data = _paths[icon];
    if (data == null) return Icon(icon, size: size, color: ink);
    return CustomPaint(size: Size.square(size), painter: _LinePainter(data, ink, stroke));
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter(this.data, this.color, this.stroke);
  final String data;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
      svgPath(data),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.data != data || old.color != color || old.stroke != stroke;
}

final _cache = <String, Path>{};
final _tokens = RegExp(r'([a-zA-Z])|(-?(?:\d+\.\d+|\.\d+|\d+))');

/// `d` de um SVG como [Path]: M, L, H, V, C, S, A e Z, absolutos ou relativos. Só para desenhos do próprio app.
Path svgPath(String d) => _cache[d] ??= _parse(d);

Path _parse(String d) {
  final path = Path();
  final tokens = [for (final m in _tokens.allMatches(d)) m[0]!];
  var i = 0;
  var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0;
  var ctrlX = 0.0, ctrlY = 0.0; // 2º ponto de controle da última curva, espelhado pelo S
  var cmd = '';
  double next() => double.parse(tokens[i++]);
  while (i < tokens.length) {
    if (RegExp('[a-zA-Z]').hasMatch(tokens[i])) cmd = tokens[i++];
    final rel = cmd == cmd.toLowerCase();
    final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
    final op = cmd.toUpperCase();
    switch (op) {
      case 'M':
        x = ox + next();
        y = oy + next();
        path.moveTo(x, y);
        startX = x;
        startY = y;
        cmd = rel ? 'l' : 'L'; // pares seguintes são linhas
      case 'L':
        x = ox + next();
        y = oy + next();
        path.lineTo(x, y);
      case 'H':
        x = ox + next();
        path.lineTo(x, y);
      case 'V':
        y = oy + next();
        path.lineTo(x, y);
      case 'C' || 'S':
        final x1 = op == 'C' ? ox + next() : 2 * x - ctrlX;
        final y1 = op == 'C' ? oy + next() : 2 * y - ctrlY;
        ctrlX = ox + next();
        ctrlY = oy + next();
        x = ox + next();
        y = oy + next();
        path.cubicTo(x1, y1, ctrlX, ctrlY, x, y);
      case 'A':
        final radius = Radius.elliptical(next(), next());
        final rotation = next();
        final large = next() != 0, clockwise = next() != 0;
        x = ox + next();
        y = oy + next();
        path.arcToPoint(Offset(x, y), radius: radius, rotation: rotation, largeArc: large, clockwise: clockwise);
      case 'Z':
        path.close();
        x = startX;
        y = startY;
      default:
        throw FormatException('Comando de SVG não suportado: $cmd', d);
    }
    if (op != 'C' && op != 'S') {
      ctrlX = x;
      ctrlY = y;
    }
  }
  return path;
}
