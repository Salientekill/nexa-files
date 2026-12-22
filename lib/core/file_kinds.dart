import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';

/// Categoria de arquivo. A cor segue a categoria (nunca a posição num ranking)
/// e vem da paleta categórica validada para daltonismo nos temas claro e escuro.
enum FileKind {
  image(
    Icons.image_rounded,
    Color(0xFFEB6834),
    Color(0xFFD95926),
    'jpg jpeg png gif bmp webp tif tiff heic heif raw cr2 nef arw dng psd svg ico avif',
  ),
  video(Icons.movie_rounded, Color(0xFF2A78D6), Color(0xFF3987E5), 'mp4 mkv avi mov wmv flv webm m4v mpg mpeg ts 3gp'),
  audio(Icons.music_note_rounded, Color(0xFF1BAF7A), Color(0xFF199E70), 'mp3 wav flac aac ogg m4a wma opus mid amr'),
  document(
    Icons.description_rounded,
    Color(0xFFEDA100),
    Color(0xFFC98500),
    'pdf doc docx xls xlsx ppt pptx odt ods odp txt rtf csv md epub',
  ),
  archive(
    Icons.folder_zip_rounded,
    Color(0xFFE87BA4),
    Color(0xFFD55181),
    'zip rar 7z tar gz tgz bz2 xz zst iso img cab',
  ),
  apk(Icons.android_rounded, Color(0xFF008300), Color(0xFF008300), 'apk apks xapk aab exe msi msix appx dll'),
  code(
    Icons.code_rounded,
    Color(0xFF6250D6),
    Color(0xFF9085E9),
    'py js ts json xml html css c cpp h hpp java kt dart cs go rs db sqlite sql '
    'yaml yml toml ini log rlib rmeta pdb o obj lib so jar class pyc',
  ),
  other(Icons.insert_drive_file_rounded, Color(0xFF7A8699), Color(0xFF5B6B85), '');

  const FileKind(this.icon, this.light, this.dark, this._exts);

  String get label => switch (this) {
    image => currentL10n.coreKindImages,
    video => currentL10n.coreKindVideos,
    audio => currentL10n.coreKindAudio,
    document => currentL10n.coreKindDocuments,
    archive => currentL10n.coreKindArchives,
    apk => currentL10n.coreKindApps,
    code => currentL10n.coreKindCode,
    other => currentL10n.coreKindOther,
  };
  final IconData icon;
  final Color light;
  final Color dark;
  final String _exts;

  Color color(Brightness b) => b == Brightness.dark ? dark : light;

  /// Cor dos ícones de categoria (tela inicial, menu lateral e lista da Análise).
  /// Gráficos continuam com [color], a paleta validada para daltonismo.
  Color get accent => switch (this) {
    image => const Color(0xFFF59E0B),
    video => const Color(0xFF8B5CF6),
    document => const Color(0xFF3B82F6),
    audio => const Color(0xFFF43F5E),
    archive => const Color(0xFF6366F1),
    apk => const Color(0xFF10B981),
    other => const Color(0xFF64748B),
    code => dark,
  };

  static final Map<String, FileKind> _byExt = {
    for (final k in FileKind.values)
      for (final e in k._exts.split(' '))
        if (e.isNotEmpty) e: k,
  };

  static FileKind of(String path) => _byExt[extensionOf(path)] ?? FileKind.other;

  /// Como [of], mas um .ts de vídeo (MPEG-TS) dá [video] em vez de código (TypeScript).
  static FileKind ofFile(String path) {
    final k = of(path);
    if (extensionOf(path) != 'ts') return k;
    return (_tsCache[path] ??= isMpegTs(path)) ? video : k;
  }

  // shortcut: cache sem limite nem invalidação; .ts são poucos. Limitar se aparecer pasta com milhares.
  static final _tsCache = <String, bool>{};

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

/// .ts é TypeScript ou vídeo MPEG-TS: o vídeo começa com o byte 0x47 e o repete a cada pacote de 188 bytes.
bool isMpegTs(String path) {
  try {
    final f = File(path).openSync();
    try {
      final b = f.readSync(189);
      return b.length == 189 && b[0] == 0x47 && b[188] == 0x47;
    } finally {
      f.closeSync();
    }
  } on FileSystemException {
    return false;
  }
}
