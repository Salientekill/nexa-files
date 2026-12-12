import 'package:material_ui/material_ui.dart';

/// Categoria de arquivo. A cor segue a categoria (nunca a posição num ranking)
/// e vem da paleta categórica validada para daltonismo nos temas claro e escuro.
enum FileKind {
  image(
    'Imagens',
    Icons.image_rounded,
    Color(0xFFEB6834),
    Color(0xFFD95926),
    'jpg jpeg png gif bmp webp tif tiff heic heif raw cr2 nef arw dng psd svg ico avif',
  ),
  video(
    'Vídeos',
    Icons.movie_rounded,
    Color(0xFF2A78D6),
    Color(0xFF3987E5),
    'mp4 mkv avi mov wmv flv webm m4v mpg mpeg ts 3gp',
  ),
  audio(
    'Áudio',
    Icons.music_note_rounded,
    Color(0xFF1BAF7A),
    Color(0xFF199E70),
    'mp3 wav flac aac ogg m4a wma opus mid amr',
  ),
  document(
    'Documentos',
    Icons.description_rounded,
    Color(0xFFEDA100),
    Color(0xFFC98500),
    'pdf doc docx xls xlsx ppt pptx odt ods odp txt rtf csv md epub',
  ),
  archive(
    'Compactados',
    Icons.folder_zip_rounded,
    Color(0xFFE87BA4),
    Color(0xFFD55181),
    'zip rar 7z tar gz tgz bz2 xz zst iso img cab',
  ),
  apk(
    'APKs e programas',
    Icons.android_rounded,
    Color(0xFF008300),
    Color(0xFF008300),
    'apk apks xapk aab exe msi msix appx dll',
  ),
  code(
    'Código e dados',
    Icons.code_rounded,
    Color(0xFF6250D6),
    Color(0xFF9085E9),
    'py js ts json xml html css c cpp h hpp java kt dart cs go rs db sqlite sql '
        'yaml yml toml ini log rlib rmeta pdb o obj lib so jar class pyc',
  ),
  other('Outros', Icons.insert_drive_file_rounded, Color(0xFF7A8699), Color(0xFF5B6B85), '');

  const FileKind(this.label, this.icon, this.light, this.dark, this._exts);

  final String label;
  final IconData icon;
  final Color light;
  final Color dark;
  final String _exts;

  Color color(Brightness b) => b == Brightness.dark ? dark : light;

  /// Cor dos atalhos de categoria (círculos da tela inicial, menu lateral e lista da Análise).
  /// Gráficos continuam com [color], a paleta validada para daltonismo.
  Color get accent => switch (this) {
    video => const Color(0xFFB04BD6),
    document => const Color(0xFF3987E5),
    audio => const Color(0xFFE5484D),
    _ => dark,
  };

  static final Map<String, FileKind> _byExt = {
    for (final k in FileKind.values)
      for (final e in k._exts.split(' '))
        if (e.isNotEmpty) e: k,
  };

  static FileKind of(String path) => _byExt[extensionOf(path)] ?? FileKind.other;

  /// Extensões de texto que o editor embutido abre.
  static const textExts = {
    'txt',
    'md',
    'log',
    'json',
    'xml',
    'html',
    'css',
    'js',
    'ts',
    'py',
    'dart',
    'java',
    'kt',
    'c',
    'cpp',
    'h',
    'hpp',
    'cs',
    'go',
    'rs',
    'yaml',
    'yml',
    'toml',
    'ini',
    'csv',
    'sql',
    'sh',
    'bat',
    'ps1',
    'properties',
    'gradle',
    'conf',
    'cfg',
    'srt',
    'vtt',
    'jsx',
    'tsx',
    'mjs',
    'cjs',
    'php',
    'rb',
    'swift',
    'lua',
    'kts',
    'scss',
    'sass',
    'markdown',
    'htm',
    'env',
    'smali',
    'jsonc',
    'arb',
    'zsh',
    'bash',
    'cmd',
    'psm1',
    'dockerfile',
    'cc',
    'cxx',
    'ino',
    'plist',
    'xaml',
    'tex',
    'nfo',
  };
}

/// Extensão em minúsculas, sem o ponto ("" se não houver).
String extensionOf(String path) {
  final name = path.split(RegExp(r'[\\/]')).last;
  final dot = name.lastIndexOf('.');
  return dot <= 0 ? '' : name.substring(dot + 1).toLowerCase();
}

const folderColorLight = Color(0xFF5B7BB0);
const folderColorDark = Color(0xFF7C9CD6);
