import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:path_provider/path_provider.dart';

import 'play_queue.dart' show playlistStore;
import 'resume_store.dart';
import 'home_widget.dart';
import 'moved_paths.dart';
import 'name_query.dart';
import '../l10n/l10n.dart' show appLocale, currentL10n, resolveAppLocale;
import 'archive_multi.dart' show PackFormat, PackLevel;
import 'fs.dart';
import 'notifications.dart' show notifyTransfer;
import 'storage_index_service.dart';
import 'photo_index.dart';
import 'platform_bridge.dart';
import 'saf.dart';
import 'tags.dart';
import 'transfer.dart';
import 'trash.dart';

/// Escolhas da tela Aparência. O primeiro valor de cada uma é o padrão do Nexa.
enum IconShape { square, circle, outline }

enum FolderTint { blue, yellow, accent }

/// Ao enviar uma foto que diz onde foi tirada: perguntar, sempre tirar o lugar ou enviar como está.
enum PhotoLocation { ask, remove, keep }

/// O contorno das letras da legenda.
enum SubtitleEdge { none, shadow, thin, medium, thick }

enum ViewMode {
  list('list'),
  compact('compact'),
  grid('grid'),
  gallery('gallery');

  const ViewMode(this.id);
  final String id;
  String get label => switch (this) {
    list => currentL10n.coreViewList,
    compact => currentL10n.coreViewCompact,
    grid => currentL10n.coreViewGrid,
    gallery => currentL10n.coreViewGallery,
  };
  bool get isGrid => this == grid || this == gallery;
}

/// O que o player faz quando o vídeo chega ao fim.
enum VideoEndAction {
  next,
  stop,
  close,
  repeat;

  String get label => switch (this) {
    next => currentL10n.coreVideoEndNext,
    stop => currentL10n.coreVideoEndStop,
    close => currentL10n.coreVideoEndClose,
    repeat => currentL10n.coreVideoEndRepeat,
  };
}

@immutable
class Settings {
  const Settings({
    this.themeMode = ThemeMode.dark,
    this.dynamicColor = false,
    this.showHidden = false,
    this.viewMode = ViewMode.list,
    this.sortBy = SortBy.name,
    this.sortDesc = false,
    this.useTrash = true,
    this.oled = false,
    this.iconShape = IconShape.square,
    this.folderTint = FolderTint.blue,
    this.photoLocation = PhotoLocation.ask,
    this.fixedBar = false,
    this.autoCleanDays = 0,
    this.subtitleScale = 1,
    this.subtitleColor = 0xFFFFFFFF,
    this.subtitleBack = 0,
    this.subtitleFont = '',
    this.subtitleBold = false,
    this.subtitleEdge = SubtitleEdge.shadow,
    this.subtitleEdgeColor = 0xFF000000,
    this.subtitleLift = 0,
    this.appLock = false,
    this.thumbnails = true,
    this.folderAppIcons = true,
    this.folderCounts = true,
    this.searchHistory = true,
    this.volumeAlerts = true,
    this.homeDir = '',
    this.downloadDir = '',
    this.receiveDir = '',
    this.lastSaveDir = '',
    this.resumePlayback = true,
    this.hwDecoder = true,
    this.playInBackground = false,
    this.packFormat = PackFormat.zip,
    this.trashDays = 30,
    this.defaultSpeed = 1,
    this.doubleTapSeek = 10,
    this.videoEnd = VideoEndAction.next,
    this.playerGestures = true,
    this.openLandscape = true,
    this.pauseOnNoisy = true,
    this.respectNomedia = true,
    this.hideStickers = true,
    this.memoryNotice = false,
    this.photoMap = false,
    this.spaceNotice = true,
    this.simple = false,
    this.tips = true,
    this.backupBeforeUninstall = false,
    this.appBackupDir = '',
    this.offerCleanAppFolders = true,
    this.editorFontSize = 14,
    this.editorWrap = true,
    this.editorLineNumbers = true,
    this.editorAutoSave = false,
    this.ftpPort = 0,
    this.ftpRoot = '',
    this.lockServers = false,
    this.linkVisible = true,
    this.shownName = '',
    this.syncEdited = true,
    this.checkUpdates = true,
    this.devMode = false,
    this.galleryColumns = 0,
    this.packLevel = PackLevel.normal,
    this.seedColor = defaultSeedColor,
    this.language = '',
  });

  final ThemeMode themeMode;
  final bool dynamicColor;
  final bool showHidden;
  final ViewMode viewMode;
  final SortBy sortBy;
  final bool sortDesc;
  final bool useTrash;
  final IconShape iconShape;
  final FolderTint folderTint;
  final PhotoLocation photoLocation;
  final bool fixedBar; // barra de baixo colada na borda, em vez de flutuante
  final bool oled; // tema escuro em preto puro (economiza bateria em telas OLED/AMOLED)
  final int autoCleanDays; // 0 = desligada
  // Estilo das legendas no player.
  final double subtitleScale;
  final int subtitleColor;
  final int subtitleBack; // fundo preto atrás do texto, de 0 (sem) a 100%
  final String subtitleFont; // família de letra; '' = a do app
  final bool subtitleBold;
  final SubtitleEdge subtitleEdge;
  final int subtitleEdgeColor;
  final double subtitleLift; // quanto sobe a partir de baixo, de 0 a 1
  final bool appLock; // pede digital/PIN para abrir o app
  final bool thumbnails; // miniaturas de fotos, vídeos e APKs nas listas
  final bool folderAppIcons; // ícone do app nas pastas criadas por apps
  final bool searchHistory; // lembra as últimas buscas
  final bool folderCounts; // "12 itens" embaixo das pastas
  final bool volumeAlerts; // aviso ao conectar pendrive/cartão
  // Pastas escolhidas pela pessoa; '' = padrão (ver [configuredDir]).
  final String homeDir;
  final String downloadDir;
  final String receiveDir;
  final String lastSaveDir; // último destino do "Salvar no Nexa"
  final bool resumePlayback; // player continua de onde parou
  final bool hwDecoder; // decodificação por hardware ao abrir o player
  final bool playInBackground; // player continua tocando ao sair do app
  final PackFormat packFormat; // formato já marcado ao compactar
  final int trashDays; // dias na lixeira antes da limpeza automática apagar
  final double defaultSpeed; // velocidade ao abrir o player
  final int doubleTapSeek; // segundos do toque duplo nas laterais
  final VideoEndAction videoEnd;
  final bool playerGestures; // arrastar na vertical muda brilho/volume
  final bool openLandscape; // gira para a horizontal conforme o vídeo; desligado = abre em retrato
  final bool pauseOnNoisy; // pausa ao desconectar o fone (Android)
  final bool respectNomedia; // listas de Imagens/Vídeos/Áudio ignoram pastas com .nomedia
  final bool hideStickers; // Imagens sem as pastas de figurinhas (WhatsApp Stickers…), que lotam a lista
  final bool memoryNotice; // aviso de manhã quando há fotos deste dia em outros anos
  final bool simple; // modo simples: letras e botões grandes, só o essencial
  final bool tips; // dicas curtas, uma por vez
  final bool spaceNotice; // aviso quando o armazenamento chega a 90%
  final bool photoMap; // a pessoa aceitou que o desenho do mapa venha da internet
  final bool backupBeforeUninstall; // copia o APK antes de desinstalar
  final String appBackupDir; // '' = Download/Nexa Files Apps
  final bool offerCleanAppFolders; // pergunta se apaga Android/data|media|obb do app removido
  final int editorFontSize;
  final bool editorWrap;
  final bool editorLineNumbers;
  final bool editorAutoSave; // editor de texto salva sozinho alguns segundos depois de cada mudança
  final int ftpPort; // 0 = automática; senão fixa (1025–65534), ver [clampFtpPort]
  final String ftpRoot; // pasta servida pelo FTP; '' = a pasta aberta (ver [configuredDir])
  final bool linkVisible; // aparece na busca de outros aparelhos com o Nexa
  final String shownName; // nome que os outros aparelhos veem; '' = o do sistema
  final bool lockServers; // pede digital/PIN antes de abrir um servidor salvo
  final bool syncEdited; // oferece reenviar arquivo remoto editado em outro app
  final bool checkUpdates; // consulta as Releases do GitHub ao abrir o app
  final bool devMode; // modo desenvolvedor: log detalhado em diag/dev.log (desligado por padrão)
  final int galleryColumns; // colunas da grade de fotos (pinça); 0 = automático pela largura
  final PackLevel packLevel; // compressão já marcada ao criar ZIP
  final int seedColor; // cor do app quando não usa as cores do papel de parede
  final String language; // '' = automático (segue o sistema); senão 'pt' ou 'en'

  Settings copyWith({
    ThemeMode? themeMode,
    bool? dynamicColor,
    bool? showHidden,
    ViewMode? viewMode,
    SortBy? sortBy,
    bool? sortDesc,
    bool? useTrash,
    bool? oled,
    IconShape? iconShape,
    FolderTint? folderTint,
    PhotoLocation? photoLocation,
    bool? fixedBar,
    int? autoCleanDays,
    double? subtitleScale,
    int? subtitleColor,
    int? subtitleBack,
    String? subtitleFont,
    bool? subtitleBold,
    SubtitleEdge? subtitleEdge,
    int? subtitleEdgeColor,
    double? subtitleLift,
    bool? appLock,
    bool? thumbnails,
    bool? folderAppIcons,
    bool? folderCounts,
    bool? searchHistory,
    bool? volumeAlerts,
    String? homeDir,
    String? downloadDir,
    String? receiveDir,
    String? lastSaveDir,
    bool? resumePlayback,
    bool? hwDecoder,
    bool? playInBackground,
    PackFormat? packFormat,
    int? trashDays,
    double? defaultSpeed,
    int? doubleTapSeek,
    VideoEndAction? videoEnd,
    bool? playerGestures,
    bool? openLandscape,
    bool? pauseOnNoisy,
    bool? respectNomedia,
    bool? hideStickers,
    bool? memoryNotice,
    bool? photoMap,
    bool? spaceNotice,
    bool? simple,
    bool? tips,
    bool? backupBeforeUninstall,
    String? appBackupDir,
    bool? offerCleanAppFolders,
    int? editorFontSize,
    bool? editorWrap,
    bool? editorLineNumbers,
    bool? editorAutoSave,
    int? ftpPort,
    String? ftpRoot,
    bool? lockServers,
    bool? linkVisible,
    String? shownName,
    bool? syncEdited,
    bool? checkUpdates,
    bool? devMode,
    int? galleryColumns,
    PackLevel? packLevel,
    int? seedColor,
    String? language,
  }) => Settings(
    themeMode: themeMode ?? this.themeMode,
    dynamicColor: dynamicColor ?? this.dynamicColor,
    showHidden: showHidden ?? this.showHidden,
    viewMode: viewMode ?? this.viewMode,
    sortBy: sortBy ?? this.sortBy,
    sortDesc: sortDesc ?? this.sortDesc,
    useTrash: useTrash ?? this.useTrash,
    oled: oled ?? this.oled,
    iconShape: iconShape ?? this.iconShape,
    folderTint: folderTint ?? this.folderTint,
    photoLocation: photoLocation ?? this.photoLocation,
    fixedBar: fixedBar ?? this.fixedBar,
    autoCleanDays: autoCleanDays ?? this.autoCleanDays,
    subtitleScale: subtitleScale ?? this.subtitleScale,
    subtitleColor: subtitleColor ?? this.subtitleColor,
    subtitleBack: subtitleBack ?? this.subtitleBack,
    subtitleFont: subtitleFont ?? this.subtitleFont,
    subtitleBold: subtitleBold ?? this.subtitleBold,
    subtitleEdge: subtitleEdge ?? this.subtitleEdge,
    subtitleEdgeColor: subtitleEdgeColor ?? this.subtitleEdgeColor,
    subtitleLift: subtitleLift ?? this.subtitleLift,
    appLock: appLock ?? this.appLock,
    thumbnails: thumbnails ?? this.thumbnails,
    folderAppIcons: folderAppIcons ?? this.folderAppIcons,
    folderCounts: folderCounts ?? this.folderCounts,
    searchHistory: searchHistory ?? this.searchHistory,
    volumeAlerts: volumeAlerts ?? this.volumeAlerts,
    homeDir: homeDir ?? this.homeDir,
    downloadDir: downloadDir ?? this.downloadDir,
    receiveDir: receiveDir ?? this.receiveDir,
    lastSaveDir: lastSaveDir ?? this.lastSaveDir,
    resumePlayback: resumePlayback ?? this.resumePlayback,
    hwDecoder: hwDecoder ?? this.hwDecoder,
    playInBackground: playInBackground ?? this.playInBackground,
    packFormat: packFormat ?? this.packFormat,
    trashDays: trashDays ?? this.trashDays,
    defaultSpeed: defaultSpeed ?? this.defaultSpeed,
    doubleTapSeek: doubleTapSeek ?? this.doubleTapSeek,
    videoEnd: videoEnd ?? this.videoEnd,
    playerGestures: playerGestures ?? this.playerGestures,
    openLandscape: openLandscape ?? this.openLandscape,
    pauseOnNoisy: pauseOnNoisy ?? this.pauseOnNoisy,
    respectNomedia: respectNomedia ?? this.respectNomedia,
    hideStickers: hideStickers ?? this.hideStickers,
    memoryNotice: memoryNotice ?? this.memoryNotice,
    photoMap: photoMap ?? this.photoMap,
    spaceNotice: spaceNotice ?? this.spaceNotice,
    simple: simple ?? this.simple,
    tips: tips ?? this.tips,
    backupBeforeUninstall: backupBeforeUninstall ?? this.backupBeforeUninstall,
    appBackupDir: appBackupDir ?? this.appBackupDir,
    offerCleanAppFolders: offerCleanAppFolders ?? this.offerCleanAppFolders,
    editorFontSize: editorFontSize ?? this.editorFontSize,
    editorWrap: editorWrap ?? this.editorWrap,
    editorLineNumbers: editorLineNumbers ?? this.editorLineNumbers,
    editorAutoSave: editorAutoSave ?? this.editorAutoSave,
    ftpPort: ftpPort ?? this.ftpPort,
    ftpRoot: ftpRoot ?? this.ftpRoot,
    lockServers: lockServers ?? this.lockServers,
    linkVisible: linkVisible ?? this.linkVisible,
    shownName: shownName ?? this.shownName,
    syncEdited: syncEdited ?? this.syncEdited,
    checkUpdates: checkUpdates ?? this.checkUpdates,
    devMode: devMode ?? this.devMode,
    galleryColumns: galleryColumns ?? this.galleryColumns,
    packLevel: packLevel ?? this.packLevel,
    seedColor: seedColor ?? this.seedColor,
    language: language ?? this.language,
  );

  Map<String, Object> toJson() => {
    'themeMode': themeMode.name,
    'dynamicColor': dynamicColor,
    'showHidden': showHidden,
    'viewMode': viewMode.name,
    'sortBy': sortBy.name,
    'sortDesc': sortDesc,
    'useTrash': useTrash,
    'oled': oled,
    'iconShape': iconShape.name,
    'folderTint': folderTint.name,
    'photoLocation': photoLocation.name,
    'fixedBar': fixedBar,
    'autoCleanDays': autoCleanDays,
    'subtitleScale': subtitleScale,
    'subtitleColor': subtitleColor,
    'subtitleBack': subtitleBack,
    'subtitleFont': subtitleFont,
    'subtitleBold': subtitleBold,
    'subtitleEdge': subtitleEdge.name,
    'subtitleEdgeColor': subtitleEdgeColor,
    'subtitleLift': subtitleLift,
    'appLock': appLock,
    'thumbnails': thumbnails,
    'folderAppIcons': folderAppIcons,
    'folderCounts': folderCounts,
    'searchHistory': searchHistory,
    'volumeAlerts': volumeAlerts,
    'homeDir': homeDir,
    'downloadDir': downloadDir,
    'receiveDir': receiveDir,
    'lastSaveDir': lastSaveDir,
    'resumePlayback': resumePlayback,
    'hwDecoder': hwDecoder,
    'playInBackground': playInBackground,
    'packFormat': packFormat.name,
    'trashDays': trashDays,
    'defaultSpeed': defaultSpeed,
    'doubleTapSeek': doubleTapSeek,
    'videoEnd': videoEnd.name,
    'playerGestures': playerGestures,
    'openLandscape': openLandscape,
    'pauseOnNoisy': pauseOnNoisy,
    'respectNomedia': respectNomedia,
    'hideStickers': hideStickers,
    'memoryNotice': memoryNotice,
    'photoMap': photoMap,
    'spaceNotice': spaceNotice,
    'simple': simple,
    'tips': tips,
    'backupBeforeUninstall': backupBeforeUninstall,
    'appBackupDir': appBackupDir,
    'offerCleanAppFolders': offerCleanAppFolders,
    'editorFontSize': editorFontSize,
    'editorWrap': editorWrap,
    'editorLineNumbers': editorLineNumbers,
    'editorAutoSave': editorAutoSave,
    'ftpPort': ftpPort,
    'ftpRoot': ftpRoot,
    'lockServers': lockServers,
    'linkVisible': linkVisible,
    'shownName': shownName,
    'syncEdited': syncEdited,
    'checkUpdates': checkUpdates,
    'devMode': devMode,
    'galleryColumns': galleryColumns,
    'packLevel': packLevel.name,
    'seedColor': seedColor,
    'identity': _identity,
    'language': language,
  };

  static Settings fromJson(Map<String, dynamic> j) {
    T pick<T extends Enum>(List<T> values, Object? name, T fallback) =>
        values.where((v) => v.name == name).firstOrNull ?? fallback;
    const d = Settings();
    final oldLook = ((j['identity'] as num?)?.toInt() ?? 0) < _identity;
    return Settings(
      themeMode: pick(ThemeMode.values, j['themeMode'], d.themeMode),
      dynamicColor: oldLook ? d.dynamicColor : j['dynamicColor'] as bool? ?? d.dynamicColor,
      showHidden: j['showHidden'] as bool? ?? d.showHidden,
      viewMode: pick(ViewMode.values, j['viewMode'], d.viewMode),
      sortBy: pick(SortBy.values, j['sortBy'], d.sortBy),
      sortDesc: j['sortDesc'] as bool? ?? d.sortDesc,
      useTrash: j['useTrash'] as bool? ?? d.useTrash,
      oled: oldLook ? d.oled : j['oled'] as bool? ?? d.oled,
      iconShape: pick(IconShape.values, j['iconShape'], d.iconShape),
      folderTint: pick(FolderTint.values, j['folderTint'], d.folderTint),
      photoLocation: pick(PhotoLocation.values, j['photoLocation'], d.photoLocation),
      fixedBar: j['fixedBar'] as bool? ?? d.fixedBar,
      autoCleanDays: (j['autoCleanDays'] as num?)?.toInt() ?? d.autoCleanDays,
      subtitleScale: (j['subtitleScale'] as num?)?.toDouble() ?? d.subtitleScale,
      subtitleColor: (j['subtitleColor'] as num?)?.toInt() ?? d.subtitleColor,
      // Até a 1.18 o fundo só ligava e desligava.
      subtitleBack: (j['subtitleBack'] as num?)?.toInt() ?? (j['subtitleBox'] == true ? 55 : d.subtitleBack),
      subtitleFont: j['subtitleFont'] as String? ?? d.subtitleFont,
      subtitleBold: j['subtitleBold'] as bool? ?? d.subtitleBold,
      subtitleEdge: SubtitleEdge.values.asNameMap()[j['subtitleEdge']] ?? d.subtitleEdge,
      subtitleEdgeColor: (j['subtitleEdgeColor'] as num?)?.toInt() ?? d.subtitleEdgeColor,
      subtitleLift: (j['subtitleLift'] as num?)?.toDouble() ?? d.subtitleLift,
      appLock: j['appLock'] as bool? ?? d.appLock,
      thumbnails: j['thumbnails'] as bool? ?? d.thumbnails,
      folderAppIcons: j['folderAppIcons'] as bool? ?? d.folderAppIcons,
      folderCounts: j['folderCounts'] as bool? ?? d.folderCounts,
      searchHistory: j['searchHistory'] as bool? ?? d.searchHistory,
      volumeAlerts: j['volumeAlerts'] as bool? ?? d.volumeAlerts,
      homeDir: j['homeDir'] as String? ?? d.homeDir,
      downloadDir: j['downloadDir'] as String? ?? d.downloadDir,
      receiveDir: j['receiveDir'] as String? ?? d.receiveDir,
      lastSaveDir: j['lastSaveDir'] as String? ?? d.lastSaveDir,
      resumePlayback: j['resumePlayback'] as bool? ?? d.resumePlayback,
      hwDecoder: j['hwDecoder'] as bool? ?? d.hwDecoder,
      playInBackground: j['playInBackground'] as bool? ?? d.playInBackground,
      packFormat: pick(PackFormat.values, j['packFormat'], d.packFormat),
      trashDays: ((j['trashDays'] as num?)?.toInt() ?? d.trashDays).clamp(1, 365),
      defaultSpeed: ((j['defaultSpeed'] as num?)?.toDouble() ?? d.defaultSpeed).clamp(.25, 4.0),
      doubleTapSeek: ((j['doubleTapSeek'] as num?)?.toInt() ?? d.doubleTapSeek).clamp(1, 120),
      videoEnd: pick(VideoEndAction.values, j['videoEnd'], d.videoEnd),
      playerGestures: j['playerGestures'] as bool? ?? d.playerGestures,
      openLandscape: j['openLandscape'] as bool? ?? d.openLandscape,
      pauseOnNoisy: j['pauseOnNoisy'] as bool? ?? d.pauseOnNoisy,
      respectNomedia: j['respectNomedia'] as bool? ?? d.respectNomedia,
      hideStickers: j['hideStickers'] as bool? ?? d.hideStickers,
      memoryNotice: j['memoryNotice'] as bool? ?? d.memoryNotice,
      photoMap: j['photoMap'] as bool? ?? d.photoMap,
      spaceNotice: j['spaceNotice'] as bool? ?? d.spaceNotice,
      simple: j['simple'] as bool? ?? d.simple,
      tips: j['tips'] as bool? ?? d.tips,
      backupBeforeUninstall: j['backupBeforeUninstall'] as bool? ?? d.backupBeforeUninstall,
      appBackupDir: j['appBackupDir'] as String? ?? d.appBackupDir,
      offerCleanAppFolders: j['offerCleanAppFolders'] as bool? ?? d.offerCleanAppFolders,
      editorFontSize: ((j['editorFontSize'] as num?)?.toInt() ?? d.editorFontSize).clamp(12, 20),
      editorWrap: j['editorWrap'] as bool? ?? d.editorWrap,
      editorLineNumbers: j['editorLineNumbers'] as bool? ?? d.editorLineNumbers,
      editorAutoSave: j['editorAutoSave'] as bool? ?? d.editorAutoSave,
      ftpPort: clampFtpPort((j['ftpPort'] as num?)?.toInt() ?? d.ftpPort),
      ftpRoot: j['ftpRoot'] as String? ?? d.ftpRoot,
      lockServers: j['lockServers'] as bool? ?? d.lockServers,
      linkVisible: j['linkVisible'] as bool? ?? d.linkVisible,
      shownName: j['shownName'] as String? ?? d.shownName,
      syncEdited: j['syncEdited'] as bool? ?? d.syncEdited,
      checkUpdates: j['checkUpdates'] as bool? ?? d.checkUpdates,
      devMode: j['devMode'] as bool? ?? d.devMode,
      galleryColumns: (j['galleryColumns'] as num?)?.toInt() ?? d.galleryColumns,
      packLevel: pick(PackLevel.values, j['packLevel'], d.packLevel),
      seedColor: oldLook ? d.seedColor : (j['seedColor'] as num?)?.toInt() ?? d.seedColor,
      language: const ['pt', 'en'].contains(j['language']) ? j['language'] as String : d.language,
    );
  }
}

/// Indigo da marca: primeira opção de "Cor do app" e padrão.
const defaultSeedColor = 0xFF6CB4FF; // azul do Nexa

/// Versão da identidade visual gravada com as configurações: quem vem de antes passa uma vez para o azul do Nexa.
const _identity = 113;

/// Porta do servidor FTP: 0 = automática; fora disso, uma porta sem privilégio (1025–65534).
int clampFtpPort(int port) => port <= 0 ? 0 : port.clamp(1025, 65534);

/// [custom] se foi escolhida e ainda existe (pode ter sido apagada ou estar num cartão removido); senão [fallback].
String configuredDir(String custom, String fallback) =>
    custom.isNotEmpty && Directory(custom).existsSync() ? custom : fallback;

enum RemoteKind {
  sftp('SFTP', 22),
  ftp('FTP', 21),
  smb('SMB', 445),
  webdav('WebDAV', 443),
  s3('S3', 443), // Amazon S3, Cloudflare R2, Backblaze B2, Wasabi, MinIO
  gdrive('Google Drive', 443), // "senha" = credencial do login Google (ver google_auth.dart)
  dropbox('Dropbox', 443), // "senha" = credencial do login (ver cloud_auth.dart)
  onedrive('OneDrive', 443);

  const RemoteKind(this.label, this.defaultPort);
  final String label;
  final int defaultPort;
}

/// Segurança do FTP: comum, TLS explícito (AUTH TLS, porta 21) ou implícito (porta 990).
const ftpSecurities = ['ftp', 'ftpes', 'ftps'];

/// Servidor salvo. A senha (e a chave privada do SFTP) fica no cofre do sistema (ServerPasswords),
/// nunca no settings.json.
@immutable
class RemoteServer {
  const RemoteServer({
    required this.kind,
    required this.host,
    this.port,
    this.user = '',
    this.label = '',
    this.ftpSecurity = 'ftp',
    this.ftpActive = false,
    this.domain = '',
    this.keyAuth = false,
  });

  /// Chave da identidade SSH em [AppState.knownHosts].
  String get hostPort => '$host:${port ?? kind.defaultPort}';

  final RemoteKind kind;
  final String host;
  final int? port;
  final String user;
  final String label;
  final String ftpSecurity; // um de [ftpSecurities]
  final bool ftpActive; // FTP em modo ativo (padrão: passivo)
  final String domain; // domínio/grupo de trabalho do SMB
  final bool keyAuth; // SFTP com chave privada; a "senha" salva vira a senha da chave

  String get title => label.isNotEmpty ? label : '${kind.label} · $host';

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'host': host,
    'port': port,
    'user': user,
    'label': label,
    if (ftpSecurity != 'ftp') 'ftpSecurity': ftpSecurity,
    if (ftpActive) 'ftpActive': true,
    if (domain.isNotEmpty) 'domain': domain,
    if (keyAuth) 'keyAuth': true,
  };

  static RemoteServer fromJson(Map<String, dynamic> j) => RemoteServer(
    kind: RemoteKind.values.byName(j['kind'] as String),
    host: j['host'] as String,
    port: j['port'] as int?,
    user: j['user'] as String? ?? '',
    label: j['label'] as String? ?? '',
    ftpSecurity: ftpSecurities.contains(j['ftpSecurity']) ? j['ftpSecurity'] as String : 'ftp',
    ftpActive: j['ftpActive'] == true,
    domain: j['domain'] as String? ?? '',
    keyAuth: j['keyAuth'] == true,
  );
}

@immutable
class ClipboardData {
  const ClipboardData(this.paths, {required this.cut, this.time});
  final List<String> paths;
  final bool cut;
  final DateTime? time; // quando foi copiado/recortado (histórico da área de transferência)
}

const clipHistoryMax = 10;

/// [entry] no topo do histórico, sem repetir o mesmo conjunto (mesmos caminhos e operação), no máximo [clipHistoryMax].
List<ClipboardData> pushClipHistory(List<ClipboardData> history, ClipboardData entry) => [
  entry,
  ...history.where((c) => c.cut != entry.cut || !listEquals(c.paths, entry.paths)),
].take(clipHistoryMax).toList(growable: false);

/// [item] no início de [list], sem repetir, com no máximo [max] itens.
List<String> pushRecent(List<String> list, String item, int max) =>
    [item, ...list.where((p) => p != item)].take(max).toList(growable: false);

class AppState extends ChangeNotifier {
  AppState._();
  static final instance = AppState._();

  Settings settings = const Settings();
  List<String> bookmarks = const [];
  List<String> favoritePhotos = const []; // coração na galeria (separado dos favoritos do menu)
  List<String> openTabs = const []; // janelas do navegador, reabertas ao iniciar
  List<String>? homeTools; // "Minhas ferramentas" no início (null = padrão)
  List<String> tabRoots = const []; // o local que abriu cada janela de [openTabs]
  int activeTab = 0;
  int sideTab = -1; // a janela do outro painel, com dois lado a lado
  bool sideLeft = false; // ela fica à esquerda
  List<String> homeHidden = const []; // cartões recolhidos no Início ('recent', 'bookmarks')
  final firstRun = ValueNotifier(false); // acabou de instalar: mostra as telas de boas-vindas
  List<String>? tipsSeen; // dicas já vistas; null até carregar
  String arrivalSeen = ''; // o cartão "Acabou de chegar" que a pessoa fechou
  List<RemoteServer> servers = const [];
  Map<String, String> knownHosts = const {}; // host:porta -> impressão digital SSH confiável
  List<StorageVolume> volumes = const [];
  ClipboardData? clipboard;
  List<ClipboardData> clipHistory =
      const []; // últimos conjuntos copiados/recortados, mais novo primeiro (só na memória)
  List<String> hiddenPaths = const []; // "Ocultar da lista": some do navegador sem renomear (não é segurança)
  List<String> pinnedPaths = const []; // "Fixar no topo": aparecem primeiro na pasta
  List<String> recentSearches = const []; // o que foi buscado, mais novo primeiro; não vai no backup
  List<String> recentDirs = const []; // pastas visitadas, mais nova primeiro
  List<String> recentFiles = const []; // últimos arquivos abertos no editor de texto, mais novo primeiro
  List<String> defaultTabs = const []; // "Janelas padrão": abertas ao iniciar no lugar das últimas
  final List<TransferTask> tasks = [];
  String home = '';

  /// Onde o navegador abre (app novo, nova janela): a "Pasta inicial" das configurações.
  String get startDir => configuredDir(settings.homeDir, home);
  late Trash trash;
  File? _file;

  /// Nome que os outros aparelhos veem: o escolhido ou, sem um, o do sistema.
  Future<String> shownName() async => settings.shownName.isEmpty ? await deviceName() : settings.shownName;

  /// Um servidor ilegível não leva os outros junto.
  static RemoteServer? _readServer(Object? s) {
    try {
      return RemoteServer.fromJson((s as Map).cast<String, dynamic>());
    } on Object catch (e) {
      debugPrint('Servidor ignorado nas configurações: $e');
      return null;
    }
  }

  Future<void> load() async {
    final dir = await getApplicationSupportDirectory();
    _file = File(joinPath(dir.path, 'settings.json'));
    tipsSeen = const [];
    try {
      if (!await _file!.exists()) {
        firstRun.value = true;
      } else {
        final j = jsonDecode(await _file!.readAsString()) as Map<String, dynamic>;
        settings = Settings.fromJson((j['settings'] as Map?)?.cast<String, dynamic>() ?? const {});
        knownHosts = readKnownHostsMap(j['knownHosts']);
        bookmarks = List<String>.from(j['bookmarks'] as List? ?? const []);
        hiddenPaths = List<String>.from(j['hiddenPaths'] as List? ?? const []);
        List<String> strings(String k) => List<String>.from(j[k] as List? ?? const []);
        pinnedPaths = strings('pinnedPaths');
        favoritePhotos = strings('favoritePhotos');
        recentDirs = strings('recentDirs');
        recentSearches = strings('recentSearches');
        recentFiles = strings('recentFiles');
        defaultTabs = strings('defaultTabs');
        openTabs = List<String>.from(j['openTabs'] as List? ?? const []);
        tabRoots = strings('tabRoots');
        activeTab = (j['activeTab'] as num?)?.toInt() ?? 0;
        sideTab = (j['sideTab'] as num?)?.toInt() ?? -1;
        sideLeft = j['sideLeft'] == true;
        homeTools = (j['homeTools'] as List?)?.cast<String>();
        homeHidden = strings('homeHidden');
        tipsSeen = strings('tipsSeen');
        firstRun.value = j['introPending'] == true;
        arrivalSeen = j['arrivalSeen'] as String? ?? '';
        servers = [for (final s in j['servers'] as List? ?? const []) ?_readServer(s)];
      }
    } on Object catch (e) {
      debugPrint('Configurações ilegíveis, usando padrão: $e');
      // A próxima gravação passaria por cima: guarda uma cópia para dar para recuperar.
      await _file!.copy('${_file!.path}.bad').then((_) {}, onError: (_) {});
    }
    appLocale = resolveAppLocale(settings.language);
    sdVolumeSource = () async => [for (final v in volumes) v.path];
    await refreshVolumes();
    home = await defaultHome(volumes: volumes); // no Android sai dos volumes recém-lidos
    await Tags.instance.load();
    await PhotoIndex.load();
    StorageIndexService.instance.addListener(_checkTags);
  }

  List<IndexInfo?> _tagsChecked = const [];
  Set<String> _tagsSought = const {};

  /// Índice novo: vê se outro app mudou de lugar algo etiquetado.
  void _checkTags() {
    final now = [for (final v in volumes) StorageIndexService.instance.indexFor(v.path)];
    if (now.every((i) => i == null) || listEquals(now, _tagsChecked)) return;
    _tagsChecked = now;
    findLostTags().ignore();
  }

  /// Procura no índice o que tem etiqueta e saiu do lugar. O índice salvo pode ser de antes da mudança: se algo
  /// continua perdido, pede para atualizá-lo (só as pastas alteradas) uma vez, e o índice novo chama de novo.
  Future<void> findLostTags() async {
    final index = StorageIndexService.instance;
    final indexed = [
      for (final v in volumes)
        if (index.indexFor(v.path) != null) v.path,
    ];
    if (indexed.isEmpty) return;
    try {
      final lost = await Tags.instance.check(
        mounted: [for (final v in volumes) v.path],
        trashed: () async => {for (final i in await trash.list()) i.originalPath},
        find: (lost) async {
          final all = {for (final p in lost.keys) p: <String>[]};
          for (final root in indexed) {
            (await index.query(root, findLost(root, lost))).forEach((p, hits) => all[p]!.addAll(hits));
          }
          return all;
        },
      );
      if (lost == null) return;
      final fresh = lost.difference(_tagsSought).isNotEmpty;
      _tagsSought = lost;
      if (!fresh) return;
      for (final root in indexed) {
        await index.refresh(root);
      }
    } on Object catch (e) {
      debugPrint('Conferência das etiquetas: $e'); // tenta de novo no próximo índice
    }
  }

  /// [quiet]: só avisa as telas se algo mudou (checagem periódica do [VolumeWatcher]).
  Future<void> refreshVolumes({bool quiet = false}) async {
    final before = [for (final v in volumes) v.path];
    try {
      volumes = await listVolumes();
    } on Object catch (e) {
      debugPrint('Falha ao listar volumes: $e');
    }
    final changed = !listEquals(before, [for (final v in volumes) v.path]);
    if (quiet && !changed) return;
    trash = Trash(volumes);
    notifyListeners();
  }

  Future<void> _save() async {
    final f = _file;
    if (f == null) return;
    final data = {
      'settings': settings.toJson(),
      'bookmarks': bookmarks,
      'hiddenPaths': hiddenPaths,
      'pinnedPaths': pinnedPaths,
      'favoritePhotos': favoritePhotos,
      'recentDirs': recentDirs,
      'recentSearches': recentSearches,
      'recentFiles': recentFiles,
      'defaultTabs': defaultTabs,
      'openTabs': openTabs,
      'tabRoots': tabRoots,
      'activeTab': activeTab,
      'sideTab': sideTab,
      'sideLeft': sideLeft,
      'homeTools': ?homeTools,
      'homeHidden': homeHidden,
      'arrivalSeen': arrivalSeen,
      'tipsSeen': tipsSeen ?? const <String>[],
      if (firstRun.value) 'introPending': true,
      'servers': [for (final s in servers) s.toJson()],
      'knownHosts': knownHosts,
    };
    // Em fila: gravações seguidas (abas, favoritos) não se atropelam nem gravam fora de ordem.
    // Atômica: uma queda no meio não corrompe as configurações.
    _saving = _saving.then((_) => writeJsonAtomic(f.path, data)).catchError((Object e) {
      debugPrint('Falha ao salvar configurações: $e');
    });
    await _saving;
  }

  Future<void> _saving = Future.value();

  void updateSettings(Settings s) {
    final languageChanged = s.language != settings.language;
    settings = s;
    appLocale = resolveAppLocale(s.language);
    notifyListeners();
    _save();
    if (languageChanged) refreshVolumes(); // os nomes dos volumes ("Armazenamento interno") vêm no idioma atual
  }

  StorageVolume? volumeOf(String path) {
    StorageVolume? best;
    for (final v in volumes) {
      if (isWithin(v.path, path) && (best == null || v.path.length > best.path.length)) best = v;
    }
    return best;
  }

  /// Nome para exibir: a raiz de um volume aparece como "Armazenamento interno", não "0".
  String displayName(String path) {
    final v = volumeOf(path);
    if (v != null && isWithin(path, v.path)) return v.label;
    final name = baseName(path);
    return name.isEmpty ? path : name;
  }

  /// "/storage/emulated/0/DCIM/Camera" -> "Armazenamento interno/DCIM/Camera".
  String friendlyPath(String path) {
    final v = volumeOf(path);
    if (v == null) return path;
    final rest = path.substring(v.path.length).replaceAll(r'\', '/');
    return '${v.label}${rest.startsWith('/') || rest.isEmpty ? rest : '/$rest'}';
  }

  void saveTabs(List<String> paths, List<String> roots, int active, {int side = -1, bool sideLeft = false}) {
    if (listEquals(paths, openTabs) &&
        listEquals(roots, tabRoots) &&
        active == activeTab &&
        side == sideTab &&
        sideLeft == this.sideLeft) {
      return;
    }
    sideTab = side;
    this.sideLeft = sideLeft;
    tabRoots = List.unmodifiable(roots);
    openTabs = List.unmodifiable(paths);
    activeTab = active;
    _save();
  }

  /// Configurações, favoritos, servidores e ferramentas num JSON (sem senhas: elas ficam no cofre).
  String exportJson() => const JsonEncoder.withIndent('  ').convert({
    'nexaSettings': 1,
    'settings': settings.toJson(),
    'bookmarks': bookmarks,
    'hiddenPaths': hiddenPaths,
    'favoritePhotos': favoritePhotos,
    'servers': [for (final s in servers) s.toJson()],
    'homeTools': ?homeTools,
    'tags': Tags.instance.toJson(),
  });

  /// Restaura um JSON de [exportJson]. Lança [FormatException] se não for um backup do Nexa.
  void importJson(String text) {
    final j = jsonDecode(text);
    if (j is! Map<String, dynamic> || j['nexaSettings'] != 1) {
      throw FormatException(currentL10n.coreNotSettingsBackup);
    }
    // Os bloqueios não vêm do arquivo: um backup adulterado não pode desligá-los. Nem o nome: é de cada aparelho.
    settings = Settings.fromJson((j['settings'] as Map?)?.cast<String, dynamic>() ?? const {})
        .copyWith(appLock: settings.appLock, lockServers: settings.lockServers, shownName: settings.shownName);
    bookmarks = List<String>.from(j['bookmarks'] as List? ?? const []);
    hiddenPaths = List<String>.from(j['hiddenPaths'] as List? ?? const []);
    favoritePhotos = List<String>.from(j['favoritePhotos'] as List? ?? const []);
    servers = [
      for (final s in j['servers'] as List? ?? const []) RemoteServer.fromJson((s as Map).cast<String, dynamic>()),
    ];
    // Identidades de servidores SSH não são importadas: um backup adulterado poderia "pré-confiar" num
    // servidor falso. A primeira conexão volta a perguntar.
    homeTools = (j['homeTools'] as List?)?.cast<String>();
    Tags.instance.restore(j['tags']);
    notifyListeners();
    _save();
  }

  void toggleHomeSection(String id) {
    homeHidden = List.unmodifiable(homeHidden.contains(id) ? homeHidden.where((s) => s != id) : [...homeHidden, id]);
    notifyListeners();
    _save();
  }

  void introDone() {
    firstRun.value = false;
    _save();
  }

  bool wantsTip(String id) => settings.tips && tipsSeen != null && !tipsSeen!.contains(id);

  void tipSeen(String id, {bool noMore = false}) {
    tipsSeen = [...?tipsSeen, id];
    if (noMore) return updateSettings(settings.copyWith(tips: false));
    _save();
  }

  void dismissArrival(String key) {
    arrivalSeen = key;
    _save();
  }

  void setHomeTools(List<String> ids) {
    homeTools = List.unmodifiable(ids);
    notifyListeners();
    _save();
  }

  bool isBookmarked(String path) => bookmarks.contains(path);

  void toggleBookmark(String path) {
    bookmarks = isBookmarked(path) ? [...bookmarks.where((b) => b != path)] : [...bookmarks, path];
    notifyListeners();
    _save();
  }

  bool isFavoritePhoto(String path) => favoritePhotos.contains(path);

  void toggleFavoritePhoto(String path) {
    favoritePhotos = isFavoritePhoto(path) ? [...favoritePhotos.where((p) => p != path)] : [path, ...favoritePhotos];
    notifyListeners();
    _save();
  }

  void saveServer(RemoteServer server, {RemoteServer? replacing}) {
    servers = [...servers.where((s) => s != replacing), server];
    notifyListeners();
    _save();
  }

  void trustHost(String hostPort, String fingerprint) {
    knownHosts = {...knownHosts, hostPort: fingerprint};
    _save();
  }

  void removeServer(RemoteServer server) {
    servers = [...servers.where((s) => s != server)];
    // Sem isto, um servidor reinstalado (identidade nova) ficaria bloqueado mesmo removido e adicionado de novo.
    if (!servers.any((s) => s.hostPort == server.hostPort)) {
      knownHosts = {
        for (final e in knownHosts.entries)
          if (e.key != server.hostPort) e.key: e.value,
      };
    }
    notifyListeners();
    _save();
  }

  void setClipboard(List<String> paths, {required bool cut}) {
    clipboard = ClipboardData(List.unmodifiable(paths), cut: cut, time: DateTime.now());
    clipHistory = pushClipHistory(clipHistory, clipboard!);
    notifyListeners();
  }

  void hidePaths(List<String> paths) {
    hiddenPaths = List.unmodifiable({...hiddenPaths, ...paths});
    notifyListeners();
    _save();
    _followPhotos();
  }

  void _followPhotos([Map<String, String> moves = const {}]) =>
      PhotoIndex.follow(hiddenPaths, moves).catchError((Object e) => debugPrint('Texto das fotos: $e')).ignore();

  void unhidePath(String path) {
    hiddenPaths = List.unmodifiable(hiddenPaths.where((p) => p != path));
    notifyListeners();
    _save();
    _followPhotos();
  }

  /// Avisa o navegador, para as janelas abertas seguirem a pasta.
  void Function(Map<String, String> moves)? onPathsMoved;

  /// Itens renomeados ou movidos pelo Nexa ([moves]: antigo -> novo): favoritos, fixados, ocultos, janelas e pastas
  /// escolhidas continuam valendo no endereço novo. Sem isto, um item oculto reaparecia só por ser renomeado.
  void pathsMoved(Map<String, String> moves) {
    if (moves.isEmpty) return;
    bookmarks = movedPaths(bookmarks, moves);
    favoritePhotos = movedPaths(favoritePhotos, moves);
    hiddenPaths = movedPaths(hiddenPaths, moves);
    pinnedPaths = movedPaths(pinnedPaths, moves);
    recentDirs = movedPaths(recentDirs, moves);
    recentFiles = movedPaths(recentFiles, moves);
    defaultTabs = movedPaths(defaultTabs, moves);
    for (final t in tasks) {
      t.relocate(moves);
    }
    if (clipboard case final c?) clipboard = ClipboardData(movedPaths(c.paths, moves), cut: c.cut, time: c.time);
    String dir(String d) => d.isEmpty ? d : movedPath(d, moves);
    settings = settings.copyWith(
      homeDir: dir(settings.homeDir),
      downloadDir: dir(settings.downloadDir),
      receiveDir: dir(settings.receiveDir),
      lastSaveDir: dir(settings.lastSaveDir),
      appBackupDir: dir(settings.appBackupDir),
    );
    onPathsMoved?.call(moves);
    notifyListeners();
    _save();
    unawaited(ResumeStore.moved(moves));
    unawaited(VideoSeen.moved(moves));
    unawaited(TrackStore.moved(moves));
    unawaited(SubtitleStore.moved(moves));
    Tags.instance.moved(moves);
    _followPhotos(moves);
    unawaited(
      playlistStore().then((s) => s.moved(moves)).catchError((Object e) => debugPrint('Playlists não atualizadas: $e')),
    );
  }

  bool isPinned(String path) => pinnedPaths.contains(path);

  /// Fixa ou solta vários de uma vez.
  void setPinned(Iterable<String> paths, {required bool pinned}) {
    final set = paths.toSet();
    pinnedPaths = List.unmodifiable([...pinnedPaths.where((p) => !set.contains(p)), if (pinned) ...set]);
    notifyListeners();
    _save();
  }

  /// Pasta visitada no navegador (sem avisar as telas: muda a cada navegação).
  void addRecentDir(String path) {
    if (recentDirs.isNotEmpty && recentDirs.first == path) return;
    recentDirs = List.unmodifiable(pushRecent(recentDirs, path, 30));
    _save();
  }

  /// Guarda uma busca que a pessoa usou (abriu um resultado ou confirmou), se ela deixa.
  void addSearch(String query) {
    final q = query.trim(), key = foldName(q);
    if (!settings.searchHistory || q.isEmpty) return;
    // "Ferias" e "férias" são a mesma: fica o jeito mais novo de escrever.
    recentSearches = List.unmodifiable([q, ...recentSearches.where((s) => foldName(s) != key)].take(12));
    notifyListeners();
    _save();
  }

  void removeSearch(String query) => _setSearches(recentSearches.where((s) => s != query));

  void clearSearches() => _setSearches(const []);

  void _setSearches(Iterable<String> list) {
    recentSearches = List.unmodifiable(list);
    notifyListeners();
    _save();
  }

  void clearRecentDirs() {
    recentDirs = const [];
    notifyListeners();
    _save();
  }

  void addRecentFile(String path) {
    recentFiles = List.unmodifiable(pushRecent(recentFiles, path, 15));
    _save();
  }

  void setDefaultTabs(List<String> paths) {
    defaultTabs = List.unmodifiable(paths);
    notifyListeners();
    _save();
  }

  void clearClipboard() {
    clipboard = null;
    notifyListeners();
  }

  /// Inicia cópia/movimentação em segundo plano. A UI acompanha por [tasks].
  TransferTask startTransfer(
    List<String> sources,
    String targetDir, {
    required bool move,
    ConflictPolicy policy = ConflictPolicy.keepBoth,
  }) {
    final task = TransferTask(sources: sources, targetDir: targetDir, move: move, policy: policy);
    startTask(task);
    return task;
  }

  final _taskListeners = <TransferTask, VoidCallback>{};

  /// Roda [task] em segundo plano, com cartão de progresso e notificação. Uma cópia por vez: as outras esperam na
  /// fila, porque juntas disputariam o armazenamento e todas demorariam mais.
  void startTask(TransferTask task) {
    final wait = task.queues && !_instant(task) && tasks.any((t) => t.queues && !t.finished && !t.paused);
    if (wait) task.enqueue();
    tasks.add(task);
    // Só mudanças de fase (preparando, copiando, terminou): o progresso, várias vezes por segundo,
    // redesenharia todas as telas que ouvem o app.
    var phase = task.state;
    void onTask() {
      if (task.state == phase) return;
      final left = phase == TransferState.queued && task.state == TransferState.cancelled;
      phase = task.state;
      if (left) return dismissTask(task); // saiu da fila sem começar: não há o que mostrar
      notifyListeners();
    }

    _taskListeners[task] = onTask;
    task.addListener(onTask);
    notifyTransfer(task);
    notifyListeners();
    if (!wait) _runTask(task);
  }

  /// Mover dentro do mesmo armazenamento só troca o nome: não há por que esperar a vez.
  bool _instant(TransferTask task) {
    if (!task.move) return false;
    final to = volumeOf(task.targetDir)?.path;
    return to != null &&
        safDocId(task.targetDir) == null &&
        task.sources.every((s) => volumeOf(s)?.path == to && safDocId(s) == null);
  }

  /// Fura a fila: [task] começa já, junto com o que estiver rodando.
  void startNow(TransferTask task) {
    if (task.state != TransferState.queued) return;
    task.dequeue();
    notifyListeners();
    _runTask(task);
  }

  /// Terminou uma: começa a próxima, se nenhuma outra estiver copiando.
  void _nextInQueue() {
    if (tasks.any((t) => t.queues && !t.finished && !t.paused && t.state != TransferState.queued)) return;
    final next = tasks.where((t) => t.state == TransferState.queued).firstOrNull;
    if (next != null) startNow(next);
  }

  void _runTask(TransferTask task) {
    task.run().then((_) {
      StorageIndexService.instance.markDirty(task.touched);
      // Também quando parou no meio: o que já foi movido mudou de lugar.
      pathsMoved(task.moved);
      HomeWidget.refresh(); // pode ter terminado com o app fora da tela
      _nextInQueue();
      if (task.state == TransferState.done && task.errors.isEmpty) {
        // Com "Desfazer" o cartão fica mais tempo.
        Future.delayed(Duration(seconds: task.undoable ? 10 : 4), () {
          if (tasks.contains(task)) dismissTask(task);
        });
      }
    });
  }

  void dismissTask(TransferTask task) {
    tasks.remove(task);
    if (_taskListeners.remove(task) case final l?) task.removeListener(l);
    notifyListeners();
  }
}

/// Identidades SSH aceitas. Até a 1.8 eram gravadas com o "SHA256:…" codificado em base64 outra vez: desfaz, para
/// ninguém precisar confirmar de novo nem ver a identidade como trocada.
Map<String, String> readKnownHostsMap(Object? json) => {
  if (json is Map)
    for (final MapEntry(:key, :value) in json.entries)
      if (key is String && value is String) key: _plainFingerprint(value),
};

String _plainFingerprint(String saved) {
  final i = saved.indexOf(' SHA256:U0hBMjU2O'); // "SHA256:" em base64
  if (i < 0) return saved;
  try {
    return '${saved.substring(0, i)} ${utf8.decode(base64.decode(base64.normalize(saved.substring(i + 8))))}';
  } on FormatException {
    return saved;
  }
}
