// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'Nexa Files';

  @override
  String get ok => 'OK';

  @override
  String get cancel => 'Cancelar';

  @override
  String get close => 'Fechar';

  @override
  String get save => 'Salvar';

  @override
  String get delete => 'Excluir';

  @override
  String get remove => 'Remover';

  @override
  String get rename => 'Renomear';

  @override
  String get replace => 'Substituir';

  @override
  String get details => 'Propriedades';

  @override
  String get clear => 'Limpar';

  @override
  String get share => 'Compartilhar';

  @override
  String get open => 'Abrir';

  @override
  String get openFolder => 'Abrir a pasta';

  @override
  String get refresh => 'Atualizar';

  @override
  String get settings => 'Configurações';

  @override
  String get copy => 'Copiar';

  @override
  String get copyTo => 'Copiar para…';

  @override
  String get moveTo => 'Mover para…';

  @override
  String get compress => 'Compactar';

  @override
  String get retry => 'Tentar de novo';

  @override
  String get back => 'Voltar';

  @override
  String get size => 'Tamanho';

  @override
  String get name => 'Nome';

  @override
  String get no => 'Não';

  @override
  String get done => 'Concluído';

  @override
  String get error => 'Erro';

  @override
  String today(String time) {
    return 'Hoje $time';
  }

  @override
  String get yesterday => 'Ontem';

  @override
  String nFiles(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString arquivos',
      one: '$countString arquivo',
      zero: '$countString arquivos',
    );
    return '$_temp0';
  }

  @override
  String nItems(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString itens',
      one: '$countString item',
      zero: '$countString itens',
    );
    return '$_temp0';
  }

  @override
  String nFolders(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString pastas',
      one: '$countString pasta',
      zero: '$countString pastas',
    );
    return '$_temp0';
  }

  @override
  String nSubfolders(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString subpastas',
      one: '$countString subpasta',
      zero: '$countString subpastas',
    );
    return '$_temp0';
  }

  @override
  String nSelected(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString selecionados',
      one: '$countString selecionado',
      zero: '$countString selecionados',
    );
    return '$_temp0';
  }

  @override
  String nApps(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString apps',
      one: '$countString app',
      zero: '$countString apps',
    );
    return '$_temp0';
  }

  @override
  String nImages(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString imagens',
      one: '$countString imagem',
      zero: '$countString imagens',
    );
    return '$_temp0';
  }

  @override
  String nVideos(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString vídeos',
      one: '$countString vídeo',
      zero: '$countString vídeos',
    );
    return '$_temp0';
  }

  @override
  String nTracks(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString faixas',
      one: '$countString faixa',
      zero: '$countString faixas',
    );
    return '$_temp0';
  }

  @override
  String nDays(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString dias',
      one: '$countString dia',
      zero: '$countString dias',
    );
    return '$_temp0';
  }

  @override
  String nGroups(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString grupos',
      one: '$countString grupo',
      zero: '$countString grupos',
    );
    return '$_temp0';
  }

  @override
  String get settingsLanguage => 'Idioma';

  @override
  String get settingsLanguageAuto => 'Automático';

  @override
  String get settingsLanguageAutoHint => 'Segue o idioma do sistema';

  @override
  String get analysisAlbumsImages => 'Álbuns de imagens';

  @override
  String get analysisAlbumsVideos => 'Álbuns de vídeos';

  @override
  String get analysisAlbumsFailed => 'Falha ao montar os álbuns';

  @override
  String get analysisAlbumsEmpty => 'Nenhum álbum encontrado';

  @override
  String get analysisTitle => 'Análise';

  @override
  String get analysisFreeableHeader => 'O que dá para liberar';

  @override
  String get analysisAppStorageHeader => 'Espaço por app';

  @override
  String get analysisHistoryHeader => 'Histórico';

  @override
  String get analysisToolsHeader => 'Ferramentas';

  @override
  String get analysisToolCleaner => 'Limpeza';

  @override
  String get analysisToolCleanerHint => 'Lixo e temporários';

  @override
  String get analysisToolDuplicates => 'Duplicados';

  @override
  String get analysisToolDuplicatesHint => 'Cópias idênticas';

  @override
  String get analysisToolSimilar => 'Imagens semelhantes';

  @override
  String get analysisToolSimilarHint => 'Fotos quase iguais';

  @override
  String get analysisToolLarge => 'Arquivos grandes';

  @override
  String get analysisToolLargeHint => 'Acima de 100 MB';

  @override
  String get analysisToolTrash => 'Lixeira';

  @override
  String get analysisToolTrashHint => 'Restaurar ou esvaziar';

  @override
  String get analysisAppStorageSee => 'Ver espaço por app';

  @override
  String get analysisLoading => 'Carregando…';

  @override
  String get analysisAppStorageInvite => 'Quanto cada app ocupa com app, dados e cache';

  @override
  String analysisAppsUse(String size) {
    return 'Apps ocupam $size';
  }

  @override
  String get analysisTheLargest => 'Os maiores';

  @override
  String get analysisAnalyzedNow => 'analisado agora';

  @override
  String analysisAnalyzedMinutes(int minutes) {
    final intl.NumberFormat minutesNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String minutesString = minutesNumberFormat.format(minutes);

    return 'analisado há $minutesString min';
  }

  @override
  String analysisAnalyzedHours(int hours) {
    final intl.NumberFormat hoursNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String hoursString = hoursNumberFormat.format(hours);

    return 'analisado há $hoursString h';
  }

  @override
  String analysisAnalyzedDays(int days) {
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String daysString = daysNumberFormat.format(days);

    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'analisado há $daysString dias',
      one: 'analisado há $daysString dia',
      zero: 'analisado há $daysString dias',
    );
    return '$_temp0';
  }

  @override
  String analysisScanFailed(String error) {
    return 'Falha na análise: $error';
  }

  @override
  String get analysisRefreshIncrementalHint => 'Só as pastas que mudaram';

  @override
  String get analysisRescanAll => 'Analisar tudo de novo';

  @override
  String get analysisRescanAllHint => 'Varredura completa';

  @override
  String get analysisPartApp => 'App';

  @override
  String get analysisPartData => 'Dados';

  @override
  String get analysisPartCache => 'Cache';

  @override
  String get analysisPartTotal => 'Total';

  @override
  String analysisOpenSettingsFailed(String error) {
    return 'Não foi possível abrir as configurações: $error';
  }

  @override
  String get analysisUnavailableDevice => 'Indisponível neste aparelho';

  @override
  String get analysisAppStorageNeedsAndroid8 => 'O espaço por app precisa do Android 8 ou mais novo.';

  @override
  String get analysisAppStorageReadFailed => 'Não foi possível ler o espaço dos apps';

  @override
  String get analysisShowSystemApps => 'Mostrar apps do sistema';

  @override
  String get analysisNoAppsToShow => 'Nenhum app para mostrar';

  @override
  String get analysisExternalCache => 'Cache externo';

  @override
  String get analysisOpenAppInfo => 'Abrir informações do app';

  @override
  String analysisOpenFailed(String error) {
    return 'Não foi possível abrir: $error';
  }

  @override
  String get analysisClearCacheHint => 'Limpar cache: abra as informações do app';

  @override
  String get analysisClearCacheExplain => 'O Android não deixa outros apps limparem o cache de um app.';

  @override
  String get analysisUsageAccessExplain =>
      'O Android só mostra o espaço de cada app com a permissão Acesso ao uso. O Nexa usa só os tamanhos; nada sai do aparelho.';

  @override
  String get analysisGrantAccess => 'Liberar acesso';

  @override
  String analysisNAppsUse(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString apps ocupam',
      one: '$countString app ocupa',
      zero: '$countString apps ocupam',
    );
    return '$_temp0';
  }

  @override
  String analysisAppParts(String app, String data, String cache) {
    return 'App $app · Dados $data · Cache $cache';
  }

  @override
  String analysisCleanConfirmTitle(String size) {
    return 'Limpar $size?';
  }

  @override
  String analysisCleanConfirmMessage(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString arquivos serão apagados permanentemente.',
      one: '$countString arquivo será apagado permanentemente.',
      zero: '$countString arquivos serão apagados permanentemente.',
    );
    return '$_temp0';
  }

  @override
  String analysisFreed(String size) {
    return '$size liberados';
  }

  @override
  String analysisInUseSkipped(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString em uso foram ignorados',
      one: '$countString em uso foi ignorado',
      zero: '$countString em uso foram ignorados',
    );
    return '$_temp0';
  }

  @override
  String analysisCleanButton(String size) {
    return 'Limpar $size';
  }

  @override
  String get analysisSearchingJunk => 'Procurando lixo…';

  @override
  String analysisNFilesChecked(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString arquivos verificados',
      one: '$countString arquivo verificado',
      zero: '$countString arquivos verificados',
    );
    return '$_temp0';
  }

  @override
  String get analysisAllClean => 'Tudo limpo!';

  @override
  String get analysisNoJunk => 'Nenhum lixo encontrado.';

  @override
  String get analysisSelectRangeHint => 'Selecione o primeiro e o último item do intervalo';

  @override
  String get analysisAllFiles => 'Todos os arquivos';

  @override
  String get analysisSelectRange => 'Selecionar intervalo';

  @override
  String get analysisSelectAll => 'Selecionar tudo';

  @override
  String get analysisCouldNotAnalyze => 'Não foi possível analisar';

  @override
  String get analysisMeasuringFolders => 'Medindo pastas…';

  @override
  String get analysisEmptyFolder => 'Pasta vazia';

  @override
  String get analysisPercentOfTotal => '% do total';

  @override
  String get analysisFilesFoldersColumn => 'Arq./pastas';

  @override
  String get analysisMoveTo => 'Mover para';

  @override
  String get analysisMore => 'Mais';

  @override
  String get analysisUsed => 'Usado';

  @override
  String get analysisFree => 'Livre';

  @override
  String get analysisHistoryStartsToday => 'O histórico começa hoje. Volte em alguns dias para ver como o uso muda.';

  @override
  String analysisGrewLast30(String size) {
    return 'Cresceu $size nos últimos 30 dias';
  }

  @override
  String analysisShrankLast30(String size) {
    return 'Diminuiu $size nos últimos 30 dias';
  }

  @override
  String analysisGrowthTopFolder(String summary, String folder, String delta) {
    return '$summary; o que mais cresceu: $folder ($delta).';
  }

  @override
  String get analysisOneYear => '1 ano';

  @override
  String analysisDayUsed(String day, String size) {
    return '$day: $size usados';
  }

  @override
  String get analysisNoRecordsPeriod => 'Sem registros neste período';

  @override
  String get analysisUsedSpaceHint => 'Espaço usado · toque e segure para ver um dia';

  @override
  String analysisHistoryChartLabel(String fromSize, String fromDay, String toSize, String toDay) {
    return 'Gráfico do espaço usado: de $fromSize em $fromDay para $toSize em $toDay';
  }

  @override
  String get analysisSeeAll => 'Ver tudo';

  @override
  String get analysisAllFilesWhy => 'Pastas e arquivos pelo espaço que ocupam. Entre nas pastas para ver o que pesa.';

  @override
  String analysisShareOfStorage(String share) {
    return '$share do armazenamento';
  }

  @override
  String get analysisRecentlyCreated => 'Criados recentemente';

  @override
  String analysisRecentWhy(int count, int days) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String daysString = daysNumberFormat.format(days);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString arquivos novos ou alterados nos últimos $daysString dias.',
      one: '$countString arquivo novo ou alterado nos últimos $daysString dias.',
      zero: '$countString arquivos novos ou alterados nos últimos $daysString dias.',
    );
    return '$_temp0';
  }

  @override
  String get analysisAppFolders => 'Pastas de apps';

  @override
  String get analysisAppFoldersWhy => 'Pastas criadas pelos seus apps. Confira e apague o que não usa mais.';

  @override
  String get analysisRecJunk => 'Lixo e cache';

  @override
  String get analysisRecJunkWhy => 'Miniaturas, temporários, logs e restos de apps desinstalados.';

  @override
  String get analysisRecDuplicatesEstimateWhy => 'Arquivos com o mesmo tamanho. Toque para conferir o conteúdo.';

  @override
  String get analysisRecDuplicatesWhy => 'Cópias idênticas; a mais antiga de cada grupo é mantida.';

  @override
  String get analysisCheck => 'Conferir';

  @override
  String analysisRecLargeWhy(String size) {
    return 'Arquivos com $size ou mais.';
  }

  @override
  String get analysisRecVideos => 'Vídeos grandes';

  @override
  String analysisRecVideosWhy(String size) {
    return 'Vídeos com $size ou mais.';
  }

  @override
  String get analysisRecOldDownloads => 'Downloads antigos';

  @override
  String analysisRecOldDownloadsWhy(int days) {
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String daysString = daysNumberFormat.format(days);

    return 'Na pasta Download e sem alteração há mais de $daysString dias.';
  }

  @override
  String get analysisRecInstalledApks => 'APKs já instalados';

  @override
  String get analysisRecInstalledApksWhy => 'O app já está no aparelho; o instalador não é mais necessário.';

  @override
  String get analysisRecScreenshots => 'Capturas de tela';

  @override
  String get analysisRecScreenshotsWhy => 'Prints e gravações de tela acumulados.';

  @override
  String get analysisRecMessengers => 'Mídias do WhatsApp e Telegram';

  @override
  String get analysisRecMessengersWhy => 'Fotos, vídeos, áudios e documentos recebidos e enviados.';

  @override
  String get analysisRecOldFiles => 'Arquivos antigos';

  @override
  String analysisRecOldFilesWhy(String size) {
    return 'Com mais de $size e sem alteração há mais de um ano.';
  }

  @override
  String get analysisRecTrash => 'Lixeira do Nexa';

  @override
  String get analysisRecTrashWhy => 'Itens excluídos ainda ocupam espaço até a lixeira ser esvaziada.';

  @override
  String analysisUpTo(String size) {
    return 'até $size';
  }

  @override
  String analysisDeletedAgo(String when) {
    return 'Excluído $when';
  }

  @override
  String analysisSent(String size) {
    return '$size enviados';
  }

  @override
  String analysisSentByYou(String size) {
    return '$size enviados por você';
  }

  @override
  String get analysisReceived => 'Recebidos';

  @override
  String get analysisNewestFirst => 'Mais recentes primeiro';

  @override
  String analysisContentTitle(String query) {
    return 'Conteúdo: \"$query\"';
  }

  @override
  String analysisTextFilesIn(String folder) {
    return 'Arquivos de texto em $folder';
  }

  @override
  String get analysisRecent => 'Recentes';

  @override
  String analysisChangedInDays(int days) {
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String daysString = daysNumberFormat.format(days);

    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Alterados nos últimos $daysString dias',
      one: 'Alterados no último $daysString dia',
      zero: 'Alterados nos últimos $daysString dias',
    );
    return '$_temp0';
  }

  @override
  String analysisSizeOrMore(String size) {
    return 'Com $size ou mais';
  }

  @override
  String get analysisIdenticalContent => 'Conteúdo idêntico';

  @override
  String get analysisSimilarSubtitle => 'Fotos quase iguais';

  @override
  String get analysisKeepCopiesInFolder => 'Manter as cópias desta pasta';

  @override
  String analysisLoadMoreFailed(String error) {
    return 'Falha ao carregar mais: $error';
  }

  @override
  String get analysisNothingToRemove => 'Nada a remover: a cópia marcada como Original de cada grupo é sempre mantida.';

  @override
  String analysisTrashCopiesTitle(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mover $countString cópias para a lixeira?',
      one: 'Mover $countString cópia para a lixeira?',
      zero: 'Mover $countString cópias para a lixeira?',
    );
    return '$_temp0';
  }

  @override
  String analysisTrashCopiesMessage(String size) {
    return 'Manda $size para a Lixeira: o espaço é liberado quando ela for esvaziada. Uma cópia de cada grupo é mantida.';
  }

  @override
  String get analysisMove => 'Mover';

  @override
  String analysisCopiesTrashed(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString cópias na lixeira',
      one: '$countString cópia na lixeira',
      zero: '$countString cópias na lixeira',
    );
    return '$_temp0';
  }

  @override
  String analysisCopiesSkipped(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString ignoradas porque mudaram desde a análise',
      one: '$countString ignorada porque mudou desde a análise',
      zero: '$countString ignoradas porque mudaram desde a análise',
    );
    return '$_temp0';
  }

  @override
  String get analysisAlbums => 'Álbuns';

  @override
  String get galleryFavorites => 'Favoritos';

  @override
  String get galleryFavoriteAdd => 'Favoritar';

  @override
  String get galleryFavoriteRemove => 'Tirar dos favoritos';

  @override
  String get galleryFavoritesHint => 'Toque no coração ao ver uma foto';

  @override
  String get analysisWhichCopyToKeep => 'Qual cópia manter';

  @override
  String get analysisKeepInEachGroup => 'Manter em cada grupo';

  @override
  String get analysisClearSelection => 'Limpar seleção';

  @override
  String get analysisRemoveSelectedCopies => 'Remover cópias selecionadas';

  @override
  String get analysisRemoveExtraCopies => 'Remover cópias extras';

  @override
  String get analysisFailedTitle => 'Falha na análise';

  @override
  String get analysisAnalyzing => 'Analisando…';

  @override
  String get analysisNothingFound => 'Nada encontrado';

  @override
  String analysisLargeSummary(int count, String minSize, String total) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString arquivos com $minSize ou mais · $total no total',
      one: '$countString arquivo com $minSize ou mais · $total no total',
      zero: '$countString arquivos com $minSize ou mais · $total no total',
    );
    return '$_temp0';
  }

  @override
  String analysisCanBeFreed(String size) {
    return '$size podem ser liberados';
  }

  @override
  String get analysisOriginal => 'Original';

  @override
  String analysisSimilarGroup(int count, String group) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Grupo $group · $countString imagens parecidas',
      one: 'Grupo $group · $countString imagem parecida',
      zero: 'Grupo $group · $countString imagens parecidas',
    );
    return '$_temp0';
  }

  @override
  String analysisDuplicateGroup(int count, String group, String size) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Grupo $group · $countString cópias de $size',
      one: 'Grupo $group · $countString cópia de $size',
      zero: 'Grupo $group · $countString cópias de $size',
    );
    return '$_temp0';
  }

  @override
  String get analysisType => 'Tipo';

  @override
  String get analysisModified => 'Modificado';

  @override
  String get analysisAnyType => 'Qualquer tipo';

  @override
  String get analysisMinMb => 'Mínimo (MB)';

  @override
  String get analysisNoMin => 'Sem mínimo';

  @override
  String get analysisMaxMb => 'Máximo (MB)';

  @override
  String get analysisNoMax => 'Sem máximo';

  @override
  String get analysisApply => 'Aplicar';

  @override
  String analysisUsedOfTotal(String used, String total) {
    return '$used de $total usados';
  }

  @override
  String get analysisAnalyzingStorage => 'Analisando o armazenamento…';

  @override
  String get analysisNotAnalyzedYet => 'Ainda não analisado. Toque em atualizar para começar.';

  @override
  String analysisFirstScanProgress(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Primeira análise: $countString arquivos',
      one: 'Primeira análise: $countString arquivo',
      zero: 'Primeira análise: $countString arquivos',
    );
    return '$_temp0';
  }

  @override
  String analysisUpdatingProgress(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Atualizando: $countString arquivos',
      one: 'Atualizando: $countString arquivo',
      zero: 'Atualizando: $countString arquivos',
    );
    return '$_temp0';
  }

  @override
  String get analysisCalculatingFreeable => 'Calculando o que dá para liberar…';

  @override
  String get analysisNothingToFree => 'Nada para liberar agora. Tudo em ordem!';

  @override
  String get analysisYouCanFree => 'Você pode liberar';

  @override
  String get analysisReview => 'Revisar';

  @override
  String get analysisCurrentFolder => 'Pasta atual';

  @override
  String get analysisCurrentFolderHint => 'Analisar a pasta aberta na aba Arquivos';

  @override
  String analysisDonutLabel(String share, String breakdown) {
    return '$share usado. $breakdown';
  }

  @override
  String get analysisUsedLower => 'usado';

  @override
  String get analysisSystem => 'Sistema';

  @override
  String get analysisStorageAnalysis => 'Análise do armazenamento';

  @override
  String analysisNFilesAnalyzed(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString arquivos analisados…',
      one: '$countString arquivo analisado…',
      zero: '$countString arquivos analisados…',
    );
    return '$_temp0';
  }

  @override
  String get analysisRecentFiles => 'Arquivos criados recentemente';

  @override
  String analysisRecentSummary(int count, int days, String size) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String daysString = daysNumberFormat.format(days);

    return '$countString nos últimos $daysString dias · $size';
  }

  @override
  String get analysisJunkFiles => 'Arquivos de lixo';

  @override
  String analysisJunkSummary(String size) {
    return 'Miniaturas em cache e temporários · $size';
  }

  @override
  String get analysisCleanNow => 'Limpar agora';

  @override
  String get analysisDuplicateFiles => 'Arquivos duplicados';

  @override
  String get analysisDuplicateFilesHint => 'Compara o conteúdo dos arquivos (pode demorar)';

  @override
  String analysisLargeCardSummary(int count, String minSize, String total) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString com $minSize ou mais · $total';
  }

  @override
  String get analysisRedundantFiles => 'Arquivos redundantes';

  @override
  String analysisRedundantSummary(int count, String size) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString itens (.tmp, .log, vazios e pastas vazias) · $size',
      one: '$countString item (.tmp, .log, vazios e pastas vazias) · $size',
      zero: '$countString itens (.tmp, .log, vazios e pastas vazias) · $size',
    );
    return '$_temp0';
  }

  @override
  String get analysisRedundantHint => 'Temporários, logs, arquivos e pastas vazios';

  @override
  String get analysisAppLinkedFolders => 'Pastas associadas a aplicativos';

  @override
  String get analysisIdentifying => 'Identificando…';

  @override
  String get analysisAppFoldersTitle => 'Pastas de aplicativos';

  @override
  String get analysisShowInFolder => 'Mostrar na pasta';

  @override
  String analysisSizeInItems(int count, String size) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$size em $countString itens',
      one: '$size em $countString item',
      zero: '$size em $countString itens',
    );
    return '$_temp0';
  }

  @override
  String get analysisViewBlocks => 'Ver em blocos';

  @override
  String get analysisViewList => 'Ver lista';

  @override
  String analysisSmallerItems(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '+$countString menores';
  }

  @override
  String get viewerMoreOptions => 'Mais opções';

  @override
  String get viewerUndo => 'Desfazer';

  @override
  String get viewerEdit => 'Editar';

  @override
  String get viewerPlay => 'Tocar';

  @override
  String get viewerPause => 'Pausar';

  @override
  String get viewerPrevious => 'Anterior';

  @override
  String get viewerPassword => 'Senha';

  @override
  String viewerEnterNumberRange(int max) {
    return 'Digite um número de 1 a $max';
  }

  @override
  String get viewerApkTitle => 'Instalar app';

  @override
  String get viewerApkUnreadable => 'Não foi possível ler este APK (pode estar corrompido).';

  @override
  String get viewerApkVersion => 'Versão';

  @override
  String get viewerApkPackage => 'Pacote';

  @override
  String get viewerApkInstalled => 'Instalada';

  @override
  String get viewerApkNotInstalled => 'Não instalado';

  @override
  String viewerApkInstallerError(String error) {
    return 'Não foi possível abrir o instalador: $error';
  }

  @override
  String get viewerApkReinstall => 'Atualizar / reinstalar';

  @override
  String get viewerApkInstall => 'Instalar';

  @override
  String get viewerApkViewContents => 'Ver conteúdo';

  @override
  String viewerImageRotateError(String error) {
    return 'Não foi possível girar: $error';
  }

  @override
  String viewerImageDeleteError(String error) {
    return 'Não foi possível excluir: $error';
  }

  @override
  String viewerImageMovedToTrash(String name) {
    return '\"$name\" movido para a lixeira';
  }

  @override
  String get viewerSlideshow => 'Slideshow';

  @override
  String viewerSlideshowEvery(int seconds) {
    final intl.NumberFormat secondsNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return 'Slideshow a cada $secondsString s';
  }

  @override
  String get viewerImageRotateSave => 'Girar 90° e salvar';

  @override
  String get viewerSetAs => 'Definir como…';

  @override
  String viewerTrackOf(int current, int total) {
    final intl.NumberFormat currentNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Faixa $currentString de $totalString';
  }

  @override
  String get viewerUnsupportedFormat => 'Formato não suportado pelo player embutido.';

  @override
  String get viewerNowPlaying => 'Tocando agora';

  @override
  String get viewerQueue => 'Fila';

  @override
  String get viewerPlaylists => 'Playlists';

  @override
  String get viewerAddToPlaylist => 'Adicionar à playlist';

  @override
  String get viewerSetAsRingtone => 'Definir como toque';

  @override
  String get viewerShuffleOn => 'Aleatório: ligado';

  @override
  String get viewerShuffleOff => 'Aleatório: desligado';

  @override
  String viewerSeekBack(int seconds) {
    final intl.NumberFormat secondsNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return 'Voltar $secondsString s';
  }

  @override
  String viewerSeekForward(int seconds) {
    final intl.NumberFormat secondsNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return 'Avançar $secondsString s';
  }

  @override
  String get viewerNextTrack => 'Próxima';

  @override
  String get viewerRepeatOff => 'Repetir: desligado';

  @override
  String get viewerRepeatAll => 'Repetir: todas';

  @override
  String get viewerRepeatOne => 'Repetir: esta faixa';

  @override
  String viewerPlaylistEmpty(String name) {
    return 'Nenhuma música de \"$name\" foi encontrada.';
  }

  @override
  String viewerQueueTitle(String tracks) {
    return 'Fila · $tracks';
  }

  @override
  String get viewerEnterName => 'Digite um nome';

  @override
  String get viewerNewPlaylistItem => 'Nova playlist…';

  @override
  String get viewerNewPlaylist => 'Nova playlist';

  @override
  String viewerAddedTo(String name) {
    return 'Adicionado a $name';
  }

  @override
  String viewerPlaylistSaveError(String error) {
    return 'Não foi possível salvar a playlist: $error';
  }

  @override
  String get viewerNoPlaylists => 'Nenhuma playlist ainda';

  @override
  String get viewerNoPlaylistsHint => 'Use \"Adicionar à playlist\" no menu de uma música ou salve a fila do player.';

  @override
  String get viewerOptions => 'Opções';

  @override
  String get viewerRenamePlaylist => 'Renomear playlist';

  @override
  String viewerDeleteNamed(String name) {
    return 'Excluir \"$name\"?';
  }

  @override
  String get viewerSongsStay => 'As músicas continuam no aparelho.';

  @override
  String get viewerAndroidOnly => 'Disponível só no Android.';

  @override
  String viewerSetNamedAs(String name) {
    return 'Definir \"$name\" como';
  }

  @override
  String get viewerRingtonePhone => 'Toque do telefone';

  @override
  String get viewerRingtoneNotification => 'Som de notificação';

  @override
  String get viewerRingtoneAlarm => 'Alarme';

  @override
  String get viewerRingtonePermTitle => 'Permitir alterar o toque';

  @override
  String get viewerRingtonePermBody =>
      'O Android exige que você libere \"Modificar configurações do sistema\" para o Nexa Files. Ative a opção na próxima tela, volte e toque em \"Definir como toque\" de novo.';

  @override
  String get viewerOpenSettings => 'Abrir configurações';

  @override
  String get viewerRingtoneSetNotification => 'Som de notificação definido';

  @override
  String get viewerRingtoneSetAlarm => 'Alarme definido';

  @override
  String get viewerRingtoneSetPhone => 'Toque do telefone definido';

  @override
  String viewerSetError(String error) {
    return 'Não foi possível definir: $error';
  }

  @override
  String get viewerPdfProtected => 'PDF protegido';

  @override
  String get viewerGoToPage => 'Ir para a página';

  @override
  String viewerRangeLabel(int max) {
    return '1 a $max';
  }

  @override
  String get viewerGo => 'Ir';

  @override
  String get viewerCloseSearch => 'Fechar busca';

  @override
  String get viewerSearchPdf => 'Buscar no PDF';

  @override
  String get viewerNextMatch => 'Próximo';

  @override
  String viewerPageOf(int current, int total) {
    final intl.NumberFormat currentNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Página $currentString de $totalString';
  }

  @override
  String get viewerSearch => 'Buscar';

  @override
  String get viewerNormalMode => 'Modo normal';

  @override
  String get viewerNightMode => 'Modo noturno';

  @override
  String get viewerExtractPages => 'Extrair páginas';

  @override
  String get viewerPdfOpenError => 'Não foi possível abrir o PDF';

  @override
  String get viewerPdfOpenErrorHint => 'O arquivo pode estar corrompido ou protegido por senha.';

  @override
  String get viewerReset => 'Zerar';

  @override
  String get viewerSubtitleStyle => 'Estilo da legenda';

  @override
  String get viewerSubtitleSample => 'Exemplo de legenda';

  @override
  String viewerSizePercent(int percent) {
    final intl.NumberFormat percentNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return 'Tamanho: $percentString%';
  }

  @override
  String get viewerEqualizer => 'Equalizador';

  @override
  String viewerVolumePercent(int percent) {
    final intl.NumberFormat percentNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return 'Volume: $percentString%';
  }

  @override
  String viewerVolumeBoosted(int percent) {
    final intl.NumberFormat percentNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return 'Volume: $percentString% (reforçado)';
  }

  @override
  String get viewerVideoColors => 'Cores do vídeo';

  @override
  String get viewerBrightness => 'Brilho';

  @override
  String get viewerContrast => 'Contraste';

  @override
  String get viewerSaturation => 'Saturação';

  @override
  String get viewerRestore => 'Restaurar';

  @override
  String viewerNMinutes(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString minutos',
      one: '$countString minuto',
      zero: '$countString minutos',
    );
    return '$_temp0';
  }

  @override
  String get viewerSleepEndOfThisVideo => 'No fim deste vídeo';

  @override
  String get viewerSleepTurnOff => 'Desligar timer';

  @override
  String get viewerFileTooLarge => 'Arquivo grande demais para o editor (máximo 5 MB).';

  @override
  String viewerOpenError(String error) {
    return 'Não foi possível abrir: $error';
  }

  @override
  String get viewerEncoding => 'Codificação';

  @override
  String viewerWillSaveAs(String encoding) {
    return 'Será salvo em $encoding';
  }

  @override
  String get viewerGoToLine => 'Ir para a linha';

  @override
  String viewerLineRange(int max) {
    return 'Linha (1 a $max)';
  }

  @override
  String get viewerNoRecent => 'Nenhum outro arquivo aberto recentemente';

  @override
  String get viewerRecent => 'Abertos recentemente';

  @override
  String viewerCopySaved(String path) {
    return 'Cópia salva em $path';
  }

  @override
  String viewerSaveFailed(String error) {
    return 'Falha ao salvar: $error';
  }

  @override
  String get viewerSaved => 'Salvo';

  @override
  String viewerNotSavedEncoding(String error) {
    return 'Não salvo: $error. Escolha UTF-8 em Codificação.';
  }

  @override
  String get viewerDiscardTitle => 'Descartar alterações?';

  @override
  String get viewerDiscardBody => 'As mudanças não salvas serão perdidas.';

  @override
  String get viewerDiscard => 'Descartar';

  @override
  String get viewerPlainText => 'Texto';

  @override
  String get viewerReadOnly => 'somente leitura';

  @override
  String get viewerWebImageBlocked => 'imagem da internet (bloqueada)';

  @override
  String get viewerRedo => 'Refazer';

  @override
  String get viewerPreview => 'Pré-visualizar';

  @override
  String get viewerSaveCopy => 'Salvar cópia';

  @override
  String get viewerFind => 'Localizar';

  @override
  String get viewerUseLf => 'Usar fim de linha LF';

  @override
  String get viewerUseCrlf => 'Usar fim de linha CRLF';

  @override
  String get viewerNowCrlf => 'Agora: CRLF (Windows)';

  @override
  String get viewerNowLf => 'Agora: LF (Linux, Android)';

  @override
  String get viewerNoWrap => 'Sem quebra de linha';

  @override
  String get viewerWrap => 'Quebrar linhas';

  @override
  String get viewerFontBigger => 'Aumentar fonte';

  @override
  String get viewerFontSmaller => 'Diminuir fonte';

  @override
  String get viewerFitFit => 'Ajustar';

  @override
  String get viewerFitCrop => 'Preencher (cortar)';

  @override
  String get viewerFitStretch => 'Esticar';

  @override
  String get viewerAudioSubtitles => 'Áudio e legendas';

  @override
  String get viewerSpeed => 'Velocidade';

  @override
  String get viewerEditVideo => 'Editar vídeo';

  @override
  String get viewerRotateScreen => 'Girar tela';

  @override
  String get viewerPip => 'Janela flutuante';

  @override
  String get viewerMore => 'Mais';

  @override
  String get viewerPrevVideo => 'Vídeo anterior';

  @override
  String get viewerNextVideo => 'Próximo vídeo';

  @override
  String get viewerLockControls => 'Travar controles';

  @override
  String get viewerLangPortuguese => 'Português';

  @override
  String get viewerLangEnglish => 'Inglês';

  @override
  String get viewerLangSpanish => 'Espanhol';

  @override
  String get viewerLangFrench => 'Francês';

  @override
  String get viewerLangGerman => 'Alemão';

  @override
  String get viewerLangItalian => 'Italiano';

  @override
  String get viewerLangJapanese => 'Japonês';

  @override
  String get viewerLangKorean => 'Coreano';

  @override
  String get viewerLangChinese => 'Chinês';

  @override
  String get viewerLangRussian => 'Russo';

  @override
  String viewerTrackN(int n) {
    final intl.NumberFormat nNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String nString = nNumberFormat.format(n);

    return 'Faixa $nString';
  }

  @override
  String get viewerMono => 'mono';

  @override
  String get viewerStereo => 'estéreo';

  @override
  String get viewerAudio => 'Áudio';

  @override
  String get viewerSubtitles => 'Legendas';

  @override
  String get viewerSubtitlesOff => 'Desligadas';

  @override
  String get viewerImportSubtitleItem => 'Importar legenda…';

  @override
  String get viewerImportSubtitleHint => 'Arquivo .srt ou .vtt de qualquer pasta';

  @override
  String viewerVideoOf(int current, int total) {
    final intl.NumberFormat currentNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Vídeo $currentString de $totalString';
  }

  @override
  String get viewerImportSubtitle => 'Importar legenda';

  @override
  String get viewerStreamError => 'Não foi possível abrir o stream. Confira o link e a conexão.';

  @override
  String viewerResumingFrom(String time) {
    return 'Continuando de $time';
  }

  @override
  String get viewerFromStart => 'Do início';

  @override
  String get viewerTimerEndReached => 'Timer: fim do vídeo';

  @override
  String viewerZoomPercent(int percent) {
    final intl.NumberFormat percentNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return 'Zoom $percentString%';
  }

  @override
  String viewerBrightnessPercent(int percent) {
    final intl.NumberFormat percentNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return 'Brilho $percentString%';
  }

  @override
  String viewerVolumeLevel(int current, int total) {
    final intl.NumberFormat currentNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Volume $currentString/$totalString';
  }

  @override
  String get viewerPipUnavailable => 'Janela flutuante indisponível';

  @override
  String get viewerUnlock => 'Destravar';

  @override
  String get viewerControlsLocked => 'Controles travados';

  @override
  String get viewerAbMarkA => 'Repetir trecho A-B: marcar A';

  @override
  String get viewerAbMarkB => 'Repetir trecho A-B: marcar B';

  @override
  String get viewerAbStop => 'Parar repetição A-B';

  @override
  String get viewerSyncSubtitle => 'Sincronizar legenda';

  @override
  String get viewerSyncAudio => 'Sincronizar áudio';

  @override
  String get viewerEqAndVolume => 'Equalizador e volume';

  @override
  String get viewerSleepTimer => 'Timer para parar';

  @override
  String get viewerSleepAtEnd => 'No fim do vídeo';

  @override
  String get viewerActive => 'Ativo';

  @override
  String get viewerOff => 'Desligado';

  @override
  String get viewerLoopOn => 'Repetir este vídeo: ligado';

  @override
  String get viewerLoop => 'Repetir este vídeo';

  @override
  String get viewerCast => 'Transmitir para TV';

  @override
  String get viewerSnapshot => 'Capturar quadro';

  @override
  String get viewerSnapshotHint => 'Salva em Imagens/Nexa Player';

  @override
  String get viewerFrameStep => 'Avançar um quadro';

  @override
  String get viewerBackgroundOn => 'Tocar em segundo plano: ligado';

  @override
  String get viewerBackground => 'Tocar em segundo plano';

  @override
  String get viewerBackgroundHint => 'Continua o som com a tela desligada ou em outro app';

  @override
  String get viewerDecoderSw => 'Decodificador: software (SW)';

  @override
  String get viewerDecoderHw => 'Decodificador: hardware (HW)';

  @override
  String get viewerDecoderHint => 'Troque se o vídeo travar ou a imagem ficar errada';

  @override
  String get viewerSubDelayHint => 'Positivo: a legenda aparece mais tarde. Negativo: mais cedo.';

  @override
  String get viewerAudioDelayHint => 'Atrasa o som quando ele chega antes da imagem.';

  @override
  String get viewerTimerPaused => 'Timer: pausado';

  @override
  String get viewerTimerOff => 'Timer desligado';

  @override
  String get viewerStopAtEnd => 'Para no fim do vídeo';

  @override
  String viewerStopInMinutes(int minutes) {
    final intl.NumberFormat minutesNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String minutesString = minutesNumberFormat.format(minutes);

    return 'Para em $minutesString min';
  }

  @override
  String get viewerLooping => 'Repetindo este vídeo';

  @override
  String get viewerLoopOff => 'Repetição desligada';

  @override
  String get viewerBgPlays => 'Toca em segundo plano';

  @override
  String get viewerBgPauses => 'Pausa ao sair do app';

  @override
  String get viewerDecoderSoftware => 'Decodificador: software';

  @override
  String get viewerDecoderHardware => 'Decodificador: hardware';

  @override
  String viewerAbRepeating(String from, String to) {
    return 'Repetindo $from → $to';
  }

  @override
  String get viewerAbOff => 'Repetição A-B desligada';

  @override
  String get viewerSnapshotFailed => 'Não foi possível capturar';

  @override
  String get viewerFrameSaved => 'Quadro salvo';

  @override
  String get viewerOpenStreamTitle => 'Abrir link de vídeo ou áudio';

  @override
  String get viewerStreamLabel => 'https://… (MP4, M3U8, rádio)';

  @override
  String get viewerPlayAction => 'Reproduzir';

  @override
  String get viewerStreamInvalid => 'Use um link http:// ou https://';

  @override
  String get viewerArchiveProtected => 'Arquivo protegido';

  @override
  String viewerExtractError(String error) {
    return 'Não foi possível extrair: $error';
  }

  @override
  String get viewerArchivePasswordProtected => 'Arquivo protegido por senha';

  @override
  String get viewerWrongPassword => 'Senha incorreta';

  @override
  String get viewerExtract => 'Extrair';

  @override
  String get viewerOpening => 'Abrindo…';

  @override
  String get viewerExtractSelectedTitle => 'Extrair selecionados para';

  @override
  String get viewerExtractHere => 'Extrair aqui';

  @override
  String get viewerExtracting => 'Extraindo…';

  @override
  String viewerExtractingIn(String path) {
    return 'Extraindo em $path';
  }

  @override
  String get viewerClearSelection => 'Limpar seleção';

  @override
  String get viewerExtractSelectedTo => 'Extrair selecionados para…';

  @override
  String get viewerExtractAll => 'Extrair tudo';

  @override
  String get viewerPasswordProtected => 'Protegido por senha';

  @override
  String get viewerArchiveInvalid => 'Arquivo inválido, corrompido ou formato não suportado';

  @override
  String get viewerEnterPassword => 'Digitar senha';

  @override
  String get viewerParentFolder => 'Pasta acima';

  @override
  String viewerArchiveSummary(String files, String size) {
    return '$files · $size descompactado';
  }

  @override
  String get viewerArchiveHint => 'Toque para abrir; toque longo para selecionar';

  @override
  String get vaultPasswordTooShort => 'Use pelo menos 8 caracteres (não há como recuperar)';

  @override
  String get vaultCreatePasswordTitle => 'Criar senha do cofre';

  @override
  String get vaultPasswordTitle => 'Senha do cofre';

  @override
  String get vaultPasswordLabel => 'Senha';

  @override
  String get vaultContinue => 'Continuar';

  @override
  String get vaultRepeatPassword => 'Repita a senha';

  @override
  String get vaultCreateVault => 'Criar cofre';

  @override
  String get vaultPasswordsDontMatch => 'As senhas não coincidem';

  @override
  String get vaultCreating => 'Criando cofre…';

  @override
  String get vaultOpening => 'Abrindo cofre…';

  @override
  String get vaultUseFingerprintTitle => 'Usar digital?';

  @override
  String get vaultUseFingerprintMessage =>
      'Destrancar o cofre com a digital nas próximas vezes. A senha continua valendo.';

  @override
  String get vaultUseFingerprint => 'Usar digital';

  @override
  String get vaultNotNow => 'Agora não';

  @override
  String get vaultMoveTitle => 'Mover para o cofre?';

  @override
  String vaultMoveOneMessage(String name) {
    return '\"$name\" será criptografado (AES-256) e removido daqui. Só volta com a senha do cofre.';
  }

  @override
  String vaultMoveManyMessage(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString itens serão criptografados (AES-256) e removidos daqui. Só voltam com a senha do cofre.',
      one: '$countString item será criptografado (AES-256) e removido daqui. Só volta com a senha do cofre.',
      zero: '$countString itens serão criptografados (AES-256) e removidos daqui. Só voltam com a senha do cofre.',
    );
    return '$_temp0';
  }

  @override
  String get vaultMove => 'Mover';

  @override
  String get vaultEncrypting => 'Criptografando…';

  @override
  String vaultFilesInVault(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString arquivos no cofre',
      one: '$countString arquivo no cofre',
      zero: '$countString arquivos no cofre',
    );
    return '$_temp0';
  }

  @override
  String get vaultOpeningFile => 'Abrindo…';

  @override
  String get vaultRestoring => 'Restaurando…';

  @override
  String vaultRestoredIn(String path) {
    return 'Restaurado em $path';
  }

  @override
  String get vaultDeleteTitle => 'Apagar do cofre?';

  @override
  String vaultDeleteMessage(String name) {
    return '\"$name\" será apagado para sempre.';
  }

  @override
  String get vaultDeleteAction => 'Apagar';

  @override
  String get vaultRestoreOriginal => 'Restaurar ao local original';

  @override
  String get vaultDeleteFromVault => 'Apagar do cofre';

  @override
  String get vaultTitle => 'Cofre';

  @override
  String get vaultLock => 'Trancar';

  @override
  String get vaultLocked => 'Cofre trancado';

  @override
  String get vaultEncrypted => 'Cofre criptografado';

  @override
  String get vaultLockedMessage => 'Digite a senha para ver seus arquivos protegidos.';

  @override
  String get vaultIntroMessage => 'Guarde fotos e documentos com criptografia AES-256.';

  @override
  String get vaultUnlock => 'Destrancar';

  @override
  String get vaultEmpty => 'Cofre vazio';

  @override
  String get vaultEmptyMessage => 'Em Arquivos, selecione itens e toque em Mais › Mover para o cofre.';

  @override
  String get vaultFingerprintOn => 'Digital ativada para o cofre';

  @override
  String get vaultFingerprintOff => 'Digital desativada';

  @override
  String get vaultDisableFingerprint => 'Desativar digital';

  @override
  String get vaultUnlockWithFingerprint => 'Destrancar com digital';

  @override
  String get vaultBiometricReason => 'Destrancar o cofre do Nexa Files';

  @override
  String get netBackupNeedServer => 'Cadastre um servidor em Rede primeiro (SFTP, WebDAV, S3…).';

  @override
  String get netBackupPickFolder => 'Pasta para fazer backup';

  @override
  String get netBackupScheduled => 'Backup agendado';

  @override
  String get netBackupRemoveTitle => 'Remover este backup?';

  @override
  String get netBackupRemoveMessage => 'Os arquivos já enviados continuam no servidor.';

  @override
  String netPasswordFor(String server) {
    return 'Senha de $server';
  }

  @override
  String get netPassword => 'Senha';

  @override
  String get netConnecting => 'Conectando…';

  @override
  String netBackupNoticeTitle(String server) {
    return 'Backup: $server';
  }

  @override
  String netProgressOf(int done, int total, String name) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$doneString de $totalString · $name';
  }

  @override
  String get netCancelled => 'Cancelado';

  @override
  String netFailedWith(String error) {
    return 'Falhou: $error';
  }

  @override
  String get netAutoBackupTitle => 'Backup automático';

  @override
  String get netNewBackup => 'Novo backup';

  @override
  String get netNoBackups => 'Nenhum backup ainda';

  @override
  String get netNoBackupsMessage =>
      'Envie fotos, vídeos ou documentos sozinho para um servidor seu. Só manda o que ainda não está lá e nunca apaga nada.';

  @override
  String get netWifiOnlySuffix => ' · só no Wi-Fi';

  @override
  String get netNeverRun => 'Ainda não rodou';

  @override
  String netLastRun(String date, String result) {
    return 'Última: $date · $result';
  }

  @override
  String get netRunNow => 'Fazer agora';

  @override
  String get netDaily => 'Diário';

  @override
  String get netWeekly => 'Semanal';

  @override
  String netEveryHours(int hours) {
    final intl.NumberFormat hoursNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String hoursString = hoursNumberFormat.format(hours);

    return 'A cada $hoursString h';
  }

  @override
  String get netServer => 'Servidor';

  @override
  String get netServerFolder => 'Pasta no servidor';

  @override
  String get netWifiOnly => 'Só no Wi-Fi';

  @override
  String netCastSearchFailed(String error) {
    return 'Falha ao procurar: $error';
  }

  @override
  String get netCastTitle => 'Transmitir para TV';

  @override
  String get netSearchAgain => 'Procurar de novo';

  @override
  String get netCastConnecting => 'Conectando à TV…';

  @override
  String get netCastSearching => 'Procurando TVs na rede…';

  @override
  String get netCastNoTv => 'Nenhuma TV encontrada';

  @override
  String get netCastNoTvMessage =>
      'A TV precisa estar ligada, na mesma rede Wi-Fi e com o compartilhamento DLNA/\"Espelhamento de mídia\" ativo.';

  @override
  String get netBack10 => 'Voltar 10 s';

  @override
  String get netPause => 'Pausar';

  @override
  String get netPlay => 'Tocar';

  @override
  String get netForward30 => 'Avançar 30 s';

  @override
  String get netStopCasting => 'Parar transmissão';

  @override
  String get netFtpNoticeTitle => 'Servidor FTP ligado';

  @override
  String get netStop => 'Parar';

  @override
  String get netFtpNeedWifi => 'Conecte-se a uma rede Wi-Fi para usar o FTP.';

  @override
  String netCouldNotStart(String error) {
    return 'Não foi possível iniciar: $error';
  }

  @override
  String netFtpPortBusy(String port) {
    return 'A porta $port está ocupada ou indisponível. Escolha outra em Configurações > Servidor FTP.';
  }

  @override
  String get netFtpPickRoot => 'Pasta do servidor FTP';

  @override
  String get netUseThisFolder => 'Usar esta pasta';

  @override
  String netCopiedLabel(String label) {
    return '$label copiado';
  }

  @override
  String get netFtpTitle => 'Servidor FTP';

  @override
  String netFtpIntro(String folder) {
    return 'Acesse \"$folder\" pelo Explorador de Arquivos do Windows, FileZilla ou outro cliente FTP na mesma rede.';
  }

  @override
  String get netAddress => 'Endereço';

  @override
  String get netUser => 'Usuário';

  @override
  String get netStopServer => 'Parar servidor';

  @override
  String get netStartServer => 'Iniciar servidor';

  @override
  String get netSharedFolder => 'Pasta compartilhada';

  @override
  String get netChange => 'Trocar';

  @override
  String get netTrustedOnly => 'Use só em rede confiável';

  @override
  String get netFtpWarning =>
      'FTP não é criptografado. Sem senha fixa nas Configurações, a senha muda a cada início. O servidor desliga ao sair desta tela.';

  @override
  String get netScanTitle => 'Procurar na rede';

  @override
  String get netUnreachable => 'Não foi possível conectar. Veja se o aparelho está ligado e na mesma rede.';

  @override
  String get netSendTo => 'Enviar para';

  @override
  String get netSearching => 'Procurando…';

  @override
  String get netTapServiceToAdd => 'Toque no serviço para cadastrar';

  @override
  String get netFolderGone => 'A pasta não existe mais';

  @override
  String get netHistoryTitle => 'Histórico de envios';

  @override
  String get netHistoryEmpty => 'Nada enviado ou recebido ainda';

  @override
  String netSentTo(String peer) {
    return 'Enviado para $peer';
  }

  @override
  String netReceivedFrom(String peer) {
    return 'Recebido de $peer';
  }

  @override
  String get netMore => 'Mais';

  @override
  String get netDeleteRecord => 'Apagar registro';

  @override
  String get netSyncTitle => 'Sincronizar pastas';

  @override
  String get netSyncLocalHint => 'Pasta aberta em Arquivos';

  @override
  String get netSyncRemoteHint => 'Pasta atual do servidor';

  @override
  String get netSyncNote => 'Copia só o que falta do outro lado. Nada é apagado nem sobrescrito.';

  @override
  String get netCompare => 'Comparar';

  @override
  String get netSyncComparing => 'Comparando as pastas…';

  @override
  String get netSyncUpToDate => 'Tudo em dia: nada a copiar.';

  @override
  String netSyncToUpload(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString para enviar';
  }

  @override
  String netSyncToDownload(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString para baixar';
  }

  @override
  String get netAndSeparator => ' e ';

  @override
  String netSyncConflicts(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString com tamanho diferente nos dois lados (mantidos).',
      one: '$countString com tamanho diferente nos dois lados (mantidos).',
      zero: '$countString com tamanho diferente nos dois lados (mantidos).',
    );
    return '$_temp0';
  }

  @override
  String netSyncCompareFailed(String error) {
    return 'Falha ao comparar: $error';
  }

  @override
  String get netSyncDone => 'Sincronização concluída.';

  @override
  String netSyncDoneWithFailures(int count, String names) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Concluída com $countString falhas: $names',
      one: 'Concluída com $countString falha: $names',
      zero: 'Concluída com $countString falhas: $names',
    );
    return '$_temp0';
  }

  @override
  String get netSync => 'Sincronizar';

  @override
  String get netNearbyTitle => 'Enviar para aparelho';

  @override
  String get netShareNexa => 'Compartilhar o Nexa';

  @override
  String get netHistory => 'Histórico';

  @override
  String get netSend => 'Enviar';

  @override
  String get netReceive => 'Receber';

  @override
  String netWaitingAccept(String peer) {
    return 'Aguardando $peer aceitar…';
  }

  @override
  String netConfirmCode(String code) {
    return 'Código de confirmação: $code\nConfira se é o mesmo nos dois aparelhos.';
  }

  @override
  String netSendingTo(String peer) {
    return 'Enviando para $peer';
  }

  @override
  String netTransferProgress(String name, String done, String total) {
    return '$name · $done de $total';
  }

  @override
  String get netSendCancelled => 'Envio cancelado';

  @override
  String netSendFailed(String error) {
    return 'Falha no envio: $error';
  }

  @override
  String get netNearbyHint =>
      'O outro aparelho precisa abrir o Nexa em Enviar para aparelho → Receber, na mesma rede Wi-Fi.';

  @override
  String get netNoFilesChosenHint =>
      'Toque nos tipos acima ou selecione itens em Arquivos e use Mais → Enviar para aparelho.';

  @override
  String netAndMore(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'e mais $countString…';
  }

  @override
  String get netReceivingFiles => 'Recebendo arquivos';

  @override
  String netReceivedCount(int count, String peer) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Recebidos $countString de $peer';
  }

  @override
  String netNotVisible(String error) {
    return 'Não foi possível ficar visível na rede: $error';
  }

  @override
  String netReceiveTitle(String peer) {
    return 'Receber de $peer?';
  }

  @override
  String get netAccept => 'Aceitar';

  @override
  String get netDecline => 'Recusar';

  @override
  String netReceivingFrom(String peer) {
    return 'Recebendo de $peer…';
  }

  @override
  String get netPreparing => 'Preparando…';

  @override
  String netVisibleAs(String name) {
    return 'Visível como \"$name\"';
  }

  @override
  String netReceiveHint(String folder) {
    return 'Mantenha esta tela aberta. Você confirma cada envio antes de receber.\nOs arquivos vão para $folder.';
  }

  @override
  String get netWifiNoticeApp => 'Compartilhando o Nexa por Wi-Fi';

  @override
  String get netWifiNotice => 'Compartilhamento por Wi-Fi ligado';

  @override
  String get netApkNotFound => 'APK do app não encontrado';

  @override
  String get netWifiNeeded => 'Conecte-se a uma rede Wi-Fi para compartilhar.';

  @override
  String get netWifiTitle => 'Transferir por Wi-Fi';

  @override
  String get netWifiIntroApp =>
      'Envie o instalador do Nexa para um celular que ainda não tem o app. Ele lê o QR na mesma rede Wi-Fi, baixa o APK e instala.';

  @override
  String netWifiIntro(String folder) {
    return 'Compartilhe \"$folder\" com qualquer computador ou celular na mesma rede.';
  }

  @override
  String get netWifiScanQr => 'Leia o QR ou abra no navegador do outro celular:';

  @override
  String get netWifiOpenBrowser => 'Abra no navegador do outro aparelho:';

  @override
  String get netAddressCopied => 'Endereço copiado';

  @override
  String get netCopyAddress => 'Copiar endereço';

  @override
  String get netStopSharing => 'Parar compartilhamento';

  @override
  String get netStartSharing => 'Iniciar compartilhamento';

  @override
  String get netPrivate => 'Privado por padrão';

  @override
  String get netPrivateHint =>
      'O endereço tem um código aleatório novo a cada início, só funciona na sua rede e o servidor desliga ao sair desta tela.';

  @override
  String get netNoScreenLock => 'O aparelho não tem bloqueio de tela: servidores abrem sem desbloqueio.';

  @override
  String get netUnlockReason => 'Desbloquear para abrir o servidor';

  @override
  String get netUnlockCancelled => 'Desbloqueio cancelado';

  @override
  String netConnectFailed(String error) {
    return 'Falha ao conectar: $error';
  }

  @override
  String get netTitle => 'Rede';

  @override
  String get netAddServer => 'Adicionar servidor';

  @override
  String get netSectionTransfer => 'Transferir e fazer backup';

  @override
  String get netNearbySubtitle => 'Para outro celular ou PC com o Nexa, na mesma rede Wi-Fi.';

  @override
  String get netAutoBackupSubtitle => 'Envia fotos e pastas sozinho para um servidor seu.';

  @override
  String get netFtpSubtitle => 'Abra a pasta no Explorador do Windows ou no FileZilla.';

  @override
  String get netSectionServers => 'Servidores e nuvens';

  @override
  String get netNoServers => 'Nenhum servidor salvo';

  @override
  String get netNoServersHint => 'Conecte um PC, NAS ou nuvem por SFTP, WebDAV (Nextcloud), SMB, FTP ou S3.';

  @override
  String get netServerOptions => 'Opções do servidor';

  @override
  String get netPasswordForgotten => 'Senha esquecida';

  @override
  String get netEdit => 'Editar';

  @override
  String get netForgetPassword => 'Esquecer senha';

  @override
  String get netPasswordNote =>
      'A senha fica no cofre criptografado do sistema depois da primeira conexão; use \"Esquecer senha\" para apagá-la. O suporte a SMB ainda é experimental.';

  @override
  String get netWifiSubtitle => 'Abra a pasta atual de Arquivos no navegador do PC, sem cabo.';

  @override
  String get netHostChangedTitle => 'A identidade do servidor mudou';

  @override
  String netHostChangedMessage(String expected, String received) {
    return 'A conexão foi bloqueada. Isso acontece quando o servidor é reinstalado, mas também pode ser alguém se passando por ele.\n\nEsperado: $expected\nRecebido: $received\n\nSe a mudança for legítima, remova e adicione o servidor de novo.';
  }

  @override
  String get netGotIt => 'Entendi';

  @override
  String netFirstConnection(String host) {
    return 'Primeira conexão com $host';
  }

  @override
  String netCheckFingerprint(String fingerprint) {
    return 'Confira se a impressão digital abaixo é a do seu servidor:\n\n$fingerprint\n\nSó perguntamos na primeira vez. Se ela mudar, a conexão é bloqueada.';
  }

  @override
  String get netTrustConnect => 'Confiar e conectar';

  @override
  String get netPresetNextcloud => 'https://SEU-SERVIDOR/remote.php/dav/files/USUARIO/';

  @override
  String get netPresetR2 => 'https://ID-DA-CONTA.r2.cloudflarestorage.com/BUCKET';

  @override
  String get netNewServer => 'Novo servidor';

  @override
  String get netEditServer => 'Editar servidor';

  @override
  String get netSftpHint => 'Servidores Linux, Raspberry Pi, NAS e VPS (SSH). Criptografado.';

  @override
  String get netWebdavHint => 'Nextcloud, ownCloud, NAS e serviços com WebDAV. Use https.';

  @override
  String get netSmbHint => 'Pastas compartilhadas do Windows (experimental).';

  @override
  String get netFtpPlainHint => 'FTP comum.';

  @override
  String get netFtpTlsHint => 'FTP com TLS: criptografado, mas o certificado do servidor não é conferido.';

  @override
  String get netS3Hint => 'Amazon S3, Cloudflare R2, Backblaze B2, Wasabi ou MinIO. Usuário = chave de acesso.';

  @override
  String get netGdriveHint => 'Ao salvar, abre o login da sua conta Google.';

  @override
  String get netAddressWebdav => 'Endereço WebDAV (ex.: https://nuvem.com/remote.php/dav/files/usuario/)';

  @override
  String get netAddressS3 => 'Endereço (ex.: s3.sa-east-1.amazonaws.com ou …/meu-bucket)';

  @override
  String get netAddressExample => 'Endereço (ex.: 192.168.0.10)';

  @override
  String netPortDefault(String port) {
    return 'Porta (padrão $port)';
  }

  @override
  String get netAccessKey => 'Chave de acesso (Access Key ID)';

  @override
  String get netEncryption => 'Criptografia';

  @override
  String get netEncryptionNone => 'Nenhuma';

  @override
  String get netTlsExplicit => 'TLS explícito (FTPES)';

  @override
  String get netTlsImplicit => 'TLS implícito (FTPS)';

  @override
  String get netActiveMode => 'Modo ativo';

  @override
  String get netActiveModeHint => 'Use só se o modo passivo (padrão) não listar as pastas.';

  @override
  String get netDomain => 'Domínio ou grupo de trabalho (opcional)';

  @override
  String get netKeyLogin => 'Entrar com chave privada';

  @override
  String get netKeyLoginHint => 'Arquivo PEM ou OpenSSH (id_rsa, id_ed25519…).';

  @override
  String get netKeyChosen => 'Chave escolhida';

  @override
  String get netKeySaved => 'Chave salva no cofre';

  @override
  String get netKeyNone => 'Nenhuma chave escolhida';

  @override
  String get netChoose => 'Escolher…';

  @override
  String get netNickname => 'Apelido (opcional)';

  @override
  String netKeySaveFailed(String error) {
    return 'Não foi possível guardar a chave no cofre: $error';
  }

  @override
  String get netKeyFileTitle => 'Arquivo da chave privada';

  @override
  String get netKeyTooLarge => 'grande demais para uma chave';

  @override
  String netKeyInvalid(String error) {
    return 'Esse arquivo não é uma chave privada SSH (PEM ou OpenSSH): $error';
  }

  @override
  String netGoogleLoginFailed(String error) {
    return 'Não foi possível entrar no Google: $error';
  }

  @override
  String get netGoogleOneAccount => 'No Android, o Nexa usa uma conta Google por vez. Remova a atual para trocar.';

  @override
  String netDriveFailed(String error) {
    return 'Falha ao acessar o Google Drive: $error';
  }

  @override
  String get netKeyPasswordTitle => 'Senha da chave privada';

  @override
  String get netKeyPassword => 'Senha da chave';

  @override
  String get netConnect => 'Conectar';

  @override
  String get netSecretKey => 'Chave secreta';

  @override
  String get netAccessPassword => 'Senha de acesso';

  @override
  String get netPasswordOptional => 'Senha (deixe vazio se não houver)';

  @override
  String netErrorWith(String error) {
    return 'Erro: $error';
  }

  @override
  String netDownloadedTo(String folder) {
    return 'Baixado em $folder';
  }

  @override
  String netOpeningName(String name) {
    return 'Abrindo $name';
  }

  @override
  String get netFileChangedTitle => 'O arquivo foi alterado. Enviar a nova versão para o servidor?';

  @override
  String netFileChangedMessage(String name, String folder) {
    return '$name será substituído em $folder.';
  }

  @override
  String get netUpload => 'Enviar';

  @override
  String get netNewVersionSent => 'Nova versão enviada';

  @override
  String get netCopyFirst => 'Copie arquivos na aba Arquivos e volte aqui para enviar.';

  @override
  String netFilesUploaded(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString arquivos enviados',
      one: '$countString arquivo enviado',
      zero: '$countString arquivos enviados',
    );
    return '$_temp0';
  }

  @override
  String get netNewRemoteFolder => 'Nova pasta remota';

  @override
  String get netCreate => 'Criar';

  @override
  String get netFolderCreated => 'Pasta criada';

  @override
  String get netRenamed => 'Renomeado';

  @override
  String get netDeleteRemoteTitle => 'Excluir no servidor?';

  @override
  String get netDeleted => 'Excluído';

  @override
  String get netUploadCopied => 'Enviar copiados';

  @override
  String get netSyncWithOpen => 'Sincronizar com a pasta aberta em Arquivos';

  @override
  String get netServerError => 'Erro no servidor';

  @override
  String get netOpenInOther => 'Abrir em outro app';

  @override
  String get netDownload => 'Baixar';

  @override
  String get browserNoPermission => 'Sem permissão para abrir esta pasta.';

  @override
  String browserCannotOpen(String message) {
    return 'Não foi possível abrir: $message';
  }

  @override
  String get browserCreate => 'Criar';

  @override
  String get browserFilterHint => 'Filtrar nesta pasta…';

  @override
  String get browserSearchSubfolders => 'Buscar o nome nas subpastas';

  @override
  String get browserSearchContent => 'Buscar dentro dos arquivos de texto';

  @override
  String get browserSearch => 'Buscar';

  @override
  String get browserViewMode => 'Modo de exibição';

  @override
  String get browserMoreOptions => 'Mais opções';

  @override
  String get browserForward => 'Avançar';

  @override
  String get browserRecentFolders => 'Pastas recentes';

  @override
  String get browserNewWindow => 'Nova janela';

  @override
  String browserWindowsCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Janelas ($countString)';
  }

  @override
  String get browserRemoveBookmark => 'Remover dos favoritos';

  @override
  String get browserAddBookmark => 'Adicionar aos favoritos';

  @override
  String get browserShowHidden => 'Mostrar ocultos';

  @override
  String get browserClipboard => 'Área de transferência';

  @override
  String get browserSelectAll => 'Selecionar tudo';

  @override
  String get browserInvertSelection => 'Inverter seleção';

  @override
  String get browserNoRecentFolders => 'Nenhuma pasta visitada ainda';

  @override
  String get browserNewFolder => 'Nova pasta';

  @override
  String get browserNewTextFile => 'Novo arquivo de texto';

  @override
  String get browserNewWordDoc => 'Novo documento do Word (.docx)';

  @override
  String get browserNewDocument => 'Novo documento';

  @override
  String get browserNewDocumentFileName => 'Documento.docx';

  @override
  String get browserGoToParent => 'Voltar para a pasta acima';

  @override
  String get browserEmptyFolder => 'Pasta vazia';

  @override
  String get browserNothingFound => 'Nada encontrado nesta pasta';

  @override
  String get browserWindows => 'Janelas';

  @override
  String browserPasteToMove(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString itens para mover',
      one: '$countString item para mover',
      zero: '$countString itens para mover',
    );
    return '$_temp0';
  }

  @override
  String browserPasteToCopy(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString itens para copiar',
      one: '$countString item para copiar',
      zero: '$countString itens para copiar',
    );
    return '$_temp0';
  }

  @override
  String get browserPasteHere => 'Colar aqui';

  @override
  String get browserSortDate => 'Data';

  @override
  String get browserSortType => 'Tipo';

  @override
  String get browserSort => 'Ordenar';

  @override
  String get browserSortDescending => 'Ordem decrescente';

  @override
  String get browserCut => 'Recortar';

  @override
  String get browserSend => 'Enviar';

  @override
  String get browserMore => 'Mais';

  @override
  String get browserPlayInOrder => 'Tocar em sequência';

  @override
  String get videoNewBadge => 'NOVO';

  @override
  String get musicArtists => 'Artistas';

  @override
  String get musicAlbums => 'Álbuns de música';

  @override
  String get musicUnknown => 'Desconhecido';

  @override
  String get musicPlayAll => 'Tocar tudo';

  @override
  String get musicEmpty => 'Nenhuma música encontrada';

  @override
  String musicSongs(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count músicas', one: '1 música');
    return '$_temp0';
  }

  @override
  String get browserSelectRange => 'Selecionar intervalo';

  @override
  String get browserSelectRangeHint => 'Marca tudo entre o primeiro e o último selecionado';

  @override
  String get browserSendToDevice => 'Enviar para aparelho';

  @override
  String get browserBatchRename => 'Renomear em lote';

  @override
  String get browserCompressZip7z => 'Compactar (ZIP/7z)';

  @override
  String get browserMergePdfs => 'Juntar PDFs';

  @override
  String get browserMergeVideos => 'Juntar vídeos';

  @override
  String get browserInListOrder => 'Na ordem da lista';

  @override
  String get browserImagesToPdf => 'Criar PDF com as imagens';

  @override
  String get browserMoveToVault => 'Mover para o cofre';

  @override
  String get browserHideFromList => 'Ocultar da lista';

  @override
  String get browserHideFromListHint => 'Some do navegador sem renomear';

  @override
  String get browserPinned => 'Fixado';

  @override
  String get browserOptions => 'Opções';

  @override
  String get browserFullStorageAnalysis => 'Análise completa do armazenamento';

  @override
  String get browserClipboardHint => 'Toque num conjunto para colar nesta pasta';

  @override
  String get browserClipCut => 'Recortado';

  @override
  String get browserClipCopied => 'Copiado';

  @override
  String get browserClipGone => 'Esses itens não existem mais no lugar de origem';

  @override
  String get browserPasteIntoItself => 'Não dá para colar uma pasta dentro dela mesma';

  @override
  String get browserMoveToTitle => 'Mover para';

  @override
  String get browserCopyToTitle => 'Copiar para';

  @override
  String get browserMoveHere => 'Mover aqui';

  @override
  String get browserCopyHere => 'Copiar aqui';

  @override
  String get browserPutIntoItself => 'Não dá para colocar uma pasta dentro dela mesma';

  @override
  String get browserAlreadyHere => 'Já está nesta pasta';

  @override
  String browserHiddenMarked(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString itens marcados — some quando \"Mostrar ocultos\" estiver desligado',
      one: '$countString item marcado — some quando \"Mostrar ocultos\" estiver desligado',
      zero: '$countString itens marcados — some quando \"Mostrar ocultos\" estiver desligado',
    );
    return '$_temp0';
  }

  @override
  String browserHiddenFromList(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString itens ocultos da lista · Configurações › Itens ocultos',
      one: '$countString item oculto da lista · Configurações › Itens ocultos',
      zero: '$countString itens ocultos da lista · Configurações › Itens ocultos',
    );
    return '$_temp0';
  }

  @override
  String get browserPathCopied => 'Caminho copiado';

  @override
  String get browserExtractTo => 'Extrair para';

  @override
  String get browserExtractHere => 'Extrair aqui';

  @override
  String browserSetAsFailed(String message) {
    return 'Não foi possível abrir o \"Usar como\": $message';
  }

  @override
  String get browserNoShortcuts => 'O launcher deste aparelho não aceita atalhos';

  @override
  String get browserOpenAsText => 'Texto';

  @override
  String get browserOpenAsImage => 'Imagem';

  @override
  String get browserOpenAsVideo => 'Vídeo';

  @override
  String get browserOpenAsAudio => 'Áudio';

  @override
  String get browserOpenAsOtherApp => 'Outro app…';

  @override
  String get browserApkNotInstalled => 'Não instalado';

  @override
  String get browserApkInstalled => 'Instalado';

  @override
  String browserApkInstalledVersion(String version) {
    return 'Instalado ($version)';
  }

  @override
  String get browserCloseOthers => 'Fechar as outras';

  @override
  String get browserStartupWindows => 'Janelas ao iniciar';

  @override
  String get browserStartupKeepSnack => 'Estas janelas abrem ao iniciar o app';

  @override
  String get browserStartupLastSnack => 'Ao iniciar, reabre as janelas da última vez';

  @override
  String get browserStartupKeep => 'Abrir estas janelas ao iniciar';

  @override
  String get browserStartupLast => 'Reabrir as da última vez ao iniciar';

  @override
  String get browserCloseWindow => 'Fechar janela';

  @override
  String get browserKeyboardShortcuts => 'Atalhos de teclado';

  @override
  String get browserKeyDeleteForever => 'Excluir sem passar pela lixeira';

  @override
  String get browserKeySwitchWindow => 'Janela seguinte / anterior';

  @override
  String get browserKeyClearSelection => 'Limpar seleção ou fechar a busca';

  @override
  String get browserKeyOpenSelected => 'Abrir o item selecionado';

  @override
  String get browserKeyClickSelect => 'Ctrl+clique marca um a um; Shift+clique marca o intervalo';

  @override
  String get browserKeyMouseButtons => 'Botões laterais do mouse: voltar e avançar';

  @override
  String get browserKeyDrop => 'Arraste arquivos do sistema para cá para copiá-los';

  @override
  String get browserDropHere => 'Solte para copiar para esta pasta';

  @override
  String get browserDetailType => 'Tipo';

  @override
  String get browserDetailFolder => 'Pasta';

  @override
  String get browserDetailContains => 'Contém';

  @override
  String browserAndJoin(String first, String second) {
    return '$first e $second';
  }

  @override
  String browserFilesInSubfolders(String files, String subfolders) {
    return '$files em $subfolders';
  }

  @override
  String get browserDetailModified => 'Modificado';

  @override
  String get browserAnalyzeFolder => 'Analisar pasta';

  @override
  String get browserDetailSelected => 'Selecionados';

  @override
  String get browserDetailTotalSize => 'Tamanho total';

  @override
  String get browserDetailInTotal => 'Ao todo';

  @override
  String get browserDetailPath => 'Caminho';

  @override
  String get browserCalculating => 'Calculando…';

  @override
  String get browserUnavailable => 'Indisponível';

  @override
  String get browserDetailCreated => 'Criado';

  @override
  String get browserDetailAccessed => 'Último acesso';

  @override
  String get browserPermRead => 'Leitura';

  @override
  String get browserPermNoRead => 'Sem leitura';

  @override
  String get browserPermWrite => 'gravação';

  @override
  String get browserPermReadOnly => 'somente leitura';

  @override
  String get browserPermHidden => 'oculto';

  @override
  String get browserDetailPermissions => 'Permissões';

  @override
  String get browserChecking => 'Verificando…';

  @override
  String get browserDetailPhoto => 'Foto';

  @override
  String get browserDetailResolution => 'Resolução';

  @override
  String get browserDetailPhotoDate => 'Data da foto';

  @override
  String get browserDetailMake => 'Fabricante';

  @override
  String get browserDetailModel => 'Modelo';

  @override
  String get browserDetailLocation => 'Localização';

  @override
  String get browserPhotoLocationWarning =>
      'Esta foto carrega o local onde foi tirada. Quem receber o arquivo pode ver.';

  @override
  String get browserDetailDuration => 'Duração';

  @override
  String get browserDetailVideoCodec => 'Codec de vídeo';

  @override
  String get browserDetailAudioCodec => 'Codec de áudio';

  @override
  String get browserDetailApp => 'Aplicativo';

  @override
  String get browserDetailVersion => 'Versão';

  @override
  String get browserDetailPackage => 'Pacote';

  @override
  String browserDetailYesVersion(String version) {
    return 'Sim (versão $version)';
  }

  @override
  String get browserNoAppToOpen => 'Nenhum app instalado abre este tipo de arquivo';

  @override
  String browserCannotReadFolder(String message) {
    return 'Não foi possível ler a pasta: $message';
  }

  @override
  String get browserNothingToShare => 'Nada para compartilhar: a pasta está vazia';

  @override
  String browserTooManyToShare(int limit) {
    return 'Mais de $limit arquivos é demais para compartilhar de uma vez. Compacte a pasta ou use \"Enviar para aparelho\".';
  }

  @override
  String get browserNewNoteFileName => 'nota.txt';

  @override
  String browserQuotedName(String name) {
    return '\"$name\"';
  }

  @override
  String get browserTrashConfirmTitle => 'Mover para a lixeira?';

  @override
  String get browserDeleteConfirmTitle => 'Excluir permanentemente?';

  @override
  String browserTrashConfirmBody(String what) {
    return '$what: dá para restaurar pela Lixeira.';
  }

  @override
  String browserDeleteConfirmBody(String what) {
    return '$what será apagado para sempre.';
  }

  @override
  String get browserMove => 'Mover';

  @override
  String browserMovedToTrash(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString itens movidos para a lixeira',
      one: '$countString item movido para a lixeira',
      zero: '$countString itens movidos para a lixeira',
    );
    return '$_temp0';
  }

  @override
  String browserDeletedCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString itens excluídos',
      one: '$countString item excluído',
      zero: '$countString itens excluídos',
    );
    return '$_temp0';
  }

  @override
  String browserConflicts(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString itens já existem aqui',
      one: '$countString item já existe aqui',
      zero: '$countString itens já existem aqui',
    );
    return '$_temp0';
  }

  @override
  String get browserKeepBoth => 'Manter os dois';

  @override
  String get browserKeepBothHint => 'Os novos recebem \" (1)\" no nome';

  @override
  String get browserSkipDuplicates => 'Pular os repetidos';

  @override
  String get browserArchiveDefaultName => 'Arquivos';

  @override
  String get browserCompressing => 'Compactando…';

  @override
  String browserPasswordArchiveCreated(String format) {
    return '$format protegido com senha (AES-256) criado';
  }

  @override
  String get browserPasswordTooShort => 'A senha precisa de pelo menos 4 caracteres';

  @override
  String get browserPasswordsMismatch => 'As senhas não conferem';

  @override
  String get browserZipHint => 'Abre em qualquer aparelho, sem app extra.';

  @override
  String get browser7zHint => 'Arquivos menores (LZMA2). Precisa de 7-Zip ou similar para abrir.';

  @override
  String get browserTarHint => 'Junta sem comprimir; comum em Linux e backups.';

  @override
  String get browserCompression => 'Compressão';

  @override
  String get browserProtectWithPassword => 'Proteger com senha';

  @override
  String get browserAesEncryption => 'Criptografia AES-256';

  @override
  String get browserPassword => 'Senha';

  @override
  String get browserRepeatPassword => 'Repita a senha';

  @override
  String get browserExtracting => 'Extraindo…';

  @override
  String browserExtractedTo(String path) {
    return 'Extraído em $path';
  }

  @override
  String browserCannotExtract(String error) {
    return 'Não foi possível extrair: $error';
  }

  @override
  String get browserPasswordProtected => 'Arquivo protegido por senha';

  @override
  String get browserWrongPassword => 'Senha incorreta';

  @override
  String get browserExtract => 'Extrair';

  @override
  String get browserInProgress => 'Em andamento…';

  @override
  String browserErrorWith(String error) {
    return 'Erro: $error';
  }

  @override
  String get browserOpenInNewTab => 'Abrir em nova aba';

  @override
  String get browserOpenWith => 'Abrir com…';

  @override
  String get browserCopyPath => 'Copiar caminho';

  @override
  String get compareTitle => 'Comparar pastas';

  @override
  String get compareWith => 'Comparar com…';

  @override
  String get compareWithHint => 'Ver o que falta ou mudou na outra pasta';

  @override
  String get comparePickTitle => 'Comparar com qual pasta?';

  @override
  String get compareNested => 'Uma pasta está dentro da outra. Escolha duas pastas separadas.';

  @override
  String compareReading(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Lendo as pastas… $countString itens',
      one: 'Lendo as pastas… $countString item',
      zero: 'Lendo as pastas…',
    );
    return '$_temp0';
  }

  @override
  String get compareCheckingContent => 'Conferindo o conteúdo byte a byte. Em pastas grandes pode demorar.';

  @override
  String get compareIdentical => 'As pastas são iguais';

  @override
  String compareSame(int count, String size) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString arquivos iguais ($size)',
      one: '$countString arquivo igual ($size)',
      zero: 'Nenhum arquivo igual',
    );
    return '$_temp0';
  }

  @override
  String get compareBySize =>
      'Comparado pelo nome e tamanho. Para ter certeza de que nenhuma cópia está corrompida, confira o conteúdo.';

  @override
  String get compareByContent => 'Conteúdo conferido byte a byte.';

  @override
  String get compareCheckContent => 'Conferir conteúdo';

  @override
  String compareOnlyIn(String name) {
    return 'Só em $name';
  }

  @override
  String get compareDifferent => 'Mesmo nome, conteúdo diferente';

  @override
  String get compareDifferentHint =>
      'Esses não são copiados nem substituídos. Toque para abrir a pasta e decidir qual manter.';

  @override
  String compareCopyTo(String name) {
    return 'Copiar para $name';
  }

  @override
  String get compareCopyConfirmTitle => 'Copiar o que falta?';

  @override
  String compareCopyConfirm(int count, String size, String name) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString arquivos ($size) vão para $name. Nada é substituído nem apagado.',
      one: '$countString arquivo ($size) vai para $name. Nada é substituído nem apagado.',
      zero: 'Nada a copiar.',
    );
    return '$_temp0';
  }

  @override
  String compareNoSpace(String need, String free) {
    return 'Falta espaço: precisa de $need e há $free livres';
  }

  @override
  String get compareCopyStarted => 'Copiando. Quando terminar, a comparação é refeita.';

  @override
  String compareFailed(String error) {
    return 'Não foi possível comparar: $error';
  }

  @override
  String compareTargetGone(String path) {
    return 'A pasta não existe mais: $path';
  }

  @override
  String get browserOpenAs => 'Abrir como…';

  @override
  String get browserAddToPlaylist => 'Adicionar à playlist';

  @override
  String get browserSetAsRingtone => 'Definir como toque';

  @override
  String get browserAddToHomeScreen => 'Adicionar à tela inicial';

  @override
  String get browserSearchWeb => 'Pesquisar na web';

  @override
  String get browserEditImage => 'Editar imagem';

  @override
  String get browserSetAs => 'Definir como…';

  @override
  String get browserSetAsHint => 'Papel de parede, foto do contato';

  @override
  String get browserEditVideo => 'Editar vídeo';

  @override
  String get browserCastToTv => 'Transmitir para TV';

  @override
  String get browserViewContents => 'Ver conteúdo';

  @override
  String get browserExtractToEllipsis => 'Extrair para…';

  @override
  String get browserUnpinFromTop => 'Desafixar do topo';

  @override
  String get browserPinToTop => 'Fixar no topo';

  @override
  String browserNotFound(String path) {
    return 'Não encontrado: $path';
  }

  @override
  String appsCannotInstall(String error) {
    return 'Não foi possível instalar: $error';
  }

  @override
  String get appsNoBackups => 'Nenhum backup';

  @override
  String appsNoBackupsHint(String path) {
    return 'Os APKs salvos ficam em $path';
  }

  @override
  String appsBackupsIn(int count, String path) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString backups em $path',
      one: '$countString backup em $path',
      zero: '$countString backups em $path',
    );
    return '$_temp0';
  }

  @override
  String get appsInstall => 'Instalar';

  @override
  String appsLeftoverTitle(String name) {
    return 'Apagar as pastas de $name?';
  }

  @override
  String appsLeftoverBody(String folders) {
    return 'O app foi removido, mas deixou:\n$folders';
  }

  @override
  String get appsErase => 'Apagar';

  @override
  String appsFoldersDeleted(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString pastas apagadas',
      one: '$countString pasta apagada',
      zero: '$countString pastas apagadas',
    );
    return '$_temp0';
  }

  @override
  String appsFoldersDeletedPartial(int count, int failed) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);
    final intl.NumberFormat failedNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String failedString = failedNumberFormat.format(failed);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString pastas apagadas; o Android não deixou apagar $failedString',
      one: '$countString pasta apagada; o Android não deixou apagar $failedString',
      zero: '$countString pastas apagadas; o Android não deixou apagar $failedString',
    );
    return '$_temp0';
  }

  @override
  String get appsRemovedApps => 'apps removidos';

  @override
  String appsSaving(String name) {
    return 'Salvando $name…';
  }

  @override
  String appsBackupSavedTo(String path) {
    return 'Backup salvo em $path';
  }

  @override
  String get appsOpenFolder => 'Abrir pasta';

  @override
  String appsCannotSaveApk(String error) {
    return 'Não foi possível salvar o APK: $error';
  }

  @override
  String appsCannotUninstall(String error) {
    return 'Não foi possível desinstalar: $error';
  }

  @override
  String appsBackupsSavedTo(int count, String path) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString backups salvos em $path',
      one: '$countString backup salvo em $path',
      zero: '$countString backups salvos em $path',
    );
    return '$_temp0';
  }

  @override
  String get appsSystemCannotUninstall => 'Apps do sistema não podem ser desinstalados.';

  @override
  String appsUninstallTitle(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Desinstalar $countString apps?',
      one: 'Desinstalar $countString app?',
      zero: 'Desinstalar $countString apps?',
    );
    return '$_temp0';
  }

  @override
  String get appsUninstallBody => 'O Android vai pedir confirmação de cada um.';

  @override
  String get appsUninstall => 'Desinstalar';

  @override
  String appsVersion(String version) {
    return 'Versão $version';
  }

  @override
  String appsParts(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString partes',
      one: '$countString parte',
      zero: '$countString partes',
    );
    return '$_temp0';
  }

  @override
  String get appsBackupApk => 'Backup do APK';

  @override
  String appsSavesTo(String path) {
    return 'Salva em $path';
  }

  @override
  String get appsSplitHint => 'App em partes: salva um .apks';

  @override
  String get appsShareApk => 'Compartilhar APK';

  @override
  String get appsSystemDetails => 'Detalhes no sistema';

  @override
  String get appsSystemDetailsHint => 'Permissões, armazenamento, forçar parada';

  @override
  String get appsClearSelection => 'Limpar seleção';

  @override
  String get appsTitle => 'Apps';

  @override
  String get appsBackupApks => 'Backup dos APKs';

  @override
  String get appsSortFilter => 'Ordenar e filtrar';

  @override
  String get appsRecentlyUpdated => 'Atualizados recentemente';

  @override
  String get appsShowSystem => 'Mostrar apps do sistema';

  @override
  String get appsTabInstalled => 'Instalados';

  @override
  String get appsTabBackups => 'Backups';

  @override
  String get appsSearch => 'Buscar apps';

  @override
  String get appsCannotList => 'Não foi possível listar os apps';

  @override
  String appsSummary(int count, String size) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString apps · $size em APKs',
      one: '$countString app · $size em APKs',
      zero: '$countString apps · $size em APKs',
    );
    return '$_temp0';
  }

  @override
  String get appsSystem => 'Sistema';

  @override
  String get editorCut => 'Recortar';

  @override
  String get editorPaste => 'Colar';

  @override
  String get editorSelectAll => 'Selecionar tudo';

  @override
  String get editorFind => 'Localizar';

  @override
  String get editorFindRegex => 'Localizar (regex)';

  @override
  String get editorMatchCase => 'Diferenciar maiúsculas';

  @override
  String get editorRegex => 'Expressão regular';

  @override
  String get editorPrevious => 'Anterior';

  @override
  String get editorNext => 'Próximo';

  @override
  String get editorReplaceWith => 'Substituir por';

  @override
  String get editorReplaceWithRegex => 'Substituir por (\$1, \$&)';

  @override
  String get editorReplaceAll => 'Todos';

  @override
  String editorOpenDocFailed(String error) {
    return 'Não foi possível abrir o documento: $error';
  }

  @override
  String editorSavedTo(String path) {
    return 'Salvo em $path';
  }

  @override
  String editorSaveFailed(String error) {
    return 'Falha ao salvar: $error';
  }

  @override
  String get editorDiscardTitle => 'Descartar alterações?';

  @override
  String get editorDiscardMessage => 'As mudanças não salvas serão perdidas.';

  @override
  String get editorDiscard => 'Descartar';

  @override
  String get editorDocxLossy =>
      'Este documento tem tabelas ou imagens, que este editor não preserva. Ao salvar, será criada uma cópia — o original fica intacto.';

  @override
  String get editorStartWriting => 'Comece a escrever…';

  @override
  String get editorSaveEditTitle => 'Salvar edição';

  @override
  String get editorSaveEditMessage => 'Substituir o original ou salvar como uma cópia nova?';

  @override
  String get editorReplaceOriginal => 'Substituir original';

  @override
  String get editorSaveCopy => 'Salvar cópia';

  @override
  String get editorWholeVideoMarked => 'O trecho marcado é o vídeo inteiro: não sobraria nada';

  @override
  String editorVideoSavedTo(String path) {
    return 'Vídeo salvo em $path';
  }

  @override
  String get editorExportVideo => 'Exportar vídeo';

  @override
  String get editorKeepSegment => 'Manter o trecho';

  @override
  String get editorRemoveSegment => 'Remover o trecho';

  @override
  String get editorRemoveSegmentHint => 'Junta o início e o fim, sem o trecho marcado';

  @override
  String get editorKeepSegmentHint => 'Exporta só o trecho marcado';

  @override
  String get editorSpeed => 'Velocidade';

  @override
  String get editorSpeedNormal => 'Normal';

  @override
  String get editorBackgroundMusic => 'Música de fundo';

  @override
  String get editorNoMusicHint => 'Nenhuma — toque para escolher';

  @override
  String get editorTapToChange => 'Toque para trocar';

  @override
  String get editorRemoveMusic => 'Remover música';

  @override
  String get editorKeepOriginalAudio => 'Manter o som original';

  @override
  String get editorKeepOriginalAudioHint => 'Mais baixo, por baixo da música';

  @override
  String get editorExport => 'Exportar';

  @override
  String editorMergeVideosTitle(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Juntar $countString vídeos',
      one: 'Juntar $countString vídeo',
      zero: 'Juntar $countString vídeos',
    );
    return '$_temp0';
  }

  @override
  String get editorMergedVideosName => 'Vídeos juntos.mp4';

  @override
  String get editorMerge => 'Juntar';

  @override
  String get editorExportingVideo => 'Exportando vídeo…';

  @override
  String editorExportFailed(String error) {
    return 'Não foi possível exportar: $error';
  }

  @override
  String get editorVideoOpenFailed => 'Não foi possível abrir este vídeo no editor.';

  @override
  String get homeCategoryFiles => 'Gerenciar arquivos';

  @override
  String get homeCategoryClean => 'Limpeza e análise';

  @override
  String get homeCategoryNetwork => 'Rede e nuvem';

  @override
  String get homeCategoryTransfer => 'Transferência';

  @override
  String get homeCategoryMedia => 'Foto, vídeo e som';

  @override
  String get homeCategorySystem => 'Sistema';

  @override
  String get homeToolRecent => 'Recentes';

  @override
  String get homeToolTrash => 'Lixeira';

  @override
  String get homeToolVault => 'Cofre';

  @override
  String get homeToolEditor => 'Editor';

  @override
  String get homeToolWindows => 'Janelas';

  @override
  String get homeToolClean => 'Limpeza';

  @override
  String get homeToolReport => 'Análise';

  @override
  String get homeToolDupes => 'Duplicados';

  @override
  String get homeToolLarge => 'Grandes';

  @override
  String get homeToolCloud => 'Nuvem';

  @override
  String get homeToolScan => 'Procurar rede';

  @override
  String get homeToolCast => 'Transmitir';

  @override
  String get homeToolSend => 'Enviar';

  @override
  String get homeToolPc => 'Ver no PC';

  @override
  String get homeToolGif => 'Vídeo p/ GIF';

  @override
  String get homeToolMergeVideos => 'Juntar vídeos';

  @override
  String get homeToolEditVideo => 'Editar vídeo';

  @override
  String get homeToolEditImage => 'Editar imagem';

  @override
  String get homeToolImagesToPdf => 'Imagens p/ PDF';

  @override
  String get homeToolMergePdfs => 'Juntar PDFs';

  @override
  String get homePickVideoForTv => 'Vídeo para a TV';

  @override
  String get homePickVideoForGif => 'Vídeo para GIF';

  @override
  String get homePickVideosInOrder => 'Escolha os vídeos na ordem';

  @override
  String get homePickImagesInOrder => 'Escolha as imagens na ordem';

  @override
  String get homePickPdfsInOrder => 'Escolha os PDFs na ordem';

  @override
  String homeNoteFileName(String date) {
    return 'Nota $date.txt';
  }

  @override
  String homeNoteCreateFailed(String error) {
    return 'Não foi possível criar a nota: $error';
  }

  @override
  String get homeToolbox => 'Caixa de ferramentas';

  @override
  String get homeToolsDefault => 'Padrão';

  @override
  String get homeToolsDone => 'Concluir';

  @override
  String get homeToolsEdit => 'Editar';

  @override
  String get homeMyTools => 'Minhas ferramentas';

  @override
  String get homeMyToolsEditing => 'Minhas ferramentas (toque para tirar do início)';

  @override
  String get homeSectionPlaces => 'Locais';

  @override
  String get homeSectionBookmarks => 'Favoritos';

  @override
  String get homeSectionLibrary => 'Biblioteca';

  @override
  String get homeSectionNetwork => 'Rede';

  @override
  String get homeSectionTools => 'Ferramentas';

  @override
  String get homeServers => 'Servidores (SFTP, WebDAV, SMB, FTP)';

  @override
  String get homeMenu => 'Menu';

  @override
  String get homeSearchAll => 'Buscar em todo o armazenamento';

  @override
  String searchIn(String folder) {
    return 'Buscar em $folder';
  }

  @override
  String get searchRecent => 'Últimas buscas';

  @override
  String searchForget(String query) {
    return 'Esquecer \"$query\"';
  }

  @override
  String get searchStart => 'O que você procura?';

  @override
  String get searchStartHint => 'Digite parte do nome. Acentos e a ordem das palavras não importam.';

  @override
  String get settingsSearchHistory => 'Lembrar as últimas buscas';

  @override
  String get settingsSearchHistoryHint => 'Ficam só neste aparelho. Desligar apaga as que existem.';

  @override
  String get homeSearch => 'Buscar';

  @override
  String get homeAllTools => 'Todas as ferramentas';

  @override
  String get homeCheckUpdate => 'Verificar atualização';

  @override
  String get homeAll => 'Todas';

  @override
  String get homeLibPhotos => 'Fotos';

  @override
  String get homeLibVideos => 'Vídeos';

  @override
  String get homeLibDocuments => 'Documentos';

  @override
  String get homeLibMusic => 'Música';

  @override
  String get homeLibPrograms => 'Programas';

  @override
  String get homeStorage => 'Armazenamento';

  @override
  String get homeLowSpace => 'Pouco espaço';

  @override
  String get homeAnalyzeSpace => 'Analisar espaço';

  @override
  String get homeLowSpaceHint => 'veja o que limpar';

  @override
  String get homeAnalyzeSpaceHint => 'o que ocupa mais';

  @override
  String homeMinutesAgo(int minutes) {
    final intl.NumberFormat minutesNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String minutesString = minutesNumberFormat.format(minutes);

    return 'há $minutesString min';
  }

  @override
  String homeHoursAgo(int hours) {
    final intl.NumberFormat hoursNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String hoursString = hoursNumberFormat.format(hours);

    return 'há $hoursString h';
  }

  @override
  String get homeRecent => 'Recentes';

  @override
  String get homeHide => 'Ocultar';

  @override
  String get homeShow => 'Mostrar';

  @override
  String get homeSeeAll => 'Ver tudo';

  @override
  String get homeNothingRecent => 'Nada alterado nos últimos 3 dias.';

  @override
  String get homeBookmarks => 'Favoritos';

  @override
  String get homeBookmarksEmpty => 'No menu ⋮ de uma pasta ou arquivo, toque em \"Adicionar aos favoritos\".';

  @override
  String get toolsDefaultBaseName => 'Arquivo';

  @override
  String toolsItemsRenamed(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString itens renomeados',
      one: '$countString item renomeado',
      zero: '$countString itens renomeados',
    );
    return '$_temp0';
  }

  @override
  String toolsRenameFailed(String error) {
    return 'Não foi possível renomear: $error';
  }

  @override
  String get toolsTemplateLabel => 'Modelo do nome';

  @override
  String get toolsTokenName => 'Nome original';

  @override
  String get toolsTokenCounter => 'Contador';

  @override
  String get toolsTokenDate => 'Data';

  @override
  String get toolsTokenExt => 'Extensão';

  @override
  String get toolsStart => 'Início';

  @override
  String get toolsDigits => 'Dígitos (0 = auto)';

  @override
  String get toolsLetterCase => 'Letras';

  @override
  String get toolsChangeExt => 'Trocar extensão';

  @override
  String get toolsExtHint => 'ex.: jpg (vazio tira)';

  @override
  String get toolsModeNumber => 'Numerar';

  @override
  String get toolsModeTemplate => 'Modelo';

  @override
  String get toolsBaseName => 'Nome base';

  @override
  String get toolsFind => 'Localizar';

  @override
  String get toolsReplaceWith => 'Substituir por';

  @override
  String toolsFixNames(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Corrija $countString nomes',
      one: 'Corrija $countString nome',
      zero: 'Corrija $countString nomes',
    );
    return '$_temp0';
  }

  @override
  String toolsRenameItems(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Renomear $countString itens',
      one: 'Renomear $countString item',
      zero: 'Renomear $countString itens',
    );
    return '$_temp0';
  }

  @override
  String get toolsUrlInvalid => 'Digite um link http:// ou https://';

  @override
  String get toolsSaveDownloadsTo => 'Salvar downloads em';

  @override
  String get toolsUrlHint => 'https://exemplo.com/arquivo.zip';

  @override
  String get toolsFileNameHint => 'Nome do arquivo (opcional, senão vem do link)';

  @override
  String get toolsDestination => 'Destino';

  @override
  String get toolsChange => 'Alterar';

  @override
  String toolsDownloadTo(String folder) {
    return 'Baixar para $folder';
  }

  @override
  String get toolsNoDownloads => 'Nenhum download ainda';

  @override
  String get toolsLinkCopied => 'Link copiado';

  @override
  String toolsDownloadProgress(String received, String total) {
    return '$received de $total';
  }

  @override
  String toolsDownloadDone(String size) {
    return 'Concluído · $size';
  }

  @override
  String toolsDownloadFailed(String error) {
    return 'Falhou: $error';
  }

  @override
  String get toolsDownloadCanceled => 'Cancelado';

  @override
  String get toolsDownloadOptions => 'Opções do download';

  @override
  String get toolsDownloadAgain => 'Baixar de novo';

  @override
  String get toolsCopyLink => 'Copiar o link';

  @override
  String toolsPdfFailed(String error) {
    return 'Não foi possível concluir: $error';
  }

  @override
  String toolsPdfSavedTo(String path) {
    return 'PDF salvo em $path';
  }

  @override
  String toolsMergePdfsTitle(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Juntar $countString PDFs',
      one: 'Juntar $countString PDF',
      zero: 'Juntar $countString PDFs',
    );
    return '$_temp0';
  }

  @override
  String get toolsMergedPdfName => 'PDFs juntos.pdf';

  @override
  String get toolsMerge => 'Juntar';

  @override
  String get toolsMergingPdfs => 'Juntando PDFs…';

  @override
  String toolsCreatePdfTitle(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Criar PDF com $countString imagens',
      one: 'Criar PDF com $countString imagem',
      zero: 'Criar PDF com $countString imagens',
    );
    return '$_temp0';
  }

  @override
  String get toolsNewPdfName => 'Documento.pdf';

  @override
  String get toolsCreate => 'Criar';

  @override
  String get toolsPreparingImages => 'Preparando imagens…';

  @override
  String get toolsCreatingPdf => 'Criando PDF…';

  @override
  String toolsExtractTitle(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Extrair páginas ($countString no total)';
  }

  @override
  String get toolsPagesLabel => 'Páginas, ex.: 1-3, 5, 8-';

  @override
  String get toolsExtract => 'Extrair';

  @override
  String toolsPagesFileName(String name) {
    return '$name (páginas).pdf';
  }

  @override
  String get toolsExtractingPages => 'Extraindo páginas…';

  @override
  String get toolsVideoReadFailed => 'Não foi possível ler o vídeo';

  @override
  String get toolsCreatingGif => 'Criando o GIF…';

  @override
  String toolsGifSaved(String name) {
    return 'GIF salvo: $name';
  }

  @override
  String toolsGifFailed(String error) {
    return 'Falha ao criar o GIF: $error';
  }

  @override
  String get toolsGifTitle => 'Vídeo para GIF';

  @override
  String toolsGifStart(String time) {
    return 'Início: $time';
  }

  @override
  String toolsGifDuration(int seconds) {
    final intl.NumberFormat secondsNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return 'Duração: $secondsString s';
  }

  @override
  String get toolsGifSmoothness => 'Fluidez';

  @override
  String toolsGifFps(int fps) {
    final intl.NumberFormat fpsNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String fpsString = fpsNumberFormat.format(fps);

    return '$fpsString qps';
  }

  @override
  String get toolsGifWidth => 'Largura';

  @override
  String get toolsGifCreate => 'Criar GIF';

  @override
  String editorEditedFileName(String name) {
    return '$name (editado)';
  }

  @override
  String editorEditedImageName(String name) {
    return '$name (editada)';
  }

  @override
  String get settingsSectionAppearance => 'Aparência';

  @override
  String get settingsSectionDisplay => 'Exibição';

  @override
  String get settingsSectionFolders => 'Pastas';

  @override
  String get settingsSectionVideoPlayer => 'Player de vídeo';

  @override
  String get settingsSectionArchives => 'Compactação';

  @override
  String get settingsSectionTextEditor => 'Editor de texto';

  @override
  String get settingsSectionNetwork => 'Rede';

  @override
  String get settingsSectionApps => 'Apps';

  @override
  String get settingsSectionSecurity => 'Segurança';

  @override
  String get settingsSectionCleanup => 'Limpeza';

  @override
  String get settingsSectionBackup => 'Backup das configurações';

  @override
  String get settingsSectionAbout => 'Sobre';

  @override
  String get settingsUseTrash => 'Usar a lixeira';

  @override
  String get settingsUseTrashHint => 'Excluir move para a Lixeira do Nexa Files, de onde dá para restaurar';

  @override
  String get settingsAppLock => 'Bloquear o app';

  @override
  String get settingsAppLockHint => 'Pede digital, rosto ou PIN do aparelho ao abrir o Nexa Files';

  @override
  String get settingsAppLockConfirmReason => 'Confirmar o bloqueio do Nexa Files';

  @override
  String get settingsAppLockNoCredential => 'Configure uma digital ou PIN no aparelho antes.';

  @override
  String get settingsLockServers => 'Pedir desbloqueio para abrir servidores';

  @override
  String get settingsLockServersHint => 'Digital, rosto ou PIN antes de conectar a um servidor salvo';

  @override
  String get settingsExportSettings => 'Salvar configurações';

  @override
  String get settingsExportSettingsHint => 'Favoritos, servidores e preferências (senhas não vão junto)';

  @override
  String get settingsImportSettings => 'Restaurar configurações';

  @override
  String get settingsRestoreDefaults => 'Restaurar configurações padrão';

  @override
  String get settingsRestoreDefaultsHint => 'Mantém favoritos, servidores, senhas e o bloqueio do app';

  @override
  String settingsAboutVersion(String version) {
    return 'Nexa Files $version';
  }

  @override
  String get settingsAboutLegal =>
      '© 2026 Salientekill. Sem anúncios nem rastreamento; uso comercial proibido. Nada sai do aparelho sem você pedir.';

  @override
  String get settingsCheckUpdates => 'Verificar atualizações ao abrir';

  @override
  String get settingsCheckUpdatesHint => 'Consulta o GitHub do Nexa no máximo a cada 12 horas';

  @override
  String get settingsCheckUpdatesNow => 'Verificar atualizações';

  @override
  String get settingsExportDiagnostics => 'Exportar diagnóstico';

  @override
  String get settingsExportDiagnosticsHint =>
      'Registros de lentidão e travamentos para Download (sem conteúdo de arquivos)';

  @override
  String get settingsDevMode => 'Modo desenvolvedor';

  @override
  String get settingsDevModeHint =>
      'Grava um registro detalhado (erros, player de vídeo e logs do sistema) que vai junto no diagnóstico. Pode incluir nomes de arquivos. Deixe desligado no uso normal';

  @override
  String get galleryNoDate => 'Sem data';

  @override
  String settingsDiagnosticsSaved(String path) {
    return 'Diagnóstico salvo em $path';
  }

  @override
  String settingsDiagnosticsFailed(String error) {
    return 'Não foi possível exportar o diagnóstico: $error';
  }

  @override
  String settingsAutoCleanScheduleFailed(String error) {
    return 'Não foi possível agendar: $error';
  }

  @override
  String settingsAutoCleanHint(int days) {
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String daysString = daysNumberFormat.format(days);

    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other:
          'Apaga sozinho miniaturas em cache, arquivos temporários e o que está há mais de $daysString dias na lixeira.',
      one:
          'Apaga sozinho miniaturas em cache, arquivos temporários e o que está há mais de $daysString dias na lixeira.',
      zero:
          'Apaga sozinho miniaturas em cache, arquivos temporários e o que está há mais de $daysString dias na lixeira.',
    );
    return '$_temp0';
  }

  @override
  String get settingsAutoCleanOff => 'Desligada';

  @override
  String get settingsAutoCleanDaily => 'Diária';

  @override
  String get settingsAutoCleanWeekly => 'Semanal';

  @override
  String get settingsAutoCleanMonthly => 'Mensal';

  @override
  String settingsAutoCleanLast(String date, String freed, String items) {
    return 'Última: $date · $freed liberados ($items)';
  }

  @override
  String get settingsAutoCleanWindowsNote => 'No Windows, roda ao abrir o app.';

  @override
  String settingsSavedTo(String path) {
    return 'Salvo em $path';
  }

  @override
  String settingsSaveFailed(String error) {
    return 'Não foi possível salvar: $error';
  }

  @override
  String get settingsPickBackup => 'Escolha o backup (.json)';

  @override
  String get settingsRestored => 'Configurações restauradas';

  @override
  String get settingsInvalidFile => 'Arquivo inválido';

  @override
  String get settingsDynamicColor => 'Cores do papel de parede';

  @override
  String get settingsShowHidden => 'Mostrar arquivos ocultos';

  @override
  String get settingsShowHiddenHint => 'Itens que começam com \".\"';

  @override
  String get settingsHiddenItems => 'Itens ocultos';

  @override
  String get settingsHiddenItemsEmpty => 'Escondidos com \"Ocultar da lista\"';

  @override
  String settingsHiddenItemsCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString itens fora da lista do navegador',
      one: '$countString item fora da lista do navegador',
      zero: '$countString itens fora da lista do navegador',
    );
    return '$_temp0';
  }

  @override
  String get settingsHiddenItemsAuthReason => 'Abrir os itens ocultos';

  @override
  String get settingsThumbnails => 'Miniaturas de fotos, vídeos e APKs';

  @override
  String get settingsThumbnailsHint => 'Mostra a prévia no lugar do ícone';

  @override
  String get settingsFolderAppIcons => 'Ícone do app nas pastas';

  @override
  String get settingsFolderAppIconsHint => 'WhatsApp, Telegram e outras pastas criadas por apps';

  @override
  String get settingsFolderCounts => 'Quantidade de itens nas pastas';

  @override
  String get settingsFolderCountsHint => 'Mostra \"12 itens\" embaixo do nome';

  @override
  String get settingsVolumeAlerts => 'Aviso ao conectar pendrive ou cartão';

  @override
  String get settingsVolumeAlertsHint => 'Com atalho para abrir';

  @override
  String get settingsRespectNomedia => 'Respeitar .nomedia';

  @override
  String get settingsRespectNomediaHint => 'Imagens, Vídeos e Áudio ignoram pastas marcadas, como nas galerias';

  @override
  String get settingsHomeDir => 'Pasta inicial';

  @override
  String get settingsDownloadDir => 'Pasta de downloads';

  @override
  String get settingsReceiveDir => 'Pasta para arquivos recebidos';

  @override
  String settingsFolderDefault(String path) {
    return '$path (padrão)';
  }

  @override
  String get settingsResetToDefault => 'Voltar ao padrão';

  @override
  String get settingsUseThisFolder => 'Usar esta pasta';

  @override
  String get settingsResumePlayback => 'Continuar de onde parou';

  @override
  String get settingsResumePlaybackHint => 'Reabre vídeos e áudios longos (10 min ou mais) no ponto em que você saiu';

  @override
  String get settingsHwDecoder => 'Decodificação por hardware';

  @override
  String get settingsHwDecoderHint => 'Mais leve na bateria; desligue se o vídeo travar';

  @override
  String get settingsPlayInBackground => 'Tocar em segundo plano';

  @override
  String get settingsPlayInBackgroundHint => 'O áudio continua ao sair do app';

  @override
  String get settingsSubtitles => 'Legendas';

  @override
  String settingsSubtitlesSummary(int percent) {
    final intl.NumberFormat percentNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return 'Tamanho $percentString%';
  }

  @override
  String settingsSubtitlesSummaryBox(int percent) {
    final intl.NumberFormat percentNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return 'Tamanho $percentString%, com fundo escuro';
  }

  @override
  String get settingsDefaultSpeed => 'Velocidade padrão';

  @override
  String get settingsDefaultSpeedHint => 'No player, o menu de velocidade muda só o vídeo aberto';

  @override
  String get settingsDoubleTapSeek => 'Avanço do toque duplo';

  @override
  String get settingsDoubleTapSeekHint => 'Toque duas vezes nas laterais do vídeo';

  @override
  String get settingsVideoEnd => 'Ao terminar o vídeo';

  @override
  String get settingsPlayerGestures => 'Gestos de brilho e volume';

  @override
  String get settingsPlayerGesturesHint => 'Arrastar na vertical: esquerda brilho, direita volume';

  @override
  String get settingsOpenLandscape => 'Abrir na horizontal';

  @override
  String get settingsOpenLandscapeHint => 'Gira a tela conforme o vídeo; desligado, abre em pé';

  @override
  String get settingsPauseOnNoisy => 'Pausar ao desconectar o fone';

  @override
  String get settingsPauseOnNoisyHint => 'Vale para fone com fio e Bluetooth';

  @override
  String get settingsDefaultPackFormat => 'Formato padrão ao compactar';

  @override
  String get settingsDefaultZipLevel => 'Compressão padrão do ZIP';

  @override
  String get settingsBackupBeforeUninstall => 'Copiar o APK antes de desinstalar';

  @override
  String get settingsBackupBeforeUninstallHint => 'Dá para reinstalar depois, mesmo sem a loja';

  @override
  String get settingsAppBackupDir => 'Pasta de backup de apps';

  @override
  String get settingsOfferCleanAppFolders => 'Oferecer limpar as pastas do app ao desinstalar';

  @override
  String get settingsOfferCleanAppFoldersHint => 'Android/data, media e obb que o app deixou para trás';

  @override
  String get settingsEditorFontSize => 'Tamanho da fonte do editor';

  @override
  String get settingsEditorWrap => 'Quebrar linhas';

  @override
  String get settingsEditorWrapHint => 'Linhas longas continuam embaixo, sem rolar para o lado';

  @override
  String get settingsEditorLineNumbers => 'Números de linha';

  @override
  String get settingsEditorAutoSave => 'Salvar automaticamente';

  @override
  String get settingsEditorAutoSaveHint => 'Grava o arquivo alguns segundos depois de cada mudança';

  @override
  String get settingsFtpPort => 'Porta do servidor FTP';

  @override
  String get settingsFtpPortLabel => 'Porta (vazio = automática)';

  @override
  String get settingsFtpPortInvalid => 'Use um número de 1025 a 65534';

  @override
  String get settingsFtpPortAuto => 'Automática (2121 ou outra livre)';

  @override
  String get settingsFtpPortReset => 'Voltar à automática';

  @override
  String get settingsSyncEdited => 'Enviar de volta arquivos editados';

  @override
  String get settingsSyncEditedHint => 'Ao voltar de outro app, oferece enviar ao servidor o arquivo remoto alterado';

  @override
  String get settingsFtpPasswordRandom => 'Senha aleatória a cada início';

  @override
  String get settingsFtpPasswordSaved => 'Senha fixa salva';

  @override
  String settingsFtpPasswordSaveFailed(String error) {
    return 'Não foi possível salvar a senha: $error';
  }

  @override
  String get settingsFtpPassword => 'Senha fixa do FTP';

  @override
  String get settingsFtpPasswordLabel => 'Senha (vazio = aleatória)';

  @override
  String get settingsFtpPasswordTooShort => 'Use pelo menos 4 caracteres';

  @override
  String get settingsFtpPasswordSet => 'Definida (o usuário continua \"nexa\")';

  @override
  String get settingsFtpPasswordNone => 'Nenhuma: muda a cada início';

  @override
  String get settingsFtpPasswordReset => 'Voltar à senha aleatória';

  @override
  String get settingsCleaning => 'Limpando…';

  @override
  String settingsFreed(String size) {
    return '$size liberados';
  }

  @override
  String settingsCleanFailed(String error) {
    return 'Não foi possível limpar: $error';
  }

  @override
  String settingsRescheduleFailed(String error) {
    return 'Não foi possível reagendar: $error';
  }

  @override
  String get settingsClearCache => 'Limpar cache agora';

  @override
  String get settingsClearCacheHint => 'Miniaturas e arquivos temporários';

  @override
  String get settingsTrashDays => 'Dias na lixeira';

  @override
  String get settingsTrashDaysHint => 'Depois disso, a limpeza automática apaga de vez';

  @override
  String get settingsClearHistory => 'Limpar histórico de reprodução';

  @override
  String get settingsClearHistoryHint => 'Esquece onde você parou em cada vídeo';

  @override
  String get settingsHistoryAlreadyEmpty => 'O histórico já estava vazio';

  @override
  String settingsHistoryCleared(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Histórico limpo: $countString vídeos',
      one: 'Histórico limpo: $countString vídeo',
      zero: 'Histórico limpo: $countString vídeos',
    );
    return '$_temp0';
  }

  @override
  String get settingsRestoreDefaultsTitle => 'Restaurar configurações padrão?';

  @override
  String get settingsRestoreDefaultsBody =>
      'Tema, exibição, player e limpeza voltam ao original. Favoritos, servidores, senhas e o bloqueio do app continuam como estão.';

  @override
  String get settingsRestore => 'Restaurar';

  @override
  String settingsUnscheduleFailed(String error) {
    return 'Não foi possível desagendar a limpeza: $error';
  }

  @override
  String get settingsRestoredDefaults => 'Configurações restauradas ao padrão';

  @override
  String get commonConfirm => 'Confirmar';

  @override
  String commonChecksumReadFailed(String error) {
    return 'Não foi possível ler o arquivo: $error';
  }

  @override
  String get commonChecksumCompareTitle => 'Comparar com hash';

  @override
  String get commonChecksumCompareLabel => 'MD5, SHA-1 ou SHA-256';

  @override
  String commonChecksumMatch(String algorithm) {
    return '✓ Confere ($algorithm): arquivo íntegro';
  }

  @override
  String get commonChecksumMismatch => '✗ Não confere: arquivo diferente ou corrompido';

  @override
  String get commonChecksumVerify => 'Verificar integridade (MD5/SHA)';

  @override
  String get commonChecksumComputing => 'Calculando hashes…';

  @override
  String commonChecksumCopied(String algorithm) {
    return '$algorithm copiado';
  }

  @override
  String get commonChecksumCompareButton => 'Comparar com um hash';

  @override
  String commonPickKind(String kind) {
    return 'Escolher $kind';
  }

  @override
  String get commonFilterByName => 'Filtrar por nome';

  @override
  String commonUseCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Usar $countString';
  }

  @override
  String get commonNothingFound => 'Nada encontrado';

  @override
  String get commonChoose => 'Escolher';

  @override
  String get commonUse => 'Usar';

  @override
  String commonLabelWithCount(int count, String label) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$label $countString';
  }

  @override
  String get commonNoFolderPermission => 'Sem permissão para abrir esta pasta.';

  @override
  String get commonNewFolder => 'Nova pasta';

  @override
  String get commonCreate => 'Criar';

  @override
  String get commonEmptyFolder => 'Pasta vazia';

  @override
  String get commonNoSubfolders => 'Nenhuma subpasta';

  @override
  String get commonThemeLight => 'Claro';

  @override
  String get commonThemeDark => 'Escuro';

  @override
  String get commonThemeOled => 'Preto OLED';

  @override
  String get commonTheme => 'Tema';

  @override
  String get commonThemeOledHint => 'Em telas OLED/AMOLED, pixel preto fica apagado e gasta menos bateria.';

  @override
  String get commonThemeSystemHintOled => 'Segue o aparelho; no modo escuro usa preto OLED.';

  @override
  String get commonThemeSystemHintGray => 'Segue o aparelho; no modo escuro usa cinza escuro.';

  @override
  String get commonAppColor => 'Cor do app';

  @override
  String commonAppColorSemantics(String name) {
    return 'Cor $name';
  }

  @override
  String get commonSeedTeal => 'Verde-água';

  @override
  String get commonSeedGreen => 'Verde';

  @override
  String get commonSeedAmber => 'Âmbar';

  @override
  String get commonSeedOrange => 'Laranja';

  @override
  String get commonSeedPink => 'Rosa';

  @override
  String get commonSeedPurple => 'Roxo';

  @override
  String get settingsNoDownloadFolder => 'pasta Download não encontrada';

  @override
  String get uiUnlockReason => 'Desbloquear o Nexa Files';

  @override
  String get uiLocked => 'Nexa Files está bloqueado';

  @override
  String get uiUnlock => 'Desbloquear';

  @override
  String get uiHiddenNotice => 'Só somem da lista do Nexa. Não é proteção: para isso use o Cofre.';

  @override
  String get uiHiddenEmpty => 'Nenhum item oculto';

  @override
  String get uiHiddenEmptyHint => 'Use \"Ocultar da lista\" no menu de um arquivo ou pasta.';

  @override
  String get uiOptions => 'Opções';

  @override
  String get uiShowAgain => 'Mostrar de novo';

  @override
  String get uiOpenLocation => 'Abrir local';

  @override
  String uiUnhidden(String name) {
    return '\"$name\" voltou para a lista';
  }

  @override
  String get uiUnnamedFile => 'arquivo';

  @override
  String uiReceiving(String what) {
    return 'Recebendo $what…';
  }

  @override
  String uiReceivingSize(String size, String what) {
    return 'Recebendo $what ($size)…';
  }

  @override
  String uiReadFailed(String error) {
    return 'Não foi possível ler: $error';
  }

  @override
  String get uiSaveIn => 'Salvar em';

  @override
  String get uiSaveHere => 'Salvar aqui';

  @override
  String uiSavingTo(String path) {
    return 'Salvando em $path';
  }

  @override
  String get uiNothingShared => 'Nada que dê para salvar foi compartilhado';

  @override
  String get uiReceivedText => 'Texto recebido';

  @override
  String uiReceivedFiles(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString arquivos recebidos',
      one: '$countString arquivo recebido',
      zero: '$countString arquivos recebidos',
    );
    return '$_temp0';
  }

  @override
  String uiAndMore(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'e mais $countString…';
  }

  @override
  String get uiSaveToNexa => 'Salvar no Nexa';

  @override
  String uiLastFolder(String path) {
    return 'Última pasta: $path';
  }

  @override
  String get uiSendToDevice => 'Enviar para aparelho';

  @override
  String get uiSaveAsText => 'Salvar como texto (.txt)';

  @override
  String get uiDownloadWithDownloader => 'Baixar com o Downloader';

  @override
  String get uiPickFiles => 'Escolher arquivos';

  @override
  String get uiPickFile => 'Escolher arquivo';

  @override
  String get uiWelcome => 'Bem-vindo ao Nexa Files';

  @override
  String get uiPermissionBody =>
      'Para navegar, copiar, analisar e limpar seus arquivos, o Nexa Files precisa de acesso ao armazenamento. Nada sai do seu aparelho sem você pedir.';

  @override
  String get uiAllowAccess => 'Permitir acesso';

  @override
  String get uiTabHome => 'Início';

  @override
  String get uiTabFiles => 'Arquivos';

  @override
  String get uiTabAnalysis => 'Análise';

  @override
  String get uiTabNetwork => 'Rede';

  @override
  String get uiTaskPreparing => 'Preparando…';

  @override
  String get uiTaskMoved => 'Movido';

  @override
  String get uiTaskQueued => 'Na fila';

  @override
  String get uiTaskPaused => 'Pausado';

  @override
  String get uiTaskPausing => 'Pausando…';

  @override
  String get uiTaskPause => 'Pausar';

  @override
  String get uiTaskResume => 'Continuar';

  @override
  String get uiTaskStartNow => 'Começar agora';

  @override
  String uiTaskQueueTo(String what, String folder) {
    return '$what para $folder';
  }

  @override
  String uiTaskQueueMore(int count) {
    return 'Mais $count na fila';
  }

  @override
  String get uiTaskUndone => 'Desfeito';

  @override
  String get coreUndoing => 'Desfazendo';

  @override
  String get uiTaskCopied => 'Copiado';

  @override
  String get uiTaskFailed => 'Falhou';

  @override
  String get uiTaskCancelled => 'Cancelado';

  @override
  String uiProgress(String done, String total) {
    return '$done de $total';
  }

  @override
  String uiErrorWith(String error) {
    return 'Erro: $error';
  }

  @override
  String get uiTrashEmptyTitle => 'Esvaziar a lixeira?';

  @override
  String uiTrashEmptyBody(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString itens serão apagados para sempre.',
      one: '$countString item será apagado para sempre.',
      zero: '$countString itens serão apagados para sempre.',
    );
    return '$_temp0';
  }

  @override
  String get uiTrashEmptyAction => 'Esvaziar';

  @override
  String get uiTrashEmptied => 'Lixeira esvaziada';

  @override
  String get uiTrash => 'Lixeira';

  @override
  String get uiTrashIsEmpty => 'Lixeira vazia';

  @override
  String get uiTrashIsEmptyHint => 'Itens excluídos ficam aqui até você restaurar ou esvaziar.';

  @override
  String uiTrashDeletedAt(String date, String size) {
    return '$size · excluído $date';
  }

  @override
  String get uiTrashRestored => 'Restaurado';

  @override
  String get uiTrashDeleteForever => 'Apagar para sempre';

  @override
  String get uiTrashDeleteForeverTitle => 'Apagar para sempre?';

  @override
  String get uiTrashDeleteAction => 'Apagar';

  @override
  String get uiTrashDeleted => 'Apagado';

  @override
  String uiUpdateCheckFailed(String error) {
    return 'Não foi possível verificar: $error';
  }

  @override
  String get uiUpdateNone => 'Você já está na versão mais recente.';

  @override
  String uiUpdateAvailable(String version) {
    return 'Nexa Files $version disponível';
  }

  @override
  String get uiUpdateNoNotes => 'Há uma nova versão no GitHub.';

  @override
  String get uiUpdateSkip => 'Ignorar esta versão';

  @override
  String get uiUpdateLater => 'Agora não';

  @override
  String get uiUpdateNow => 'Atualizar';

  @override
  String uiUpdateDownloading(String version) {
    return 'Baixando $version';
  }

  @override
  String uiUpdateInstallerFailed(String error) {
    return 'Não foi possível abrir o instalador: $error';
  }

  @override
  String uiUpdateDownloadFailed(String error) {
    return 'Falha ao baixar a atualização: $error';
  }

  @override
  String uiVolumeConnected(String name) {
    return '$name conectado';
  }

  @override
  String get coreViewList => 'Lista';

  @override
  String get coreViewCompact => 'Lista compacta';

  @override
  String get coreViewGrid => 'Grade';

  @override
  String get coreViewGallery => 'Grade grande';

  @override
  String get coreVideoEndNext => 'Próximo da pasta';

  @override
  String get coreVideoEndStop => 'Parar';

  @override
  String get coreVideoEndClose => 'Fechar o player';

  @override
  String get coreVideoEndRepeat => 'Repetir';

  @override
  String get coreNotSettingsBackup => 'Não é um backup de configurações do Nexa Files';

  @override
  String get coreKeepOldest => 'Mais antiga';

  @override
  String get coreKeepNewest => 'Mais nova';

  @override
  String get coreKeepShortestPath => 'Caminho mais curto';

  @override
  String get coreKeepInFolder => 'Numa pasta…';

  @override
  String get coreJunkLeftoversTitle => 'Restos de apps desinstalados';

  @override
  String get coreJunkLeftoversDesc =>
      'Pastas que apps já removidos deixaram. Revise antes de marcar; vão para a lixeira.';

  @override
  String get coreJunkThumbsTitle => 'Miniaturas em cache';

  @override
  String get coreJunkThumbsDesc => 'Prévias geradas pela galeria; são recriadas quando necessário.';

  @override
  String get coreJunkCacheTitle => 'Cache temporário';

  @override
  String get coreJunkCacheDesc => 'Pastas temporárias do sistema e deste app, sem uso há mais de um dia.';

  @override
  String get coreJunkLooseTitle => 'Logs e temporários soltos';

  @override
  String get coreJunkLooseDesc => 'Arquivos .tmp e .log fora das pastas de apps. Revise antes de marcar.';

  @override
  String get coreJunkApksTitle => 'Instaladores APK';

  @override
  String get coreJunkApksDesc => 'APKs baixados. Depois de instalar o app, o arquivo não é mais necessário.';

  @override
  String get coreArchiveTooManyItems => 'Arquivo com itens demais';

  @override
  String get coreArchiveNoSpace => 'O conteúdo não cabe no espaço livre';

  @override
  String get corePackLevelFast => 'Rápida';

  @override
  String get corePackLevelNormal => 'Normal';

  @override
  String get corePackLevelMax => 'Máxima';

  @override
  String get coreZipNoEntries => 'Nenhuma entrada ZIP encontrada';

  @override
  String get coreEqNormal => 'Normal';

  @override
  String get coreEqBass => 'Graves';

  @override
  String get coreEqVocal => 'Vocal';

  @override
  String get coreEqTreble => 'Agudos';

  @override
  String get coreEqRock => 'Rock';

  @override
  String get coreEqPop => 'Pop';

  @override
  String get coreEqClassical => 'Clássico';

  @override
  String get coreEqNight => 'Noite (menos graves)';

  @override
  String get coreCaseKeep => 'Manter';

  @override
  String get coreCaseLower => 'minúsculas';

  @override
  String get coreCaseUpper => 'MAIÚSCULAS';

  @override
  String get coreCaseTitle => 'Iniciais Maiúsculas';

  @override
  String get coreRenameDuplicate => 'Nome repetido';

  @override
  String coreRenameExists(String name) {
    return 'Já existe \"$name\" na pasta';
  }

  @override
  String get coreDocxTooLarge => 'Documento grande demais para abrir';

  @override
  String get coreDocxNotWord => 'Não é um documento do Word (.docx)';

  @override
  String get coreDocxNoBody => 'Documento sem corpo';

  @override
  String coreServerResponded(String code) {
    return 'Servidor respondeu $code';
  }

  @override
  String get coreKindImages => 'Imagens';

  @override
  String get coreKindVideos => 'Vídeos';

  @override
  String get coreKindAudio => 'Áudio';

  @override
  String get coreKindDocuments => 'Documentos';

  @override
  String get coreKindArchives => 'Compactados';

  @override
  String get coreKindApps => 'APKs e programas';

  @override
  String get coreKindCode => 'Código e dados';

  @override
  String get coreKindOther => 'Outros';

  @override
  String get coreNameEmpty => 'Digite um nome';

  @override
  String get coreNameInvalid => 'Nome inválido';

  @override
  String get coreNameTrailing => 'O nome não pode terminar com ponto ou espaço';

  @override
  String get coreNameReserved => 'Nome reservado pelo sistema';

  @override
  String get coreNameTooLong => 'Nome muito longo';

  @override
  String get coreNameExists => 'Já existe um item com esse nome';

  @override
  String get coreGifNoFrames => 'Nenhum quadro válido para o GIF';

  @override
  String get coreImageUnreadable => 'Imagem ilegível';

  @override
  String get corePagesEmpty => 'Digite as páginas, ex.: 1-3, 5';

  @override
  String corePageNotNumber(String text) {
    return '\"$text\" não é um número de página';
  }

  @override
  String corePageMissing(String page, String total) {
    return 'A página $page não existe (o PDF tem $total)';
  }

  @override
  String corePageRangeReversed(String range) {
    return 'Intervalo invertido: $range';
  }

  @override
  String corePdfImageUnsupported(String name) {
    return 'Imagem não suportada: $name';
  }

  @override
  String get coreVolumeSystem => 'Sistema';

  @override
  String get coreVolumeInternal => 'Armazenamento interno';

  @override
  String get coreVolumeSdCard => 'Cartão SD';

  @override
  String coreVolumeDisk(String root) {
    return 'Disco $root';
  }

  @override
  String coreSharedTextName(String date) {
    return 'Texto $date';
  }

  @override
  String coreEncodingNoChar(String char, String encoding) {
    return '\"$char\" não existe em $encoding';
  }

  @override
  String get coreMoving => 'Movendo';

  @override
  String get coreCopying => 'Copiando';

  @override
  String get coreCopyIntoItself => 'Não é possível copiar uma pasta para dentro dela mesma';

  @override
  String get coreAlreadyInTrash => 'O item já está na lixeira';

  @override
  String coreGithubResponded(String code) {
    return 'GitHub respondeu $code';
  }

  @override
  String get coreUpdateNoSums => 'A release não traz as somas SHA-256';

  @override
  String coreUpdateNoSumFor(String name) {
    return 'Sem soma SHA-256 para $name';
  }

  @override
  String get coreDownloadCancelled => 'Download cancelado';

  @override
  String get coreUpdateSumMismatch => 'O arquivo baixado não confere com a soma SHA-256 da release';

  @override
  String get coreVaultCorrupt => 'Arquivo do cofre corrompido ou alterado';

  @override
  String get coreVaultExists => 'O cofre já existe';

  @override
  String get coreVaultKeyDamaged => 'Arquivo de chave do cofre danificado';

  @override
  String get coreVaultWrongPassword => 'Senha incorreta';

  @override
  String get coreVaultNotVaultFile => 'Não é um arquivo do cofre';

  @override
  String get coreVaultIncomplete => 'Arquivo do cofre incompleto';

  @override
  String get coreVaultOwnItems => 'Itens do próprio cofre não podem ir para o cofre';

  @override
  String coreVaultVerifyFailed(String name) {
    return 'Falha ao conferir \"$name\"';
  }

  @override
  String coreTaskDone(String title) {
    return '$title: concluído';
  }

  @override
  String coreTaskFailed(String title) {
    return '$title: falhou';
  }

  @override
  String coreBytesOf(String done, String total) {
    return '$done de $total';
  }

  @override
  String coreDownloadingName(String name) {
    return 'Baixando $name';
  }

  @override
  String get coreNameBadChars => 'Não use < > : \" / \\ | ? *';

  @override
  String get coreIndexStopped => 'O isolate do índice terminou';

  @override
  String get coreIndexClosed => 'Encerrado';

  @override
  String get coreCancelled => 'Cancelado';

  @override
  String get networkBackupNothingNew => 'Nada novo para enviar';

  @override
  String networkBackupSent(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString arquivos enviados',
      one: '$countString arquivo enviado',
      zero: '$countString arquivos enviados',
    );
    return '$_temp0';
  }

  @override
  String networkBackupWithFailures(String sent, int failed) {
    final intl.NumberFormat failedNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String failedString = failedNumberFormat.format(failed);

    return '$sent, $failedString com falha';
  }

  @override
  String get networkBackupFailedNoPassword => 'Falhou: abra o servidor uma vez no app para salvar a senha';

  @override
  String networkBackupFailed(String error) {
    return 'Falhou: $error';
  }

  @override
  String get networkSyncUpload => 'Enviar ao servidor';

  @override
  String get networkSyncDownload => 'Baixar do servidor';

  @override
  String get networkSyncBoth => 'Nos dois sentidos';

  @override
  String get networkResponseTooLarge => 'Resposta grande demais';

  @override
  String get networkDriveNotFound => 'Não encontrado no Drive';

  @override
  String get networkDriveCannotDownload => 'Este tipo de item do Google não pode ser baixado';

  @override
  String get networkDriveUploadNotStarted => 'Google Drive não abriu o envio';

  @override
  String get networkGoogleNoKey => 'Build sem a chave do Google Drive';

  @override
  String get networkGoogleLoginIncomplete => 'O login no Google não foi concluído';

  @override
  String get networkGoogleNoAuthorization => 'O Google não devolveu a autorização';

  @override
  String get networkGoogleLoginDonePage => 'Pronto! Pode fechar esta janela e voltar ao Nexa Files.';

  @override
  String get networkGoogleLoginCanceledPage => 'Login cancelado.';

  @override
  String networkGoogleLoginCanceled(String error) {
    return 'Login cancelado ($error)';
  }

  @override
  String get networkGoogleNoCode => 'sem código';

  @override
  String get networkGoogleSignInAgain => 'Entre de novo na conta Google';

  @override
  String get networkNearbyDefaultSender => 'Aparelho';

  @override
  String get networkNearbyNothingToSend => 'Nada para enviar';

  @override
  String get networkNearbyDeclined => 'O outro aparelho recusou';

  @override
  String get networkNearbyBusy => 'O outro aparelho está ocupado';

  @override
  String get networkNearbyOutdated =>
      'O outro aparelho usa uma versão antiga do Nexa: atualize os dois para enviar com criptografia';

  @override
  String networkNearbyFailedCode(String code) {
    return 'Falha ($code)';
  }

  @override
  String networkNearbySendFailed(String name) {
    return 'Falha ao enviar $name';
  }

  @override
  String get networkPrivateKeyNotFound => 'Chave privada não encontrada. Edite o servidor e escolha a chave.';

  @override
  String get networkFtpLoginFailed => 'Não foi possível entrar no servidor FTP';

  @override
  String get networkFolderInaccessible => 'Pasta inacessível';

  @override
  String get networkDownloadFailed => 'Falha ao baixar';

  @override
  String get networkUploadFailed => 'Falha ao enviar';

  @override
  String get networkMkdirFailed => 'Falha ao criar pasta';

  @override
  String get networkDeleteFailed => 'Falha ao excluir';

  @override
  String get networkRenameFailed => 'Falha ao renomear';

  @override
  String get networkS3OpenBucket => 'Abra um bucket para enviar arquivos';

  @override
  String get networkS3RenameFilesOnly => 'No S3 só é possível renomear arquivos';

  @override
  String get networkS3CopyFailed => 'S3: falha ao copiar';

  @override
  String get networkWrongCredentials => 'Usuário ou senha incorretos';

  @override
  String networkServerResponded(String code) {
    return 'Servidor respondeu $code';
  }

  @override
  String get networkWebFolder => 'Pasta';

  @override
  String get networkWebUpload => 'Enviar para esta pasta';

  @override
  String get networkWebError => 'Erro ao processar o pedido.';

  @override
  String networkBackupDifferent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count diferentes no servidor, mantidos',
      one: '$count diferente no servidor, mantido',
    );
    return '$_temp0';
  }

  @override
  String get networkFolderSameName => 'Já existe uma pasta com esse nome no servidor';

  @override
  String get uiTaskUploaded => 'Enviado';

  @override
  String get uiTaskDownloaded => 'Baixado';

  @override
  String coreLinkNotCopied(String path) {
    return 'Atalho (link) não copiado: $path';
  }

  @override
  String get networkUploading => 'Enviando';

  @override
  String get networkDownloading => 'Baixando';

  @override
  String networkConnectionLost(String cause) {
    return 'Conexão perdida: $cause';
  }

  @override
  String networkNameUnsupported(String name) {
    return 'Nome não suportado: $name';
  }

  @override
  String get netDownloadTo => 'Baixar para';

  @override
  String get netDownloadHere => 'Baixar aqui';

  @override
  String get netUploadFiles => 'Enviar arquivos';

  @override
  String get netUploadFolder => 'Enviar uma pasta';

  @override
  String get netUploadThis => 'Enviar esta';

  @override
  String get netUploadCopiedItems => 'Enviar os itens copiados';

  @override
  String get coreJobKilled => 'A tarefa foi interrompida pelo sistema';

  @override
  String get coreVolumeHome => 'Pasta pessoal';

  @override
  String get networkDownloadIncomplete => 'O download terminou incompleto';

  @override
  String get timelineAdd => 'Adicionar';

  @override
  String get timelineAddVideos => 'Vídeos';

  @override
  String get timelineAddPhotos => 'Fotos';

  @override
  String get timelineUndo => 'Desfazer';

  @override
  String get timelineRedo => 'Refazer';

  @override
  String get timelinePlay => 'Reproduzir';

  @override
  String get timelinePause => 'Pausar';

  @override
  String get timelineZoomIn => 'Aproximar';

  @override
  String get timelineZoomOut => 'Afastar';

  @override
  String get timelineSplit => 'Dividir';

  @override
  String get timelineSplitHint => 'Coloque a linha no meio de um trecho para dividir';

  @override
  String get timelineVolume => 'Volume';

  @override
  String get timelineDuplicate => 'Duplicar';

  @override
  String get timelineText => 'Texto';

  @override
  String get timelineMusic => 'Música';

  @override
  String get timelineFormat => 'Formato';

  @override
  String get timelineFormatOriginal => 'Original';

  @override
  String get timelineDuck => 'Abaixar durante os sons do vídeo';

  @override
  String get timelineDuckHint => 'A música diminui quando alguém fala e volta depois. Só no vídeo exportado.';

  @override
  String get timelineTransition => 'Transição';

  @override
  String get timelineTransitionNone => 'Nenhuma';

  @override
  String get timelineTransitionDissolve => 'Dissolver';

  @override
  String get timelineTransitionBlack => 'Escurecer';

  @override
  String get timelineTransitionWhite => 'Clarear';

  @override
  String get timelineTransitionSlide => 'Deslizar';

  @override
  String get timelineTransitionPush => 'Empurrar';

  @override
  String get timelineTransitionWipe => 'Cortina';

  @override
  String get timelineTransitionZoomIn => 'Aproximar';

  @override
  String get timelineTransitionZoomOut => 'Afastar';

  @override
  String get timelineTransitionSpin => 'Girar';

  @override
  String get timelineTransitionBlur => 'Desfocar';

  @override
  String get timelineTransitionCircle => 'Círculo';

  @override
  String get timelineTransitionLength => 'Duração';

  @override
  String get timelineTransitionHint => 'A transição aparece no vídeo exportado; a prévia mostra um corte simples.';

  @override
  String get timelineTool => 'Criar vídeo';

  @override
  String get timelineToolHint => 'Cortes, transições, textos e música';

  @override
  String timelineOpenFailed(String name) {
    return 'Não foi possível abrir: $name';
  }

  @override
  String get linkTitle => 'Conectar a um aparelho';

  @override
  String get linkSubtitle => 'Abra os arquivos do PC ou de outro celular com o Nexa.';

  @override
  String get linkDevices => 'Aparelhos com o Nexa';

  @override
  String get linkOtherServers => 'Outros servidores da rede';

  @override
  String get linkTapToConnect => 'Toque para conectar';

  @override
  String get linkNone => 'Nenhum aparelho com o Nexa por perto';

  @override
  String get linkNoneHint => 'Abra o Nexa no outro aparelho, na mesma rede Wi-Fi, e procure de novo.';

  @override
  String get linkSearchAgain => 'Procurar de novo';

  @override
  String linkWaiting(String name) {
    return 'Agora toque em Permitir em $name';
  }

  @override
  String linkDenied(String name) {
    return '$name não permitiu o acesso';
  }

  @override
  String linkBusy(String name) {
    return '$name já está respondendo a outro pedido';
  }

  @override
  String get linkAskTitle => 'Permitir acesso?';

  @override
  String linkAskBody(String name, String host) {
    return '$name ($host) quer abrir os arquivos deste aparelho.';
  }

  @override
  String get linkCanWrite => 'Pode alterar e apagar';

  @override
  String get linkCanWriteHint => 'Desligado, só vê e copia.';

  @override
  String get linkFolder => 'Pasta liberada';

  @override
  String get linkAllow => 'Permitir';

  @override
  String get linkDeny => 'Recusar';

  @override
  String linkSharingWith(String name) {
    return '$name está com acesso aos seus arquivos';
  }

  @override
  String get linkVisible => 'Visível para outros aparelhos';

  @override
  String get linkVisibleHint => 'Com o Nexa aberto. Ninguém abre nada sem você permitir.';

  @override
  String get linkFirewall => 'O celular não acha este PC?';

  @override
  String get linkFirewallHint => 'Libera o Nexa no Firewall do Windows, em redes privadas.';

  @override
  String get linkFirewallDone => 'Nexa liberado no firewall';

  @override
  String get linkFirewallFailed => 'O firewall não foi alterado';

  @override
  String get networkNotSftp => 'O servidor não respondeu como SFTP. Confira o tipo (FTP ou SFTP) e a porta';

  @override
  String linkAskBack(String name) {
    return 'Ver também os arquivos de $name';
  }

  @override
  String get linkAskBackHint => 'A permissão aparece na tela do outro aparelho.';

  @override
  String get linkSeeTheirs => 'Ver os arquivos dele também';

  @override
  String get linkRadarTap => 'Toque para abrir os arquivos';

  @override
  String get linkRadarNone => 'Nenhum aparelho por perto';

  @override
  String get linkRadarHint => 'Abra o Nexa no PC ou em outro celular, no mesmo Wi-Fi. Ele aparece aqui sozinho.';

  @override
  String linkVisibleAs(String name) {
    return 'Visível como $name';
  }

  @override
  String get linkHidden => 'Invisível para outros aparelhos';

  @override
  String get netAddShort => 'Adicionar';

  @override
  String get netInBrowser => 'No navegador';

  @override
  String get netBackupShort => 'Backup';

  @override
  String get docCannotOpen => 'Não deu para mostrar este arquivo aqui';

  @override
  String get docCannotOpenHint => 'Ele pode estar danificado, protegido por senha ou em um formato mais antigo.';

  @override
  String get docEmpty => 'Nada para mostrar';

  @override
  String get docSmaller => 'Diminuir a letra';

  @override
  String get docLarger => 'Aumentar a letra';

  @override
  String get docPrevious => 'Anterior';

  @override
  String get docNext => 'Próximo';

  @override
  String get docSlidesHint => 'Prévia com textos e imagens, sem as cores, os gráficos e as animações.';

  @override
  String docPart(int number) {
    return 'Parte $number';
  }

  @override
  String docSheetCut(int rows) {
    final intl.NumberFormat rowsNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String rowsString = rowsNumberFormat.format(rows);

    return 'Planilha grande: só aparecem as primeiras $rowsString linhas e 200 colunas.';
  }

  @override
  String get vaultPasswordWeak => 'Fácil de adivinhar. Use uma frase ou misture palavras e números';

  @override
  String get vaultCurrentPassword => 'Senha atual';

  @override
  String get vaultChangePassword => 'Trocar senha';

  @override
  String get vaultPasswordChanged => 'Senha trocada';

  @override
  String get vaultPasswordChangedFingerprint => 'Senha trocada. Ative a digital de novo para usá-la.';

  @override
  String homeFree(String size) {
    return '$size livres';
  }

  @override
  String homeCanFree(String size) {
    return 'libere $size';
  }

  @override
  String get vaultDeleteFromList => 'Para apagar do cofre, volte e use o menu ⋮ do arquivo';

  @override
  String get vaultFolderDeleteTitle => 'Isto apaga arquivos do seu cofre';

  @override
  String get vaultFolderDeleteMessage =>
      'A seleção inclui a pasta do cofre ou arquivos dele. Sem ela, nem a senha recupera o que está guardado.';

  @override
  String get vaultFolderDeleteAction => 'Apagar mesmo assim';

  @override
  String vaultEditNotSaved(String error) {
    return 'A edição não foi guardada no cofre: $error';
  }

  @override
  String networkTvRefused(String detail) {
    return 'A TV recusou ($detail)';
  }

  @override
  String get settingsLicenses => 'Licenças de terceiros';

  @override
  String get browserTabInternal => 'Interno';

  @override
  String get linkRename => 'Nome deste aparelho';

  @override
  String get linkRenameHint => 'Vazio = nome do sistema';

  @override
  String get netStreamImageError => 'Não foi possível abrir esta imagem daqui. Use Baixar no menu dela.';

  @override
  String get netStreamMeteredTitle => 'Você está nos dados móveis';

  @override
  String netStreamMeteredBody(String size) {
    return 'Abrir sem baixar usa a internet do seu plano, até $size neste arquivo. Continuar?';
  }

  @override
  String get netStreamNoSeek => 'Este servidor não deixa abrir sem baixar.';

  @override
  String get networkFtpCertUntrusted => 'A identidade do servidor não foi confirmada. A senha não foi enviada.';

  @override
  String get wormSendTitle => 'Enviar por código';

  @override
  String get wormReceiveTitle => 'Receber por código';

  @override
  String get wormSendHint => 'Para quem está em outra rede ou longe';

  @override
  String get wormReceiveHint => 'De quem está em outra rede ou longe';

  @override
  String get wormByCode => 'Por código';

  @override
  String get wormGettingCode => 'Pedindo um código…';

  @override
  String get wormWaiting => 'Esperando a outra pessoa digitar o código. Deixe o app aberto.';

  @override
  String get wormConnected => 'Conectando os dois aparelhos…';

  @override
  String get wormTellCode => 'Na outra ponta, abra Receber > Receber por código e digite:';

  @override
  String get wormCodeLabel => 'Código';

  @override
  String get wormNewCode => 'Gerar outro código';

  @override
  String get wormSent => 'Enviado. A outra pessoa já recebeu tudo.';

  @override
  String get wormReceiveAsk => 'Receber este arquivo?';

  @override
  String get wormWrongCode => 'O código não bate. Por segurança ele foi cancelado: peça um novo.';

  @override
  String get wormNotFound => 'Ninguém está enviando com esse código. Confira e tente de novo.';

  @override
  String get wormDeclined => 'O envio foi recusado.';

  @override
  String get wormUnreachable => 'Os dois aparelhos não conseguiram se conectar. Tente de novo em outra rede.';

  @override
  String get wormService => 'O serviço de códigos não respondeu. Confira a internet e tente mais tarde.';

  @override
  String get wormInterrupted => 'A conexão caiu no meio. Peça um código novo e tente outra vez.';

  @override
  String get wormLeaveTitle => 'Cancelar a transferência?';

  @override
  String get wormLeaveBody => 'Sair desta tela interrompe o envio ou o recebimento.';

  @override
  String get wormPrivacy =>
      'Os arquivos vão cifrados de ponta a ponta. Os servidores públicos do projeto Magic Wormhole só ligam os dois aparelhos e, quando não há caminho direto, repassam os dados sem poder ler. Funciona também com outros apps do Magic Wormhole.';

  @override
  String wormMetered(String size) {
    return 'Enviar por código usa a internet do seu plano: $size. Continuar?';
  }

  @override
  String wormReceived(String name) {
    return 'Recebido: $name';
  }

  @override
  String wormShareText(String code) {
    return 'Abra o Nexa Files, toque em Receber > Receber por código e digite: $code';
  }

  @override
  String get greenTitle => 'Fundo verde';

  @override
  String get greenNotFound => 'Não achei uma cor lisa nas bordas do vídeo. Escolha a cor do fundo abaixo.';

  @override
  String get greenColor => 'Cor a remover';

  @override
  String get greenDetected => 'Encontrada';

  @override
  String get greenGreen => 'Verde';

  @override
  String get greenBlue => 'Azul';

  @override
  String get greenStrength => 'Força';

  @override
  String get greenStrengthHint => 'Aumente se sobrar fundo; diminua se a pessoa começar a sumir.';

  @override
  String get greenBackdrop => 'Novo fundo';

  @override
  String get greenBlack => 'Preto';

  @override
  String get greenWhite => 'Branco';

  @override
  String get greenGray => 'Cinza';

  @override
  String get greenPhoto => 'Foto';

  @override
  String get greenVideo => 'Vídeo';

  @override
  String get greenVideoHint =>
      'Na prévia o vídeo de fundo fica parado. No arquivo exportado ele se move, sem som, e recomeça se for curto.';

  @override
  String get greenRemove => 'Tirar';

  @override
  String get photoAiTitle => 'Foto com IA';

  @override
  String get photoAiErase => 'Apagar objeto';

  @override
  String get photoAiBack => 'Tirar fundo';

  @override
  String get photoAiEraseHint =>
      'Pinte por cima do que quer apagar, passando um pouco da borda. Funciona melhor em objetos pequenos. Dois dedos dão zoom.';

  @override
  String get photoAiEraseRun => 'Apagar';

  @override
  String get photoAiBackRun => 'Tirar o fundo';

  @override
  String get photoAiBackNone => 'Transparente';

  @override
  String get photoAiBackBlur => 'Desfocado';

  @override
  String get photoAiModelTitle => 'Baixar o recurso?';

  @override
  String get photoAiModelGet => 'Baixar';

  @override
  String get photoAiDownloading => 'Baixando…';

  @override
  String get photoAiWorking => 'Processando…';

  @override
  String get photoAiFailed => 'Não deu certo. Tente de novo.';

  @override
  String get photoAiLeaveTitle => 'Sair sem salvar?';

  @override
  String get photoAiLeaveBody => 'As mudanças nesta foto serão perdidas.';

  @override
  String photoAiModelBody(String size) {
    return 'São $size, só na primeira vez. Depois funciona sem internet, e suas fotos não saem do aparelho.';
  }

  @override
  String photoAiBrush(int percent) {
    return 'Pincel $percent%';
  }

  @override
  String get photoAiRemoveTitle => 'Remover o recurso baixado';

  @override
  String get photoAiNothingDownloaded => 'Nada foi baixado ainda.';

  @override
  String photoAiRemoveBody(String size) {
    return 'Libera $size. Suas fotos não mudam, e dá para baixar de novo quando quiser.';
  }

  @override
  String get coreKeepLargest => 'A maior';

  @override
  String get coreKeepSmallest => 'A menor';

  @override
  String get analysisSelectExcept => 'Em cada grupo, marcar todas menos:';

  @override
  String get analysisStageEdges => 'Procurando arquivos parecidos';

  @override
  String get analysisStageContent => 'Comparando o conteúdo inteiro';

  @override
  String get analysisStagePhotos => 'Comparando as fotos';

  @override
  String analysisStageOf(int stage, int stages) {
    return 'Etapa $stage de $stages';
  }

  @override
  String analysisDoneOf(String done, String total) {
    return '$done de $total';
  }

  @override
  String analysisTimeLeftSeconds(int count) {
    return 'cerca de $count s restantes';
  }

  @override
  String analysisTimeLeftMinutes(int count) {
    return 'cerca de $count min restantes';
  }

  @override
  String get analysisLeaveHint => 'Se sair desta tela, a busca para, mas o que já foi lido fica guardado.';

  @override
  String get showPassword => 'Mostrar senha';

  @override
  String get hidePassword => 'Ocultar senha';

  @override
  String get vaultForgetWarning => 'Se esquecer a senha, não há como recuperar os arquivos.';

  @override
  String get netFtpPlainWarning => 'A senha e os arquivos trafegam sem criptografia.';

  @override
  String get sortLargest => 'Maiores primeiro';

  @override
  String get sortSmallest => 'Menores primeiro';

  @override
  String get sortOldest => 'Mais antigos primeiro';

  @override
  String get deleteRunning => 'Excluindo…';

  @override
  String progressOf(String done, String total) {
    return '$done de $total';
  }

  @override
  String analysisCleanTrashNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens vão para a lixeira e podem ser restaurados.',
      one: '$count item vai para a lixeira e pode ser restaurado.',
      zero: '$count itens vão para a lixeira e podem ser restaurados.',
    );
    return '$_temp0';
  }

  @override
  String analysisCleanTrashed(String size) {
    return '$size na lixeira';
  }

  @override
  String get analysisLeftoversWarning =>
      'Podem guardar conversas, fotos e backups que só existem aqui, como os do WhatsApp.';

  @override
  String get analysisAllCopiesTitle => 'Apagar todas as cópias?';

  @override
  String analysisAllCopiesMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Em $count grupos você marcou todas as cópias: não vai sobrar nenhuma.',
      one: 'Em $count grupo você marcou todas as cópias: não vai sobrar nenhuma.',
      zero: 'Em $count grupos você marcou todas as cópias: não vai sobrar nenhuma.',
    );
    return '$_temp0';
  }

  @override
  String get analysisAllCopiesAction => 'Apagar todas';

  @override
  String analysisChangedSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens mudaram desde a análise e ficaram',
      one: '$count item mudou desde a análise e ficou',
      zero: '$count itens mudaram desde a análise e ficaram',
    );
    return '$_temp0';
  }

  @override
  String analysisSelectedFirst(String shown, String total) {
    return 'Marcados os primeiros $shown de $total. Depois de excluir, marque de novo.';
  }

  @override
  String compareUnreadable(String path) {
    return 'Não deu para ler $path. O cartão ou pendrive foi removido?';
  }

  @override
  String compareCheckingContentCount(int done, int total) {
    return 'Conferindo o conteúdo byte a byte: $done de $total';
  }

  @override
  String get compareIsFolder => 'pasta';

  @override
  String get netCheckCodeTitle => 'Confira o código';

  @override
  String netCheckCodeBody(String peer, String host, String code) {
    return 'Confira se o outro aparelho ($peer, $host) mostra este código:\n\n$code\n\nSe for diferente, cancele: outro aparelho pode estar se passando por ele.';
  }

  @override
  String get settingsQuick => 'Rápidas';

  @override
  String get settingsAllTopics => 'Todas as configurações';

  @override
  String get settingsTopicAppearanceHint => 'Tema, cor, ícones, pastas e barra';

  @override
  String get settingsTopicDisplayHint => 'Arquivos ocultos, miniaturas e contagem nas pastas';

  @override
  String get settingsTopicFoldersHint => 'Pasta inicial, de downloads e de recebidos';

  @override
  String get settingsTopicPlayerHint => 'Retomar, legendas, velocidade e gestos';

  @override
  String get settingsTopicArchivesHint => 'Formato e nível de compactação padrão';

  @override
  String get settingsTopicEditorHint => 'Tamanho da letra, quebra de linha e salvamento';

  @override
  String get settingsTopicNetworkHint => 'Servidor FTP e envio de arquivos editados';

  @override
  String get settingsTopicAppsHint => 'Backup antes de desinstalar e restos de apps';

  @override
  String get settingsTopicSecurityHint => 'Lixeira, bloqueio do app e dos servidores';

  @override
  String get settingsTopicCleanupHint => 'Limpeza automática, cache, lixeira e histórico';

  @override
  String get settingsTopicBackupHint => 'Exportar, importar ou restaurar as configurações';

  @override
  String get settingsTopicAboutHint => 'Versão, atualizações, licenças e diagnóstico';

  @override
  String get settingsHideStickers => 'Ocultar figurinhas';

  @override
  String get settingsHideStickersHint => 'Imagens não mostra as pastas de figurinhas do WhatsApp, Telegram e outros';

  @override
  String get analysisShowStickers => 'Mostrar figurinhas';

  @override
  String get analysisHideStickers => 'Ocultar figurinhas';

  @override
  String get analysisStickersShown => 'Figurinhas visíveis em Imagens';

  @override
  String get analysisStickersHidden => 'Figurinhas ocultas de Imagens';

  @override
  String get errorNoSpace => 'Sem espaço livre no armazenamento';

  @override
  String get errorNoPermission => 'Sem permissão para acessar este local';

  @override
  String get errorNotFound => 'O arquivo ou a pasta não existe mais';

  @override
  String get errorAlreadyExists => 'Já existe um item com esse nome';

  @override
  String get errorReadOnly => 'O armazenamento está protegido contra gravação';

  @override
  String get errorInUse => 'O arquivo está em uso por outro programa';

  @override
  String get errorNameTooLong => 'Nome ou caminho longo demais';

  @override
  String get errorNetwork => 'Não foi possível falar com o outro aparelho ou servidor';

  @override
  String get errorTimeout => 'Demorou demais para responder';

  @override
  String browserUndoRenamed(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString itens voltaram com outro nome',
      one: '$countString item voltou com outro nome',
    );
    return '$_temp0';
  }

  @override
  String get browserUpFolder => 'Pasta acima';

  @override
  String get browserCloseSearch => 'Fechar busca';

  @override
  String get browserClearSelection => 'Limpar seleção';

  @override
  String get browserSelectHint => 'selecionar';

  @override
  String browserFailedWithReason(int count, String reason) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString itens falharam: $reason',
      one: '$countString item falhou: $reason',
    );
    return '$_temp0';
  }

  @override
  String get viewerSleepEndOfTrack => 'No fim desta música';

  @override
  String get viewerStopMusic => 'Parar música';

  @override
  String get viewerLyrics => 'Letra';

  @override
  String get viewerMediaInfo => 'Informações do arquivo';

  @override
  String get viewerInfoFile => 'Arquivo';

  @override
  String get viewerInfoFormat => 'Formato';

  @override
  String get viewerInfoVideo => 'Vídeo';

  @override
  String get viewerInfoAudio => 'Áudio';

  @override
  String get viewerInfoSubtitle => 'Legenda';

  @override
  String get editorProblems => 'Problemas';

  @override
  String get editorNoProblems => 'Nenhum problema encontrado';

  @override
  String editorUnclosed(String bracket) {
    return '“$bracket” aberto e nunca fechado';
  }

  @override
  String editorUnexpected(String bracket) {
    return '“$bracket” fecha algo que não foi aberto';
  }

  @override
  String get editorProblemsHint =>
      'Confere colchetes, parênteses e chaves; em JSON, XML e YAML, a sintaxe completa; em JavaScript e TypeScript (Android), os erros e sugestões do compilador do TypeScript.';

  @override
  String get editorProject => 'Pasta do projeto';

  @override
  String get editorParentFolder => 'Usar a pasta de cima';

  @override
  String get editorSearchInFiles => 'Buscar em todos os arquivos';

  @override
  String get editorQuickOpen => 'Abrir arquivo do projeto';

  @override
  String get editorNoMatches => 'Nada encontrado';

  @override
  String get editorCloseTab => 'Fechar aba';

  @override
  String get editorShortcuts => 'Atalhos';

  @override
  String get editorToggleComment => 'Comentar/descomentar linhas';

  @override
  String get editorDeleteLine => 'Apagar linha';

  @override
  String get editorDuplicateLine => 'Copiar linha para baixo';

  @override
  String get editorSelectLine => 'Selecionar linha';

  @override
  String get editorShortcutsHint =>
      'No celular: toque em CTRL na barra acima do teclado e depois na letra. Arraste a barra para ver os símbolos.';

  @override
  String get settingsShareLogs => 'Compartilhar logs';

  @override
  String get settingsShareLogsHint =>
      'Envia o diagnóstico com o log do modo desenvolvedor pelo WhatsApp, e-mail… Pode conter nomes de pastas e arquivos, mas não o conteúdo deles.';

  @override
  String get settingsShareLogsHintOff =>
      'Envia o diagnóstico pelo WhatsApp, e-mail… Ligue o modo desenvolvedor, repita o problema e compartilhe de novo para um log completo.';

  @override
  String get editorAnalyzing => 'analisando…';

  @override
  String get safTitle => 'Pasta protegida pelo Android';

  @override
  String get safBodyRoot =>
      'O Android só deixa ver o que tem aqui com a sua permissão. Toque em Permitir acesso e depois em \"Usar esta pasta\". Se o sistema não deixar, abra a pasta de um app abaixo e libere só ela.';

  @override
  String get safBody => 'Para ver e mexer nesta pasta, toque em Permitir acesso e depois em \"Usar esta pasta\".';

  @override
  String get safAllow => 'Permitir acesso';

  @override
  String get safDeniedRoot => 'O acesso não foi liberado. Abra a pasta de um app aqui e libere só ela.';

  @override
  String get safDenied => 'O acesso não foi liberado. Este aparelho pode não permitir liberar esta pasta.';

  @override
  String homeVersion(String v) {
    return 'versão $v';
  }

  @override
  String get browserSlowFolder => 'Abrindo uma pasta grande…';

  @override
  String get appearanceThemeAuto => 'Automático';

  @override
  String get appearanceNexaBlue => 'Azul do Nexa';

  @override
  String get appearanceIcons => 'Estilo dos ícones';

  @override
  String get appearanceIconsSquare => 'Quadrado';

  @override
  String get appearanceIconsCircle => 'Círculo';

  @override
  String get appearanceIconsOutline => 'Contorno';

  @override
  String get appearanceFolders => 'Cor das pastas';

  @override
  String get appearanceFoldersBlue => 'Azul';

  @override
  String get appearanceFoldersYellow => 'Amarela';

  @override
  String get appearanceBar => 'Barra de baixo';

  @override
  String get appearanceBarFloating => 'Flutuante';

  @override
  String get appearanceBarFixed => 'Fixa';

  @override
  String get appearanceDensity => 'Lista de arquivos';

  @override
  String get appearanceDensityNormal => 'Normal';

  @override
  String get appearanceDensityCompact => 'Compacta';

  @override
  String get appearanceWidget => 'Tela inicial do celular';

  @override
  String get appearanceWidgetAdd => 'Adicionar o widget';

  @override
  String get appearanceWidgetHint => 'Espaço livre e atalhos do Nexa';

  @override
  String get appearanceReset => 'Voltar ao visual do Nexa';

  @override
  String browserRenamedTo(String name) {
    return 'Renomeado para $name';
  }

  @override
  String get scanTool => 'Escanear';

  @override
  String get scanDocument => 'Escanear documento';

  @override
  String get scanDocumentHint => 'Fotografe e salve em PDF';

  @override
  String get scanPickPhotos => 'Escolher fotos';

  @override
  String scanPhotoFailed(String error) {
    return 'Não deu para usar a foto: $error';
  }

  @override
  String scanFileName(String date) {
    return 'Documento $date';
  }

  @override
  String get scanDiscardTitle => 'Descartar as páginas?';

  @override
  String get scanDiscard => 'Descartar';

  @override
  String scanDiscardMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas ainda não foram salvas.',
      one: '$count página ainda não foi salva.',
    );
    return '$_temp0';
  }

  @override
  String get scanTorch => 'Lanterna';

  @override
  String get scanAuto => 'Automático';

  @override
  String get scanManual => 'Manual';

  @override
  String get scanTake => 'Tirar foto';

  @override
  String get scanLooking => 'Aponte para a folha';

  @override
  String get scanHold => 'Segure firme…';

  @override
  String get scanPermissionTitle => 'O scanner precisa da câmera';

  @override
  String get scanPermissionMessage => 'As fotos ficam só no seu aparelho.';

  @override
  String get scanPermissionAllow => 'Permitir câmera';

  @override
  String get scanNoCamera => 'Não deu para abrir a câmera';

  @override
  String get scanNoCameraHint => 'Feche outros apps que estejam usando a câmera ou use fotos prontas.';

  @override
  String get scanAdjust => 'Ajustar';

  @override
  String get scanRotate => 'Girar';

  @override
  String get scanWhole => 'Folha inteira';

  @override
  String get scanDetected => 'Folha detectada';

  @override
  String get scanDone => 'Pronto';

  @override
  String get scanCorners => 'Cantos';

  @override
  String get scanRetake => 'Refazer';

  @override
  String scanPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count páginas',
      one: '$count página',
      zero: 'Nenhuma página',
    );
    return '$_temp0';
  }

  @override
  String scanPageOf(int page, int total) {
    return 'Página $page de $total';
  }

  @override
  String scanPageRemoved(int page) {
    return 'Página $page excluída';
  }

  @override
  String get scanMoveBack => 'Mover para antes';

  @override
  String get scanMoveNext => 'Mover para depois';

  @override
  String get scanAddPage => 'Outra página';

  @override
  String get scanFilterAll => 'Filtro de todas as páginas';

  @override
  String get scanFilterDocument => 'Documento';

  @override
  String get scanFilterOriginal => 'Original';

  @override
  String get scanFilterGray => 'Cinza';

  @override
  String get scanFilterBw => 'P&B';

  @override
  String get scanSaveTitle => 'Salvar documento';

  @override
  String get scanSaveWhere => 'Salvar em…';

  @override
  String get scanFormatJpg => 'Imagens JPG';

  @override
  String scanSaveFailed(String error) {
    return 'Não deu para salvar: $error';
  }

  @override
  String scanSavedTo(String path) {
    return 'Salvo em $path';
  }

  @override
  String browserCreateIn(String folder) {
    return 'Criar em $folder';
  }

  @override
  String get scanQuality => 'Qualidade';

  @override
  String get scanQualityHigh => 'Alta';

  @override
  String get scanQualityMedium => 'Média';

  @override
  String get scanQualitySmall => 'Arquivo pequeno';

  @override
  String scanSize(String quality, String size) {
    return '$quality · cerca de $size';
  }

  @override
  String scanSizeWorking(String quality) {
    return '$quality · calculando o tamanho…';
  }

  @override
  String get signTool => 'Assinar PDF';

  @override
  String get signTitle => 'Assinar';

  @override
  String get signNew => 'Nova assinatura';

  @override
  String get signHere => 'Assine acima da linha';

  @override
  String get signInkColor => 'Cor da tinta';

  @override
  String get signBlack => 'Preto';

  @override
  String get signBlue => 'Azul';

  @override
  String get signKeep => 'Guardar para usar de novo';

  @override
  String get signKeepHint => 'Protegida, só neste aparelho';

  @override
  String signKeepFailed(String error) {
    return 'Assinatura usada, mas não ficou guardada: $error';
  }

  @override
  String get signClear => 'Limpar';

  @override
  String get signUse => 'Usar';

  @override
  String get signSignature => 'Assinatura';

  @override
  String get signInitials => 'Rubrica';

  @override
  String get signDate => 'Data';

  @override
  String get signText => 'Texto';

  @override
  String get signTextHint => 'Nome, CPF, cidade…';

  @override
  String get signTextEmpty => 'Escreva o texto';

  @override
  String get signPut => 'Colocar';

  @override
  String get signPutTitle => 'Colocar no PDF';

  @override
  String get signNewEither => 'Nova assinatura ou rubrica';

  @override
  String get signToday => 'Data de hoje';

  @override
  String get signForgetTitle => 'Excluir a assinatura guardada?';

  @override
  String get signForgetMessage => 'Os PDFs já assinados não mudam.';

  @override
  String get signRepeat => 'Repetir';

  @override
  String get signSelectFirst => 'Toque na assinatura que quer repetir';

  @override
  String get signRepeatTitle => 'Repetir nas páginas';

  @override
  String get signRepeatHint => 'No mesmo lugar, em:';

  @override
  String get signOnlyThis => 'Só esta';

  @override
  String get signAllPages => 'Todas';

  @override
  String get signPickPages => 'Escolher';

  @override
  String signApply(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Aplicar em $count páginas',
      one: 'Aplicar em $count página',
    );
    return '$_temp0';
  }

  @override
  String get signFinish => 'Concluir';

  @override
  String get signResize => 'Mudar o tamanho';

  @override
  String get signDiscardTitle => 'Sair sem salvar?';

  @override
  String get signDiscardMessage => 'O que você colocou no PDF vai se perder.';

  @override
  String get signSaveTitle => 'Salvar PDF assinado';

  @override
  String signFileName(String name) {
    return '$name - assinado';
  }

  @override
  String get signCopy => 'Salvar cópia';

  @override
  String get signReplace => 'Trocar o original';

  @override
  String get signReplaced => 'Original trocado pelo assinado';

  @override
  String get signNotCertificate =>
      'É a imagem da sua assinatura, como no papel. Não é certificado digital (ICP-Brasil ou gov.br).';

  @override
  String get signWrongPassword => 'A senha do PDF não confere.';

  @override
  String get signCannot => 'Este PDF não aceita alterações. O original não foi mexido.';

  @override
  String get tag => 'Etiqueta';

  @override
  String get tags => 'Etiquetas';

  @override
  String get tagsEdit => 'Editar';

  @override
  String get tagsDone => 'Pronto';

  @override
  String tagsNames(String names) {
    return 'Etiquetas: $names';
  }

  @override
  String tagsOfItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Etiquetas de $count itens',
      one: 'Etiquetas de $count item',
    );
    return '$_temp0';
  }

  @override
  String get tagNew => 'Nova etiqueta';

  @override
  String get tagEdit => 'Editar etiqueta';

  @override
  String get tagDelete => 'Excluir etiqueta';

  @override
  String get tagName => 'Nome';

  @override
  String get tagColor => 'Cor';

  @override
  String get tagAny => 'Qualquer etiqueta';

  @override
  String get tagImportant => 'Importante';

  @override
  String get tagWork => 'Trabalho';

  @override
  String get tagPersonal => 'Pessoal';

  @override
  String get tagNameEmpty => 'Dê um nome à etiqueta';

  @override
  String get tagNameTaken => 'Já existe uma etiqueta com esse nome';

  @override
  String tagDeleteTitle(String name) {
    return 'Excluir \"$name\"?';
  }

  @override
  String tagDeleteMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens perdem esta etiqueta. Os arquivos não são apagados.',
      one: '$count item perde esta etiqueta. O arquivo não é apagado.',
    );
    return '$_temp0';
  }

  @override
  String tagDeleted(String name) {
    return 'Etiqueta \"$name\" excluída';
  }

  @override
  String get tagUndo => 'Desfazer';

  @override
  String get tagTakeOff => 'Tirar desta etiqueta';

  @override
  String tagRemovedFrom(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Etiqueta tirada de $count itens',
      one: 'Etiqueta tirada de $count item',
    );
    return '$_temp0';
  }

  @override
  String get tagCopyAll => 'Copiar todos';

  @override
  String tagCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens copiados. Abra a pasta de destino e toque em Colar.',
      one: '$count item copiado. Abra a pasta de destino e toque em Colar.',
    );
    return '$_temp0';
  }

  @override
  String get tagEmpty => 'Nada com esta etiqueta';

  @override
  String get tagEmptyHint => 'Selecione arquivos ou pastas, abra Mais e toque em Etiquetas.';

  @override
  String get tagsNone => 'Nenhuma etiqueta';

  @override
  String get tagsNoneHint => 'Crie uma para juntar arquivos de pastas diferentes.';

  @override
  String get tagColorRed => 'Vermelho';

  @override
  String get tagColorOrange => 'Laranja';

  @override
  String get tagColorYellow => 'Amarelo';

  @override
  String get tagColorGreen => 'Verde';

  @override
  String get tagColorTeal => 'Turquesa';

  @override
  String get tagColorBlue => 'Azul';

  @override
  String get tagColorPurple => 'Roxo';

  @override
  String get tagColorGray => 'Cinza';

  @override
  String get readerCopyText => 'Copiar texto';

  @override
  String readerCopyPages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Copiar texto das páginas',
      one: 'Copiar texto da página',
    );
    return '$_temp0';
  }

  @override
  String get readerGetTitle => 'Baixar o leitor de texto?';

  @override
  String get readerNotNow => 'Agora não';

  @override
  String get readerReading => 'Lendo o texto…';

  @override
  String readerLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count linhas', one: '$count linha');
    return '$_temp0';
  }

  @override
  String get readerSeeText => 'Ver como texto';

  @override
  String get readerTextTitle => 'Texto da foto';

  @override
  String get readerPagesTitle => 'Texto das páginas';

  @override
  String get readerCopyAll => 'Copiar tudo';

  @override
  String get readerSaveTxt => 'Salvar .txt';

  @override
  String get readerCopied => 'Texto copiado';

  @override
  String get readerCopyBoleto => 'Copiar código do boleto';

  @override
  String get readerBoletoCopied => 'Código do boleto copiado';

  @override
  String readerSaved(String name) {
    return 'Salvo: $name';
  }

  @override
  String get readerNothing => 'Nenhum texto encontrado';

  @override
  String get readerNothingHint => 'Tente uma foto mais de perto, com luz e sem tremer. Letra de mão pode não ser lida.';

  @override
  String get readerLeave => 'Sair';

  @override
  String get readerLeaveBody => 'O que você mudou no texto será perdido.';

  @override
  String get tilesTitle => 'Painel rápido';

  @override
  String get tilesRow => 'Botões no painel rápido';

  @override
  String get tilesRowHint => 'Escanear, Ver no PC, Limpar e Enviar';

  @override
  String get tilesIntro => 'Botões do Nexa ao lado do Wi-Fi e da lanterna, na barra que você puxa do topo da tela.';

  @override
  String get tilesClean => 'Limpar';

  @override
  String get tilesScanHint => 'Abre a câmera do scanner';

  @override
  String get tilesPcHint => 'Abre já ligado, com o endereço';

  @override
  String get tilesCleanHint => 'Abre a limpeza';

  @override
  String get tilesSendHint => 'Abre o envio para outro aparelho';

  @override
  String get tilesAdd => 'Pôr no painel';

  @override
  String get tilesAdded => 'No painel';

  @override
  String get tilesNotAdded => 'O botão não foi posto. Você também pode arrastá-lo na edição do painel rápido.';

  @override
  String get tilesRemoveHow =>
      'O Android põe o botão no fim do painel. Para trazê-lo para a frente ou tirá-lo, puxe a barra duas vezes e toque em editar (lápis).';

  @override
  String get tilesByHand =>
      'Nesta versão do Android, quem põe o botão é você: puxe a barra duas vezes, toque em editar (lápis) e arraste os botões do Nexa para cima.';

  @override
  String get splitOpen => 'Dois painéis';

  @override
  String get splitClose => 'Um painel só';

  @override
  String get splitSwap => 'Trocar os lados';

  @override
  String get splitCopy => 'Copiar para o outro lado';

  @override
  String get splitMove => 'Mover para o outro lado';

  @override
  String splitDropMove(String name) {
    return 'Solte para mover para $name';
  }

  @override
  String splitDropCopy(String name) {
    return 'Solte para copiar para $name';
  }

  @override
  String get splitKeyOther => 'Ir para o outro painel';

  @override
  String get photoIndexTitle => 'Busca no texto das fotos';

  @override
  String get photoIndexRowHint => 'Achar uma foto pelo que está escrito nela';

  @override
  String get photoIndexOn => 'Ler o texto das fotos';

  @override
  String get photoIndexOnHint => 'Para achar uma foto pelo que está escrito nela. Tudo fica no aparelho.';

  @override
  String get photoIndexFolders => 'Pastas';

  @override
  String get photoIndexAddFolder => 'Escolher outra pasta';

  @override
  String get photoIndexPick => 'Ler as fotos de qual pasta?';

  @override
  String photoIndexProgress(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$doneString de $totalString fotos lidas';
  }

  @override
  String get photoIndexNoPhotos => 'Nenhuma foto nestas pastas';

  @override
  String get photoIndexAllRead => 'Tudo lido. Fotos novas são lidas com o celular carregando e parado.';

  @override
  String get photoIndexReading => 'Lendo agora. Pode sair do app: a leitura continua por alguns minutos.';

  @override
  String get photoIndexWhen => 'Continua quando o celular estiver carregando e parado.';

  @override
  String get photoIndexReadNow => 'Ler agora';

  @override
  String get photoIndexStop => 'Parar';

  @override
  String get photoIndexForget => 'Apagar o que foi lido';

  @override
  String photoIndexForgetHint(String size) {
    return 'Libera $size. As fotos ficam.';
  }

  @override
  String get photoIndexForgetBody =>
      'A busca no texto das fotos é desligada, e o texto lido é apagado. Suas fotos não mudam.';

  @override
  String get photoIndexInNames => 'No nome';

  @override
  String get photoIndexInPhotos => 'No texto das fotos';

  @override
  String get photoIndexTip => 'Dá para buscar também no que está escrito nas fotos. Ligue em Configurações.';

  @override
  String get pdfPagesTool => 'Organizar páginas';

  @override
  String get pdfPagesHint => 'Segure uma página e arraste para mudar a ordem.';

  @override
  String pdfSelected(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n selecionadas', one: '1 selecionada');
    return '$_temp0';
  }

  @override
  String get pdfSelectAll => 'Todas';

  @override
  String get pdfRotate => 'Girar';

  @override
  String get pdfExtract => 'Extrair';

  @override
  String get pdfDuplicate => 'Duplicar';

  @override
  String get pdfRemove => 'Apagar';

  @override
  String get pdfKeepOne => 'O PDF precisa de pelo menos uma página.';

  @override
  String get pdfInsert => 'Inserir páginas';

  @override
  String get pdfFromPdf => 'De outro PDF';

  @override
  String get pdfFromPdfHint => 'Escolha todas ou só algumas';

  @override
  String get pdfFromPhotos => 'Fotos';

  @override
  String get pdfFromPhotosHint => 'Cada foto vira uma página';

  @override
  String get pdfFromScan => 'Escanear agora';

  @override
  String get pdfFromScanHint => 'Com a câmera';

  @override
  String get pdfBlank => 'Página em branco';

  @override
  String get pdfPickPages => 'Quais páginas?';

  @override
  String pdfInsertCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: 'Inserir $n páginas', one: 'Inserir 1 página');
    return '$_temp0';
  }

  @override
  String pdfOrganizedName(String name) {
    return '$name (organizado)';
  }

  @override
  String get pdfSaveNew => 'Como um novo PDF';

  @override
  String get pdfSaveNewHint => 'O original não muda';

  @override
  String get pdfSaveReplace => 'No lugar do original';

  @override
  String get pdfSaveReplaceHint => 'O antigo vai para a lixeira';

  @override
  String get pdfReplaced => 'PDF trocado. O antigo está na lixeira.';

  @override
  String get pdfDiscardTitle => 'Sair sem salvar?';

  @override
  String get pdfDiscardMessage => 'As mudanças nas páginas serão perdidas.';

  @override
  String get pdfDiscard => 'Sair sem salvar';

  @override
  String get pdfSignedTitle => 'PDF com assinatura digital';

  @override
  String get pdfSignedMessage =>
      'Mudar as páginas invalida a assinatura com certificado. O original só muda se você escolher trocá-lo ao salvar.';

  @override
  String get pdfSignedGo => 'Continuar';

  @override
  String get shrinkTool => 'Reduzir tamanho';

  @override
  String get shrinkPdfTool => 'Reduzir PDF';

  @override
  String get shrinkPhotosTool => 'Reduzir fotos';

  @override
  String get shrinkLight => 'Leve';

  @override
  String get shrinkMedium => 'Média';

  @override
  String get shrinkStrong => 'Forte';

  @override
  String get shrinkLightHint => 'Quase não se nota a diferença.';

  @override
  String get shrinkMediumHint => 'Boa para ler na tela e imprimir.';

  @override
  String get shrinkStrongHint => 'Para enviar rápido; perde detalhes ao ampliar.';

  @override
  String get shrinkCompare => 'Comparar antes e depois';

  @override
  String get shrinkBefore => 'Antes';

  @override
  String get shrinkAfter => 'Depois';

  @override
  String get shrinkAmount => 'Redução';

  @override
  String get shrinkFit => 'Ou caber em';

  @override
  String get shrinkFitLabel => 'Tamanho em MB';

  @override
  String get shrinkFitInvalid => 'Digite um tamanho em MB, como 3 ou 1,5.';

  @override
  String get shrinkFitOther => 'Outro tamanho';

  @override
  String shrinkFits(String size) {
    return 'Cabe em $size';
  }

  @override
  String shrinkSmallest(String size) {
    return 'Não chega a $size. Este é o menor possível.';
  }

  @override
  String shrinkPercent(int n) {
    return '$n% menor';
  }

  @override
  String get shrinkSmall => 'Este PDF já está pequeno. Não vale a pena reduzir.';

  @override
  String get shrinkSmallPhotos => 'Já estão pequenas. Não vale a pena reduzir.';

  @override
  String get shrinkLocked => 'PDF com senha';

  @override
  String get shrinkLockedHint => 'Reduzir tiraria a senha do arquivo. Por isso o Nexa não reduz PDFs protegidos.';

  @override
  String shrinkFileName(String name) {
    return '$name (reduzido)';
  }

  @override
  String shrinkPhotoCount(int n) {
    return '$n fotos';
  }

  @override
  String get shrinkAsIs => 'Já pequena';

  @override
  String shrinkSaved(int n, String place) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n fotos salvas em $place',
      one: '1 foto salva em $place',
    );
    return '$_temp0';
  }

  @override
  String shrinkFailed(String error) {
    return 'Não foi possível reduzir: $error';
  }

  @override
  String get shrinkFitHint => 'A melhor qualidade que couber no limite.';

  @override
  String shrinkPhotoName(String name) {
    return '$name (reduzida)';
  }

  @override
  String get locationTitle => 'Localização nas fotos';

  @override
  String get locationRowHint => 'Tirar o lugar da foto ao enviar';

  @override
  String locationAskTitle(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n fotos mostram onde foram tiradas',
      one: 'Esta foto mostra onde foi tirada',
    );
    return '$_temp0';
  }

  @override
  String get locationAskBody => 'Quem receber o arquivo pode ver o lugar exato no mapa.';

  @override
  String get locationSendWithout => 'Enviar sem localização';

  @override
  String get locationSendAsIs => 'Enviar como está';

  @override
  String get locationRemember => 'Não perguntar de novo';

  @override
  String locationFailed(String error) {
    return 'Não foi possível tirar a localização. Nada foi enviado. $error';
  }

  @override
  String get locationIntro => 'Ao enviar uma foto que mostra onde foi tirada:';

  @override
  String get locationAsk => 'Perguntar';

  @override
  String get locationAskHint => 'Você decide em cada envio';

  @override
  String get locationRemove => 'Sempre tirar a localização';

  @override
  String get locationRemoveHint => 'Envia uma cópia sem o lugar, sem perguntar';

  @override
  String get locationKeep => 'Enviar como está';

  @override
  String get locationKeepHint => 'Não avisa nem muda nada';

  @override
  String get locationBackupNote =>
      'Vale para fotos escolhidas uma a uma, ao compartilhar, enviar por código ou para outro aparelho. Pastas, vídeos, backup e sincronização vão completos.';

  @override
  String get locationClean => 'Remover a localização';

  @override
  String get locationCleanAll => 'Remover todos os dados';

  @override
  String get locationCleanTitle => 'Remover a localização desta foto?';

  @override
  String get locationCleanBody => 'A imagem não muda. O lugar não volta depois.';

  @override
  String get locationCleanAllTitle => 'Remover todos os dados desta foto?';

  @override
  String get locationCleanAllBody =>
      'Saem o lugar, a data em que foi tirada, a câmera e o vídeo da foto com movimento. Fotos em HDR passam a normais. Não dá para desfazer.';

  @override
  String get locationCleanOk => 'Remover';

  @override
  String get locationCleaned => 'Dados removidos.';

  @override
  String get statusTitle => 'Status';

  @override
  String get statusTool => 'Status';

  @override
  String get statusFolderName => 'Status do WhatsApp';

  @override
  String get statusAll => 'Todos';

  @override
  String get statusPhotos => 'Fotos';

  @override
  String get statusVideos => 'Vídeos';

  @override
  String get statusPhoto => 'Foto';

  @override
  String get statusVideo => 'Vídeo';

  @override
  String get statusPlay => 'Tocar';

  @override
  String get statusSavedTag => 'Salvo';

  @override
  String statusHint(int n) {
    return '$n status. Para ver mais, abra-os antes no WhatsApp.';
  }

  @override
  String statusPicked(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n marcados', one: '1 marcado');
    return '$_temp0';
  }

  @override
  String get statusPickAll => 'Marcar todos';

  @override
  String statusSaveN(int n) {
    return 'Salvar $n';
  }

  @override
  String statusSaved(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n status salvos na galeria.',
      one: 'Status salvo na galeria.',
    );
    return '$_temp0';
  }

  @override
  String get statusAlreadySaved => 'Já estava salvo.';

  @override
  String get statusOpenFolder => 'Ver';

  @override
  String get statusSavedFolder => 'Ver os salvos';

  @override
  String statusSaveFailed(String error) {
    return 'Não foi possível salvar. $error';
  }

  @override
  String get statusOpenWhatsApp => 'Abrir o WhatsApp';

  @override
  String get statusNoWhatsApp => 'O WhatsApp não está instalado.';

  @override
  String get statusEmptyTitle => 'Nenhum status por aqui';

  @override
  String get statusEmptyBody =>
      'Veja os status no WhatsApp e volte: eles aparecem aqui, prontos para guardar. Somem em cerca de 24 horas; o que você salvar fica.';

  @override
  String get statusRetry => 'Procurar de novo';

  @override
  String get statusGone => 'Este status não está mais no aparelho.';

  @override
  String get waCleanTitle => 'Faxina do WhatsApp';

  @override
  String get waReading => 'Somando os arquivos…';

  @override
  String get waNothing => 'O WhatsApp ainda não guardou arquivos neste aparelho.';

  @override
  String waOfStorage(String total) {
    return 'de $total do celular';
  }

  @override
  String get waVideos => 'Vídeos';

  @override
  String get waPhotos => 'Fotos';

  @override
  String get waAudios => 'Áudios';

  @override
  String get waStickers => 'Figurinhas e GIFs';

  @override
  String get waDocuments => 'Documentos';

  @override
  String get waOthers => 'Outros';

  @override
  String waVoice(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n áudios', one: '1 áudio');
    return '$_temp0';
  }

  @override
  String waSent(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n enviados por você',
      one: '1 enviado por você',
    );
    return '$_temp0';
  }

  @override
  String get waStart => 'Bom começo';

  @override
  String get waCopies => 'Repetidos';

  @override
  String get waCopiesHint => 'O mesmo arquivo recebido mais de uma vez';

  @override
  String get waOld => 'Com mais de 1 ano';

  @override
  String get waOldHint => 'Você revê antes de apagar';

  @override
  String get stickerTitle => 'Nova figurinha';

  @override
  String get stickerTool => 'Criar figurinha';

  @override
  String get stickerPick => 'Escolha a foto da figurinha';

  @override
  String get stickerCut => 'Recorte';

  @override
  String get stickerText => 'Texto';

  @override
  String get stickerDraw => 'Desenhar';

  @override
  String get stickerOutline => 'Sem fundo, com contorno';

  @override
  String get stickerOutlineHint => 'A borda branca destaca em qualquer conversa';

  @override
  String get stickerPlain => 'Sem fundo';

  @override
  String get stickerPlainHint => 'Só o recorte';

  @override
  String get stickerWhole => 'Foto inteira';

  @override
  String get stickerWholeHint => 'Com o fundo e os cantos arredondados';

  @override
  String get stickerCutNote => 'Mudar o recorte recomeça a figurinha. Dá para desfazer.';

  @override
  String get stickerPackName => 'Meu pacote';

  @override
  String stickerPackNameN(int n) {
    return 'Meu pacote $n';
  }

  @override
  String stickerCount(int n, int total) {
    return '$n de $total';
  }

  @override
  String get stickerNew => 'Nova figurinha';

  @override
  String get stickerSaving => 'Guardando…';

  @override
  String stickerMissing(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Guardada no pacote. O WhatsApp pede 3: faltam $n.',
      one: 'Guardada no pacote. O WhatsApp pede 3: falta 1.',
    );
    return '$_temp0';
  }

  @override
  String get stickerAdded => 'Pacote adicionado ao WhatsApp.';

  @override
  String stickerFailed(String error) {
    return 'Não deu certo. $error';
  }

  @override
  String get stickerRemoveTitle => 'Tirar do pacote?';

  @override
  String get stickerRemoveBody => 'A figurinha é apagada daqui. As que você já enviou continuam nas conversas.';

  @override
  String get stickerLeaveTitle => 'Sair sem guardar?';

  @override
  String get stickerLeaveBody => 'O que você mudou nesta figurinha se perde.';

  @override
  String get speechTitle => 'Áudio em texto';

  @override
  String get speechAction => 'Transformar em texto';

  @override
  String get speechPick => 'Escolha o áudio';

  @override
  String get speechPreparing => 'Abrindo o áudio…';

  @override
  String get speechReading => 'Escrevendo…';

  @override
  String get speechStop => 'Parar';

  @override
  String get speechStart => 'Transformar em texto';

  @override
  String get speechStopped => 'O texto deste áudio aparece aqui.';

  @override
  String get speechNothing => 'Nenhuma fala encontrada neste áudio.';

  @override
  String speechFailed(String error) {
    return 'Não foi possível ler este áudio. $error';
  }

  @override
  String get speechRetry => 'Tentar de novo';

  @override
  String get speechAgain => 'Ler de novo';

  @override
  String get speechNote => 'Pode conter erros. Toque em uma frase para ouvi-la. Nada sai do aparelho.';

  @override
  String get speechCopy => 'Copiar texto';

  @override
  String get speechCopied => 'Texto copiado.';

  @override
  String get speechPause => 'Pausar';

  @override
  String get speechBadFile => 'O arquivo pode estar danificado ou não ter som.';

  @override
  String get mediaNoSound => 'Este arquivo não tem som.';

  @override
  String get mediaBadFile => 'O arquivo pode estar danificado ou em um formato que este aparelho não abre.';

  @override
  String get mediaBadVideo => 'Não foi possível abrir este vídeo.';

  @override
  String mediaFailed(String text) {
    return 'Não deu certo. $text';
  }

  @override
  String get mediaStopTitle => 'Parar agora?';

  @override
  String get mediaStopBody => 'O que já foi feito se perde. O original continua como está.';

  @override
  String get mediaStop => 'Parar';

  @override
  String get mediaKeep => 'Continuar';

  @override
  String get videoShrinkTool => 'Reduzir vídeo';

  @override
  String get videoShrinkAction => 'Reduzir';

  @override
  String get videoShrinking => 'Reduzindo…';

  @override
  String get videoQuality => 'Qualidade';

  @override
  String get videoHigh => 'Alta';

  @override
  String get videoMedium => 'Média';

  @override
  String get videoLow => 'Baixa';

  @override
  String get videoHighHint => 'Boa também para a TV.';

  @override
  String get videoMediumHint => 'Boa para ver no celular.';

  @override
  String get videoLowHint => 'Para enviar rápido; perde detalhes.';

  @override
  String get videoSmall => 'Este vídeo já está pequeno. Não vale a pena reduzir assim.';

  @override
  String get splitTool => 'Dividir vídeo';

  @override
  String get splitAction => 'Dividir em partes';

  @override
  String get splitEach => 'Cada parte com';

  @override
  String get splitSeconds => 'Segundos';

  @override
  String get splitOther => 'Outra duração';

  @override
  String splitInvalid(int n) {
    return 'Digite de 3 a $n segundos.';
  }

  @override
  String get splitReading => 'Calculando as partes…';

  @override
  String splitParts(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n partes', one: '1 parte');
    return '$_temp0';
  }

  @override
  String splitShortEnd(int n) {
    return 'A última parte tem só $n s.';
  }

  @override
  String get splitJoin => 'Juntar com a anterior';

  @override
  String get splitUnjoin => 'Separar a última de novo';

  @override
  String splitPlayPart(int n) {
    return 'Tocar a parte $n';
  }

  @override
  String get splitting => 'Dividindo…';

  @override
  String get splitSave => 'Salvar partes';

  @override
  String splitName(String text, int n) {
    return '$text - parte $n';
  }

  @override
  String splitSaved(int n, String text) {
    return '$n partes salvas em $text';
  }

  @override
  String get splitShort => 'Este vídeo é curto demais para dividir.';

  @override
  String get turnTool => 'Girar vídeo';

  @override
  String get turnLeft => 'Esquerda';

  @override
  String get turnRight => 'Direita';

  @override
  String get turning => 'Girando…';

  @override
  String turnName(String text) {
    return '$text (girado)';
  }

  @override
  String get soundTool => 'Tirar o áudio';

  @override
  String get soundPart => 'Trecho';

  @override
  String soundWhole(String text) {
    return 'Áudio inteiro · $text';
  }

  @override
  String soundLength(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n segundos', one: '1 segundo');
    return '$_temp0';
  }

  @override
  String get soundStartAt => 'Começa em';

  @override
  String get soundEndAt => 'Termina em';

  @override
  String get soundRingtone => 'Usar como toque';

  @override
  String get soundSave => 'Salvar áudio';

  @override
  String get soundSaving => 'Salvando o áudio…';

  @override
  String get ringtoneTool => 'Cortar para toque';

  @override
  String get ringtoneListen => 'Ouvir';

  @override
  String get ringtoneSet => 'Definir';

  @override
  String get ringtoneFadeIn => 'Começar devagar';

  @override
  String get ringtoneFadeOut => 'Terminar devagar';

  @override
  String get ringtoneUse => 'Usar em';

  @override
  String get ringtoneCall => 'Chamada';

  @override
  String get ringtoneAlarm => 'Alarme';

  @override
  String get ringtoneNotice => 'Notificação';

  @override
  String get ringtoneMaking => 'Cortando…';

  @override
  String get songTool => 'Editar música';

  @override
  String get songArtist => 'Artista';

  @override
  String get songAlbum => 'Álbum';

  @override
  String get songTrack => 'Faixa';

  @override
  String get songChangeCover => 'Trocar a capa';

  @override
  String get songPickCover => 'Escolha a capa';

  @override
  String get songBadCover => 'Não foi possível abrir esta foto.';

  @override
  String songAll(int n) {
    return 'Aplicar artista, álbum e capa às $n músicas da pasta';
  }

  @override
  String songAllTitle(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Mudar mais $n músicas?',
      one: 'Mudar mais 1 música?',
    );
    return '$_temp0';
  }

  @override
  String get songAllBody => 'O artista, o álbum e a capa delas são trocados pelos desta música. Não dá para desfazer.';

  @override
  String get songAllOk => 'Mudar';

  @override
  String get songSaving => 'Salvando…';

  @override
  String songSaved(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n músicas atualizadas.',
      one: 'Música atualizada.',
    );
    return '$_temp0';
  }

  @override
  String songSavedSome(int n, int m) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n músicas atualizadas',
      one: '1 música atualizada',
    );
    return '$_temp0; $m não puderam ser mudadas.';
  }

  @override
  String get songUnsupported => 'Não dá para editar os dados deste arquivo.';

  @override
  String get homeCategoryDocs => 'Documentos';

  @override
  String get videoSoundLost => 'Este aparelho não consegue ler o som deste vídeo. A cópia sairia sem som.';

  @override
  String photoFailed(String text) {
    return 'Não deu certo com esta foto. $text';
  }

  @override
  String photoSavedTo(String text) {
    return 'Foto salva em $text';
  }

  @override
  String get photoSee => 'Ver';

  @override
  String nPhotos(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n fotos', one: '1 foto');
    return '$_temp0';
  }

  @override
  String get print => 'Imprimir';

  @override
  String get connect => 'Conectar';

  @override
  String get colorCream => 'Creme';

  @override
  String get colorBlue => 'Azul';

  @override
  String get colorPink => 'Rosa';

  @override
  String get colorIce => 'Gelo';

  @override
  String get colorGrey => 'Cinza';

  @override
  String get collageTitle => 'Montagem';

  @override
  String get collageTool => 'Montagem de fotos';

  @override
  String get collagePick => 'Escolha de 2 a 9 fotos';

  @override
  String get collageTooFew => 'Escolha pelo menos 2 fotos.';

  @override
  String collageTooMany(int n) {
    return 'A montagem leva até $n fotos.';
  }

  @override
  String get collageReset => 'Voltar ao começo';

  @override
  String get collageHint => 'Arraste uma foto para trocar de lugar. Toque nela para ajustar.';

  @override
  String get collageAdjustHint => 'Arraste para mover e use dois dedos para ampliar.';

  @override
  String get collageAdd => 'Adicionar';

  @override
  String get collageChange => 'Trocar foto';

  @override
  String collagePhotoOf(int a, int n) {
    return 'Foto $a de $n';
  }

  @override
  String get collageModel => 'Modelo';

  @override
  String collageModelN(int n) {
    return 'Modelo $n';
  }

  @override
  String get collageFormat => 'Formato';

  @override
  String get collageSquare => 'Quadrado';

  @override
  String get collageStatus => 'Status';

  @override
  String get collageFree => 'Livre';

  @override
  String get collageProportion => 'Proporção';

  @override
  String get collageBorders => 'Bordas';

  @override
  String get collageGap => 'Largura';

  @override
  String get collageRound => 'Cantos';

  @override
  String collageName(String text) {
    return 'Montagem $text';
  }

  @override
  String get heicTool => 'HEIC para JPG';

  @override
  String get heicTitle => 'Converter para JPG';

  @override
  String heicCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n fotos HEIC selecionadas',
      one: '1 foto HEIC selecionada',
    );
    return '$_temp0';
  }

  @override
  String get heicBest => 'Máxima';

  @override
  String get heicSmall => 'Menor arquivo';

  @override
  String get heicTrash => 'Mandar os HEIC para a lixeira depois';

  @override
  String get heicWorking => 'Convertendo…';

  @override
  String heicConvert(int n) {
    return 'Converter $n';
  }

  @override
  String heicDone(int n, String text) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n fotos salvas em $text.',
      one: '1 foto salva em $text.',
    );
    return '$_temp0';
  }

  @override
  String heicTrashed(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n HEIC na lixeira.',
      one: '1 HEIC na lixeira.',
    );
    return '$_temp0';
  }

  @override
  String heicFailed(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n não abriram.', one: '1 não abriu.');
    return '$_temp0';
  }

  @override
  String get idTitle => 'Foto 3×4';

  @override
  String get idBack => 'Fundo';

  @override
  String get idBackOriginal => 'Original';

  @override
  String get idSize => 'Tamanho';

  @override
  String get idInches => '2×2 pol.';

  @override
  String idSheet(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Folha 10×15 com $n fotos',
      one: 'Folha 10×15 com 1 foto',
    );
    return '$_temp0';
  }

  @override
  String get idSaveSheet => 'Salvar folha';

  @override
  String get idSaveOne => 'Salvar só a foto';

  @override
  String get idHint => 'Arraste para enquadrar e use dois dedos para ampliar.';

  @override
  String get idNoFace => 'Não achei um rosto. Enquadre com os dedos: a cabeça dentro da linha.';

  @override
  String get idFrame => 'Enquadramento da foto';

  @override
  String idSheetName(String text, String b) {
    return '$text (folha $b)';
  }

  @override
  String idPhotoName(String text, String b) {
    return '$text ($b)';
  }

  @override
  String get facesTitle => 'Esconder rostos';

  @override
  String get facesLooking => 'Procurando rostos…';

  @override
  String facesFound(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n rostos achados', one: '1 rosto achado');
    return '$_temp0';
  }

  @override
  String facesHidden(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n escondidos',
      one: '1 escondido',
      zero: 'nenhum escondido',
    );
    return '$_temp0';
  }

  @override
  String get facesNone => 'Nenhum rosto achado. Cubra com o dedo o que quiser esconder.';

  @override
  String get facesSquares => 'Quadradinhos';

  @override
  String get facesBlur => 'Desfoque';

  @override
  String get facesEmoji => 'Emoji';

  @override
  String get facesMark => 'Cobrir outra parte com o dedo';

  @override
  String get facesMarkDone => 'Pronto';

  @override
  String get facesMarkHint => 'Arraste sobre o que quer cobrir.';

  @override
  String get facesCheck => 'Confira antes de enviar: algum rosto pode passar.';

  @override
  String facesFace(int n) {
    return 'Rosto $n';
  }

  @override
  String get facesArea => 'Parte coberta';

  @override
  String facesName(String text) {
    return '$text (rostos escondidos)';
  }

  @override
  String get qrTool => 'Ler QR Code de foto';

  @override
  String get qrMenu => 'Ler QR Code';

  @override
  String get qrLooking => 'Procurando o código…';

  @override
  String get qrNone =>
      'Nenhum QR Code achado nesta foto. Se ele estiver pequeno ou torto, corte a foto em volta dele e tente de novo.';

  @override
  String get qrCannotOpen => 'Não foi possível abrir esta foto.';

  @override
  String qrMany(int n) {
    return '$n códigos nesta foto. Toque em outro para vê-lo.';
  }

  @override
  String get qrCopied => 'Copiado';

  @override
  String get qrCopyAll => 'Copiar o texto do código';

  @override
  String get qrText => 'Texto';

  @override
  String get qrOpen => 'Abrir';

  @override
  String get qrWifi => 'Rede Wi-Fi';

  @override
  String get qrWifiOpen => 'sem senha';

  @override
  String get qrWifiSecret => 'senha oculta';

  @override
  String get qrCopyName => 'Copiar nome';

  @override
  String get qrCopyPassword => 'Copiar senha';

  @override
  String get qrPasswordCopied => 'Senha copiada';

  @override
  String get qrWifiPaste => 'Escolha a rede na lista e cole a senha, que já foi copiada.';

  @override
  String qrPix(String text) {
    return 'Pix para $text';
  }

  @override
  String get qrPixAnyAmount => 'valor a escolher';

  @override
  String get qrPixCopy => 'Copiar código Pix';

  @override
  String get qrPixCopied => 'Código copiado. Cole em Pix Copia e Cola no app do banco.';

  @override
  String get qrPixNote => 'Confira o nome e o valor no app do banco antes de pagar.';

  @override
  String get qrPixBad => 'Este código parece alterado ou incompleto. Peça outro a quem enviou.';

  @override
  String get qrContact => 'Contato';

  @override
  String get qrCopyPhone => 'Copiar número';

  @override
  String get qrSaveContact => 'Salvar contato';

  @override
  String get qrLinkWarning =>
      'Confira o endereço antes de abrir: ele não usa conexão segura ou tem letras que imitam outras.';

  @override
  String get memoryTitle => 'Neste dia';

  @override
  String memoryYearsAgo(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: 'Há $n anos', one: 'Há 1 ano');
    return '$_temp0';
  }

  @override
  String get memoryShare => 'Compartilhar lembrança';

  @override
  String get memoryAsCollage => 'Fazer uma montagem';

  @override
  String memoryCollageSome(int n) {
    return 'Com $n das fotos';
  }

  @override
  String memoryAsPhotos(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: 'Enviar as $n fotos', one: 'Enviar a foto');
    return '$_temp0';
  }

  @override
  String get memoryNone => 'Nenhuma foto deste dia';

  @override
  String get memoryNoneHint => 'Quando houver fotos desta data em outros anos, elas aparecem aqui.';

  @override
  String get memoryNotice => 'Avisar de manhã';

  @override
  String get memoryNoticeOn => 'Você recebe um aviso por volta das 9h nos dias com lembranças.';

  @override
  String get memoryNoticeOff => 'Aviso desligado';

  @override
  String get memoryNeedsNotice => 'Permita as notificações do Nexa nas configurações do Android.';

  @override
  String get memoryWidget => 'Colocar na tela inicial';

  @override
  String get photoWidgetAdd => 'Widget de fotos';

  @override
  String get photoWidgetHint => 'Neste dia, favoritas ou um álbum, trocando sozinho';

  @override
  String get mapTitle => 'Mapa das fotos';

  @override
  String get mapAskTitle => 'Usar o mapa da internet?';

  @override
  String get mapAskBody =>
      'O desenho do mapa vem do OpenStreetMap. Ele recebe o endereço de internet do aparelho e a região que você está olhando. As fotos não são enviadas.';

  @override
  String get mapAskOk => 'Abrir mapa';

  @override
  String get mapReading => 'Lendo onde as fotos foram tiradas…';

  @override
  String get mapNone => 'Nenhuma foto com lugar';

  @override
  String get mapNoneHint => 'A câmera só grava o lugar quando a localização está ligada nela.';

  @override
  String get mapNoName => 'Lugar sem nome';

  @override
  String get mapSeeAll => 'Ver todas';

  @override
  String get mapCredit => '© OpenStreetMap · GeoNames';

  @override
  String get mapOffline => 'Sem internet: o mapa pode ficar incompleto';

  @override
  String get badTitle => 'Fotos ruins';

  @override
  String get badTool => 'Fotos tremidas';

  @override
  String get badLooking => 'Procurando fotos tremidas e escuras…';

  @override
  String badProgress(String a, String b) {
    return '$a de $b';
  }

  @override
  String get badNone => 'Nenhuma foto ruim';

  @override
  String get badNoneHint => 'As fotos da câmera parecem boas.';

  @override
  String get badShaky => 'Tremidas';

  @override
  String get badDark => 'Escuras';

  @override
  String get badFinger => 'Dedo na lente';

  @override
  String get badHint => 'Toque para marcar. O que apagar vai para a lixeira.';

  @override
  String badDelete(int n, String text) {
    return 'Apagar $n · $text';
  }

  @override
  String get uiOpenRefused => 'O outro app não deixou o Nexa ler este arquivo. Baixe-o e abra por aqui.';

  @override
  String get subFont => 'Letra';

  @override
  String get subFontApp => 'Padrão';

  @override
  String get subFontSerif => 'Com serifa';

  @override
  String get subFontMono => 'Máquina';

  @override
  String get subFontNarrow => 'Estreita';

  @override
  String get subFontHand => 'À mão';

  @override
  String get subBold => 'Negrito';

  @override
  String get subColor => 'Cor';

  @override
  String get subEdge => 'Borda';

  @override
  String get subEdgeNone => 'Sem';

  @override
  String get subEdgeShadow => 'Sombra';

  @override
  String get subEdgeThin => 'Fina';

  @override
  String get subEdgeMedium => 'Média';

  @override
  String get subEdgeThick => 'Grossa';

  @override
  String get subEdgeColor => 'Cor da borda';

  @override
  String get subBack => 'Fundo';

  @override
  String get subBackNone => 'Sem';

  @override
  String get subBackLight => 'Leve';

  @override
  String get subBackDark => 'Escuro';

  @override
  String get subBackFull => 'Preto';

  @override
  String get subHeight => 'Altura na tela';

  @override
  String netCastWithSubtitle(String name) {
    return 'Com a legenda $name';
  }

  @override
  String get netCastSubtitleHint =>
      'Se a TV não mostrar, ligue a legenda no controle dela. Alguns modelos não aceitam legenda enviada pelo celular.';

  @override
  String netCastNotice(String name) {
    return 'Transmitindo para $name';
  }

  @override
  String get netCastSilent => 'A TV não está respondendo. Tentando de novo…';

  @override
  String get netCastTimeout => 'A TV demorou demais para responder. Veja se ela está ligada e na mesma rede Wi-Fi.';

  @override
  String get netCastReconnecting => 'A conexão com a TV caiu. Reconectando…';

  @override
  String get netCastReconnectFailed => 'Não foi possível voltar à TV. Veja se ela continua ligada e na mesma rede.';

  @override
  String get orgTitle => 'Organizar Downloads';

  @override
  String get orgDocuments => 'Documentos';

  @override
  String get orgImages => 'Imagens';

  @override
  String get orgInstallers => 'Instaladores';

  @override
  String get orgVideos => 'Vídeos';

  @override
  String get orgMusic => 'Músicas';

  @override
  String get orgArchives => 'Compactados';

  @override
  String get orgOthers => 'Outros';

  @override
  String orgLoose(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n arquivos soltos', one: '1 arquivo solto');
    return '$_temp0';
  }

  @override
  String get orgByType => 'Por tipo';

  @override
  String get orgByMonth => 'Por mês';

  @override
  String get orgByBoth => 'Os dois';

  @override
  String orgStay(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n ficam onde estão', one: '1 fica onde está');
    return '$_temp0';
  }

  @override
  String get orgHint => 'Cada grupo vai para uma pasta dentro de Downloads.';

  @override
  String get orgHintBoth => 'Cada grupo vai para uma pasta dentro de Downloads, separada por mês.';

  @override
  String get orgTapHint => 'Toque em um grupo para ver os arquivos.';

  @override
  String get orgPick => 'Escolha o que organizar';

  @override
  String orgRun(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Organizar $n arquivos',
      one: 'Organizar 1 arquivo',
    );
    return '$_temp0';
  }

  @override
  String orgDone(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n arquivos organizados.',
      one: '1 arquivo organizado.',
    );
    return '$_temp0';
  }

  @override
  String orgFailed(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n não puderam ser movidos.',
      one: '1 não pôde ser movido.',
    );
    return '$_temp0';
  }

  @override
  String orgUndone(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n arquivos voltaram para o lugar.',
      one: '1 arquivo voltou para o lugar.',
    );
    return '$_temp0';
  }

  @override
  String orgGone(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n já não estavam lá.',
      one: '1 já não estava lá.',
    );
    return '$_temp0';
  }

  @override
  String get orgUndoLast => 'Desfazer a última organização';

  @override
  String get orgNothing => 'Nada para organizar';

  @override
  String get orgNothingHint => 'Não há arquivos soltos na pasta de downloads.';

  @override
  String get orgCannotRead => 'Não foi possível ler a pasta de downloads';

  @override
  String get printsTitle => 'Prints antigos';

  @override
  String get prints30 => 'Mais de 30 dias';

  @override
  String get prints6m => '6 meses';

  @override
  String get prints1y => '1 ano';

  @override
  String printsCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n prints', one: '1 print');
    return '$_temp0';
  }

  @override
  String get printsNone => 'Nenhum print antigo';

  @override
  String get printsNoneHint => 'Os prints com favorito ou etiqueta não aparecem aqui.';

  @override
  String get appsAll => 'Todos';

  @override
  String get appsUnused => 'Sem uso';

  @override
  String get appsLargest => 'Maiores';

  @override
  String appsUnusedCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n apps parados há mais de 3 meses',
      one: '1 app parado há mais de 3 meses',
    );
    return '$_temp0';
  }

  @override
  String get appsUnusedNone => 'Nenhum app esquecido';

  @override
  String get appsUnusedNoneHint => 'Você abriu todos os seus apps nos últimos 3 meses.';

  @override
  String appsOpenedMonths(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: 'Aberto há $n meses', one: 'Aberto há 1 mês');
    return '$_temp0';
  }

  @override
  String get appsOpenedYear => 'Aberto há mais de 1 ano';

  @override
  String get appsNeverOpened => 'Nunca aberto';

  @override
  String get appsNoRecord => 'Sem registro de uso';

  @override
  String get appsUsageTitle => 'Permita ver o uso dos apps';

  @override
  String get appsUsageBody =>
      'Para saber quais apps você não abre há meses, o Android pede a permissão \"Acesso ao uso\". O Nexa só olha a data em que cada app foi aberto, e nada sai do aparelho.';

  @override
  String get appsUsageGrant => 'Abrir a permissão';

  @override
  String get appsSaveApk => 'Salvar APK';

  @override
  String appsUninstallN(int n) {
    return 'Desinstalar $n';
  }

  @override
  String get spaceNotice => 'Avisar quando o espaço acabar';

  @override
  String get spaceNoticeHint => 'Uma notificação ao chegar em 90%, no máximo uma por semana';

  @override
  String vaultTries(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n tentativas com a senha errada',
      one: '1 tentativa com a senha errada',
    );
    return '$_temp0';
  }

  @override
  String vaultTriesAt(String day, String time) {
    return '$day, às $time.';
  }

  @override
  String vaultTriesBetween(String day, String from, String to) {
    return '$day, entre $from e $to.';
  }

  @override
  String vaultTriesDays(String from, String to) {
    return 'De $from a $to.';
  }

  @override
  String get vaultTriesAll => 'Ver todas';

  @override
  String get vaultTriesOk => 'Entendi';

  @override
  String get vaultTriesTitle => 'Senha errada no cofre';

  @override
  String get vaultTriesNote => 'O Nexa sabe quando erraram, mas não quem foi.';

  @override
  String get dayToday => 'Hoje';

  @override
  String get dayYesterday => 'Ontem';

  @override
  String get appsUnusedTool => 'Apps sem uso';

  @override
  String get whenTitle => 'Quando';

  @override
  String get whenWeek => 'Esta semana';

  @override
  String get whenLastMonth => 'Mês passado';

  @override
  String get whenPick => 'Escolha um dia no calendário';

  @override
  String whenRange(String from, String to) {
    return '$from a $to';
  }

  @override
  String whenSearchRange(String from, String to) {
    return 'Buscar de $from a $to';
  }

  @override
  String whenSearchDay(String day) {
    return 'Buscar em $day';
  }

  @override
  String get printTitle => 'Imprimir';

  @override
  String get printTool => 'Imprimir fotos';

  @override
  String get printPick => 'Escolha as fotos';

  @override
  String printTooMany(int n) {
    return 'Só as primeiras $n fotos foram abertas.';
  }

  @override
  String get printPerSheet => 'Fotos por folha';

  @override
  String get printPaper => 'Papel';

  @override
  String get printLetter => 'Carta';

  @override
  String get printFill => 'Preencher o espaço';

  @override
  String get printFillHint => 'Corta um pouco as bordas da foto';

  @override
  String printCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n fotos', one: '1 foto');
    return '$_temp0';
  }

  @override
  String printSheets(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: 'em $n folhas.', one: 'em 1 folha.');
    return '$_temp0';
  }

  @override
  String get printNext => 'A impressora é escolhida na próxima tela, do Android.';

  @override
  String printSheetOf(int n, int total) {
    return 'Folha $n de $total';
  }

  @override
  String get printGo => 'Continuar';

  @override
  String get printPreparing => 'Preparando a impressão…';

  @override
  String get printJob => 'Fotos';

  @override
  String get printCannotOpen => 'Não foi possível abrir as fotos';

  @override
  String get printTextTooBig => 'Este texto é grande demais para imprimir.';

  @override
  String get printEmpty => 'Não há nada para imprimir.';

  @override
  String get printLocked => 'Este PDF tem senha e não pode ser impresso por aqui.';

  @override
  String printFailed(String reason) {
    return 'Não foi possível imprimir. $reason';
  }

  @override
  String get simpleTitle => 'Modo simples';

  @override
  String get simpleHint => 'Letras e botões grandes, só com o essencial';

  @override
  String get simpleLeave => 'Voltar ao modo normal';

  @override
  String get simpleLeaveHint => 'Com todas as ferramentas';

  @override
  String get simpleWhatsApp => 'Fotos e vídeos recebidos';

  @override
  String get simpleClean => 'Limpar';

  @override
  String get simpleCleanHint => 'Ver o que ocupa espaço';

  @override
  String simpleCanFree(String size) {
    return 'Liberar $size';
  }

  @override
  String simplePhotos(int n, String text) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$text fotos', one: '$text foto');
    return '$_temp0';
  }

  @override
  String simpleVideos(int n, String text) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$text vídeos', one: '$text vídeo');
    return '$_temp0';
  }

  @override
  String simpleFiles(int n, String text) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$text arquivos', one: '$text arquivo');
    return '$_temp0';
  }

  @override
  String get introSkip => 'Pular';

  @override
  String get introNext => 'Continuar';

  @override
  String get introStart => 'Começar';

  @override
  String get introFilesTitle => 'Seus arquivos num lugar só';

  @override
  String get introFilesText =>
      'Fotos, vídeos, documentos e músicas separados por tipo. A lupa acha qualquer um pelo nome, pelo tipo ou pela data.';

  @override
  String get introStatusTitle => 'Salve status antes que sumam';

  @override
  String get introStatusText => 'Veja o status no WhatsApp e volte aqui: ele estará na tela, pronto para guardar.';

  @override
  String get introSendTitle => 'Passe arquivos para o celular';

  @override
  String get introSendText => 'Com os dois na mesma rede, sem cabo e sem depender da internet.';

  @override
  String get introCleanTitle => 'Libere espaço sem medo';

  @override
  String get introCleanText => 'Veja o que ocupa mais espaço. Nada é apagado sem você conferir.';

  @override
  String get tipsTitle => 'Dicas';

  @override
  String get tipsHint => 'Uma dica curta de vez em quando, no lugar em que ela serve';

  @override
  String get tipNoMore => 'Não mostrar dicas';

  @override
  String get tipTools => 'Toque em \"Todas\" para ver as outras ferramentas e escolher quais ficam aqui.';

  @override
  String get tipSelect => 'Segure um arquivo e deslize o dedo para marcar vários de uma vez.';

  @override
  String get tipPhotos => 'Junte ou afaste dois dedos na tela para mudar o tamanho das fotos.';

  @override
  String get tipDates => 'Lembra só de quando foi? Toque em \"Quando\" e escolha os dias, sem digitar nada.';

  @override
  String get recTitle => 'Gravador';

  @override
  String get recTool => 'Gravador de voz';

  @override
  String get recName => 'Gravação';

  @override
  String get recReady => 'Toque no microfone para gravar';

  @override
  String get recOn => 'Gravando';

  @override
  String get recPaused => 'Em pausa';

  @override
  String get recSaving => 'Salvando…';

  @override
  String get recSaved => 'Gravação salva.';

  @override
  String get recStart => 'Gravar';

  @override
  String get recStop => 'Terminar e salvar';

  @override
  String get recPause => 'Pausar';

  @override
  String get recResume => 'Continuar gravando';

  @override
  String get recListen => 'Ouvir';

  @override
  String get recMarkNow => 'Marcar este momento';

  @override
  String recMark(int n) {
    return 'Marca $n';
  }

  @override
  String get recMarkName => 'Nome da marca';

  @override
  String recMarks(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n marcas', one: '1 marca');
    return '$_temp0';
  }

  @override
  String get recList => 'Gravações';

  @override
  String get recNone => 'Nenhuma gravação ainda';

  @override
  String recNoneHint(String path) {
    return 'O que você gravar fica em $path.';
  }

  @override
  String get recCannotList => 'Não foi possível abrir as gravações';

  @override
  String get recToText => 'Transformar em texto';

  @override
  String get recNeedMic => 'Para gravar, permita o uso do microfone.';

  @override
  String get recFailed => 'Não foi possível gravar. Outro app pode estar usando o microfone.';

  @override
  String recRecovered(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n gravações interrompidas foram recuperadas.',
      one: 'Uma gravação interrompida foi recuperada.',
    );
    return '$_temp0';
  }

  @override
  String netCloudHint(String name) {
    return 'Ao salvar, abre no navegador a entrada na sua conta $name.';
  }

  @override
  String netCloudLoginFailed(String name, String error) {
    return 'Não foi possível entrar no $name: $error';
  }

  @override
  String netCloudFailed(String name, String error) {
    return 'Falha ao acessar o $name: $error';
  }

  @override
  String networkCloudNoKey(String name) {
    return 'Esta versão do Nexa não tem a chave do $name';
  }

  @override
  String networkCloudPortBusy(String name) {
    return 'Outro app está usando o endereço de que o login do $name precisa. Feche-o e tente de novo';
  }

  @override
  String networkCloudLoginIncomplete(String name) {
    return 'A entrada no $name não foi concluída';
  }

  @override
  String networkCloudNoAuthorization(String name) {
    return 'O $name não devolveu a autorização';
  }

  @override
  String networkCloudLoginCanceled(String name) {
    return 'A entrada no $name foi cancelada';
  }

  @override
  String networkCloudSignInAgain(String name) {
    return 'Entre de novo na conta $name';
  }

  @override
  String networkCloudSigningIn(String name) {
    return 'Entrando no $name';
  }

  @override
  String get networkCloudUseBrowser => 'Termine no navegador e volte ao Nexa';

  @override
  String get trashMoving => 'Movendo para a lixeira…';

  @override
  String get trashRestoring => 'Restaurando…';

  @override
  String get trashEmptying => 'Esvaziando a lixeira…';

  @override
  String get cleanRunning => 'Limpando…';

  @override
  String trashItemsBack(int n, String text) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$text itens de volta',
      one: '$text item de volta',
    );
    return '$_temp0';
  }

  @override
  String get trashMerged => 'Restaurado. O conteúdo voltou para a pasta que já existia, sem trocar nada.';

  @override
  String trashPartly(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n itens não puderam voltar e continuam na Lixeira',
      one: '1 item não pôde voltar e continua na Lixeira',
    );
    return '$_temp0';
  }

  @override
  String browserUndoFailedWhy(int n, String reason) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n itens não foram restaurados: $reason',
      one: '1 item não foi restaurado: $reason',
    );
    return '$_temp0';
  }

  @override
  String get trashRestoreStopped => 'Restauração interrompida. O que falta continua na Lixeira.';

  @override
  String get trashEmptyStopped => 'Parado. O que falta continua na Lixeira.';

  @override
  String get trashFreeing => 'Liberando espaço';

  @override
  String get trashFreeingHint => 'Apagando o que saiu da lixeira';

  @override
  String get trashMeasuring => 'calculando';

  @override
  String get workStopping => 'Parando…';

  @override
  String get workShrink => 'Encolher';

  @override
  String get workShow => 'Mostrar o andamento';

  @override
  String get deleteAlready => 'Já está sendo excluído.';

  @override
  String deleteItemsGone(int n, String text) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$text arquivos apagados',
      one: '$text arquivo apagado',
    );
    return '$_temp0';
  }

  @override
  String apkInstalledTitle(String app) {
    return '$app foi instalado';
  }

  @override
  String apkInstalledBody(String size) {
    return 'O APK continua no aparelho e ocupa $size. Quer apagar?';
  }

  @override
  String get apkToTrash => 'Mover para a lixeira';

  @override
  String get apkDelete => 'Apagar';

  @override
  String get apkKeep => 'Manter';
}
