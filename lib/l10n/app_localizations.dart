import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('pt'), Locale('en')];

  /// No description provided for @appTitle.
  ///
  /// In pt, this message translates to:
  /// **'Nexa Files'**
  String get appTitle;

  /// No description provided for @ok.
  ///
  /// In pt, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @cancel.
  ///
  /// In pt, this message translates to:
  /// **'Cancelar'**
  String get cancel;

  /// No description provided for @close.
  ///
  /// In pt, this message translates to:
  /// **'Fechar'**
  String get close;

  /// No description provided for @save.
  ///
  /// In pt, this message translates to:
  /// **'Salvar'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In pt, this message translates to:
  /// **'Excluir'**
  String get delete;

  /// No description provided for @remove.
  ///
  /// In pt, this message translates to:
  /// **'Remover'**
  String get remove;

  /// No description provided for @rename.
  ///
  /// In pt, this message translates to:
  /// **'Renomear'**
  String get rename;

  /// No description provided for @replace.
  ///
  /// In pt, this message translates to:
  /// **'Substituir'**
  String get replace;

  /// No description provided for @details.
  ///
  /// In pt, this message translates to:
  /// **'Propriedades'**
  String get details;

  /// No description provided for @clear.
  ///
  /// In pt, this message translates to:
  /// **'Limpar'**
  String get clear;

  /// No description provided for @share.
  ///
  /// In pt, this message translates to:
  /// **'Compartilhar'**
  String get share;

  /// No description provided for @open.
  ///
  /// In pt, this message translates to:
  /// **'Abrir'**
  String get open;

  /// No description provided for @openFolder.
  ///
  /// In pt, this message translates to:
  /// **'Abrir a pasta'**
  String get openFolder;

  /// No description provided for @refresh.
  ///
  /// In pt, this message translates to:
  /// **'Atualizar'**
  String get refresh;

  /// No description provided for @settings.
  ///
  /// In pt, this message translates to:
  /// **'Configurações'**
  String get settings;

  /// No description provided for @copy.
  ///
  /// In pt, this message translates to:
  /// **'Copiar'**
  String get copy;

  /// No description provided for @copyTo.
  ///
  /// In pt, this message translates to:
  /// **'Copiar para…'**
  String get copyTo;

  /// No description provided for @moveTo.
  ///
  /// In pt, this message translates to:
  /// **'Mover para…'**
  String get moveTo;

  /// No description provided for @compress.
  ///
  /// In pt, this message translates to:
  /// **'Compactar'**
  String get compress;

  /// No description provided for @retry.
  ///
  /// In pt, this message translates to:
  /// **'Tentar de novo'**
  String get retry;

  /// No description provided for @back.
  ///
  /// In pt, this message translates to:
  /// **'Voltar'**
  String get back;

  /// No description provided for @size.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho'**
  String get size;

  /// No description provided for @name.
  ///
  /// In pt, this message translates to:
  /// **'Nome'**
  String get name;

  /// No description provided for @no.
  ///
  /// In pt, this message translates to:
  /// **'Não'**
  String get no;

  /// No description provided for @done.
  ///
  /// In pt, this message translates to:
  /// **'Concluído'**
  String get done;

  /// No description provided for @error.
  ///
  /// In pt, this message translates to:
  /// **'Erro'**
  String get error;

  /// No description provided for @today.
  ///
  /// In pt, this message translates to:
  /// **'Hoje {time}'**
  String today(String time);

  /// No description provided for @yesterday.
  ///
  /// In pt, this message translates to:
  /// **'Ontem'**
  String get yesterday;

  /// No description provided for @nFiles.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} arquivos} =1{{count} arquivo} other{{count} arquivos}}'**
  String nFiles(int count);

  /// No description provided for @nItems.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} itens} =1{{count} item} other{{count} itens}}'**
  String nItems(int count);

  /// No description provided for @nFolders.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} pastas} =1{{count} pasta} other{{count} pastas}}'**
  String nFolders(int count);

  /// No description provided for @nSubfolders.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} subpastas} =1{{count} subpasta} other{{count} subpastas}}'**
  String nSubfolders(int count);

  /// No description provided for @nSelected.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} selecionados} =1{{count} selecionado} other{{count} selecionados}}'**
  String nSelected(int count);

  /// No description provided for @nApps.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} apps} =1{{count} app} other{{count} apps}}'**
  String nApps(int count);

  /// No description provided for @nImages.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} imagens} =1{{count} imagem} other{{count} imagens}}'**
  String nImages(int count);

  /// No description provided for @nVideos.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} vídeos} =1{{count} vídeo} other{{count} vídeos}}'**
  String nVideos(int count);

  /// No description provided for @nTracks.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} faixas} =1{{count} faixa} other{{count} faixas}}'**
  String nTracks(int count);

  /// No description provided for @nDays.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} dias} =1{{count} dia} other{{count} dias}}'**
  String nDays(int count);

  /// No description provided for @nGroups.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} grupos} =1{{count} grupo} other{{count} grupos}}'**
  String nGroups(int count);

  /// No description provided for @settingsLanguage.
  ///
  /// In pt, this message translates to:
  /// **'Idioma'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageAuto.
  ///
  /// In pt, this message translates to:
  /// **'Automático'**
  String get settingsLanguageAuto;

  /// No description provided for @settingsLanguageAutoHint.
  ///
  /// In pt, this message translates to:
  /// **'Segue o idioma do sistema'**
  String get settingsLanguageAutoHint;

  /// No description provided for @analysisAlbumsImages.
  ///
  /// In pt, this message translates to:
  /// **'Álbuns de imagens'**
  String get analysisAlbumsImages;

  /// No description provided for @analysisAlbumsVideos.
  ///
  /// In pt, this message translates to:
  /// **'Álbuns de vídeos'**
  String get analysisAlbumsVideos;

  /// No description provided for @analysisAlbumsFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao montar os álbuns'**
  String get analysisAlbumsFailed;

  /// No description provided for @analysisAlbumsEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum álbum encontrado'**
  String get analysisAlbumsEmpty;

  /// No description provided for @analysisTitle.
  ///
  /// In pt, this message translates to:
  /// **'Análise'**
  String get analysisTitle;

  /// No description provided for @analysisFreeableHeader.
  ///
  /// In pt, this message translates to:
  /// **'O que dá para liberar'**
  String get analysisFreeableHeader;

  /// No description provided for @analysisAppStorageHeader.
  ///
  /// In pt, this message translates to:
  /// **'Espaço por app'**
  String get analysisAppStorageHeader;

  /// No description provided for @analysisHistoryHeader.
  ///
  /// In pt, this message translates to:
  /// **'Histórico'**
  String get analysisHistoryHeader;

  /// No description provided for @analysisToolsHeader.
  ///
  /// In pt, this message translates to:
  /// **'Ferramentas'**
  String get analysisToolsHeader;

  /// No description provided for @analysisToolCleaner.
  ///
  /// In pt, this message translates to:
  /// **'Limpeza'**
  String get analysisToolCleaner;

  /// No description provided for @analysisToolCleanerHint.
  ///
  /// In pt, this message translates to:
  /// **'Lixo e temporários'**
  String get analysisToolCleanerHint;

  /// No description provided for @analysisToolDuplicates.
  ///
  /// In pt, this message translates to:
  /// **'Duplicados'**
  String get analysisToolDuplicates;

  /// No description provided for @analysisToolDuplicatesHint.
  ///
  /// In pt, this message translates to:
  /// **'Cópias idênticas'**
  String get analysisToolDuplicatesHint;

  /// No description provided for @analysisToolSimilar.
  ///
  /// In pt, this message translates to:
  /// **'Imagens semelhantes'**
  String get analysisToolSimilar;

  /// No description provided for @analysisToolSimilarHint.
  ///
  /// In pt, this message translates to:
  /// **'Fotos quase iguais'**
  String get analysisToolSimilarHint;

  /// No description provided for @analysisToolLarge.
  ///
  /// In pt, this message translates to:
  /// **'Arquivos grandes'**
  String get analysisToolLarge;

  /// No description provided for @analysisToolLargeHint.
  ///
  /// In pt, this message translates to:
  /// **'Acima de 100 MB'**
  String get analysisToolLargeHint;

  /// No description provided for @analysisToolTrash.
  ///
  /// In pt, this message translates to:
  /// **'Lixeira'**
  String get analysisToolTrash;

  /// No description provided for @analysisToolTrashHint.
  ///
  /// In pt, this message translates to:
  /// **'Restaurar ou esvaziar'**
  String get analysisToolTrashHint;

  /// No description provided for @analysisAppStorageSee.
  ///
  /// In pt, this message translates to:
  /// **'Ver espaço por app'**
  String get analysisAppStorageSee;

  /// No description provided for @analysisLoading.
  ///
  /// In pt, this message translates to:
  /// **'Carregando…'**
  String get analysisLoading;

  /// No description provided for @analysisAppStorageInvite.
  ///
  /// In pt, this message translates to:
  /// **'Quanto cada app ocupa com app, dados e cache'**
  String get analysisAppStorageInvite;

  /// No description provided for @analysisAppsUse.
  ///
  /// In pt, this message translates to:
  /// **'Apps ocupam {size}'**
  String analysisAppsUse(String size);

  /// No description provided for @analysisTheLargest.
  ///
  /// In pt, this message translates to:
  /// **'Os maiores'**
  String get analysisTheLargest;

  /// No description provided for @analysisAnalyzedNow.
  ///
  /// In pt, this message translates to:
  /// **'analisado agora'**
  String get analysisAnalyzedNow;

  /// No description provided for @analysisAnalyzedMinutes.
  ///
  /// In pt, this message translates to:
  /// **'analisado há {minutes} min'**
  String analysisAnalyzedMinutes(int minutes);

  /// No description provided for @analysisAnalyzedHours.
  ///
  /// In pt, this message translates to:
  /// **'analisado há {hours} h'**
  String analysisAnalyzedHours(int hours);

  /// No description provided for @analysisAnalyzedDays.
  ///
  /// In pt, this message translates to:
  /// **'{days, plural, =0{analisado há {days} dias} =1{analisado há {days} dia} other{analisado há {days} dias}}'**
  String analysisAnalyzedDays(int days);

  /// No description provided for @analysisScanFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha na análise: {error}'**
  String analysisScanFailed(String error);

  /// No description provided for @analysisRefreshIncrementalHint.
  ///
  /// In pt, this message translates to:
  /// **'Só as pastas que mudaram'**
  String get analysisRefreshIncrementalHint;

  /// No description provided for @analysisRescanAll.
  ///
  /// In pt, this message translates to:
  /// **'Analisar tudo de novo'**
  String get analysisRescanAll;

  /// No description provided for @analysisRescanAllHint.
  ///
  /// In pt, this message translates to:
  /// **'Varredura completa'**
  String get analysisRescanAllHint;

  /// No description provided for @analysisPartApp.
  ///
  /// In pt, this message translates to:
  /// **'App'**
  String get analysisPartApp;

  /// No description provided for @analysisPartData.
  ///
  /// In pt, this message translates to:
  /// **'Dados'**
  String get analysisPartData;

  /// No description provided for @analysisPartCache.
  ///
  /// In pt, this message translates to:
  /// **'Cache'**
  String get analysisPartCache;

  /// No description provided for @analysisPartTotal.
  ///
  /// In pt, this message translates to:
  /// **'Total'**
  String get analysisPartTotal;

  /// No description provided for @analysisOpenSettingsFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir as configurações: {error}'**
  String analysisOpenSettingsFailed(String error);

  /// No description provided for @analysisUnavailableDevice.
  ///
  /// In pt, this message translates to:
  /// **'Indisponível neste aparelho'**
  String get analysisUnavailableDevice;

  /// No description provided for @analysisAppStorageNeedsAndroid8.
  ///
  /// In pt, this message translates to:
  /// **'O espaço por app precisa do Android 8 ou mais novo.'**
  String get analysisAppStorageNeedsAndroid8;

  /// No description provided for @analysisAppStorageReadFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível ler o espaço dos apps'**
  String get analysisAppStorageReadFailed;

  /// No description provided for @analysisShowSystemApps.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar apps do sistema'**
  String get analysisShowSystemApps;

  /// No description provided for @analysisNoAppsToShow.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum app para mostrar'**
  String get analysisNoAppsToShow;

  /// No description provided for @analysisExternalCache.
  ///
  /// In pt, this message translates to:
  /// **'Cache externo'**
  String get analysisExternalCache;

  /// No description provided for @analysisOpenAppInfo.
  ///
  /// In pt, this message translates to:
  /// **'Abrir informações do app'**
  String get analysisOpenAppInfo;

  /// No description provided for @analysisOpenFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir: {error}'**
  String analysisOpenFailed(String error);

  /// No description provided for @analysisClearCacheHint.
  ///
  /// In pt, this message translates to:
  /// **'Limpar cache: abra as informações do app'**
  String get analysisClearCacheHint;

  /// No description provided for @analysisClearCacheExplain.
  ///
  /// In pt, this message translates to:
  /// **'O Android não deixa outros apps limparem o cache de um app.'**
  String get analysisClearCacheExplain;

  /// No description provided for @analysisUsageAccessExplain.
  ///
  /// In pt, this message translates to:
  /// **'O Android só mostra o espaço de cada app com a permissão Acesso ao uso. O Nexa usa só os tamanhos; nada sai do aparelho.'**
  String get analysisUsageAccessExplain;

  /// No description provided for @analysisGrantAccess.
  ///
  /// In pt, this message translates to:
  /// **'Liberar acesso'**
  String get analysisGrantAccess;

  /// No description provided for @analysisNAppsUse.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} apps ocupam} =1{{count} app ocupa} other{{count} apps ocupam}}'**
  String analysisNAppsUse(int count);

  /// No description provided for @analysisAppParts.
  ///
  /// In pt, this message translates to:
  /// **'App {app} · Dados {data} · Cache {cache}'**
  String analysisAppParts(String app, String data, String cache);

  /// No description provided for @analysisCleanConfirmTitle.
  ///
  /// In pt, this message translates to:
  /// **'Limpar {size}?'**
  String analysisCleanConfirmTitle(String size);

  /// No description provided for @analysisCleanConfirmMessage.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} arquivos serão apagados permanentemente.} =1{{count} arquivo será apagado permanentemente.} other{{count} arquivos serão apagados permanentemente.}}'**
  String analysisCleanConfirmMessage(int count);

  /// No description provided for @analysisFreed.
  ///
  /// In pt, this message translates to:
  /// **'{size} liberados'**
  String analysisFreed(String size);

  /// No description provided for @analysisInUseSkipped.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} em uso foram ignorados} =1{{count} em uso foi ignorado} other{{count} em uso foram ignorados}}'**
  String analysisInUseSkipped(int count);

  /// No description provided for @analysisCleanButton.
  ///
  /// In pt, this message translates to:
  /// **'Limpar {size}'**
  String analysisCleanButton(String size);

  /// No description provided for @analysisSearchingJunk.
  ///
  /// In pt, this message translates to:
  /// **'Procurando lixo…'**
  String get analysisSearchingJunk;

  /// No description provided for @analysisNFilesChecked.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} arquivos verificados} =1{{count} arquivo verificado} other{{count} arquivos verificados}}'**
  String analysisNFilesChecked(int count);

  /// No description provided for @analysisAllClean.
  ///
  /// In pt, this message translates to:
  /// **'Tudo limpo!'**
  String get analysisAllClean;

  /// No description provided for @analysisNoJunk.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum lixo encontrado.'**
  String get analysisNoJunk;

  /// No description provided for @analysisSelectRangeHint.
  ///
  /// In pt, this message translates to:
  /// **'Selecione o primeiro e o último item do intervalo'**
  String get analysisSelectRangeHint;

  /// No description provided for @analysisAllFiles.
  ///
  /// In pt, this message translates to:
  /// **'Todos os arquivos'**
  String get analysisAllFiles;

  /// No description provided for @analysisSelectRange.
  ///
  /// In pt, this message translates to:
  /// **'Selecionar intervalo'**
  String get analysisSelectRange;

  /// No description provided for @analysisSelectAll.
  ///
  /// In pt, this message translates to:
  /// **'Selecionar tudo'**
  String get analysisSelectAll;

  /// No description provided for @analysisCouldNotAnalyze.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível analisar'**
  String get analysisCouldNotAnalyze;

  /// No description provided for @analysisMeasuringFolders.
  ///
  /// In pt, this message translates to:
  /// **'Medindo pastas…'**
  String get analysisMeasuringFolders;

  /// No description provided for @analysisEmptyFolder.
  ///
  /// In pt, this message translates to:
  /// **'Pasta vazia'**
  String get analysisEmptyFolder;

  /// No description provided for @analysisPercentOfTotal.
  ///
  /// In pt, this message translates to:
  /// **'% do total'**
  String get analysisPercentOfTotal;

  /// No description provided for @analysisFilesFoldersColumn.
  ///
  /// In pt, this message translates to:
  /// **'Arq./pastas'**
  String get analysisFilesFoldersColumn;

  /// No description provided for @analysisMoveTo.
  ///
  /// In pt, this message translates to:
  /// **'Mover para'**
  String get analysisMoveTo;

  /// No description provided for @analysisMore.
  ///
  /// In pt, this message translates to:
  /// **'Mais'**
  String get analysisMore;

  /// No description provided for @analysisUsed.
  ///
  /// In pt, this message translates to:
  /// **'Usado'**
  String get analysisUsed;

  /// No description provided for @analysisFree.
  ///
  /// In pt, this message translates to:
  /// **'Livre'**
  String get analysisFree;

  /// No description provided for @analysisHistoryStartsToday.
  ///
  /// In pt, this message translates to:
  /// **'O histórico começa hoje. Volte em alguns dias para ver como o uso muda.'**
  String get analysisHistoryStartsToday;

  /// No description provided for @analysisGrewLast30.
  ///
  /// In pt, this message translates to:
  /// **'Cresceu {size} nos últimos 30 dias'**
  String analysisGrewLast30(String size);

  /// No description provided for @analysisShrankLast30.
  ///
  /// In pt, this message translates to:
  /// **'Diminuiu {size} nos últimos 30 dias'**
  String analysisShrankLast30(String size);

  /// No description provided for @analysisGrowthTopFolder.
  ///
  /// In pt, this message translates to:
  /// **'{summary}; o que mais cresceu: {folder} ({delta}).'**
  String analysisGrowthTopFolder(String summary, String folder, String delta);

  /// No description provided for @analysisOneYear.
  ///
  /// In pt, this message translates to:
  /// **'1 ano'**
  String get analysisOneYear;

  /// No description provided for @analysisDayUsed.
  ///
  /// In pt, this message translates to:
  /// **'{day}: {size} usados'**
  String analysisDayUsed(String day, String size);

  /// No description provided for @analysisNoRecordsPeriod.
  ///
  /// In pt, this message translates to:
  /// **'Sem registros neste período'**
  String get analysisNoRecordsPeriod;

  /// No description provided for @analysisUsedSpaceHint.
  ///
  /// In pt, this message translates to:
  /// **'Espaço usado · toque e segure para ver um dia'**
  String get analysisUsedSpaceHint;

  /// No description provided for @analysisHistoryChartLabel.
  ///
  /// In pt, this message translates to:
  /// **'Gráfico do espaço usado: de {fromSize} em {fromDay} para {toSize} em {toDay}'**
  String analysisHistoryChartLabel(String fromSize, String fromDay, String toSize, String toDay);

  /// No description provided for @analysisSeeAll.
  ///
  /// In pt, this message translates to:
  /// **'Ver tudo'**
  String get analysisSeeAll;

  /// No description provided for @analysisAllFilesWhy.
  ///
  /// In pt, this message translates to:
  /// **'Pastas e arquivos pelo espaço que ocupam. Entre nas pastas para ver o que pesa.'**
  String get analysisAllFilesWhy;

  /// No description provided for @analysisShareOfStorage.
  ///
  /// In pt, this message translates to:
  /// **'{share} do armazenamento'**
  String analysisShareOfStorage(String share);

  /// No description provided for @analysisRecentlyCreated.
  ///
  /// In pt, this message translates to:
  /// **'Criados recentemente'**
  String get analysisRecentlyCreated;

  /// No description provided for @analysisRecentWhy.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} arquivos novos ou alterados nos últimos {days} dias.} =1{{count} arquivo novo ou alterado nos últimos {days} dias.} other{{count} arquivos novos ou alterados nos últimos {days} dias.}}'**
  String analysisRecentWhy(int count, int days);

  /// No description provided for @analysisAppFolders.
  ///
  /// In pt, this message translates to:
  /// **'Pastas de apps'**
  String get analysisAppFolders;

  /// No description provided for @analysisAppFoldersWhy.
  ///
  /// In pt, this message translates to:
  /// **'Pastas criadas pelos seus apps. Confira e apague o que não usa mais.'**
  String get analysisAppFoldersWhy;

  /// No description provided for @analysisRecJunk.
  ///
  /// In pt, this message translates to:
  /// **'Lixo e cache'**
  String get analysisRecJunk;

  /// No description provided for @analysisRecJunkWhy.
  ///
  /// In pt, this message translates to:
  /// **'Miniaturas, temporários, logs e restos de apps desinstalados.'**
  String get analysisRecJunkWhy;

  /// No description provided for @analysisRecDuplicatesEstimateWhy.
  ///
  /// In pt, this message translates to:
  /// **'Arquivos com o mesmo tamanho. Toque para conferir o conteúdo.'**
  String get analysisRecDuplicatesEstimateWhy;

  /// No description provided for @analysisRecDuplicatesWhy.
  ///
  /// In pt, this message translates to:
  /// **'Cópias idênticas; a mais antiga de cada grupo é mantida.'**
  String get analysisRecDuplicatesWhy;

  /// No description provided for @analysisCheck.
  ///
  /// In pt, this message translates to:
  /// **'Conferir'**
  String get analysisCheck;

  /// No description provided for @analysisRecLargeWhy.
  ///
  /// In pt, this message translates to:
  /// **'Arquivos com {size} ou mais.'**
  String analysisRecLargeWhy(String size);

  /// No description provided for @analysisRecVideos.
  ///
  /// In pt, this message translates to:
  /// **'Vídeos grandes'**
  String get analysisRecVideos;

  /// No description provided for @analysisRecVideosWhy.
  ///
  /// In pt, this message translates to:
  /// **'Vídeos com {size} ou mais.'**
  String analysisRecVideosWhy(String size);

  /// No description provided for @analysisRecOldDownloads.
  ///
  /// In pt, this message translates to:
  /// **'Downloads antigos'**
  String get analysisRecOldDownloads;

  /// No description provided for @analysisRecOldDownloadsWhy.
  ///
  /// In pt, this message translates to:
  /// **'Na pasta Download e sem alteração há mais de {days} dias.'**
  String analysisRecOldDownloadsWhy(int days);

  /// No description provided for @analysisRecInstalledApks.
  ///
  /// In pt, this message translates to:
  /// **'APKs já instalados'**
  String get analysisRecInstalledApks;

  /// No description provided for @analysisRecInstalledApksWhy.
  ///
  /// In pt, this message translates to:
  /// **'O app já está no aparelho; o instalador não é mais necessário.'**
  String get analysisRecInstalledApksWhy;

  /// No description provided for @analysisRecScreenshots.
  ///
  /// In pt, this message translates to:
  /// **'Capturas de tela'**
  String get analysisRecScreenshots;

  /// No description provided for @analysisRecScreenshotsWhy.
  ///
  /// In pt, this message translates to:
  /// **'Prints e gravações de tela acumulados.'**
  String get analysisRecScreenshotsWhy;

  /// No description provided for @analysisRecMessengers.
  ///
  /// In pt, this message translates to:
  /// **'Mídias do WhatsApp e Telegram'**
  String get analysisRecMessengers;

  /// No description provided for @analysisRecMessengersWhy.
  ///
  /// In pt, this message translates to:
  /// **'Fotos, vídeos, áudios e documentos recebidos e enviados.'**
  String get analysisRecMessengersWhy;

  /// No description provided for @analysisRecOldFiles.
  ///
  /// In pt, this message translates to:
  /// **'Arquivos antigos'**
  String get analysisRecOldFiles;

  /// No description provided for @analysisRecOldFilesWhy.
  ///
  /// In pt, this message translates to:
  /// **'Com mais de {size} e sem alteração há mais de um ano.'**
  String analysisRecOldFilesWhy(String size);

  /// No description provided for @analysisRecTrash.
  ///
  /// In pt, this message translates to:
  /// **'Lixeira do Nexa'**
  String get analysisRecTrash;

  /// No description provided for @analysisRecTrashWhy.
  ///
  /// In pt, this message translates to:
  /// **'Itens excluídos ainda ocupam espaço até a lixeira ser esvaziada.'**
  String get analysisRecTrashWhy;

  /// No description provided for @analysisUpTo.
  ///
  /// In pt, this message translates to:
  /// **'até {size}'**
  String analysisUpTo(String size);

  /// No description provided for @analysisDeletedAgo.
  ///
  /// In pt, this message translates to:
  /// **'Excluído {when}'**
  String analysisDeletedAgo(String when);

  /// No description provided for @analysisSent.
  ///
  /// In pt, this message translates to:
  /// **'{size} enviados'**
  String analysisSent(String size);

  /// No description provided for @analysisSentByYou.
  ///
  /// In pt, this message translates to:
  /// **'{size} enviados por você'**
  String analysisSentByYou(String size);

  /// No description provided for @analysisReceived.
  ///
  /// In pt, this message translates to:
  /// **'Recebidos'**
  String get analysisReceived;

  /// No description provided for @analysisNewestFirst.
  ///
  /// In pt, this message translates to:
  /// **'Mais recentes primeiro'**
  String get analysisNewestFirst;

  /// No description provided for @analysisContentTitle.
  ///
  /// In pt, this message translates to:
  /// **'Conteúdo: \"{query}\"'**
  String analysisContentTitle(String query);

  /// No description provided for @analysisTextFilesIn.
  ///
  /// In pt, this message translates to:
  /// **'Arquivos de texto em {folder}'**
  String analysisTextFilesIn(String folder);

  /// No description provided for @analysisRecent.
  ///
  /// In pt, this message translates to:
  /// **'Recentes'**
  String get analysisRecent;

  /// No description provided for @analysisChangedInDays.
  ///
  /// In pt, this message translates to:
  /// **'{days, plural, =0{Alterados nos últimos {days} dias} =1{Alterados no último {days} dia} other{Alterados nos últimos {days} dias}}'**
  String analysisChangedInDays(int days);

  /// No description provided for @analysisSizeOrMore.
  ///
  /// In pt, this message translates to:
  /// **'Com {size} ou mais'**
  String analysisSizeOrMore(String size);

  /// No description provided for @analysisIdenticalContent.
  ///
  /// In pt, this message translates to:
  /// **'Conteúdo idêntico'**
  String get analysisIdenticalContent;

  /// No description provided for @analysisSimilarSubtitle.
  ///
  /// In pt, this message translates to:
  /// **'Fotos quase iguais'**
  String get analysisSimilarSubtitle;

  /// No description provided for @analysisKeepCopiesInFolder.
  ///
  /// In pt, this message translates to:
  /// **'Manter as cópias desta pasta'**
  String get analysisKeepCopiesInFolder;

  /// No description provided for @analysisLoadMoreFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao carregar mais: {error}'**
  String analysisLoadMoreFailed(String error);

  /// No description provided for @analysisNothingToRemove.
  ///
  /// In pt, this message translates to:
  /// **'Nada a remover: a cópia marcada como Original de cada grupo é sempre mantida.'**
  String get analysisNothingToRemove;

  /// No description provided for @analysisTrashCopiesTitle.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Mover {count} cópias para a lixeira?} =1{Mover {count} cópia para a lixeira?} other{Mover {count} cópias para a lixeira?}}'**
  String analysisTrashCopiesTitle(int count);

  /// No description provided for @analysisTrashCopiesMessage.
  ///
  /// In pt, this message translates to:
  /// **'Manda {size} para a Lixeira: o espaço é liberado quando ela for esvaziada. Uma cópia de cada grupo é mantida.'**
  String analysisTrashCopiesMessage(String size);

  /// No description provided for @analysisMove.
  ///
  /// In pt, this message translates to:
  /// **'Mover'**
  String get analysisMove;

  /// No description provided for @analysisCopiesTrashed.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} cópias na lixeira} =1{{count} cópia na lixeira} other{{count} cópias na lixeira}}'**
  String analysisCopiesTrashed(int count);

  /// No description provided for @analysisCopiesSkipped.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} ignoradas porque mudaram desde a análise} =1{{count} ignorada porque mudou desde a análise} other{{count} ignoradas porque mudaram desde a análise}}'**
  String analysisCopiesSkipped(int count);

  /// No description provided for @analysisAlbums.
  ///
  /// In pt, this message translates to:
  /// **'Álbuns'**
  String get analysisAlbums;

  /// No description provided for @galleryFavorites.
  ///
  /// In pt, this message translates to:
  /// **'Favoritos'**
  String get galleryFavorites;

  /// No description provided for @galleryFavoriteAdd.
  ///
  /// In pt, this message translates to:
  /// **'Favoritar'**
  String get galleryFavoriteAdd;

  /// No description provided for @galleryFavoriteRemove.
  ///
  /// In pt, this message translates to:
  /// **'Tirar dos favoritos'**
  String get galleryFavoriteRemove;

  /// No description provided for @galleryFavoritesHint.
  ///
  /// In pt, this message translates to:
  /// **'Toque no coração ao ver uma foto'**
  String get galleryFavoritesHint;

  /// No description provided for @analysisWhichCopyToKeep.
  ///
  /// In pt, this message translates to:
  /// **'Qual cópia manter'**
  String get analysisWhichCopyToKeep;

  /// No description provided for @analysisKeepInEachGroup.
  ///
  /// In pt, this message translates to:
  /// **'Manter em cada grupo'**
  String get analysisKeepInEachGroup;

  /// No description provided for @analysisClearSelection.
  ///
  /// In pt, this message translates to:
  /// **'Limpar seleção'**
  String get analysisClearSelection;

  /// No description provided for @analysisRemoveSelectedCopies.
  ///
  /// In pt, this message translates to:
  /// **'Remover cópias selecionadas'**
  String get analysisRemoveSelectedCopies;

  /// No description provided for @analysisRemoveExtraCopies.
  ///
  /// In pt, this message translates to:
  /// **'Remover cópias extras'**
  String get analysisRemoveExtraCopies;

  /// No description provided for @analysisFailedTitle.
  ///
  /// In pt, this message translates to:
  /// **'Falha na análise'**
  String get analysisFailedTitle;

  /// No description provided for @analysisAnalyzing.
  ///
  /// In pt, this message translates to:
  /// **'Analisando…'**
  String get analysisAnalyzing;

  /// No description provided for @analysisNothingFound.
  ///
  /// In pt, this message translates to:
  /// **'Nada encontrado'**
  String get analysisNothingFound;

  /// No description provided for @analysisLargeSummary.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} arquivos com {minSize} ou mais · {total} no total} =1{{count} arquivo com {minSize} ou mais · {total} no total} other{{count} arquivos com {minSize} ou mais · {total} no total}}'**
  String analysisLargeSummary(int count, String minSize, String total);

  /// No description provided for @analysisCanBeFreed.
  ///
  /// In pt, this message translates to:
  /// **'{size} podem ser liberados'**
  String analysisCanBeFreed(String size);

  /// No description provided for @analysisOriginal.
  ///
  /// In pt, this message translates to:
  /// **'Original'**
  String get analysisOriginal;

  /// No description provided for @analysisSimilarGroup.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Grupo {group} · {count} imagens parecidas} =1{Grupo {group} · {count} imagem parecida} other{Grupo {group} · {count} imagens parecidas}}'**
  String analysisSimilarGroup(int count, String group);

  /// No description provided for @analysisDuplicateGroup.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Grupo {group} · {count} cópias de {size}} =1{Grupo {group} · {count} cópia de {size}} other{Grupo {group} · {count} cópias de {size}}}'**
  String analysisDuplicateGroup(int count, String group, String size);

  /// No description provided for @analysisType.
  ///
  /// In pt, this message translates to:
  /// **'Tipo'**
  String get analysisType;

  /// No description provided for @analysisModified.
  ///
  /// In pt, this message translates to:
  /// **'Modificado'**
  String get analysisModified;

  /// No description provided for @analysisAnyType.
  ///
  /// In pt, this message translates to:
  /// **'Qualquer tipo'**
  String get analysisAnyType;

  /// No description provided for @analysisMinMb.
  ///
  /// In pt, this message translates to:
  /// **'Mínimo (MB)'**
  String get analysisMinMb;

  /// No description provided for @analysisNoMin.
  ///
  /// In pt, this message translates to:
  /// **'Sem mínimo'**
  String get analysisNoMin;

  /// No description provided for @analysisMaxMb.
  ///
  /// In pt, this message translates to:
  /// **'Máximo (MB)'**
  String get analysisMaxMb;

  /// No description provided for @analysisNoMax.
  ///
  /// In pt, this message translates to:
  /// **'Sem máximo'**
  String get analysisNoMax;

  /// No description provided for @analysisApply.
  ///
  /// In pt, this message translates to:
  /// **'Aplicar'**
  String get analysisApply;

  /// No description provided for @analysisUsedOfTotal.
  ///
  /// In pt, this message translates to:
  /// **'{used} de {total} usados'**
  String analysisUsedOfTotal(String used, String total);

  /// No description provided for @analysisAnalyzingStorage.
  ///
  /// In pt, this message translates to:
  /// **'Analisando o armazenamento…'**
  String get analysisAnalyzingStorage;

  /// No description provided for @analysisNotAnalyzedYet.
  ///
  /// In pt, this message translates to:
  /// **'Ainda não analisado. Toque em atualizar para começar.'**
  String get analysisNotAnalyzedYet;

  /// No description provided for @analysisFirstScanProgress.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Primeira análise: {count} arquivos} =1{Primeira análise: {count} arquivo} other{Primeira análise: {count} arquivos}}'**
  String analysisFirstScanProgress(int count);

  /// No description provided for @analysisUpdatingProgress.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Atualizando: {count} arquivos} =1{Atualizando: {count} arquivo} other{Atualizando: {count} arquivos}}'**
  String analysisUpdatingProgress(int count);

  /// No description provided for @analysisCalculatingFreeable.
  ///
  /// In pt, this message translates to:
  /// **'Calculando o que dá para liberar…'**
  String get analysisCalculatingFreeable;

  /// No description provided for @analysisNothingToFree.
  ///
  /// In pt, this message translates to:
  /// **'Nada para liberar agora. Tudo em ordem!'**
  String get analysisNothingToFree;

  /// No description provided for @analysisYouCanFree.
  ///
  /// In pt, this message translates to:
  /// **'Você pode liberar'**
  String get analysisYouCanFree;

  /// No description provided for @analysisReview.
  ///
  /// In pt, this message translates to:
  /// **'Revisar'**
  String get analysisReview;

  /// No description provided for @analysisCurrentFolder.
  ///
  /// In pt, this message translates to:
  /// **'Pasta atual'**
  String get analysisCurrentFolder;

  /// No description provided for @analysisCurrentFolderHint.
  ///
  /// In pt, this message translates to:
  /// **'Analisar a pasta aberta na aba Arquivos'**
  String get analysisCurrentFolderHint;

  /// No description provided for @analysisDonutLabel.
  ///
  /// In pt, this message translates to:
  /// **'{share} usado. {breakdown}'**
  String analysisDonutLabel(String share, String breakdown);

  /// No description provided for @analysisUsedLower.
  ///
  /// In pt, this message translates to:
  /// **'usado'**
  String get analysisUsedLower;

  /// No description provided for @analysisSystem.
  ///
  /// In pt, this message translates to:
  /// **'Sistema'**
  String get analysisSystem;

  /// No description provided for @analysisStorageAnalysis.
  ///
  /// In pt, this message translates to:
  /// **'Análise do armazenamento'**
  String get analysisStorageAnalysis;

  /// No description provided for @analysisNFilesAnalyzed.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} arquivos analisados…} =1{{count} arquivo analisado…} other{{count} arquivos analisados…}}'**
  String analysisNFilesAnalyzed(int count);

  /// No description provided for @analysisRecentFiles.
  ///
  /// In pt, this message translates to:
  /// **'Arquivos criados recentemente'**
  String get analysisRecentFiles;

  /// No description provided for @analysisRecentSummary.
  ///
  /// In pt, this message translates to:
  /// **'{count} nos últimos {days} dias · {size}'**
  String analysisRecentSummary(int count, int days, String size);

  /// No description provided for @analysisJunkFiles.
  ///
  /// In pt, this message translates to:
  /// **'Arquivos de lixo'**
  String get analysisJunkFiles;

  /// No description provided for @analysisJunkSummary.
  ///
  /// In pt, this message translates to:
  /// **'Miniaturas em cache e temporários · {size}'**
  String analysisJunkSummary(String size);

  /// No description provided for @analysisCleanNow.
  ///
  /// In pt, this message translates to:
  /// **'Limpar agora'**
  String get analysisCleanNow;

  /// No description provided for @analysisDuplicateFiles.
  ///
  /// In pt, this message translates to:
  /// **'Arquivos duplicados'**
  String get analysisDuplicateFiles;

  /// No description provided for @analysisDuplicateFilesHint.
  ///
  /// In pt, this message translates to:
  /// **'Compara o conteúdo dos arquivos (pode demorar)'**
  String get analysisDuplicateFilesHint;

  /// No description provided for @analysisLargeCardSummary.
  ///
  /// In pt, this message translates to:
  /// **'{count} com {minSize} ou mais · {total}'**
  String analysisLargeCardSummary(int count, String minSize, String total);

  /// No description provided for @analysisRedundantFiles.
  ///
  /// In pt, this message translates to:
  /// **'Arquivos redundantes'**
  String get analysisRedundantFiles;

  /// No description provided for @analysisRedundantSummary.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} itens (.tmp, .log, vazios e pastas vazias) · {size}} =1{{count} item (.tmp, .log, vazios e pastas vazias) · {size}} other{{count} itens (.tmp, .log, vazios e pastas vazias) · {size}}}'**
  String analysisRedundantSummary(int count, String size);

  /// No description provided for @analysisRedundantHint.
  ///
  /// In pt, this message translates to:
  /// **'Temporários, logs, arquivos e pastas vazios'**
  String get analysisRedundantHint;

  /// No description provided for @analysisAppLinkedFolders.
  ///
  /// In pt, this message translates to:
  /// **'Pastas associadas a aplicativos'**
  String get analysisAppLinkedFolders;

  /// No description provided for @analysisIdentifying.
  ///
  /// In pt, this message translates to:
  /// **'Identificando…'**
  String get analysisIdentifying;

  /// No description provided for @analysisAppFoldersTitle.
  ///
  /// In pt, this message translates to:
  /// **'Pastas de aplicativos'**
  String get analysisAppFoldersTitle;

  /// No description provided for @analysisShowInFolder.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar na pasta'**
  String get analysisShowInFolder;

  /// No description provided for @analysisSizeInItems.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{size} em {count} itens} =1{{size} em {count} item} other{{size} em {count} itens}}'**
  String analysisSizeInItems(int count, String size);

  /// No description provided for @analysisViewBlocks.
  ///
  /// In pt, this message translates to:
  /// **'Ver em blocos'**
  String get analysisViewBlocks;

  /// No description provided for @analysisViewList.
  ///
  /// In pt, this message translates to:
  /// **'Ver lista'**
  String get analysisViewList;

  /// No description provided for @analysisSmallerItems.
  ///
  /// In pt, this message translates to:
  /// **'+{count} menores'**
  String analysisSmallerItems(int count);

  /// No description provided for @viewerMoreOptions.
  ///
  /// In pt, this message translates to:
  /// **'Mais opções'**
  String get viewerMoreOptions;

  /// No description provided for @viewerUndo.
  ///
  /// In pt, this message translates to:
  /// **'Desfazer'**
  String get viewerUndo;

  /// No description provided for @viewerEdit.
  ///
  /// In pt, this message translates to:
  /// **'Editar'**
  String get viewerEdit;

  /// No description provided for @viewerPlay.
  ///
  /// In pt, this message translates to:
  /// **'Tocar'**
  String get viewerPlay;

  /// No description provided for @viewerPause.
  ///
  /// In pt, this message translates to:
  /// **'Pausar'**
  String get viewerPause;

  /// No description provided for @viewerPrevious.
  ///
  /// In pt, this message translates to:
  /// **'Anterior'**
  String get viewerPrevious;

  /// No description provided for @viewerPassword.
  ///
  /// In pt, this message translates to:
  /// **'Senha'**
  String get viewerPassword;

  /// No description provided for @viewerEnterNumberRange.
  ///
  /// In pt, this message translates to:
  /// **'Digite um número de 1 a {max}'**
  String viewerEnterNumberRange(int max);

  /// No description provided for @viewerApkTitle.
  ///
  /// In pt, this message translates to:
  /// **'Instalar app'**
  String get viewerApkTitle;

  /// No description provided for @viewerApkUnreadable.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível ler este APK (pode estar corrompido).'**
  String get viewerApkUnreadable;

  /// No description provided for @viewerApkVersion.
  ///
  /// In pt, this message translates to:
  /// **'Versão'**
  String get viewerApkVersion;

  /// No description provided for @viewerApkPackage.
  ///
  /// In pt, this message translates to:
  /// **'Pacote'**
  String get viewerApkPackage;

  /// No description provided for @viewerApkInstalled.
  ///
  /// In pt, this message translates to:
  /// **'Instalada'**
  String get viewerApkInstalled;

  /// No description provided for @viewerApkNotInstalled.
  ///
  /// In pt, this message translates to:
  /// **'Não instalado'**
  String get viewerApkNotInstalled;

  /// No description provided for @viewerApkInstallerError.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir o instalador: {error}'**
  String viewerApkInstallerError(String error);

  /// No description provided for @viewerApkReinstall.
  ///
  /// In pt, this message translates to:
  /// **'Atualizar / reinstalar'**
  String get viewerApkReinstall;

  /// No description provided for @viewerApkInstall.
  ///
  /// In pt, this message translates to:
  /// **'Instalar'**
  String get viewerApkInstall;

  /// No description provided for @viewerApkViewContents.
  ///
  /// In pt, this message translates to:
  /// **'Ver conteúdo'**
  String get viewerApkViewContents;

  /// No description provided for @viewerImageRotateError.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível girar: {error}'**
  String viewerImageRotateError(String error);

  /// No description provided for @viewerImageDeleteError.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível excluir: {error}'**
  String viewerImageDeleteError(String error);

  /// No description provided for @viewerImageMovedToTrash.
  ///
  /// In pt, this message translates to:
  /// **'\"{name}\" movido para a lixeira'**
  String viewerImageMovedToTrash(String name);

  /// No description provided for @viewerSlideshow.
  ///
  /// In pt, this message translates to:
  /// **'Slideshow'**
  String get viewerSlideshow;

  /// No description provided for @viewerSlideshowEvery.
  ///
  /// In pt, this message translates to:
  /// **'Slideshow a cada {seconds} s'**
  String viewerSlideshowEvery(int seconds);

  /// No description provided for @viewerImageRotateSave.
  ///
  /// In pt, this message translates to:
  /// **'Girar 90° e salvar'**
  String get viewerImageRotateSave;

  /// No description provided for @viewerSetAs.
  ///
  /// In pt, this message translates to:
  /// **'Definir como…'**
  String get viewerSetAs;

  /// No description provided for @viewerTrackOf.
  ///
  /// In pt, this message translates to:
  /// **'Faixa {current} de {total}'**
  String viewerTrackOf(int current, int total);

  /// No description provided for @viewerUnsupportedFormat.
  ///
  /// In pt, this message translates to:
  /// **'Formato não suportado pelo player embutido.'**
  String get viewerUnsupportedFormat;

  /// No description provided for @viewerNowPlaying.
  ///
  /// In pt, this message translates to:
  /// **'Tocando agora'**
  String get viewerNowPlaying;

  /// No description provided for @viewerQueue.
  ///
  /// In pt, this message translates to:
  /// **'Fila'**
  String get viewerQueue;

  /// No description provided for @viewerPlaylists.
  ///
  /// In pt, this message translates to:
  /// **'Playlists'**
  String get viewerPlaylists;

  /// No description provided for @viewerAddToPlaylist.
  ///
  /// In pt, this message translates to:
  /// **'Adicionar à playlist'**
  String get viewerAddToPlaylist;

  /// No description provided for @viewerSetAsRingtone.
  ///
  /// In pt, this message translates to:
  /// **'Definir como toque'**
  String get viewerSetAsRingtone;

  /// No description provided for @viewerShuffleOn.
  ///
  /// In pt, this message translates to:
  /// **'Aleatório: ligado'**
  String get viewerShuffleOn;

  /// No description provided for @viewerShuffleOff.
  ///
  /// In pt, this message translates to:
  /// **'Aleatório: desligado'**
  String get viewerShuffleOff;

  /// No description provided for @viewerSeekBack.
  ///
  /// In pt, this message translates to:
  /// **'Voltar {seconds} s'**
  String viewerSeekBack(int seconds);

  /// No description provided for @viewerSeekForward.
  ///
  /// In pt, this message translates to:
  /// **'Avançar {seconds} s'**
  String viewerSeekForward(int seconds);

  /// No description provided for @viewerNextTrack.
  ///
  /// In pt, this message translates to:
  /// **'Próxima'**
  String get viewerNextTrack;

  /// No description provided for @viewerRepeatOff.
  ///
  /// In pt, this message translates to:
  /// **'Repetir: desligado'**
  String get viewerRepeatOff;

  /// No description provided for @viewerRepeatAll.
  ///
  /// In pt, this message translates to:
  /// **'Repetir: todas'**
  String get viewerRepeatAll;

  /// No description provided for @viewerRepeatOne.
  ///
  /// In pt, this message translates to:
  /// **'Repetir: esta faixa'**
  String get viewerRepeatOne;

  /// No description provided for @viewerPlaylistEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma música de \"{name}\" foi encontrada.'**
  String viewerPlaylistEmpty(String name);

  /// No description provided for @viewerQueueTitle.
  ///
  /// In pt, this message translates to:
  /// **'Fila · {tracks}'**
  String viewerQueueTitle(String tracks);

  /// No description provided for @viewerEnterName.
  ///
  /// In pt, this message translates to:
  /// **'Digite um nome'**
  String get viewerEnterName;

  /// No description provided for @viewerNewPlaylistItem.
  ///
  /// In pt, this message translates to:
  /// **'Nova playlist…'**
  String get viewerNewPlaylistItem;

  /// No description provided for @viewerNewPlaylist.
  ///
  /// In pt, this message translates to:
  /// **'Nova playlist'**
  String get viewerNewPlaylist;

  /// No description provided for @viewerAddedTo.
  ///
  /// In pt, this message translates to:
  /// **'Adicionado a {name}'**
  String viewerAddedTo(String name);

  /// No description provided for @viewerPlaylistSaveError.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível salvar a playlist: {error}'**
  String viewerPlaylistSaveError(String error);

  /// No description provided for @viewerNoPlaylists.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma playlist ainda'**
  String get viewerNoPlaylists;

  /// No description provided for @viewerNoPlaylistsHint.
  ///
  /// In pt, this message translates to:
  /// **'Use \"Adicionar à playlist\" no menu de uma música ou salve a fila do player.'**
  String get viewerNoPlaylistsHint;

  /// No description provided for @viewerOptions.
  ///
  /// In pt, this message translates to:
  /// **'Opções'**
  String get viewerOptions;

  /// No description provided for @viewerRenamePlaylist.
  ///
  /// In pt, this message translates to:
  /// **'Renomear playlist'**
  String get viewerRenamePlaylist;

  /// No description provided for @viewerDeleteNamed.
  ///
  /// In pt, this message translates to:
  /// **'Excluir \"{name}\"?'**
  String viewerDeleteNamed(String name);

  /// No description provided for @viewerSongsStay.
  ///
  /// In pt, this message translates to:
  /// **'As músicas continuam no aparelho.'**
  String get viewerSongsStay;

  /// No description provided for @viewerAndroidOnly.
  ///
  /// In pt, this message translates to:
  /// **'Disponível só no Android.'**
  String get viewerAndroidOnly;

  /// No description provided for @viewerSetNamedAs.
  ///
  /// In pt, this message translates to:
  /// **'Definir \"{name}\" como'**
  String viewerSetNamedAs(String name);

  /// No description provided for @viewerRingtonePhone.
  ///
  /// In pt, this message translates to:
  /// **'Toque do telefone'**
  String get viewerRingtonePhone;

  /// No description provided for @viewerRingtoneNotification.
  ///
  /// In pt, this message translates to:
  /// **'Som de notificação'**
  String get viewerRingtoneNotification;

  /// No description provided for @viewerRingtoneAlarm.
  ///
  /// In pt, this message translates to:
  /// **'Alarme'**
  String get viewerRingtoneAlarm;

  /// No description provided for @viewerRingtonePermTitle.
  ///
  /// In pt, this message translates to:
  /// **'Permitir alterar o toque'**
  String get viewerRingtonePermTitle;

  /// No description provided for @viewerRingtonePermBody.
  ///
  /// In pt, this message translates to:
  /// **'O Android exige que você libere \"Modificar configurações do sistema\" para o Nexa Files. Ative a opção na próxima tela, volte e toque em \"Definir como toque\" de novo.'**
  String get viewerRingtonePermBody;

  /// No description provided for @viewerOpenSettings.
  ///
  /// In pt, this message translates to:
  /// **'Abrir configurações'**
  String get viewerOpenSettings;

  /// No description provided for @viewerRingtoneSetNotification.
  ///
  /// In pt, this message translates to:
  /// **'Som de notificação definido'**
  String get viewerRingtoneSetNotification;

  /// No description provided for @viewerRingtoneSetAlarm.
  ///
  /// In pt, this message translates to:
  /// **'Alarme definido'**
  String get viewerRingtoneSetAlarm;

  /// No description provided for @viewerRingtoneSetPhone.
  ///
  /// In pt, this message translates to:
  /// **'Toque do telefone definido'**
  String get viewerRingtoneSetPhone;

  /// No description provided for @viewerSetError.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível definir: {error}'**
  String viewerSetError(String error);

  /// No description provided for @viewerPdfProtected.
  ///
  /// In pt, this message translates to:
  /// **'PDF protegido'**
  String get viewerPdfProtected;

  /// No description provided for @viewerGoToPage.
  ///
  /// In pt, this message translates to:
  /// **'Ir para a página'**
  String get viewerGoToPage;

  /// No description provided for @viewerRangeLabel.
  ///
  /// In pt, this message translates to:
  /// **'1 a {max}'**
  String viewerRangeLabel(int max);

  /// No description provided for @viewerGo.
  ///
  /// In pt, this message translates to:
  /// **'Ir'**
  String get viewerGo;

  /// No description provided for @viewerCloseSearch.
  ///
  /// In pt, this message translates to:
  /// **'Fechar busca'**
  String get viewerCloseSearch;

  /// No description provided for @viewerSearchPdf.
  ///
  /// In pt, this message translates to:
  /// **'Buscar no PDF'**
  String get viewerSearchPdf;

  /// No description provided for @viewerNextMatch.
  ///
  /// In pt, this message translates to:
  /// **'Próximo'**
  String get viewerNextMatch;

  /// No description provided for @viewerPageOf.
  ///
  /// In pt, this message translates to:
  /// **'Página {current} de {total}'**
  String viewerPageOf(int current, int total);

  /// No description provided for @viewerSearch.
  ///
  /// In pt, this message translates to:
  /// **'Buscar'**
  String get viewerSearch;

  /// No description provided for @viewerNormalMode.
  ///
  /// In pt, this message translates to:
  /// **'Modo normal'**
  String get viewerNormalMode;

  /// No description provided for @viewerNightMode.
  ///
  /// In pt, this message translates to:
  /// **'Modo noturno'**
  String get viewerNightMode;

  /// No description provided for @viewerExtractPages.
  ///
  /// In pt, this message translates to:
  /// **'Extrair páginas'**
  String get viewerExtractPages;

  /// No description provided for @viewerPdfOpenError.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir o PDF'**
  String get viewerPdfOpenError;

  /// No description provided for @viewerPdfOpenErrorHint.
  ///
  /// In pt, this message translates to:
  /// **'O arquivo pode estar corrompido ou protegido por senha.'**
  String get viewerPdfOpenErrorHint;

  /// No description provided for @viewerReset.
  ///
  /// In pt, this message translates to:
  /// **'Zerar'**
  String get viewerReset;

  /// No description provided for @viewerSubtitleStyle.
  ///
  /// In pt, this message translates to:
  /// **'Estilo da legenda'**
  String get viewerSubtitleStyle;

  /// No description provided for @viewerSubtitleSample.
  ///
  /// In pt, this message translates to:
  /// **'Exemplo de legenda'**
  String get viewerSubtitleSample;

  /// No description provided for @viewerSizePercent.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho: {percent}%'**
  String viewerSizePercent(int percent);

  /// No description provided for @viewerEqualizer.
  ///
  /// In pt, this message translates to:
  /// **'Equalizador'**
  String get viewerEqualizer;

  /// No description provided for @viewerVolumePercent.
  ///
  /// In pt, this message translates to:
  /// **'Volume: {percent}%'**
  String viewerVolumePercent(int percent);

  /// No description provided for @viewerVolumeBoosted.
  ///
  /// In pt, this message translates to:
  /// **'Volume: {percent}% (reforçado)'**
  String viewerVolumeBoosted(int percent);

  /// No description provided for @viewerVideoColors.
  ///
  /// In pt, this message translates to:
  /// **'Cores do vídeo'**
  String get viewerVideoColors;

  /// No description provided for @viewerBrightness.
  ///
  /// In pt, this message translates to:
  /// **'Brilho'**
  String get viewerBrightness;

  /// No description provided for @viewerContrast.
  ///
  /// In pt, this message translates to:
  /// **'Contraste'**
  String get viewerContrast;

  /// No description provided for @viewerSaturation.
  ///
  /// In pt, this message translates to:
  /// **'Saturação'**
  String get viewerSaturation;

  /// No description provided for @viewerRestore.
  ///
  /// In pt, this message translates to:
  /// **'Restaurar'**
  String get viewerRestore;

  /// No description provided for @viewerNMinutes.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} minutos} =1{{count} minuto} other{{count} minutos}}'**
  String viewerNMinutes(int count);

  /// No description provided for @viewerSleepEndOfThisVideo.
  ///
  /// In pt, this message translates to:
  /// **'No fim deste vídeo'**
  String get viewerSleepEndOfThisVideo;

  /// No description provided for @viewerSleepTurnOff.
  ///
  /// In pt, this message translates to:
  /// **'Desligar timer'**
  String get viewerSleepTurnOff;

  /// No description provided for @viewerFileTooLarge.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo grande demais para o editor (máximo 5 MB).'**
  String get viewerFileTooLarge;

  /// No description provided for @viewerOpenError.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir: {error}'**
  String viewerOpenError(String error);

  /// No description provided for @viewerEncoding.
  ///
  /// In pt, this message translates to:
  /// **'Codificação'**
  String get viewerEncoding;

  /// No description provided for @viewerWillSaveAs.
  ///
  /// In pt, this message translates to:
  /// **'Será salvo em {encoding}'**
  String viewerWillSaveAs(String encoding);

  /// No description provided for @viewerGoToLine.
  ///
  /// In pt, this message translates to:
  /// **'Ir para a linha'**
  String get viewerGoToLine;

  /// No description provided for @viewerLineRange.
  ///
  /// In pt, this message translates to:
  /// **'Linha (1 a {max})'**
  String viewerLineRange(int max);

  /// No description provided for @viewerNoRecent.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum outro arquivo aberto recentemente'**
  String get viewerNoRecent;

  /// No description provided for @viewerRecent.
  ///
  /// In pt, this message translates to:
  /// **'Abertos recentemente'**
  String get viewerRecent;

  /// No description provided for @viewerCopySaved.
  ///
  /// In pt, this message translates to:
  /// **'Cópia salva em {path}'**
  String viewerCopySaved(String path);

  /// No description provided for @viewerSaveFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao salvar: {error}'**
  String viewerSaveFailed(String error);

  /// No description provided for @viewerSaved.
  ///
  /// In pt, this message translates to:
  /// **'Salvo'**
  String get viewerSaved;

  /// No description provided for @viewerNotSavedEncoding.
  ///
  /// In pt, this message translates to:
  /// **'Não salvo: {error}. Escolha UTF-8 em Codificação.'**
  String viewerNotSavedEncoding(String error);

  /// No description provided for @viewerDiscardTitle.
  ///
  /// In pt, this message translates to:
  /// **'Descartar alterações?'**
  String get viewerDiscardTitle;

  /// No description provided for @viewerDiscardBody.
  ///
  /// In pt, this message translates to:
  /// **'As mudanças não salvas serão perdidas.'**
  String get viewerDiscardBody;

  /// No description provided for @viewerDiscard.
  ///
  /// In pt, this message translates to:
  /// **'Descartar'**
  String get viewerDiscard;

  /// No description provided for @viewerPlainText.
  ///
  /// In pt, this message translates to:
  /// **'Texto'**
  String get viewerPlainText;

  /// No description provided for @viewerReadOnly.
  ///
  /// In pt, this message translates to:
  /// **'somente leitura'**
  String get viewerReadOnly;

  /// No description provided for @viewerWebImageBlocked.
  ///
  /// In pt, this message translates to:
  /// **'imagem da internet (bloqueada)'**
  String get viewerWebImageBlocked;

  /// No description provided for @viewerRedo.
  ///
  /// In pt, this message translates to:
  /// **'Refazer'**
  String get viewerRedo;

  /// No description provided for @viewerPreview.
  ///
  /// In pt, this message translates to:
  /// **'Pré-visualizar'**
  String get viewerPreview;

  /// No description provided for @viewerSaveCopy.
  ///
  /// In pt, this message translates to:
  /// **'Salvar cópia'**
  String get viewerSaveCopy;

  /// No description provided for @viewerFind.
  ///
  /// In pt, this message translates to:
  /// **'Localizar'**
  String get viewerFind;

  /// No description provided for @viewerUseLf.
  ///
  /// In pt, this message translates to:
  /// **'Usar fim de linha LF'**
  String get viewerUseLf;

  /// No description provided for @viewerUseCrlf.
  ///
  /// In pt, this message translates to:
  /// **'Usar fim de linha CRLF'**
  String get viewerUseCrlf;

  /// No description provided for @viewerNowCrlf.
  ///
  /// In pt, this message translates to:
  /// **'Agora: CRLF (Windows)'**
  String get viewerNowCrlf;

  /// No description provided for @viewerNowLf.
  ///
  /// In pt, this message translates to:
  /// **'Agora: LF (Linux, Android)'**
  String get viewerNowLf;

  /// No description provided for @viewerNoWrap.
  ///
  /// In pt, this message translates to:
  /// **'Sem quebra de linha'**
  String get viewerNoWrap;

  /// No description provided for @viewerWrap.
  ///
  /// In pt, this message translates to:
  /// **'Quebrar linhas'**
  String get viewerWrap;

  /// No description provided for @viewerFontBigger.
  ///
  /// In pt, this message translates to:
  /// **'Aumentar fonte'**
  String get viewerFontBigger;

  /// No description provided for @viewerFontSmaller.
  ///
  /// In pt, this message translates to:
  /// **'Diminuir fonte'**
  String get viewerFontSmaller;

  /// No description provided for @viewerFitFit.
  ///
  /// In pt, this message translates to:
  /// **'Ajustar'**
  String get viewerFitFit;

  /// No description provided for @viewerFitCrop.
  ///
  /// In pt, this message translates to:
  /// **'Preencher (cortar)'**
  String get viewerFitCrop;

  /// No description provided for @viewerFitStretch.
  ///
  /// In pt, this message translates to:
  /// **'Esticar'**
  String get viewerFitStretch;

  /// No description provided for @viewerAudioSubtitles.
  ///
  /// In pt, this message translates to:
  /// **'Áudio e legendas'**
  String get viewerAudioSubtitles;

  /// No description provided for @viewerSpeed.
  ///
  /// In pt, this message translates to:
  /// **'Velocidade'**
  String get viewerSpeed;

  /// No description provided for @viewerEditVideo.
  ///
  /// In pt, this message translates to:
  /// **'Editar vídeo'**
  String get viewerEditVideo;

  /// No description provided for @viewerRotateScreen.
  ///
  /// In pt, this message translates to:
  /// **'Girar tela'**
  String get viewerRotateScreen;

  /// No description provided for @viewerPip.
  ///
  /// In pt, this message translates to:
  /// **'Janela flutuante'**
  String get viewerPip;

  /// No description provided for @viewerMore.
  ///
  /// In pt, this message translates to:
  /// **'Mais'**
  String get viewerMore;

  /// No description provided for @viewerPrevVideo.
  ///
  /// In pt, this message translates to:
  /// **'Vídeo anterior'**
  String get viewerPrevVideo;

  /// No description provided for @viewerNextVideo.
  ///
  /// In pt, this message translates to:
  /// **'Próximo vídeo'**
  String get viewerNextVideo;

  /// No description provided for @viewerLockControls.
  ///
  /// In pt, this message translates to:
  /// **'Travar controles'**
  String get viewerLockControls;

  /// No description provided for @viewerLangPortuguese.
  ///
  /// In pt, this message translates to:
  /// **'Português'**
  String get viewerLangPortuguese;

  /// No description provided for @viewerLangEnglish.
  ///
  /// In pt, this message translates to:
  /// **'Inglês'**
  String get viewerLangEnglish;

  /// No description provided for @viewerLangSpanish.
  ///
  /// In pt, this message translates to:
  /// **'Espanhol'**
  String get viewerLangSpanish;

  /// No description provided for @viewerLangFrench.
  ///
  /// In pt, this message translates to:
  /// **'Francês'**
  String get viewerLangFrench;

  /// No description provided for @viewerLangGerman.
  ///
  /// In pt, this message translates to:
  /// **'Alemão'**
  String get viewerLangGerman;

  /// No description provided for @viewerLangItalian.
  ///
  /// In pt, this message translates to:
  /// **'Italiano'**
  String get viewerLangItalian;

  /// No description provided for @viewerLangJapanese.
  ///
  /// In pt, this message translates to:
  /// **'Japonês'**
  String get viewerLangJapanese;

  /// No description provided for @viewerLangKorean.
  ///
  /// In pt, this message translates to:
  /// **'Coreano'**
  String get viewerLangKorean;

  /// No description provided for @viewerLangChinese.
  ///
  /// In pt, this message translates to:
  /// **'Chinês'**
  String get viewerLangChinese;

  /// No description provided for @viewerLangRussian.
  ///
  /// In pt, this message translates to:
  /// **'Russo'**
  String get viewerLangRussian;

  /// No description provided for @viewerTrackN.
  ///
  /// In pt, this message translates to:
  /// **'Faixa {n}'**
  String viewerTrackN(int n);

  /// No description provided for @viewerMono.
  ///
  /// In pt, this message translates to:
  /// **'mono'**
  String get viewerMono;

  /// No description provided for @viewerStereo.
  ///
  /// In pt, this message translates to:
  /// **'estéreo'**
  String get viewerStereo;

  /// No description provided for @viewerAudio.
  ///
  /// In pt, this message translates to:
  /// **'Áudio'**
  String get viewerAudio;

  /// No description provided for @viewerSubtitles.
  ///
  /// In pt, this message translates to:
  /// **'Legendas'**
  String get viewerSubtitles;

  /// No description provided for @viewerSubtitlesOff.
  ///
  /// In pt, this message translates to:
  /// **'Desligadas'**
  String get viewerSubtitlesOff;

  /// No description provided for @viewerImportSubtitleItem.
  ///
  /// In pt, this message translates to:
  /// **'Importar legenda…'**
  String get viewerImportSubtitleItem;

  /// No description provided for @viewerImportSubtitleHint.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo .srt ou .vtt de qualquer pasta'**
  String get viewerImportSubtitleHint;

  /// No description provided for @viewerVideoOf.
  ///
  /// In pt, this message translates to:
  /// **'Vídeo {current} de {total}'**
  String viewerVideoOf(int current, int total);

  /// No description provided for @viewerImportSubtitle.
  ///
  /// In pt, this message translates to:
  /// **'Importar legenda'**
  String get viewerImportSubtitle;

  /// No description provided for @viewerStreamError.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir o stream. Confira o link e a conexão.'**
  String get viewerStreamError;

  /// No description provided for @viewerResumingFrom.
  ///
  /// In pt, this message translates to:
  /// **'Continuando de {time}'**
  String viewerResumingFrom(String time);

  /// No description provided for @viewerFromStart.
  ///
  /// In pt, this message translates to:
  /// **'Do início'**
  String get viewerFromStart;

  /// No description provided for @viewerTimerEndReached.
  ///
  /// In pt, this message translates to:
  /// **'Timer: fim do vídeo'**
  String get viewerTimerEndReached;

  /// No description provided for @viewerZoomPercent.
  ///
  /// In pt, this message translates to:
  /// **'Zoom {percent}%'**
  String viewerZoomPercent(int percent);

  /// No description provided for @viewerBrightnessPercent.
  ///
  /// In pt, this message translates to:
  /// **'Brilho {percent}%'**
  String viewerBrightnessPercent(int percent);

  /// No description provided for @viewerVolumeLevel.
  ///
  /// In pt, this message translates to:
  /// **'Volume {current}/{total}'**
  String viewerVolumeLevel(int current, int total);

  /// No description provided for @viewerPipUnavailable.
  ///
  /// In pt, this message translates to:
  /// **'Janela flutuante indisponível'**
  String get viewerPipUnavailable;

  /// No description provided for @viewerUnlock.
  ///
  /// In pt, this message translates to:
  /// **'Destravar'**
  String get viewerUnlock;

  /// No description provided for @viewerControlsLocked.
  ///
  /// In pt, this message translates to:
  /// **'Controles travados'**
  String get viewerControlsLocked;

  /// No description provided for @viewerAbMarkA.
  ///
  /// In pt, this message translates to:
  /// **'Repetir trecho A-B: marcar A'**
  String get viewerAbMarkA;

  /// No description provided for @viewerAbMarkB.
  ///
  /// In pt, this message translates to:
  /// **'Repetir trecho A-B: marcar B'**
  String get viewerAbMarkB;

  /// No description provided for @viewerAbStop.
  ///
  /// In pt, this message translates to:
  /// **'Parar repetição A-B'**
  String get viewerAbStop;

  /// No description provided for @viewerSyncSubtitle.
  ///
  /// In pt, this message translates to:
  /// **'Sincronizar legenda'**
  String get viewerSyncSubtitle;

  /// No description provided for @viewerSyncAudio.
  ///
  /// In pt, this message translates to:
  /// **'Sincronizar áudio'**
  String get viewerSyncAudio;

  /// No description provided for @viewerEqAndVolume.
  ///
  /// In pt, this message translates to:
  /// **'Equalizador e volume'**
  String get viewerEqAndVolume;

  /// No description provided for @viewerSleepTimer.
  ///
  /// In pt, this message translates to:
  /// **'Timer para parar'**
  String get viewerSleepTimer;

  /// No description provided for @viewerSleepAtEnd.
  ///
  /// In pt, this message translates to:
  /// **'No fim do vídeo'**
  String get viewerSleepAtEnd;

  /// No description provided for @viewerActive.
  ///
  /// In pt, this message translates to:
  /// **'Ativo'**
  String get viewerActive;

  /// No description provided for @viewerOff.
  ///
  /// In pt, this message translates to:
  /// **'Desligado'**
  String get viewerOff;

  /// No description provided for @viewerLoopOn.
  ///
  /// In pt, this message translates to:
  /// **'Repetir este vídeo: ligado'**
  String get viewerLoopOn;

  /// No description provided for @viewerLoop.
  ///
  /// In pt, this message translates to:
  /// **'Repetir este vídeo'**
  String get viewerLoop;

  /// No description provided for @viewerCast.
  ///
  /// In pt, this message translates to:
  /// **'Transmitir para TV'**
  String get viewerCast;

  /// No description provided for @viewerSnapshot.
  ///
  /// In pt, this message translates to:
  /// **'Capturar quadro'**
  String get viewerSnapshot;

  /// No description provided for @viewerSnapshotHint.
  ///
  /// In pt, this message translates to:
  /// **'Salva em Imagens/Nexa Player'**
  String get viewerSnapshotHint;

  /// No description provided for @viewerFrameStep.
  ///
  /// In pt, this message translates to:
  /// **'Avançar um quadro'**
  String get viewerFrameStep;

  /// No description provided for @viewerBackgroundOn.
  ///
  /// In pt, this message translates to:
  /// **'Tocar em segundo plano: ligado'**
  String get viewerBackgroundOn;

  /// No description provided for @viewerBackground.
  ///
  /// In pt, this message translates to:
  /// **'Tocar em segundo plano'**
  String get viewerBackground;

  /// No description provided for @viewerBackgroundHint.
  ///
  /// In pt, this message translates to:
  /// **'Continua o som com a tela desligada ou em outro app'**
  String get viewerBackgroundHint;

  /// No description provided for @viewerDecoderSw.
  ///
  /// In pt, this message translates to:
  /// **'Decodificador: software (SW)'**
  String get viewerDecoderSw;

  /// No description provided for @viewerDecoderHw.
  ///
  /// In pt, this message translates to:
  /// **'Decodificador: hardware (HW)'**
  String get viewerDecoderHw;

  /// No description provided for @viewerDecoderHint.
  ///
  /// In pt, this message translates to:
  /// **'Troque se o vídeo travar ou a imagem ficar errada'**
  String get viewerDecoderHint;

  /// No description provided for @viewerSubDelayHint.
  ///
  /// In pt, this message translates to:
  /// **'Positivo: a legenda aparece mais tarde. Negativo: mais cedo.'**
  String get viewerSubDelayHint;

  /// No description provided for @viewerAudioDelayHint.
  ///
  /// In pt, this message translates to:
  /// **'Atrasa o som quando ele chega antes da imagem.'**
  String get viewerAudioDelayHint;

  /// No description provided for @viewerTimerPaused.
  ///
  /// In pt, this message translates to:
  /// **'Timer: pausado'**
  String get viewerTimerPaused;

  /// No description provided for @viewerTimerOff.
  ///
  /// In pt, this message translates to:
  /// **'Timer desligado'**
  String get viewerTimerOff;

  /// No description provided for @viewerStopAtEnd.
  ///
  /// In pt, this message translates to:
  /// **'Para no fim do vídeo'**
  String get viewerStopAtEnd;

  /// No description provided for @viewerStopInMinutes.
  ///
  /// In pt, this message translates to:
  /// **'Para em {minutes} min'**
  String viewerStopInMinutes(int minutes);

  /// No description provided for @viewerLooping.
  ///
  /// In pt, this message translates to:
  /// **'Repetindo este vídeo'**
  String get viewerLooping;

  /// No description provided for @viewerLoopOff.
  ///
  /// In pt, this message translates to:
  /// **'Repetição desligada'**
  String get viewerLoopOff;

  /// No description provided for @viewerBgPlays.
  ///
  /// In pt, this message translates to:
  /// **'Toca em segundo plano'**
  String get viewerBgPlays;

  /// No description provided for @viewerBgPauses.
  ///
  /// In pt, this message translates to:
  /// **'Pausa ao sair do app'**
  String get viewerBgPauses;

  /// No description provided for @viewerDecoderSoftware.
  ///
  /// In pt, this message translates to:
  /// **'Decodificador: software'**
  String get viewerDecoderSoftware;

  /// No description provided for @viewerDecoderHardware.
  ///
  /// In pt, this message translates to:
  /// **'Decodificador: hardware'**
  String get viewerDecoderHardware;

  /// No description provided for @viewerAbRepeating.
  ///
  /// In pt, this message translates to:
  /// **'Repetindo {from} → {to}'**
  String viewerAbRepeating(String from, String to);

  /// No description provided for @viewerAbOff.
  ///
  /// In pt, this message translates to:
  /// **'Repetição A-B desligada'**
  String get viewerAbOff;

  /// No description provided for @viewerSnapshotFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível capturar'**
  String get viewerSnapshotFailed;

  /// No description provided for @viewerFrameSaved.
  ///
  /// In pt, this message translates to:
  /// **'Quadro salvo'**
  String get viewerFrameSaved;

  /// No description provided for @viewerOpenStreamTitle.
  ///
  /// In pt, this message translates to:
  /// **'Abrir link de vídeo ou áudio'**
  String get viewerOpenStreamTitle;

  /// No description provided for @viewerStreamLabel.
  ///
  /// In pt, this message translates to:
  /// **'https://… (MP4, M3U8, rádio)'**
  String get viewerStreamLabel;

  /// No description provided for @viewerPlayAction.
  ///
  /// In pt, this message translates to:
  /// **'Reproduzir'**
  String get viewerPlayAction;

  /// No description provided for @viewerStreamInvalid.
  ///
  /// In pt, this message translates to:
  /// **'Use um link http:// ou https://'**
  String get viewerStreamInvalid;

  /// No description provided for @viewerArchiveProtected.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo protegido'**
  String get viewerArchiveProtected;

  /// No description provided for @viewerExtractError.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível extrair: {error}'**
  String viewerExtractError(String error);

  /// No description provided for @viewerArchivePasswordProtected.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo protegido por senha'**
  String get viewerArchivePasswordProtected;

  /// No description provided for @viewerWrongPassword.
  ///
  /// In pt, this message translates to:
  /// **'Senha incorreta'**
  String get viewerWrongPassword;

  /// No description provided for @viewerExtract.
  ///
  /// In pt, this message translates to:
  /// **'Extrair'**
  String get viewerExtract;

  /// No description provided for @viewerOpening.
  ///
  /// In pt, this message translates to:
  /// **'Abrindo…'**
  String get viewerOpening;

  /// No description provided for @viewerExtractSelectedTitle.
  ///
  /// In pt, this message translates to:
  /// **'Extrair selecionados para'**
  String get viewerExtractSelectedTitle;

  /// No description provided for @viewerExtractHere.
  ///
  /// In pt, this message translates to:
  /// **'Extrair aqui'**
  String get viewerExtractHere;

  /// No description provided for @viewerExtracting.
  ///
  /// In pt, this message translates to:
  /// **'Extraindo…'**
  String get viewerExtracting;

  /// No description provided for @viewerExtractingIn.
  ///
  /// In pt, this message translates to:
  /// **'Extraindo em {path}'**
  String viewerExtractingIn(String path);

  /// No description provided for @viewerClearSelection.
  ///
  /// In pt, this message translates to:
  /// **'Limpar seleção'**
  String get viewerClearSelection;

  /// No description provided for @viewerExtractSelectedTo.
  ///
  /// In pt, this message translates to:
  /// **'Extrair selecionados para…'**
  String get viewerExtractSelectedTo;

  /// No description provided for @viewerExtractAll.
  ///
  /// In pt, this message translates to:
  /// **'Extrair tudo'**
  String get viewerExtractAll;

  /// No description provided for @viewerPasswordProtected.
  ///
  /// In pt, this message translates to:
  /// **'Protegido por senha'**
  String get viewerPasswordProtected;

  /// No description provided for @viewerArchiveInvalid.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo inválido, corrompido ou formato não suportado'**
  String get viewerArchiveInvalid;

  /// No description provided for @viewerEnterPassword.
  ///
  /// In pt, this message translates to:
  /// **'Digitar senha'**
  String get viewerEnterPassword;

  /// No description provided for @viewerParentFolder.
  ///
  /// In pt, this message translates to:
  /// **'Pasta acima'**
  String get viewerParentFolder;

  /// No description provided for @viewerArchiveSummary.
  ///
  /// In pt, this message translates to:
  /// **'{files} · {size} descompactado'**
  String viewerArchiveSummary(String files, String size);

  /// No description provided for @viewerArchiveHint.
  ///
  /// In pt, this message translates to:
  /// **'Toque para abrir; toque longo para selecionar'**
  String get viewerArchiveHint;

  /// No description provided for @vaultPasswordTooShort.
  ///
  /// In pt, this message translates to:
  /// **'Use pelo menos 8 caracteres (não há como recuperar)'**
  String get vaultPasswordTooShort;

  /// No description provided for @vaultCreatePasswordTitle.
  ///
  /// In pt, this message translates to:
  /// **'Criar senha do cofre'**
  String get vaultCreatePasswordTitle;

  /// No description provided for @vaultPasswordTitle.
  ///
  /// In pt, this message translates to:
  /// **'Senha do cofre'**
  String get vaultPasswordTitle;

  /// No description provided for @vaultPasswordLabel.
  ///
  /// In pt, this message translates to:
  /// **'Senha'**
  String get vaultPasswordLabel;

  /// No description provided for @vaultContinue.
  ///
  /// In pt, this message translates to:
  /// **'Continuar'**
  String get vaultContinue;

  /// No description provided for @vaultRepeatPassword.
  ///
  /// In pt, this message translates to:
  /// **'Repita a senha'**
  String get vaultRepeatPassword;

  /// No description provided for @vaultCreateVault.
  ///
  /// In pt, this message translates to:
  /// **'Criar cofre'**
  String get vaultCreateVault;

  /// No description provided for @vaultPasswordsDontMatch.
  ///
  /// In pt, this message translates to:
  /// **'As senhas não coincidem'**
  String get vaultPasswordsDontMatch;

  /// No description provided for @vaultCreating.
  ///
  /// In pt, this message translates to:
  /// **'Criando cofre…'**
  String get vaultCreating;

  /// No description provided for @vaultOpening.
  ///
  /// In pt, this message translates to:
  /// **'Abrindo cofre…'**
  String get vaultOpening;

  /// No description provided for @vaultUseFingerprintTitle.
  ///
  /// In pt, this message translates to:
  /// **'Usar digital?'**
  String get vaultUseFingerprintTitle;

  /// No description provided for @vaultUseFingerprintMessage.
  ///
  /// In pt, this message translates to:
  /// **'Destrancar o cofre com a digital nas próximas vezes. A senha continua valendo.'**
  String get vaultUseFingerprintMessage;

  /// No description provided for @vaultUseFingerprint.
  ///
  /// In pt, this message translates to:
  /// **'Usar digital'**
  String get vaultUseFingerprint;

  /// No description provided for @vaultNotNow.
  ///
  /// In pt, this message translates to:
  /// **'Agora não'**
  String get vaultNotNow;

  /// No description provided for @vaultMoveTitle.
  ///
  /// In pt, this message translates to:
  /// **'Mover para o cofre?'**
  String get vaultMoveTitle;

  /// No description provided for @vaultMoveOneMessage.
  ///
  /// In pt, this message translates to:
  /// **'\"{name}\" será criptografado (AES-256) e removido daqui. Só volta com a senha do cofre.'**
  String vaultMoveOneMessage(String name);

  /// No description provided for @vaultMoveManyMessage.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} itens serão criptografados (AES-256) e removidos daqui. Só voltam com a senha do cofre.} =1{{count} item será criptografado (AES-256) e removido daqui. Só volta com a senha do cofre.} other{{count} itens serão criptografados (AES-256) e removidos daqui. Só voltam com a senha do cofre.}}'**
  String vaultMoveManyMessage(int count);

  /// No description provided for @vaultMove.
  ///
  /// In pt, this message translates to:
  /// **'Mover'**
  String get vaultMove;

  /// No description provided for @vaultEncrypting.
  ///
  /// In pt, this message translates to:
  /// **'Criptografando…'**
  String get vaultEncrypting;

  /// No description provided for @vaultFilesInVault.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} arquivos no cofre} =1{{count} arquivo no cofre} other{{count} arquivos no cofre}}'**
  String vaultFilesInVault(int count);

  /// No description provided for @vaultOpeningFile.
  ///
  /// In pt, this message translates to:
  /// **'Abrindo…'**
  String get vaultOpeningFile;

  /// No description provided for @vaultRestoring.
  ///
  /// In pt, this message translates to:
  /// **'Restaurando…'**
  String get vaultRestoring;

  /// No description provided for @vaultRestoredIn.
  ///
  /// In pt, this message translates to:
  /// **'Restaurado em {path}'**
  String vaultRestoredIn(String path);

  /// No description provided for @vaultDeleteTitle.
  ///
  /// In pt, this message translates to:
  /// **'Apagar do cofre?'**
  String get vaultDeleteTitle;

  /// No description provided for @vaultDeleteMessage.
  ///
  /// In pt, this message translates to:
  /// **'\"{name}\" será apagado para sempre.'**
  String vaultDeleteMessage(String name);

  /// No description provided for @vaultDeleteAction.
  ///
  /// In pt, this message translates to:
  /// **'Apagar'**
  String get vaultDeleteAction;

  /// No description provided for @vaultRestoreOriginal.
  ///
  /// In pt, this message translates to:
  /// **'Restaurar ao local original'**
  String get vaultRestoreOriginal;

  /// No description provided for @vaultDeleteFromVault.
  ///
  /// In pt, this message translates to:
  /// **'Apagar do cofre'**
  String get vaultDeleteFromVault;

  /// No description provided for @vaultTitle.
  ///
  /// In pt, this message translates to:
  /// **'Cofre'**
  String get vaultTitle;

  /// No description provided for @vaultLock.
  ///
  /// In pt, this message translates to:
  /// **'Trancar'**
  String get vaultLock;

  /// No description provided for @vaultLocked.
  ///
  /// In pt, this message translates to:
  /// **'Cofre trancado'**
  String get vaultLocked;

  /// No description provided for @vaultEncrypted.
  ///
  /// In pt, this message translates to:
  /// **'Cofre criptografado'**
  String get vaultEncrypted;

  /// No description provided for @vaultLockedMessage.
  ///
  /// In pt, this message translates to:
  /// **'Digite a senha para ver seus arquivos protegidos.'**
  String get vaultLockedMessage;

  /// No description provided for @vaultIntroMessage.
  ///
  /// In pt, this message translates to:
  /// **'Guarde fotos e documentos com criptografia AES-256.'**
  String get vaultIntroMessage;

  /// No description provided for @vaultUnlock.
  ///
  /// In pt, this message translates to:
  /// **'Destrancar'**
  String get vaultUnlock;

  /// No description provided for @vaultEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Cofre vazio'**
  String get vaultEmpty;

  /// No description provided for @vaultEmptyMessage.
  ///
  /// In pt, this message translates to:
  /// **'Em Arquivos, selecione itens e toque em Mais › Mover para o cofre.'**
  String get vaultEmptyMessage;

  /// No description provided for @vaultFingerprintOn.
  ///
  /// In pt, this message translates to:
  /// **'Digital ativada para o cofre'**
  String get vaultFingerprintOn;

  /// No description provided for @vaultFingerprintOff.
  ///
  /// In pt, this message translates to:
  /// **'Digital desativada'**
  String get vaultFingerprintOff;

  /// No description provided for @vaultDisableFingerprint.
  ///
  /// In pt, this message translates to:
  /// **'Desativar digital'**
  String get vaultDisableFingerprint;

  /// No description provided for @vaultUnlockWithFingerprint.
  ///
  /// In pt, this message translates to:
  /// **'Destrancar com digital'**
  String get vaultUnlockWithFingerprint;

  /// No description provided for @vaultBiometricReason.
  ///
  /// In pt, this message translates to:
  /// **'Destrancar o cofre do Nexa Files'**
  String get vaultBiometricReason;

  /// No description provided for @netBackupNeedServer.
  ///
  /// In pt, this message translates to:
  /// **'Cadastre um servidor em Rede primeiro (SFTP, WebDAV, S3…).'**
  String get netBackupNeedServer;

  /// No description provided for @netBackupPickFolder.
  ///
  /// In pt, this message translates to:
  /// **'Pasta para fazer backup'**
  String get netBackupPickFolder;

  /// No description provided for @netBackupScheduled.
  ///
  /// In pt, this message translates to:
  /// **'Backup agendado'**
  String get netBackupScheduled;

  /// No description provided for @netBackupRemoveTitle.
  ///
  /// In pt, this message translates to:
  /// **'Remover este backup?'**
  String get netBackupRemoveTitle;

  /// No description provided for @netBackupRemoveMessage.
  ///
  /// In pt, this message translates to:
  /// **'Os arquivos já enviados continuam no servidor.'**
  String get netBackupRemoveMessage;

  /// No description provided for @netPasswordFor.
  ///
  /// In pt, this message translates to:
  /// **'Senha de {server}'**
  String netPasswordFor(String server);

  /// No description provided for @netPassword.
  ///
  /// In pt, this message translates to:
  /// **'Senha'**
  String get netPassword;

  /// No description provided for @netConnecting.
  ///
  /// In pt, this message translates to:
  /// **'Conectando…'**
  String get netConnecting;

  /// No description provided for @netBackupNoticeTitle.
  ///
  /// In pt, this message translates to:
  /// **'Backup: {server}'**
  String netBackupNoticeTitle(String server);

  /// No description provided for @netProgressOf.
  ///
  /// In pt, this message translates to:
  /// **'{done} de {total} · {name}'**
  String netProgressOf(int done, int total, String name);

  /// No description provided for @netCancelled.
  ///
  /// In pt, this message translates to:
  /// **'Cancelado'**
  String get netCancelled;

  /// No description provided for @netFailedWith.
  ///
  /// In pt, this message translates to:
  /// **'Falhou: {error}'**
  String netFailedWith(String error);

  /// No description provided for @netAutoBackupTitle.
  ///
  /// In pt, this message translates to:
  /// **'Backup automático'**
  String get netAutoBackupTitle;

  /// No description provided for @netNewBackup.
  ///
  /// In pt, this message translates to:
  /// **'Novo backup'**
  String get netNewBackup;

  /// No description provided for @netNoBackups.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum backup ainda'**
  String get netNoBackups;

  /// No description provided for @netNoBackupsMessage.
  ///
  /// In pt, this message translates to:
  /// **'Envie fotos, vídeos ou documentos sozinho para um servidor seu. Só manda o que ainda não está lá e nunca apaga nada.'**
  String get netNoBackupsMessage;

  /// No description provided for @netWifiOnlySuffix.
  ///
  /// In pt, this message translates to:
  /// **' · só no Wi-Fi'**
  String get netWifiOnlySuffix;

  /// No description provided for @netNeverRun.
  ///
  /// In pt, this message translates to:
  /// **'Ainda não rodou'**
  String get netNeverRun;

  /// No description provided for @netLastRun.
  ///
  /// In pt, this message translates to:
  /// **'Última: {date} · {result}'**
  String netLastRun(String date, String result);

  /// No description provided for @netRunNow.
  ///
  /// In pt, this message translates to:
  /// **'Fazer agora'**
  String get netRunNow;

  /// No description provided for @netDaily.
  ///
  /// In pt, this message translates to:
  /// **'Diário'**
  String get netDaily;

  /// No description provided for @netWeekly.
  ///
  /// In pt, this message translates to:
  /// **'Semanal'**
  String get netWeekly;

  /// No description provided for @netEveryHours.
  ///
  /// In pt, this message translates to:
  /// **'A cada {hours} h'**
  String netEveryHours(int hours);

  /// No description provided for @netServer.
  ///
  /// In pt, this message translates to:
  /// **'Servidor'**
  String get netServer;

  /// No description provided for @netServerFolder.
  ///
  /// In pt, this message translates to:
  /// **'Pasta no servidor'**
  String get netServerFolder;

  /// No description provided for @netWifiOnly.
  ///
  /// In pt, this message translates to:
  /// **'Só no Wi-Fi'**
  String get netWifiOnly;

  /// No description provided for @netCastSearchFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao procurar: {error}'**
  String netCastSearchFailed(String error);

  /// No description provided for @netCastTitle.
  ///
  /// In pt, this message translates to:
  /// **'Transmitir para TV'**
  String get netCastTitle;

  /// No description provided for @netSearchAgain.
  ///
  /// In pt, this message translates to:
  /// **'Procurar de novo'**
  String get netSearchAgain;

  /// No description provided for @netCastConnecting.
  ///
  /// In pt, this message translates to:
  /// **'Conectando à TV…'**
  String get netCastConnecting;

  /// No description provided for @netCastSearching.
  ///
  /// In pt, this message translates to:
  /// **'Procurando TVs na rede…'**
  String get netCastSearching;

  /// No description provided for @netCastNoTv.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma TV encontrada'**
  String get netCastNoTv;

  /// No description provided for @netCastNoTvMessage.
  ///
  /// In pt, this message translates to:
  /// **'A TV precisa estar ligada, na mesma rede Wi-Fi e com o compartilhamento DLNA/\"Espelhamento de mídia\" ativo.'**
  String get netCastNoTvMessage;

  /// No description provided for @netBack10.
  ///
  /// In pt, this message translates to:
  /// **'Voltar 10 s'**
  String get netBack10;

  /// No description provided for @netPause.
  ///
  /// In pt, this message translates to:
  /// **'Pausar'**
  String get netPause;

  /// No description provided for @netPlay.
  ///
  /// In pt, this message translates to:
  /// **'Tocar'**
  String get netPlay;

  /// No description provided for @netForward30.
  ///
  /// In pt, this message translates to:
  /// **'Avançar 30 s'**
  String get netForward30;

  /// No description provided for @netStopCasting.
  ///
  /// In pt, this message translates to:
  /// **'Parar transmissão'**
  String get netStopCasting;

  /// No description provided for @netFtpNoticeTitle.
  ///
  /// In pt, this message translates to:
  /// **'Servidor FTP ligado'**
  String get netFtpNoticeTitle;

  /// No description provided for @netStop.
  ///
  /// In pt, this message translates to:
  /// **'Parar'**
  String get netStop;

  /// No description provided for @netFtpNeedWifi.
  ///
  /// In pt, this message translates to:
  /// **'Conecte-se a uma rede Wi-Fi para usar o FTP.'**
  String get netFtpNeedWifi;

  /// No description provided for @netCouldNotStart.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível iniciar: {error}'**
  String netCouldNotStart(String error);

  /// No description provided for @netFtpPortBusy.
  ///
  /// In pt, this message translates to:
  /// **'A porta {port} está ocupada ou indisponível. Escolha outra em Configurações > Servidor FTP.'**
  String netFtpPortBusy(String port);

  /// No description provided for @netFtpPickRoot.
  ///
  /// In pt, this message translates to:
  /// **'Pasta do servidor FTP'**
  String get netFtpPickRoot;

  /// No description provided for @netUseThisFolder.
  ///
  /// In pt, this message translates to:
  /// **'Usar esta pasta'**
  String get netUseThisFolder;

  /// No description provided for @netCopiedLabel.
  ///
  /// In pt, this message translates to:
  /// **'{label} copiado'**
  String netCopiedLabel(String label);

  /// No description provided for @netFtpTitle.
  ///
  /// In pt, this message translates to:
  /// **'Servidor FTP'**
  String get netFtpTitle;

  /// No description provided for @netFtpIntro.
  ///
  /// In pt, this message translates to:
  /// **'Acesse \"{folder}\" pelo Explorador de Arquivos do Windows, FileZilla ou outro cliente FTP na mesma rede.'**
  String netFtpIntro(String folder);

  /// No description provided for @netAddress.
  ///
  /// In pt, this message translates to:
  /// **'Endereço'**
  String get netAddress;

  /// No description provided for @netUser.
  ///
  /// In pt, this message translates to:
  /// **'Usuário'**
  String get netUser;

  /// No description provided for @netStopServer.
  ///
  /// In pt, this message translates to:
  /// **'Parar servidor'**
  String get netStopServer;

  /// No description provided for @netStartServer.
  ///
  /// In pt, this message translates to:
  /// **'Iniciar servidor'**
  String get netStartServer;

  /// No description provided for @netSharedFolder.
  ///
  /// In pt, this message translates to:
  /// **'Pasta compartilhada'**
  String get netSharedFolder;

  /// No description provided for @netChange.
  ///
  /// In pt, this message translates to:
  /// **'Trocar'**
  String get netChange;

  /// No description provided for @netTrustedOnly.
  ///
  /// In pt, this message translates to:
  /// **'Use só em rede confiável'**
  String get netTrustedOnly;

  /// No description provided for @netFtpWarning.
  ///
  /// In pt, this message translates to:
  /// **'FTP não é criptografado. Sem senha fixa nas Configurações, a senha muda a cada início. O servidor desliga ao sair desta tela.'**
  String get netFtpWarning;

  /// No description provided for @netScanTitle.
  ///
  /// In pt, this message translates to:
  /// **'Procurar na rede'**
  String get netScanTitle;

  /// No description provided for @netUnreachable.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível conectar. Veja se o aparelho está ligado e na mesma rede.'**
  String get netUnreachable;

  /// No description provided for @netSendTo.
  ///
  /// In pt, this message translates to:
  /// **'Enviar para'**
  String get netSendTo;

  /// No description provided for @netSearching.
  ///
  /// In pt, this message translates to:
  /// **'Procurando…'**
  String get netSearching;

  /// No description provided for @netTapServiceToAdd.
  ///
  /// In pt, this message translates to:
  /// **'Toque no serviço para cadastrar'**
  String get netTapServiceToAdd;

  /// No description provided for @netFolderGone.
  ///
  /// In pt, this message translates to:
  /// **'A pasta não existe mais'**
  String get netFolderGone;

  /// No description provided for @netHistoryTitle.
  ///
  /// In pt, this message translates to:
  /// **'Histórico de envios'**
  String get netHistoryTitle;

  /// No description provided for @netHistoryEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nada enviado ou recebido ainda'**
  String get netHistoryEmpty;

  /// No description provided for @netSentTo.
  ///
  /// In pt, this message translates to:
  /// **'Enviado para {peer}'**
  String netSentTo(String peer);

  /// No description provided for @netReceivedFrom.
  ///
  /// In pt, this message translates to:
  /// **'Recebido de {peer}'**
  String netReceivedFrom(String peer);

  /// No description provided for @netMore.
  ///
  /// In pt, this message translates to:
  /// **'Mais'**
  String get netMore;

  /// No description provided for @netDeleteRecord.
  ///
  /// In pt, this message translates to:
  /// **'Apagar registro'**
  String get netDeleteRecord;

  /// No description provided for @netSyncTitle.
  ///
  /// In pt, this message translates to:
  /// **'Sincronizar pastas'**
  String get netSyncTitle;

  /// No description provided for @netSyncLocalHint.
  ///
  /// In pt, this message translates to:
  /// **'Pasta aberta em Arquivos'**
  String get netSyncLocalHint;

  /// No description provided for @netSyncRemoteHint.
  ///
  /// In pt, this message translates to:
  /// **'Pasta atual do servidor'**
  String get netSyncRemoteHint;

  /// No description provided for @netSyncNote.
  ///
  /// In pt, this message translates to:
  /// **'Copia só o que falta do outro lado. Nada é apagado nem sobrescrito.'**
  String get netSyncNote;

  /// No description provided for @netCompare.
  ///
  /// In pt, this message translates to:
  /// **'Comparar'**
  String get netCompare;

  /// No description provided for @netSyncComparing.
  ///
  /// In pt, this message translates to:
  /// **'Comparando as pastas…'**
  String get netSyncComparing;

  /// No description provided for @netSyncUpToDate.
  ///
  /// In pt, this message translates to:
  /// **'Tudo em dia: nada a copiar.'**
  String get netSyncUpToDate;

  /// No description provided for @netSyncToUpload.
  ///
  /// In pt, this message translates to:
  /// **'{count} para enviar'**
  String netSyncToUpload(int count);

  /// No description provided for @netSyncToDownload.
  ///
  /// In pt, this message translates to:
  /// **'{count} para baixar'**
  String netSyncToDownload(int count);

  /// No description provided for @netAndSeparator.
  ///
  /// In pt, this message translates to:
  /// **' e '**
  String get netAndSeparator;

  /// No description provided for @netSyncConflicts.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} com tamanho diferente nos dois lados (mantidos).} =1{{count} com tamanho diferente nos dois lados (mantidos).} other{{count} com tamanho diferente nos dois lados (mantidos).}}'**
  String netSyncConflicts(int count);

  /// No description provided for @netSyncCompareFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao comparar: {error}'**
  String netSyncCompareFailed(String error);

  /// No description provided for @netSyncDone.
  ///
  /// In pt, this message translates to:
  /// **'Sincronização concluída.'**
  String get netSyncDone;

  /// No description provided for @netSyncDoneWithFailures.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Concluída com {count} falhas: {names}} =1{Concluída com {count} falha: {names}} other{Concluída com {count} falhas: {names}}}'**
  String netSyncDoneWithFailures(int count, String names);

  /// No description provided for @netSync.
  ///
  /// In pt, this message translates to:
  /// **'Sincronizar'**
  String get netSync;

  /// No description provided for @netNearbyTitle.
  ///
  /// In pt, this message translates to:
  /// **'Enviar para aparelho'**
  String get netNearbyTitle;

  /// No description provided for @netShareNexa.
  ///
  /// In pt, this message translates to:
  /// **'Compartilhar o Nexa'**
  String get netShareNexa;

  /// No description provided for @netHistory.
  ///
  /// In pt, this message translates to:
  /// **'Histórico'**
  String get netHistory;

  /// No description provided for @netSend.
  ///
  /// In pt, this message translates to:
  /// **'Enviar'**
  String get netSend;

  /// No description provided for @netReceive.
  ///
  /// In pt, this message translates to:
  /// **'Receber'**
  String get netReceive;

  /// No description provided for @netWaitingAccept.
  ///
  /// In pt, this message translates to:
  /// **'Aguardando {peer} aceitar…'**
  String netWaitingAccept(String peer);

  /// No description provided for @netConfirmCode.
  ///
  /// In pt, this message translates to:
  /// **'Código de confirmação: {code}\nConfira se é o mesmo nos dois aparelhos.'**
  String netConfirmCode(String code);

  /// No description provided for @netSendingTo.
  ///
  /// In pt, this message translates to:
  /// **'Enviando para {peer}'**
  String netSendingTo(String peer);

  /// No description provided for @netTransferProgress.
  ///
  /// In pt, this message translates to:
  /// **'{name} · {done} de {total}'**
  String netTransferProgress(String name, String done, String total);

  /// No description provided for @netSendCancelled.
  ///
  /// In pt, this message translates to:
  /// **'Envio cancelado'**
  String get netSendCancelled;

  /// No description provided for @netSendFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha no envio: {error}'**
  String netSendFailed(String error);

  /// No description provided for @netNearbyHint.
  ///
  /// In pt, this message translates to:
  /// **'O outro aparelho precisa abrir o Nexa em Enviar para aparelho → Receber, na mesma rede Wi-Fi.'**
  String get netNearbyHint;

  /// No description provided for @netNoFilesChosenHint.
  ///
  /// In pt, this message translates to:
  /// **'Toque nos tipos acima ou selecione itens em Arquivos e use Mais → Enviar para aparelho.'**
  String get netNoFilesChosenHint;

  /// No description provided for @netAndMore.
  ///
  /// In pt, this message translates to:
  /// **'e mais {count}…'**
  String netAndMore(int count);

  /// No description provided for @netReceivingFiles.
  ///
  /// In pt, this message translates to:
  /// **'Recebendo arquivos'**
  String get netReceivingFiles;

  /// No description provided for @netReceivedCount.
  ///
  /// In pt, this message translates to:
  /// **'Recebidos {count} de {peer}'**
  String netReceivedCount(int count, String peer);

  /// No description provided for @netNotVisible.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível ficar visível na rede: {error}'**
  String netNotVisible(String error);

  /// No description provided for @netReceiveTitle.
  ///
  /// In pt, this message translates to:
  /// **'Receber de {peer}?'**
  String netReceiveTitle(String peer);

  /// No description provided for @netAccept.
  ///
  /// In pt, this message translates to:
  /// **'Aceitar'**
  String get netAccept;

  /// No description provided for @netDecline.
  ///
  /// In pt, this message translates to:
  /// **'Recusar'**
  String get netDecline;

  /// No description provided for @netReceivingFrom.
  ///
  /// In pt, this message translates to:
  /// **'Recebendo de {peer}…'**
  String netReceivingFrom(String peer);

  /// No description provided for @netPreparing.
  ///
  /// In pt, this message translates to:
  /// **'Preparando…'**
  String get netPreparing;

  /// No description provided for @netVisibleAs.
  ///
  /// In pt, this message translates to:
  /// **'Visível como \"{name}\"'**
  String netVisibleAs(String name);

  /// No description provided for @netReceiveHint.
  ///
  /// In pt, this message translates to:
  /// **'Mantenha esta tela aberta. Você confirma cada envio antes de receber.\nOs arquivos vão para {folder}.'**
  String netReceiveHint(String folder);

  /// No description provided for @netWifiNoticeApp.
  ///
  /// In pt, this message translates to:
  /// **'Compartilhando o Nexa por Wi-Fi'**
  String get netWifiNoticeApp;

  /// No description provided for @netWifiNotice.
  ///
  /// In pt, this message translates to:
  /// **'Compartilhamento por Wi-Fi ligado'**
  String get netWifiNotice;

  /// No description provided for @netApkNotFound.
  ///
  /// In pt, this message translates to:
  /// **'APK do app não encontrado'**
  String get netApkNotFound;

  /// No description provided for @netWifiNeeded.
  ///
  /// In pt, this message translates to:
  /// **'Conecte-se a uma rede Wi-Fi para compartilhar.'**
  String get netWifiNeeded;

  /// No description provided for @netWifiTitle.
  ///
  /// In pt, this message translates to:
  /// **'Transferir por Wi-Fi'**
  String get netWifiTitle;

  /// No description provided for @netWifiIntroApp.
  ///
  /// In pt, this message translates to:
  /// **'Envie o instalador do Nexa para um celular que ainda não tem o app. Ele lê o QR na mesma rede Wi-Fi, baixa o APK e instala.'**
  String get netWifiIntroApp;

  /// No description provided for @netWifiIntro.
  ///
  /// In pt, this message translates to:
  /// **'Compartilhe \"{folder}\" com qualquer computador ou celular na mesma rede.'**
  String netWifiIntro(String folder);

  /// No description provided for @netWifiScanQr.
  ///
  /// In pt, this message translates to:
  /// **'Leia o QR ou abra no navegador do outro celular:'**
  String get netWifiScanQr;

  /// No description provided for @netWifiOpenBrowser.
  ///
  /// In pt, this message translates to:
  /// **'Abra no navegador do outro aparelho:'**
  String get netWifiOpenBrowser;

  /// No description provided for @netAddressCopied.
  ///
  /// In pt, this message translates to:
  /// **'Endereço copiado'**
  String get netAddressCopied;

  /// No description provided for @netCopyAddress.
  ///
  /// In pt, this message translates to:
  /// **'Copiar endereço'**
  String get netCopyAddress;

  /// No description provided for @netStopSharing.
  ///
  /// In pt, this message translates to:
  /// **'Parar compartilhamento'**
  String get netStopSharing;

  /// No description provided for @netStartSharing.
  ///
  /// In pt, this message translates to:
  /// **'Iniciar compartilhamento'**
  String get netStartSharing;

  /// No description provided for @netPrivate.
  ///
  /// In pt, this message translates to:
  /// **'Privado por padrão'**
  String get netPrivate;

  /// No description provided for @netPrivateHint.
  ///
  /// In pt, this message translates to:
  /// **'O endereço tem um código aleatório novo a cada início, só funciona na sua rede e o servidor desliga ao sair desta tela.'**
  String get netPrivateHint;

  /// No description provided for @netNoScreenLock.
  ///
  /// In pt, this message translates to:
  /// **'O aparelho não tem bloqueio de tela: servidores abrem sem desbloqueio.'**
  String get netNoScreenLock;

  /// No description provided for @netUnlockReason.
  ///
  /// In pt, this message translates to:
  /// **'Desbloquear para abrir o servidor'**
  String get netUnlockReason;

  /// No description provided for @netUnlockCancelled.
  ///
  /// In pt, this message translates to:
  /// **'Desbloqueio cancelado'**
  String get netUnlockCancelled;

  /// No description provided for @netConnectFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao conectar: {error}'**
  String netConnectFailed(String error);

  /// No description provided for @netTitle.
  ///
  /// In pt, this message translates to:
  /// **'Rede'**
  String get netTitle;

  /// No description provided for @netAddServer.
  ///
  /// In pt, this message translates to:
  /// **'Adicionar servidor'**
  String get netAddServer;

  /// No description provided for @netSectionTransfer.
  ///
  /// In pt, this message translates to:
  /// **'Transferir e fazer backup'**
  String get netSectionTransfer;

  /// No description provided for @netNearbySubtitle.
  ///
  /// In pt, this message translates to:
  /// **'Para outro celular ou PC com o Nexa, na mesma rede Wi-Fi.'**
  String get netNearbySubtitle;

  /// No description provided for @netAutoBackupSubtitle.
  ///
  /// In pt, this message translates to:
  /// **'Envia fotos e pastas sozinho para um servidor seu.'**
  String get netAutoBackupSubtitle;

  /// No description provided for @netFtpSubtitle.
  ///
  /// In pt, this message translates to:
  /// **'Abra a pasta no Explorador do Windows ou no FileZilla.'**
  String get netFtpSubtitle;

  /// No description provided for @netSectionServers.
  ///
  /// In pt, this message translates to:
  /// **'Servidores e nuvens'**
  String get netSectionServers;

  /// No description provided for @netNoServers.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum servidor salvo'**
  String get netNoServers;

  /// No description provided for @netNoServersHint.
  ///
  /// In pt, this message translates to:
  /// **'Conecte um PC, NAS ou nuvem por SFTP, WebDAV (Nextcloud), SMB, FTP ou S3.'**
  String get netNoServersHint;

  /// No description provided for @netServerOptions.
  ///
  /// In pt, this message translates to:
  /// **'Opções do servidor'**
  String get netServerOptions;

  /// No description provided for @netPasswordForgotten.
  ///
  /// In pt, this message translates to:
  /// **'Senha esquecida'**
  String get netPasswordForgotten;

  /// No description provided for @netEdit.
  ///
  /// In pt, this message translates to:
  /// **'Editar'**
  String get netEdit;

  /// No description provided for @netForgetPassword.
  ///
  /// In pt, this message translates to:
  /// **'Esquecer senha'**
  String get netForgetPassword;

  /// No description provided for @netPasswordNote.
  ///
  /// In pt, this message translates to:
  /// **'A senha fica no cofre criptografado do sistema depois da primeira conexão; use \"Esquecer senha\" para apagá-la. O suporte a SMB ainda é experimental.'**
  String get netPasswordNote;

  /// No description provided for @netWifiSubtitle.
  ///
  /// In pt, this message translates to:
  /// **'Abra a pasta atual de Arquivos no navegador do PC, sem cabo.'**
  String get netWifiSubtitle;

  /// No description provided for @netHostChangedTitle.
  ///
  /// In pt, this message translates to:
  /// **'A identidade do servidor mudou'**
  String get netHostChangedTitle;

  /// No description provided for @netHostChangedMessage.
  ///
  /// In pt, this message translates to:
  /// **'A conexão foi bloqueada. Isso acontece quando o servidor é reinstalado, mas também pode ser alguém se passando por ele.\n\nEsperado: {expected}\nRecebido: {received}\n\nSe a mudança for legítima, remova e adicione o servidor de novo.'**
  String netHostChangedMessage(String expected, String received);

  /// No description provided for @netGotIt.
  ///
  /// In pt, this message translates to:
  /// **'Entendi'**
  String get netGotIt;

  /// No description provided for @netFirstConnection.
  ///
  /// In pt, this message translates to:
  /// **'Primeira conexão com {host}'**
  String netFirstConnection(String host);

  /// No description provided for @netCheckFingerprint.
  ///
  /// In pt, this message translates to:
  /// **'Confira se a impressão digital abaixo é a do seu servidor:\n\n{fingerprint}\n\nSó perguntamos na primeira vez. Se ela mudar, a conexão é bloqueada.'**
  String netCheckFingerprint(String fingerprint);

  /// No description provided for @netTrustConnect.
  ///
  /// In pt, this message translates to:
  /// **'Confiar e conectar'**
  String get netTrustConnect;

  /// No description provided for @netPresetNextcloud.
  ///
  /// In pt, this message translates to:
  /// **'https://SEU-SERVIDOR/remote.php/dav/files/USUARIO/'**
  String get netPresetNextcloud;

  /// No description provided for @netPresetR2.
  ///
  /// In pt, this message translates to:
  /// **'https://ID-DA-CONTA.r2.cloudflarestorage.com/BUCKET'**
  String get netPresetR2;

  /// No description provided for @netNewServer.
  ///
  /// In pt, this message translates to:
  /// **'Novo servidor'**
  String get netNewServer;

  /// No description provided for @netEditServer.
  ///
  /// In pt, this message translates to:
  /// **'Editar servidor'**
  String get netEditServer;

  /// No description provided for @netSftpHint.
  ///
  /// In pt, this message translates to:
  /// **'Servidores Linux, Raspberry Pi, NAS e VPS (SSH). Criptografado.'**
  String get netSftpHint;

  /// No description provided for @netWebdavHint.
  ///
  /// In pt, this message translates to:
  /// **'Nextcloud, ownCloud, NAS e serviços com WebDAV. Use https.'**
  String get netWebdavHint;

  /// No description provided for @netSmbHint.
  ///
  /// In pt, this message translates to:
  /// **'Pastas compartilhadas do Windows (experimental).'**
  String get netSmbHint;

  /// No description provided for @netFtpPlainHint.
  ///
  /// In pt, this message translates to:
  /// **'FTP comum.'**
  String get netFtpPlainHint;

  /// No description provided for @netFtpTlsHint.
  ///
  /// In pt, this message translates to:
  /// **'FTP com TLS: criptografado, mas o certificado do servidor não é conferido.'**
  String get netFtpTlsHint;

  /// No description provided for @netS3Hint.
  ///
  /// In pt, this message translates to:
  /// **'Amazon S3, Cloudflare R2, Backblaze B2, Wasabi ou MinIO. Usuário = chave de acesso.'**
  String get netS3Hint;

  /// No description provided for @netGdriveHint.
  ///
  /// In pt, this message translates to:
  /// **'Ao salvar, abre o login da sua conta Google.'**
  String get netGdriveHint;

  /// No description provided for @netAddressWebdav.
  ///
  /// In pt, this message translates to:
  /// **'Endereço WebDAV (ex.: https://nuvem.com/remote.php/dav/files/usuario/)'**
  String get netAddressWebdav;

  /// No description provided for @netAddressS3.
  ///
  /// In pt, this message translates to:
  /// **'Endereço (ex.: s3.sa-east-1.amazonaws.com ou …/meu-bucket)'**
  String get netAddressS3;

  /// No description provided for @netAddressExample.
  ///
  /// In pt, this message translates to:
  /// **'Endereço (ex.: 192.168.0.10)'**
  String get netAddressExample;

  /// No description provided for @netPortDefault.
  ///
  /// In pt, this message translates to:
  /// **'Porta (padrão {port})'**
  String netPortDefault(String port);

  /// No description provided for @netAccessKey.
  ///
  /// In pt, this message translates to:
  /// **'Chave de acesso (Access Key ID)'**
  String get netAccessKey;

  /// No description provided for @netEncryption.
  ///
  /// In pt, this message translates to:
  /// **'Criptografia'**
  String get netEncryption;

  /// No description provided for @netEncryptionNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma'**
  String get netEncryptionNone;

  /// No description provided for @netTlsExplicit.
  ///
  /// In pt, this message translates to:
  /// **'TLS explícito (FTPES)'**
  String get netTlsExplicit;

  /// No description provided for @netTlsImplicit.
  ///
  /// In pt, this message translates to:
  /// **'TLS implícito (FTPS)'**
  String get netTlsImplicit;

  /// No description provided for @netActiveMode.
  ///
  /// In pt, this message translates to:
  /// **'Modo ativo'**
  String get netActiveMode;

  /// No description provided for @netActiveModeHint.
  ///
  /// In pt, this message translates to:
  /// **'Use só se o modo passivo (padrão) não listar as pastas.'**
  String get netActiveModeHint;

  /// No description provided for @netDomain.
  ///
  /// In pt, this message translates to:
  /// **'Domínio ou grupo de trabalho (opcional)'**
  String get netDomain;

  /// No description provided for @netKeyLogin.
  ///
  /// In pt, this message translates to:
  /// **'Entrar com chave privada'**
  String get netKeyLogin;

  /// No description provided for @netKeyLoginHint.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo PEM ou OpenSSH (id_rsa, id_ed25519…).'**
  String get netKeyLoginHint;

  /// No description provided for @netKeyChosen.
  ///
  /// In pt, this message translates to:
  /// **'Chave escolhida'**
  String get netKeyChosen;

  /// No description provided for @netKeySaved.
  ///
  /// In pt, this message translates to:
  /// **'Chave salva no cofre'**
  String get netKeySaved;

  /// No description provided for @netKeyNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma chave escolhida'**
  String get netKeyNone;

  /// No description provided for @netChoose.
  ///
  /// In pt, this message translates to:
  /// **'Escolher…'**
  String get netChoose;

  /// No description provided for @netNickname.
  ///
  /// In pt, this message translates to:
  /// **'Apelido (opcional)'**
  String get netNickname;

  /// No description provided for @netKeySaveFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível guardar a chave no cofre: {error}'**
  String netKeySaveFailed(String error);

  /// No description provided for @netKeyFileTitle.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo da chave privada'**
  String get netKeyFileTitle;

  /// No description provided for @netKeyTooLarge.
  ///
  /// In pt, this message translates to:
  /// **'grande demais para uma chave'**
  String get netKeyTooLarge;

  /// No description provided for @netKeyInvalid.
  ///
  /// In pt, this message translates to:
  /// **'Esse arquivo não é uma chave privada SSH (PEM ou OpenSSH): {error}'**
  String netKeyInvalid(String error);

  /// No description provided for @netGoogleLoginFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível entrar no Google: {error}'**
  String netGoogleLoginFailed(String error);

  /// No description provided for @netGoogleOneAccount.
  ///
  /// In pt, this message translates to:
  /// **'No Android, o Nexa usa uma conta Google por vez. Remova a atual para trocar.'**
  String get netGoogleOneAccount;

  /// No description provided for @netDriveFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao acessar o Google Drive: {error}'**
  String netDriveFailed(String error);

  /// No description provided for @netKeyPasswordTitle.
  ///
  /// In pt, this message translates to:
  /// **'Senha da chave privada'**
  String get netKeyPasswordTitle;

  /// No description provided for @netKeyPassword.
  ///
  /// In pt, this message translates to:
  /// **'Senha da chave'**
  String get netKeyPassword;

  /// No description provided for @netConnect.
  ///
  /// In pt, this message translates to:
  /// **'Conectar'**
  String get netConnect;

  /// No description provided for @netSecretKey.
  ///
  /// In pt, this message translates to:
  /// **'Chave secreta'**
  String get netSecretKey;

  /// No description provided for @netAccessPassword.
  ///
  /// In pt, this message translates to:
  /// **'Senha de acesso'**
  String get netAccessPassword;

  /// No description provided for @netPasswordOptional.
  ///
  /// In pt, this message translates to:
  /// **'Senha (deixe vazio se não houver)'**
  String get netPasswordOptional;

  /// No description provided for @netErrorWith.
  ///
  /// In pt, this message translates to:
  /// **'Erro: {error}'**
  String netErrorWith(String error);

  /// No description provided for @netDownloadedTo.
  ///
  /// In pt, this message translates to:
  /// **'Baixado em {folder}'**
  String netDownloadedTo(String folder);

  /// No description provided for @netOpeningName.
  ///
  /// In pt, this message translates to:
  /// **'Abrindo {name}'**
  String netOpeningName(String name);

  /// No description provided for @netFileChangedTitle.
  ///
  /// In pt, this message translates to:
  /// **'O arquivo foi alterado. Enviar a nova versão para o servidor?'**
  String get netFileChangedTitle;

  /// No description provided for @netFileChangedMessage.
  ///
  /// In pt, this message translates to:
  /// **'{name} será substituído em {folder}.'**
  String netFileChangedMessage(String name, String folder);

  /// No description provided for @netUpload.
  ///
  /// In pt, this message translates to:
  /// **'Enviar'**
  String get netUpload;

  /// No description provided for @netNewVersionSent.
  ///
  /// In pt, this message translates to:
  /// **'Nova versão enviada'**
  String get netNewVersionSent;

  /// No description provided for @netCopyFirst.
  ///
  /// In pt, this message translates to:
  /// **'Copie arquivos na aba Arquivos e volte aqui para enviar.'**
  String get netCopyFirst;

  /// No description provided for @netFilesUploaded.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} arquivos enviados} =1{{count} arquivo enviado} other{{count} arquivos enviados}}'**
  String netFilesUploaded(int count);

  /// No description provided for @netNewRemoteFolder.
  ///
  /// In pt, this message translates to:
  /// **'Nova pasta remota'**
  String get netNewRemoteFolder;

  /// No description provided for @netCreate.
  ///
  /// In pt, this message translates to:
  /// **'Criar'**
  String get netCreate;

  /// No description provided for @netFolderCreated.
  ///
  /// In pt, this message translates to:
  /// **'Pasta criada'**
  String get netFolderCreated;

  /// No description provided for @netRenamed.
  ///
  /// In pt, this message translates to:
  /// **'Renomeado'**
  String get netRenamed;

  /// No description provided for @netDeleteRemoteTitle.
  ///
  /// In pt, this message translates to:
  /// **'Excluir no servidor?'**
  String get netDeleteRemoteTitle;

  /// No description provided for @netDeleted.
  ///
  /// In pt, this message translates to:
  /// **'Excluído'**
  String get netDeleted;

  /// No description provided for @netUploadCopied.
  ///
  /// In pt, this message translates to:
  /// **'Enviar copiados'**
  String get netUploadCopied;

  /// No description provided for @netSyncWithOpen.
  ///
  /// In pt, this message translates to:
  /// **'Sincronizar com a pasta aberta em Arquivos'**
  String get netSyncWithOpen;

  /// No description provided for @netServerError.
  ///
  /// In pt, this message translates to:
  /// **'Erro no servidor'**
  String get netServerError;

  /// No description provided for @netOpenInOther.
  ///
  /// In pt, this message translates to:
  /// **'Abrir em outro app'**
  String get netOpenInOther;

  /// No description provided for @netDownload.
  ///
  /// In pt, this message translates to:
  /// **'Baixar'**
  String get netDownload;

  /// No description provided for @browserNoPermission.
  ///
  /// In pt, this message translates to:
  /// **'Sem permissão para abrir esta pasta.'**
  String get browserNoPermission;

  /// No description provided for @browserCannotOpen.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir: {message}'**
  String browserCannotOpen(String message);

  /// No description provided for @browserCreate.
  ///
  /// In pt, this message translates to:
  /// **'Criar'**
  String get browserCreate;

  /// No description provided for @browserFilterHint.
  ///
  /// In pt, this message translates to:
  /// **'Filtrar nesta pasta…'**
  String get browserFilterHint;

  /// No description provided for @browserSearchSubfolders.
  ///
  /// In pt, this message translates to:
  /// **'Buscar o nome nas subpastas'**
  String get browserSearchSubfolders;

  /// No description provided for @browserSearchContent.
  ///
  /// In pt, this message translates to:
  /// **'Buscar dentro dos arquivos de texto'**
  String get browserSearchContent;

  /// No description provided for @browserSearch.
  ///
  /// In pt, this message translates to:
  /// **'Buscar'**
  String get browserSearch;

  /// No description provided for @browserViewMode.
  ///
  /// In pt, this message translates to:
  /// **'Modo de exibição'**
  String get browserViewMode;

  /// No description provided for @browserMoreOptions.
  ///
  /// In pt, this message translates to:
  /// **'Mais opções'**
  String get browserMoreOptions;

  /// No description provided for @browserForward.
  ///
  /// In pt, this message translates to:
  /// **'Avançar'**
  String get browserForward;

  /// No description provided for @browserRecentFolders.
  ///
  /// In pt, this message translates to:
  /// **'Pastas recentes'**
  String get browserRecentFolders;

  /// No description provided for @browserNewWindow.
  ///
  /// In pt, this message translates to:
  /// **'Nova janela'**
  String get browserNewWindow;

  /// No description provided for @browserWindowsCount.
  ///
  /// In pt, this message translates to:
  /// **'Janelas ({count})'**
  String browserWindowsCount(int count);

  /// No description provided for @browserRemoveBookmark.
  ///
  /// In pt, this message translates to:
  /// **'Remover dos favoritos'**
  String get browserRemoveBookmark;

  /// No description provided for @browserAddBookmark.
  ///
  /// In pt, this message translates to:
  /// **'Adicionar aos favoritos'**
  String get browserAddBookmark;

  /// No description provided for @browserShowHidden.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar ocultos'**
  String get browserShowHidden;

  /// No description provided for @browserClipboard.
  ///
  /// In pt, this message translates to:
  /// **'Área de transferência'**
  String get browserClipboard;

  /// No description provided for @browserSelectAll.
  ///
  /// In pt, this message translates to:
  /// **'Selecionar tudo'**
  String get browserSelectAll;

  /// No description provided for @browserInvertSelection.
  ///
  /// In pt, this message translates to:
  /// **'Inverter seleção'**
  String get browserInvertSelection;

  /// No description provided for @browserNoRecentFolders.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma pasta visitada ainda'**
  String get browserNoRecentFolders;

  /// No description provided for @browserNewFolder.
  ///
  /// In pt, this message translates to:
  /// **'Nova pasta'**
  String get browserNewFolder;

  /// No description provided for @browserNewTextFile.
  ///
  /// In pt, this message translates to:
  /// **'Novo arquivo de texto'**
  String get browserNewTextFile;

  /// No description provided for @browserNewWordDoc.
  ///
  /// In pt, this message translates to:
  /// **'Novo documento do Word (.docx)'**
  String get browserNewWordDoc;

  /// No description provided for @browserNewDocument.
  ///
  /// In pt, this message translates to:
  /// **'Novo documento'**
  String get browserNewDocument;

  /// No description provided for @browserNewDocumentFileName.
  ///
  /// In pt, this message translates to:
  /// **'Documento.docx'**
  String get browserNewDocumentFileName;

  /// No description provided for @browserGoToParent.
  ///
  /// In pt, this message translates to:
  /// **'Voltar para a pasta acima'**
  String get browserGoToParent;

  /// No description provided for @browserEmptyFolder.
  ///
  /// In pt, this message translates to:
  /// **'Pasta vazia'**
  String get browserEmptyFolder;

  /// No description provided for @browserNothingFound.
  ///
  /// In pt, this message translates to:
  /// **'Nada encontrado nesta pasta'**
  String get browserNothingFound;

  /// No description provided for @browserWindows.
  ///
  /// In pt, this message translates to:
  /// **'Janelas'**
  String get browserWindows;

  /// No description provided for @browserPasteToMove.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} itens para mover} =1{{count} item para mover} other{{count} itens para mover}}'**
  String browserPasteToMove(int count);

  /// No description provided for @browserPasteToCopy.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} itens para copiar} =1{{count} item para copiar} other{{count} itens para copiar}}'**
  String browserPasteToCopy(int count);

  /// No description provided for @browserPasteHere.
  ///
  /// In pt, this message translates to:
  /// **'Colar aqui'**
  String get browserPasteHere;

  /// No description provided for @browserSortDate.
  ///
  /// In pt, this message translates to:
  /// **'Data'**
  String get browserSortDate;

  /// No description provided for @browserSortType.
  ///
  /// In pt, this message translates to:
  /// **'Tipo'**
  String get browserSortType;

  /// No description provided for @browserSort.
  ///
  /// In pt, this message translates to:
  /// **'Ordenar'**
  String get browserSort;

  /// No description provided for @browserSortDescending.
  ///
  /// In pt, this message translates to:
  /// **'Ordem decrescente'**
  String get browserSortDescending;

  /// No description provided for @browserCut.
  ///
  /// In pt, this message translates to:
  /// **'Recortar'**
  String get browserCut;

  /// No description provided for @browserSend.
  ///
  /// In pt, this message translates to:
  /// **'Enviar'**
  String get browserSend;

  /// No description provided for @browserMore.
  ///
  /// In pt, this message translates to:
  /// **'Mais'**
  String get browserMore;

  /// No description provided for @browserPlayInOrder.
  ///
  /// In pt, this message translates to:
  /// **'Tocar em sequência'**
  String get browserPlayInOrder;

  /// No description provided for @videoNewBadge.
  ///
  /// In pt, this message translates to:
  /// **'NOVO'**
  String get videoNewBadge;

  /// No description provided for @musicArtists.
  ///
  /// In pt, this message translates to:
  /// **'Artistas'**
  String get musicArtists;

  /// No description provided for @musicAlbums.
  ///
  /// In pt, this message translates to:
  /// **'Álbuns de música'**
  String get musicAlbums;

  /// No description provided for @musicUnknown.
  ///
  /// In pt, this message translates to:
  /// **'Desconhecido'**
  String get musicUnknown;

  /// No description provided for @musicPlayAll.
  ///
  /// In pt, this message translates to:
  /// **'Tocar tudo'**
  String get musicPlayAll;

  /// No description provided for @musicEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma música encontrada'**
  String get musicEmpty;

  /// No description provided for @musicSongs.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 música} other{{count} músicas}}'**
  String musicSongs(int count);

  /// No description provided for @browserSelectRange.
  ///
  /// In pt, this message translates to:
  /// **'Selecionar intervalo'**
  String get browserSelectRange;

  /// No description provided for @browserSelectRangeHint.
  ///
  /// In pt, this message translates to:
  /// **'Marca tudo entre o primeiro e o último selecionado'**
  String get browserSelectRangeHint;

  /// No description provided for @browserSendToDevice.
  ///
  /// In pt, this message translates to:
  /// **'Enviar para aparelho'**
  String get browserSendToDevice;

  /// No description provided for @browserBatchRename.
  ///
  /// In pt, this message translates to:
  /// **'Renomear em lote'**
  String get browserBatchRename;

  /// No description provided for @browserCompressZip7z.
  ///
  /// In pt, this message translates to:
  /// **'Compactar (ZIP/7z)'**
  String get browserCompressZip7z;

  /// No description provided for @browserMergePdfs.
  ///
  /// In pt, this message translates to:
  /// **'Juntar PDFs'**
  String get browserMergePdfs;

  /// No description provided for @browserMergeVideos.
  ///
  /// In pt, this message translates to:
  /// **'Juntar vídeos'**
  String get browserMergeVideos;

  /// No description provided for @browserInListOrder.
  ///
  /// In pt, this message translates to:
  /// **'Na ordem da lista'**
  String get browserInListOrder;

  /// No description provided for @browserImagesToPdf.
  ///
  /// In pt, this message translates to:
  /// **'Criar PDF com as imagens'**
  String get browserImagesToPdf;

  /// No description provided for @browserMoveToVault.
  ///
  /// In pt, this message translates to:
  /// **'Mover para o cofre'**
  String get browserMoveToVault;

  /// No description provided for @browserHideFromList.
  ///
  /// In pt, this message translates to:
  /// **'Ocultar da lista'**
  String get browserHideFromList;

  /// No description provided for @browserHideFromListHint.
  ///
  /// In pt, this message translates to:
  /// **'Some do navegador sem renomear'**
  String get browserHideFromListHint;

  /// No description provided for @browserPinned.
  ///
  /// In pt, this message translates to:
  /// **'Fixado'**
  String get browserPinned;

  /// No description provided for @browserOptions.
  ///
  /// In pt, this message translates to:
  /// **'Opções'**
  String get browserOptions;

  /// No description provided for @browserFullStorageAnalysis.
  ///
  /// In pt, this message translates to:
  /// **'Análise completa do armazenamento'**
  String get browserFullStorageAnalysis;

  /// No description provided for @browserClipboardHint.
  ///
  /// In pt, this message translates to:
  /// **'Toque num conjunto para colar nesta pasta'**
  String get browserClipboardHint;

  /// No description provided for @browserClipCut.
  ///
  /// In pt, this message translates to:
  /// **'Recortado'**
  String get browserClipCut;

  /// No description provided for @browserClipCopied.
  ///
  /// In pt, this message translates to:
  /// **'Copiado'**
  String get browserClipCopied;

  /// No description provided for @browserClipGone.
  ///
  /// In pt, this message translates to:
  /// **'Esses itens não existem mais no lugar de origem'**
  String get browserClipGone;

  /// No description provided for @browserPasteIntoItself.
  ///
  /// In pt, this message translates to:
  /// **'Não dá para colar uma pasta dentro dela mesma'**
  String get browserPasteIntoItself;

  /// No description provided for @browserMoveToTitle.
  ///
  /// In pt, this message translates to:
  /// **'Mover para'**
  String get browserMoveToTitle;

  /// No description provided for @browserCopyToTitle.
  ///
  /// In pt, this message translates to:
  /// **'Copiar para'**
  String get browserCopyToTitle;

  /// No description provided for @browserMoveHere.
  ///
  /// In pt, this message translates to:
  /// **'Mover aqui'**
  String get browserMoveHere;

  /// No description provided for @browserCopyHere.
  ///
  /// In pt, this message translates to:
  /// **'Copiar aqui'**
  String get browserCopyHere;

  /// No description provided for @browserPutIntoItself.
  ///
  /// In pt, this message translates to:
  /// **'Não dá para colocar uma pasta dentro dela mesma'**
  String get browserPutIntoItself;

  /// No description provided for @browserAlreadyHere.
  ///
  /// In pt, this message translates to:
  /// **'Já está nesta pasta'**
  String get browserAlreadyHere;

  /// No description provided for @browserHiddenMarked.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} itens marcados — some quando \"Mostrar ocultos\" estiver desligado} =1{{count} item marcado — some quando \"Mostrar ocultos\" estiver desligado} other{{count} itens marcados — some quando \"Mostrar ocultos\" estiver desligado}}'**
  String browserHiddenMarked(int count);

  /// No description provided for @browserHiddenFromList.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} itens ocultos da lista · Configurações › Itens ocultos} =1{{count} item oculto da lista · Configurações › Itens ocultos} other{{count} itens ocultos da lista · Configurações › Itens ocultos}}'**
  String browserHiddenFromList(int count);

  /// No description provided for @browserPathCopied.
  ///
  /// In pt, this message translates to:
  /// **'Caminho copiado'**
  String get browserPathCopied;

  /// No description provided for @browserExtractTo.
  ///
  /// In pt, this message translates to:
  /// **'Extrair para'**
  String get browserExtractTo;

  /// No description provided for @browserExtractHere.
  ///
  /// In pt, this message translates to:
  /// **'Extrair aqui'**
  String get browserExtractHere;

  /// No description provided for @browserSetAsFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir o \"Usar como\": {message}'**
  String browserSetAsFailed(String message);

  /// No description provided for @browserNoShortcuts.
  ///
  /// In pt, this message translates to:
  /// **'O launcher deste aparelho não aceita atalhos'**
  String get browserNoShortcuts;

  /// No description provided for @browserOpenAsText.
  ///
  /// In pt, this message translates to:
  /// **'Texto'**
  String get browserOpenAsText;

  /// No description provided for @browserOpenAsImage.
  ///
  /// In pt, this message translates to:
  /// **'Imagem'**
  String get browserOpenAsImage;

  /// No description provided for @browserOpenAsVideo.
  ///
  /// In pt, this message translates to:
  /// **'Vídeo'**
  String get browserOpenAsVideo;

  /// No description provided for @browserOpenAsAudio.
  ///
  /// In pt, this message translates to:
  /// **'Áudio'**
  String get browserOpenAsAudio;

  /// No description provided for @browserOpenAsOtherApp.
  ///
  /// In pt, this message translates to:
  /// **'Outro app…'**
  String get browserOpenAsOtherApp;

  /// No description provided for @browserApkNotInstalled.
  ///
  /// In pt, this message translates to:
  /// **'Não instalado'**
  String get browserApkNotInstalled;

  /// No description provided for @browserApkInstalled.
  ///
  /// In pt, this message translates to:
  /// **'Instalado'**
  String get browserApkInstalled;

  /// No description provided for @browserApkInstalledVersion.
  ///
  /// In pt, this message translates to:
  /// **'Instalado ({version})'**
  String browserApkInstalledVersion(String version);

  /// No description provided for @browserCloseOthers.
  ///
  /// In pt, this message translates to:
  /// **'Fechar as outras'**
  String get browserCloseOthers;

  /// No description provided for @browserStartupWindows.
  ///
  /// In pt, this message translates to:
  /// **'Janelas ao iniciar'**
  String get browserStartupWindows;

  /// No description provided for @browserStartupKeepSnack.
  ///
  /// In pt, this message translates to:
  /// **'Estas janelas abrem ao iniciar o app'**
  String get browserStartupKeepSnack;

  /// No description provided for @browserStartupLastSnack.
  ///
  /// In pt, this message translates to:
  /// **'Ao iniciar, reabre as janelas da última vez'**
  String get browserStartupLastSnack;

  /// No description provided for @browserStartupKeep.
  ///
  /// In pt, this message translates to:
  /// **'Abrir estas janelas ao iniciar'**
  String get browserStartupKeep;

  /// No description provided for @browserStartupLast.
  ///
  /// In pt, this message translates to:
  /// **'Reabrir as da última vez ao iniciar'**
  String get browserStartupLast;

  /// No description provided for @browserCloseWindow.
  ///
  /// In pt, this message translates to:
  /// **'Fechar janela'**
  String get browserCloseWindow;

  /// No description provided for @browserKeyboardShortcuts.
  ///
  /// In pt, this message translates to:
  /// **'Atalhos de teclado'**
  String get browserKeyboardShortcuts;

  /// No description provided for @browserKeyDeleteForever.
  ///
  /// In pt, this message translates to:
  /// **'Excluir sem passar pela lixeira'**
  String get browserKeyDeleteForever;

  /// No description provided for @browserKeySwitchWindow.
  ///
  /// In pt, this message translates to:
  /// **'Janela seguinte / anterior'**
  String get browserKeySwitchWindow;

  /// No description provided for @browserKeyClearSelection.
  ///
  /// In pt, this message translates to:
  /// **'Limpar seleção ou fechar a busca'**
  String get browserKeyClearSelection;

  /// No description provided for @browserKeyOpenSelected.
  ///
  /// In pt, this message translates to:
  /// **'Abrir o item selecionado'**
  String get browserKeyOpenSelected;

  /// No description provided for @browserKeyClickSelect.
  ///
  /// In pt, this message translates to:
  /// **'Ctrl+clique marca um a um; Shift+clique marca o intervalo'**
  String get browserKeyClickSelect;

  /// No description provided for @browserKeyMouseButtons.
  ///
  /// In pt, this message translates to:
  /// **'Botões laterais do mouse: voltar e avançar'**
  String get browserKeyMouseButtons;

  /// No description provided for @browserKeyDrop.
  ///
  /// In pt, this message translates to:
  /// **'Arraste arquivos do sistema para cá para copiá-los'**
  String get browserKeyDrop;

  /// No description provided for @browserDropHere.
  ///
  /// In pt, this message translates to:
  /// **'Solte para copiar para esta pasta'**
  String get browserDropHere;

  /// No description provided for @browserDetailType.
  ///
  /// In pt, this message translates to:
  /// **'Tipo'**
  String get browserDetailType;

  /// No description provided for @browserDetailFolder.
  ///
  /// In pt, this message translates to:
  /// **'Pasta'**
  String get browserDetailFolder;

  /// No description provided for @browserDetailContains.
  ///
  /// In pt, this message translates to:
  /// **'Contém'**
  String get browserDetailContains;

  /// No description provided for @browserAndJoin.
  ///
  /// In pt, this message translates to:
  /// **'{first} e {second}'**
  String browserAndJoin(String first, String second);

  /// No description provided for @browserFilesInSubfolders.
  ///
  /// In pt, this message translates to:
  /// **'{files} em {subfolders}'**
  String browserFilesInSubfolders(String files, String subfolders);

  /// No description provided for @browserDetailModified.
  ///
  /// In pt, this message translates to:
  /// **'Modificado'**
  String get browserDetailModified;

  /// No description provided for @browserAnalyzeFolder.
  ///
  /// In pt, this message translates to:
  /// **'Analisar pasta'**
  String get browserAnalyzeFolder;

  /// No description provided for @browserDetailSelected.
  ///
  /// In pt, this message translates to:
  /// **'Selecionados'**
  String get browserDetailSelected;

  /// No description provided for @browserDetailTotalSize.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho total'**
  String get browserDetailTotalSize;

  /// No description provided for @browserDetailInTotal.
  ///
  /// In pt, this message translates to:
  /// **'Ao todo'**
  String get browserDetailInTotal;

  /// No description provided for @browserDetailPath.
  ///
  /// In pt, this message translates to:
  /// **'Caminho'**
  String get browserDetailPath;

  /// No description provided for @browserCalculating.
  ///
  /// In pt, this message translates to:
  /// **'Calculando…'**
  String get browserCalculating;

  /// No description provided for @browserUnavailable.
  ///
  /// In pt, this message translates to:
  /// **'Indisponível'**
  String get browserUnavailable;

  /// No description provided for @browserDetailCreated.
  ///
  /// In pt, this message translates to:
  /// **'Criado'**
  String get browserDetailCreated;

  /// No description provided for @browserDetailAccessed.
  ///
  /// In pt, this message translates to:
  /// **'Último acesso'**
  String get browserDetailAccessed;

  /// No description provided for @browserPermRead.
  ///
  /// In pt, this message translates to:
  /// **'Leitura'**
  String get browserPermRead;

  /// No description provided for @browserPermNoRead.
  ///
  /// In pt, this message translates to:
  /// **'Sem leitura'**
  String get browserPermNoRead;

  /// No description provided for @browserPermWrite.
  ///
  /// In pt, this message translates to:
  /// **'gravação'**
  String get browserPermWrite;

  /// No description provided for @browserPermReadOnly.
  ///
  /// In pt, this message translates to:
  /// **'somente leitura'**
  String get browserPermReadOnly;

  /// No description provided for @browserPermHidden.
  ///
  /// In pt, this message translates to:
  /// **'oculto'**
  String get browserPermHidden;

  /// No description provided for @browserDetailPermissions.
  ///
  /// In pt, this message translates to:
  /// **'Permissões'**
  String get browserDetailPermissions;

  /// No description provided for @browserChecking.
  ///
  /// In pt, this message translates to:
  /// **'Verificando…'**
  String get browserChecking;

  /// No description provided for @browserDetailPhoto.
  ///
  /// In pt, this message translates to:
  /// **'Foto'**
  String get browserDetailPhoto;

  /// No description provided for @browserDetailResolution.
  ///
  /// In pt, this message translates to:
  /// **'Resolução'**
  String get browserDetailResolution;

  /// No description provided for @browserDetailPhotoDate.
  ///
  /// In pt, this message translates to:
  /// **'Data da foto'**
  String get browserDetailPhotoDate;

  /// No description provided for @browserDetailMake.
  ///
  /// In pt, this message translates to:
  /// **'Fabricante'**
  String get browserDetailMake;

  /// No description provided for @browserDetailModel.
  ///
  /// In pt, this message translates to:
  /// **'Modelo'**
  String get browserDetailModel;

  /// No description provided for @browserDetailLocation.
  ///
  /// In pt, this message translates to:
  /// **'Localização'**
  String get browserDetailLocation;

  /// No description provided for @browserPhotoLocationWarning.
  ///
  /// In pt, this message translates to:
  /// **'Esta foto carrega o local onde foi tirada. Quem receber o arquivo pode ver.'**
  String get browserPhotoLocationWarning;

  /// No description provided for @browserDetailDuration.
  ///
  /// In pt, this message translates to:
  /// **'Duração'**
  String get browserDetailDuration;

  /// No description provided for @browserDetailVideoCodec.
  ///
  /// In pt, this message translates to:
  /// **'Codec de vídeo'**
  String get browserDetailVideoCodec;

  /// No description provided for @browserDetailAudioCodec.
  ///
  /// In pt, this message translates to:
  /// **'Codec de áudio'**
  String get browserDetailAudioCodec;

  /// No description provided for @browserDetailApp.
  ///
  /// In pt, this message translates to:
  /// **'Aplicativo'**
  String get browserDetailApp;

  /// No description provided for @browserDetailVersion.
  ///
  /// In pt, this message translates to:
  /// **'Versão'**
  String get browserDetailVersion;

  /// No description provided for @browserDetailPackage.
  ///
  /// In pt, this message translates to:
  /// **'Pacote'**
  String get browserDetailPackage;

  /// No description provided for @browserDetailYesVersion.
  ///
  /// In pt, this message translates to:
  /// **'Sim (versão {version})'**
  String browserDetailYesVersion(String version);

  /// No description provided for @browserNoAppToOpen.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum app instalado abre este tipo de arquivo'**
  String get browserNoAppToOpen;

  /// No description provided for @browserCannotReadFolder.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível ler a pasta: {message}'**
  String browserCannotReadFolder(String message);

  /// No description provided for @browserNothingToShare.
  ///
  /// In pt, this message translates to:
  /// **'Nada para compartilhar: a pasta está vazia'**
  String get browserNothingToShare;

  /// No description provided for @browserTooManyToShare.
  ///
  /// In pt, this message translates to:
  /// **'Mais de {limit} arquivos é demais para compartilhar de uma vez. Compacte a pasta ou use \"Enviar para aparelho\".'**
  String browserTooManyToShare(int limit);

  /// No description provided for @browserNewNoteFileName.
  ///
  /// In pt, this message translates to:
  /// **'nota.txt'**
  String get browserNewNoteFileName;

  /// No description provided for @browserQuotedName.
  ///
  /// In pt, this message translates to:
  /// **'\"{name}\"'**
  String browserQuotedName(String name);

  /// No description provided for @browserTrashConfirmTitle.
  ///
  /// In pt, this message translates to:
  /// **'Mover para a lixeira?'**
  String get browserTrashConfirmTitle;

  /// No description provided for @browserDeleteConfirmTitle.
  ///
  /// In pt, this message translates to:
  /// **'Excluir permanentemente?'**
  String get browserDeleteConfirmTitle;

  /// No description provided for @browserTrashConfirmBody.
  ///
  /// In pt, this message translates to:
  /// **'{what}: dá para restaurar pela Lixeira.'**
  String browserTrashConfirmBody(String what);

  /// No description provided for @browserDeleteConfirmBody.
  ///
  /// In pt, this message translates to:
  /// **'{what} será apagado para sempre.'**
  String browserDeleteConfirmBody(String what);

  /// No description provided for @browserMove.
  ///
  /// In pt, this message translates to:
  /// **'Mover'**
  String get browserMove;

  /// No description provided for @browserMovedToTrash.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} itens movidos para a lixeira} =1{{count} item movido para a lixeira} other{{count} itens movidos para a lixeira}}'**
  String browserMovedToTrash(int count);

  /// No description provided for @browserDeletedCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} itens excluídos} =1{{count} item excluído} other{{count} itens excluídos}}'**
  String browserDeletedCount(int count);

  /// No description provided for @browserConflicts.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} itens já existem aqui} =1{{count} item já existe aqui} other{{count} itens já existem aqui}}'**
  String browserConflicts(int count);

  /// No description provided for @browserKeepBoth.
  ///
  /// In pt, this message translates to:
  /// **'Manter os dois'**
  String get browserKeepBoth;

  /// No description provided for @browserKeepBothHint.
  ///
  /// In pt, this message translates to:
  /// **'Os novos recebem \" (1)\" no nome'**
  String get browserKeepBothHint;

  /// No description provided for @browserSkipDuplicates.
  ///
  /// In pt, this message translates to:
  /// **'Pular os repetidos'**
  String get browserSkipDuplicates;

  /// No description provided for @browserArchiveDefaultName.
  ///
  /// In pt, this message translates to:
  /// **'Arquivos'**
  String get browserArchiveDefaultName;

  /// No description provided for @browserCompressing.
  ///
  /// In pt, this message translates to:
  /// **'Compactando…'**
  String get browserCompressing;

  /// No description provided for @browserPasswordArchiveCreated.
  ///
  /// In pt, this message translates to:
  /// **'{format} protegido com senha (AES-256) criado'**
  String browserPasswordArchiveCreated(String format);

  /// No description provided for @browserPasswordTooShort.
  ///
  /// In pt, this message translates to:
  /// **'A senha precisa de pelo menos 4 caracteres'**
  String get browserPasswordTooShort;

  /// No description provided for @browserPasswordsMismatch.
  ///
  /// In pt, this message translates to:
  /// **'As senhas não conferem'**
  String get browserPasswordsMismatch;

  /// No description provided for @browserZipHint.
  ///
  /// In pt, this message translates to:
  /// **'Abre em qualquer aparelho, sem app extra.'**
  String get browserZipHint;

  /// No description provided for @browser7zHint.
  ///
  /// In pt, this message translates to:
  /// **'Arquivos menores (LZMA2). Precisa de 7-Zip ou similar para abrir.'**
  String get browser7zHint;

  /// No description provided for @browserTarHint.
  ///
  /// In pt, this message translates to:
  /// **'Junta sem comprimir; comum em Linux e backups.'**
  String get browserTarHint;

  /// No description provided for @browserCompression.
  ///
  /// In pt, this message translates to:
  /// **'Compressão'**
  String get browserCompression;

  /// No description provided for @browserProtectWithPassword.
  ///
  /// In pt, this message translates to:
  /// **'Proteger com senha'**
  String get browserProtectWithPassword;

  /// No description provided for @browserAesEncryption.
  ///
  /// In pt, this message translates to:
  /// **'Criptografia AES-256'**
  String get browserAesEncryption;

  /// No description provided for @browserPassword.
  ///
  /// In pt, this message translates to:
  /// **'Senha'**
  String get browserPassword;

  /// No description provided for @browserRepeatPassword.
  ///
  /// In pt, this message translates to:
  /// **'Repita a senha'**
  String get browserRepeatPassword;

  /// No description provided for @browserExtracting.
  ///
  /// In pt, this message translates to:
  /// **'Extraindo…'**
  String get browserExtracting;

  /// No description provided for @browserExtractedTo.
  ///
  /// In pt, this message translates to:
  /// **'Extraído em {path}'**
  String browserExtractedTo(String path);

  /// No description provided for @browserCannotExtract.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível extrair: {error}'**
  String browserCannotExtract(String error);

  /// No description provided for @browserPasswordProtected.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo protegido por senha'**
  String get browserPasswordProtected;

  /// No description provided for @browserWrongPassword.
  ///
  /// In pt, this message translates to:
  /// **'Senha incorreta'**
  String get browserWrongPassword;

  /// No description provided for @browserExtract.
  ///
  /// In pt, this message translates to:
  /// **'Extrair'**
  String get browserExtract;

  /// No description provided for @browserInProgress.
  ///
  /// In pt, this message translates to:
  /// **'Em andamento…'**
  String get browserInProgress;

  /// No description provided for @browserErrorWith.
  ///
  /// In pt, this message translates to:
  /// **'Erro: {error}'**
  String browserErrorWith(String error);

  /// No description provided for @browserOpenInNewTab.
  ///
  /// In pt, this message translates to:
  /// **'Abrir em nova aba'**
  String get browserOpenInNewTab;

  /// No description provided for @browserOpenWith.
  ///
  /// In pt, this message translates to:
  /// **'Abrir com…'**
  String get browserOpenWith;

  /// No description provided for @browserCopyPath.
  ///
  /// In pt, this message translates to:
  /// **'Copiar caminho'**
  String get browserCopyPath;

  /// No description provided for @compareTitle.
  ///
  /// In pt, this message translates to:
  /// **'Comparar pastas'**
  String get compareTitle;

  /// No description provided for @compareWith.
  ///
  /// In pt, this message translates to:
  /// **'Comparar com…'**
  String get compareWith;

  /// No description provided for @compareWithHint.
  ///
  /// In pt, this message translates to:
  /// **'Ver o que falta ou mudou na outra pasta'**
  String get compareWithHint;

  /// No description provided for @comparePickTitle.
  ///
  /// In pt, this message translates to:
  /// **'Comparar com qual pasta?'**
  String get comparePickTitle;

  /// No description provided for @compareNested.
  ///
  /// In pt, this message translates to:
  /// **'Uma pasta está dentro da outra. Escolha duas pastas separadas.'**
  String get compareNested;

  /// No description provided for @compareReading.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Lendo as pastas…} =1{Lendo as pastas… {count} item} other{Lendo as pastas… {count} itens}}'**
  String compareReading(int count);

  /// No description provided for @compareCheckingContent.
  ///
  /// In pt, this message translates to:
  /// **'Conferindo o conteúdo byte a byte. Em pastas grandes pode demorar.'**
  String get compareCheckingContent;

  /// No description provided for @compareIdentical.
  ///
  /// In pt, this message translates to:
  /// **'As pastas são iguais'**
  String get compareIdentical;

  /// No description provided for @compareSame.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhum arquivo igual} =1{{count} arquivo igual ({size})} other{{count} arquivos iguais ({size})}}'**
  String compareSame(int count, String size);

  /// No description provided for @compareBySize.
  ///
  /// In pt, this message translates to:
  /// **'Comparado pelo nome e tamanho. Para ter certeza de que nenhuma cópia está corrompida, confira o conteúdo.'**
  String get compareBySize;

  /// No description provided for @compareByContent.
  ///
  /// In pt, this message translates to:
  /// **'Conteúdo conferido byte a byte.'**
  String get compareByContent;

  /// No description provided for @compareCheckContent.
  ///
  /// In pt, this message translates to:
  /// **'Conferir conteúdo'**
  String get compareCheckContent;

  /// No description provided for @compareOnlyIn.
  ///
  /// In pt, this message translates to:
  /// **'Só em {name}'**
  String compareOnlyIn(String name);

  /// No description provided for @compareDifferent.
  ///
  /// In pt, this message translates to:
  /// **'Mesmo nome, conteúdo diferente'**
  String get compareDifferent;

  /// No description provided for @compareDifferentHint.
  ///
  /// In pt, this message translates to:
  /// **'Esses não são copiados nem substituídos. Toque para abrir a pasta e decidir qual manter.'**
  String get compareDifferentHint;

  /// No description provided for @compareCopyTo.
  ///
  /// In pt, this message translates to:
  /// **'Copiar para {name}'**
  String compareCopyTo(String name);

  /// No description provided for @compareCopyConfirmTitle.
  ///
  /// In pt, this message translates to:
  /// **'Copiar o que falta?'**
  String get compareCopyConfirmTitle;

  /// No description provided for @compareCopyConfirm.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nada a copiar.} =1{{count} arquivo ({size}) vai para {name}. Nada é substituído nem apagado.} other{{count} arquivos ({size}) vão para {name}. Nada é substituído nem apagado.}}'**
  String compareCopyConfirm(int count, String size, String name);

  /// No description provided for @compareNoSpace.
  ///
  /// In pt, this message translates to:
  /// **'Falta espaço: precisa de {need} e há {free} livres'**
  String compareNoSpace(String need, String free);

  /// No description provided for @compareCopyStarted.
  ///
  /// In pt, this message translates to:
  /// **'Copiando. Quando terminar, a comparação é refeita.'**
  String get compareCopyStarted;

  /// No description provided for @compareFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível comparar: {error}'**
  String compareFailed(String error);

  /// No description provided for @compareTargetGone.
  ///
  /// In pt, this message translates to:
  /// **'A pasta não existe mais: {path}'**
  String compareTargetGone(String path);

  /// No description provided for @browserOpenAs.
  ///
  /// In pt, this message translates to:
  /// **'Abrir como…'**
  String get browserOpenAs;

  /// No description provided for @browserAddToPlaylist.
  ///
  /// In pt, this message translates to:
  /// **'Adicionar à playlist'**
  String get browserAddToPlaylist;

  /// No description provided for @browserSetAsRingtone.
  ///
  /// In pt, this message translates to:
  /// **'Definir como toque'**
  String get browserSetAsRingtone;

  /// No description provided for @browserAddToHomeScreen.
  ///
  /// In pt, this message translates to:
  /// **'Adicionar à tela inicial'**
  String get browserAddToHomeScreen;

  /// No description provided for @browserSearchWeb.
  ///
  /// In pt, this message translates to:
  /// **'Pesquisar na web'**
  String get browserSearchWeb;

  /// No description provided for @browserEditImage.
  ///
  /// In pt, this message translates to:
  /// **'Editar imagem'**
  String get browserEditImage;

  /// No description provided for @browserSetAs.
  ///
  /// In pt, this message translates to:
  /// **'Definir como…'**
  String get browserSetAs;

  /// No description provided for @browserSetAsHint.
  ///
  /// In pt, this message translates to:
  /// **'Papel de parede, foto do contato'**
  String get browserSetAsHint;

  /// No description provided for @browserEditVideo.
  ///
  /// In pt, this message translates to:
  /// **'Editar vídeo'**
  String get browserEditVideo;

  /// No description provided for @browserCastToTv.
  ///
  /// In pt, this message translates to:
  /// **'Transmitir para TV'**
  String get browserCastToTv;

  /// No description provided for @browserViewContents.
  ///
  /// In pt, this message translates to:
  /// **'Ver conteúdo'**
  String get browserViewContents;

  /// No description provided for @browserExtractToEllipsis.
  ///
  /// In pt, this message translates to:
  /// **'Extrair para…'**
  String get browserExtractToEllipsis;

  /// No description provided for @browserUnpinFromTop.
  ///
  /// In pt, this message translates to:
  /// **'Desafixar do topo'**
  String get browserUnpinFromTop;

  /// No description provided for @browserPinToTop.
  ///
  /// In pt, this message translates to:
  /// **'Fixar no topo'**
  String get browserPinToTop;

  /// No description provided for @browserNotFound.
  ///
  /// In pt, this message translates to:
  /// **'Não encontrado: {path}'**
  String browserNotFound(String path);

  /// No description provided for @appsCannotInstall.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível instalar: {error}'**
  String appsCannotInstall(String error);

  /// No description provided for @appsNoBackups.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum backup'**
  String get appsNoBackups;

  /// No description provided for @appsNoBackupsHint.
  ///
  /// In pt, this message translates to:
  /// **'Os APKs salvos ficam em {path}'**
  String appsNoBackupsHint(String path);

  /// No description provided for @appsBackupsIn.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} backups em {path}} =1{{count} backup em {path}} other{{count} backups em {path}}}'**
  String appsBackupsIn(int count, String path);

  /// No description provided for @appsInstall.
  ///
  /// In pt, this message translates to:
  /// **'Instalar'**
  String get appsInstall;

  /// No description provided for @appsLeftoverTitle.
  ///
  /// In pt, this message translates to:
  /// **'Apagar as pastas de {name}?'**
  String appsLeftoverTitle(String name);

  /// No description provided for @appsLeftoverBody.
  ///
  /// In pt, this message translates to:
  /// **'O app foi removido, mas deixou:\n{folders}'**
  String appsLeftoverBody(String folders);

  /// No description provided for @appsErase.
  ///
  /// In pt, this message translates to:
  /// **'Apagar'**
  String get appsErase;

  /// No description provided for @appsFoldersDeleted.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} pastas apagadas} =1{{count} pasta apagada} other{{count} pastas apagadas}}'**
  String appsFoldersDeleted(int count);

  /// No description provided for @appsFoldersDeletedPartial.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} pastas apagadas; o Android não deixou apagar {failed}} =1{{count} pasta apagada; o Android não deixou apagar {failed}} other{{count} pastas apagadas; o Android não deixou apagar {failed}}}'**
  String appsFoldersDeletedPartial(int count, int failed);

  /// No description provided for @appsRemovedApps.
  ///
  /// In pt, this message translates to:
  /// **'apps removidos'**
  String get appsRemovedApps;

  /// No description provided for @appsSaving.
  ///
  /// In pt, this message translates to:
  /// **'Salvando {name}…'**
  String appsSaving(String name);

  /// No description provided for @appsBackupSavedTo.
  ///
  /// In pt, this message translates to:
  /// **'Backup salvo em {path}'**
  String appsBackupSavedTo(String path);

  /// No description provided for @appsOpenFolder.
  ///
  /// In pt, this message translates to:
  /// **'Abrir pasta'**
  String get appsOpenFolder;

  /// No description provided for @appsCannotSaveApk.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível salvar o APK: {error}'**
  String appsCannotSaveApk(String error);

  /// No description provided for @appsCannotUninstall.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível desinstalar: {error}'**
  String appsCannotUninstall(String error);

  /// No description provided for @appsBackupsSavedTo.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} backups salvos em {path}} =1{{count} backup salvo em {path}} other{{count} backups salvos em {path}}}'**
  String appsBackupsSavedTo(int count, String path);

  /// No description provided for @appsSystemCannotUninstall.
  ///
  /// In pt, this message translates to:
  /// **'Apps do sistema não podem ser desinstalados.'**
  String get appsSystemCannotUninstall;

  /// No description provided for @appsUninstallTitle.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Desinstalar {count} apps?} =1{Desinstalar {count} app?} other{Desinstalar {count} apps?}}'**
  String appsUninstallTitle(int count);

  /// No description provided for @appsUninstallBody.
  ///
  /// In pt, this message translates to:
  /// **'O Android vai pedir confirmação de cada um.'**
  String get appsUninstallBody;

  /// No description provided for @appsUninstall.
  ///
  /// In pt, this message translates to:
  /// **'Desinstalar'**
  String get appsUninstall;

  /// No description provided for @appsVersion.
  ///
  /// In pt, this message translates to:
  /// **'Versão {version}'**
  String appsVersion(String version);

  /// No description provided for @appsParts.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} partes} =1{{count} parte} other{{count} partes}}'**
  String appsParts(int count);

  /// No description provided for @appsBackupApk.
  ///
  /// In pt, this message translates to:
  /// **'Backup do APK'**
  String get appsBackupApk;

  /// No description provided for @appsSavesTo.
  ///
  /// In pt, this message translates to:
  /// **'Salva em {path}'**
  String appsSavesTo(String path);

  /// No description provided for @appsSplitHint.
  ///
  /// In pt, this message translates to:
  /// **'App em partes: salva um .apks'**
  String get appsSplitHint;

  /// No description provided for @appsShareApk.
  ///
  /// In pt, this message translates to:
  /// **'Compartilhar APK'**
  String get appsShareApk;

  /// No description provided for @appsSystemDetails.
  ///
  /// In pt, this message translates to:
  /// **'Detalhes no sistema'**
  String get appsSystemDetails;

  /// No description provided for @appsSystemDetailsHint.
  ///
  /// In pt, this message translates to:
  /// **'Permissões, armazenamento, forçar parada'**
  String get appsSystemDetailsHint;

  /// No description provided for @appsClearSelection.
  ///
  /// In pt, this message translates to:
  /// **'Limpar seleção'**
  String get appsClearSelection;

  /// No description provided for @appsTitle.
  ///
  /// In pt, this message translates to:
  /// **'Apps'**
  String get appsTitle;

  /// No description provided for @appsBackupApks.
  ///
  /// In pt, this message translates to:
  /// **'Backup dos APKs'**
  String get appsBackupApks;

  /// No description provided for @appsSortFilter.
  ///
  /// In pt, this message translates to:
  /// **'Ordenar e filtrar'**
  String get appsSortFilter;

  /// No description provided for @appsRecentlyUpdated.
  ///
  /// In pt, this message translates to:
  /// **'Atualizados recentemente'**
  String get appsRecentlyUpdated;

  /// No description provided for @appsShowSystem.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar apps do sistema'**
  String get appsShowSystem;

  /// No description provided for @appsTabInstalled.
  ///
  /// In pt, this message translates to:
  /// **'Instalados'**
  String get appsTabInstalled;

  /// No description provided for @appsTabBackups.
  ///
  /// In pt, this message translates to:
  /// **'Backups'**
  String get appsTabBackups;

  /// No description provided for @appsSearch.
  ///
  /// In pt, this message translates to:
  /// **'Buscar apps'**
  String get appsSearch;

  /// No description provided for @appsCannotList.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível listar os apps'**
  String get appsCannotList;

  /// No description provided for @appsSummary.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} apps · {size} em APKs} =1{{count} app · {size} em APKs} other{{count} apps · {size} em APKs}}'**
  String appsSummary(int count, String size);

  /// No description provided for @appsSystem.
  ///
  /// In pt, this message translates to:
  /// **'Sistema'**
  String get appsSystem;

  /// No description provided for @editorCut.
  ///
  /// In pt, this message translates to:
  /// **'Recortar'**
  String get editorCut;

  /// No description provided for @editorPaste.
  ///
  /// In pt, this message translates to:
  /// **'Colar'**
  String get editorPaste;

  /// No description provided for @editorSelectAll.
  ///
  /// In pt, this message translates to:
  /// **'Selecionar tudo'**
  String get editorSelectAll;

  /// No description provided for @editorFind.
  ///
  /// In pt, this message translates to:
  /// **'Localizar'**
  String get editorFind;

  /// No description provided for @editorFindRegex.
  ///
  /// In pt, this message translates to:
  /// **'Localizar (regex)'**
  String get editorFindRegex;

  /// No description provided for @editorMatchCase.
  ///
  /// In pt, this message translates to:
  /// **'Diferenciar maiúsculas'**
  String get editorMatchCase;

  /// No description provided for @editorRegex.
  ///
  /// In pt, this message translates to:
  /// **'Expressão regular'**
  String get editorRegex;

  /// No description provided for @editorPrevious.
  ///
  /// In pt, this message translates to:
  /// **'Anterior'**
  String get editorPrevious;

  /// No description provided for @editorNext.
  ///
  /// In pt, this message translates to:
  /// **'Próximo'**
  String get editorNext;

  /// No description provided for @editorReplaceWith.
  ///
  /// In pt, this message translates to:
  /// **'Substituir por'**
  String get editorReplaceWith;

  /// No description provided for @editorReplaceWithRegex.
  ///
  /// In pt, this message translates to:
  /// **'Substituir por (\$1, \$&)'**
  String get editorReplaceWithRegex;

  /// No description provided for @editorReplaceAll.
  ///
  /// In pt, this message translates to:
  /// **'Todos'**
  String get editorReplaceAll;

  /// No description provided for @editorOpenDocFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir o documento: {error}'**
  String editorOpenDocFailed(String error);

  /// No description provided for @editorSavedTo.
  ///
  /// In pt, this message translates to:
  /// **'Salvo em {path}'**
  String editorSavedTo(String path);

  /// No description provided for @editorSaveFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao salvar: {error}'**
  String editorSaveFailed(String error);

  /// No description provided for @editorDiscardTitle.
  ///
  /// In pt, this message translates to:
  /// **'Descartar alterações?'**
  String get editorDiscardTitle;

  /// No description provided for @editorDiscardMessage.
  ///
  /// In pt, this message translates to:
  /// **'As mudanças não salvas serão perdidas.'**
  String get editorDiscardMessage;

  /// No description provided for @editorDiscard.
  ///
  /// In pt, this message translates to:
  /// **'Descartar'**
  String get editorDiscard;

  /// No description provided for @editorDocxLossy.
  ///
  /// In pt, this message translates to:
  /// **'Este documento tem tabelas ou imagens, que este editor não preserva. Ao salvar, será criada uma cópia — o original fica intacto.'**
  String get editorDocxLossy;

  /// No description provided for @editorStartWriting.
  ///
  /// In pt, this message translates to:
  /// **'Comece a escrever…'**
  String get editorStartWriting;

  /// No description provided for @editorSaveEditTitle.
  ///
  /// In pt, this message translates to:
  /// **'Salvar edição'**
  String get editorSaveEditTitle;

  /// No description provided for @editorSaveEditMessage.
  ///
  /// In pt, this message translates to:
  /// **'Substituir o original ou salvar como uma cópia nova?'**
  String get editorSaveEditMessage;

  /// No description provided for @editorReplaceOriginal.
  ///
  /// In pt, this message translates to:
  /// **'Substituir original'**
  String get editorReplaceOriginal;

  /// No description provided for @editorSaveCopy.
  ///
  /// In pt, this message translates to:
  /// **'Salvar cópia'**
  String get editorSaveCopy;

  /// No description provided for @editorWholeVideoMarked.
  ///
  /// In pt, this message translates to:
  /// **'O trecho marcado é o vídeo inteiro: não sobraria nada'**
  String get editorWholeVideoMarked;

  /// No description provided for @editorVideoSavedTo.
  ///
  /// In pt, this message translates to:
  /// **'Vídeo salvo em {path}'**
  String editorVideoSavedTo(String path);

  /// No description provided for @editorExportVideo.
  ///
  /// In pt, this message translates to:
  /// **'Exportar vídeo'**
  String get editorExportVideo;

  /// No description provided for @editorKeepSegment.
  ///
  /// In pt, this message translates to:
  /// **'Manter o trecho'**
  String get editorKeepSegment;

  /// No description provided for @editorRemoveSegment.
  ///
  /// In pt, this message translates to:
  /// **'Remover o trecho'**
  String get editorRemoveSegment;

  /// No description provided for @editorRemoveSegmentHint.
  ///
  /// In pt, this message translates to:
  /// **'Junta o início e o fim, sem o trecho marcado'**
  String get editorRemoveSegmentHint;

  /// No description provided for @editorKeepSegmentHint.
  ///
  /// In pt, this message translates to:
  /// **'Exporta só o trecho marcado'**
  String get editorKeepSegmentHint;

  /// No description provided for @editorSpeed.
  ///
  /// In pt, this message translates to:
  /// **'Velocidade'**
  String get editorSpeed;

  /// No description provided for @editorSpeedNormal.
  ///
  /// In pt, this message translates to:
  /// **'Normal'**
  String get editorSpeedNormal;

  /// No description provided for @editorBackgroundMusic.
  ///
  /// In pt, this message translates to:
  /// **'Música de fundo'**
  String get editorBackgroundMusic;

  /// No description provided for @editorNoMusicHint.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma — toque para escolher'**
  String get editorNoMusicHint;

  /// No description provided for @editorTapToChange.
  ///
  /// In pt, this message translates to:
  /// **'Toque para trocar'**
  String get editorTapToChange;

  /// No description provided for @editorRemoveMusic.
  ///
  /// In pt, this message translates to:
  /// **'Remover música'**
  String get editorRemoveMusic;

  /// No description provided for @editorKeepOriginalAudio.
  ///
  /// In pt, this message translates to:
  /// **'Manter o som original'**
  String get editorKeepOriginalAudio;

  /// No description provided for @editorKeepOriginalAudioHint.
  ///
  /// In pt, this message translates to:
  /// **'Mais baixo, por baixo da música'**
  String get editorKeepOriginalAudioHint;

  /// No description provided for @editorExport.
  ///
  /// In pt, this message translates to:
  /// **'Exportar'**
  String get editorExport;

  /// No description provided for @editorMergeVideosTitle.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Juntar {count} vídeos} =1{Juntar {count} vídeo} other{Juntar {count} vídeos}}'**
  String editorMergeVideosTitle(int count);

  /// No description provided for @editorMergedVideosName.
  ///
  /// In pt, this message translates to:
  /// **'Vídeos juntos.mp4'**
  String get editorMergedVideosName;

  /// No description provided for @editorMerge.
  ///
  /// In pt, this message translates to:
  /// **'Juntar'**
  String get editorMerge;

  /// No description provided for @editorExportingVideo.
  ///
  /// In pt, this message translates to:
  /// **'Exportando vídeo…'**
  String get editorExportingVideo;

  /// No description provided for @editorExportFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível exportar: {error}'**
  String editorExportFailed(String error);

  /// No description provided for @editorVideoOpenFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir este vídeo no editor.'**
  String get editorVideoOpenFailed;

  /// No description provided for @homeCategoryFiles.
  ///
  /// In pt, this message translates to:
  /// **'Gerenciar arquivos'**
  String get homeCategoryFiles;

  /// No description provided for @homeCategoryClean.
  ///
  /// In pt, this message translates to:
  /// **'Limpeza e análise'**
  String get homeCategoryClean;

  /// No description provided for @homeCategoryNetwork.
  ///
  /// In pt, this message translates to:
  /// **'Rede e nuvem'**
  String get homeCategoryNetwork;

  /// No description provided for @homeCategoryTransfer.
  ///
  /// In pt, this message translates to:
  /// **'Transferência'**
  String get homeCategoryTransfer;

  /// No description provided for @homeCategoryMedia.
  ///
  /// In pt, this message translates to:
  /// **'Foto, vídeo e som'**
  String get homeCategoryMedia;

  /// No description provided for @homeCategorySystem.
  ///
  /// In pt, this message translates to:
  /// **'Sistema'**
  String get homeCategorySystem;

  /// No description provided for @homeToolRecent.
  ///
  /// In pt, this message translates to:
  /// **'Recentes'**
  String get homeToolRecent;

  /// No description provided for @homeToolTrash.
  ///
  /// In pt, this message translates to:
  /// **'Lixeira'**
  String get homeToolTrash;

  /// No description provided for @homeToolVault.
  ///
  /// In pt, this message translates to:
  /// **'Cofre'**
  String get homeToolVault;

  /// No description provided for @homeToolEditor.
  ///
  /// In pt, this message translates to:
  /// **'Editor'**
  String get homeToolEditor;

  /// No description provided for @homeToolWindows.
  ///
  /// In pt, this message translates to:
  /// **'Janelas'**
  String get homeToolWindows;

  /// No description provided for @homeToolClean.
  ///
  /// In pt, this message translates to:
  /// **'Limpeza'**
  String get homeToolClean;

  /// No description provided for @homeToolReport.
  ///
  /// In pt, this message translates to:
  /// **'Análise'**
  String get homeToolReport;

  /// No description provided for @homeToolDupes.
  ///
  /// In pt, this message translates to:
  /// **'Duplicados'**
  String get homeToolDupes;

  /// No description provided for @homeToolLarge.
  ///
  /// In pt, this message translates to:
  /// **'Grandes'**
  String get homeToolLarge;

  /// No description provided for @homeToolCloud.
  ///
  /// In pt, this message translates to:
  /// **'Nuvem'**
  String get homeToolCloud;

  /// No description provided for @homeToolScan.
  ///
  /// In pt, this message translates to:
  /// **'Procurar rede'**
  String get homeToolScan;

  /// No description provided for @homeToolCast.
  ///
  /// In pt, this message translates to:
  /// **'Transmitir'**
  String get homeToolCast;

  /// No description provided for @homeToolSend.
  ///
  /// In pt, this message translates to:
  /// **'Enviar'**
  String get homeToolSend;

  /// No description provided for @homeToolPc.
  ///
  /// In pt, this message translates to:
  /// **'Ver no PC'**
  String get homeToolPc;

  /// No description provided for @homeToolGif.
  ///
  /// In pt, this message translates to:
  /// **'Vídeo p/ GIF'**
  String get homeToolGif;

  /// No description provided for @homeToolMergeVideos.
  ///
  /// In pt, this message translates to:
  /// **'Juntar vídeos'**
  String get homeToolMergeVideos;

  /// No description provided for @homeToolEditVideo.
  ///
  /// In pt, this message translates to:
  /// **'Editar vídeo'**
  String get homeToolEditVideo;

  /// No description provided for @homeToolEditImage.
  ///
  /// In pt, this message translates to:
  /// **'Editar imagem'**
  String get homeToolEditImage;

  /// No description provided for @homeToolImagesToPdf.
  ///
  /// In pt, this message translates to:
  /// **'Imagens p/ PDF'**
  String get homeToolImagesToPdf;

  /// No description provided for @homeToolMergePdfs.
  ///
  /// In pt, this message translates to:
  /// **'Juntar PDFs'**
  String get homeToolMergePdfs;

  /// No description provided for @homePickVideoForTv.
  ///
  /// In pt, this message translates to:
  /// **'Vídeo para a TV'**
  String get homePickVideoForTv;

  /// No description provided for @homePickVideoForGif.
  ///
  /// In pt, this message translates to:
  /// **'Vídeo para GIF'**
  String get homePickVideoForGif;

  /// No description provided for @homePickVideosInOrder.
  ///
  /// In pt, this message translates to:
  /// **'Escolha os vídeos na ordem'**
  String get homePickVideosInOrder;

  /// No description provided for @homePickImagesInOrder.
  ///
  /// In pt, this message translates to:
  /// **'Escolha as imagens na ordem'**
  String get homePickImagesInOrder;

  /// No description provided for @homePickPdfsInOrder.
  ///
  /// In pt, this message translates to:
  /// **'Escolha os PDFs na ordem'**
  String get homePickPdfsInOrder;

  /// No description provided for @homeNoteFileName.
  ///
  /// In pt, this message translates to:
  /// **'Nota {date}.txt'**
  String homeNoteFileName(String date);

  /// No description provided for @homeNoteCreateFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível criar a nota: {error}'**
  String homeNoteCreateFailed(String error);

  /// No description provided for @homeToolbox.
  ///
  /// In pt, this message translates to:
  /// **'Caixa de ferramentas'**
  String get homeToolbox;

  /// No description provided for @homeToolsDefault.
  ///
  /// In pt, this message translates to:
  /// **'Padrão'**
  String get homeToolsDefault;

  /// No description provided for @homeToolsDone.
  ///
  /// In pt, this message translates to:
  /// **'Concluir'**
  String get homeToolsDone;

  /// No description provided for @homeToolsEdit.
  ///
  /// In pt, this message translates to:
  /// **'Editar'**
  String get homeToolsEdit;

  /// No description provided for @homeMyTools.
  ///
  /// In pt, this message translates to:
  /// **'Minhas ferramentas'**
  String get homeMyTools;

  /// No description provided for @homeMyToolsEditing.
  ///
  /// In pt, this message translates to:
  /// **'Minhas ferramentas (toque para tirar do início)'**
  String get homeMyToolsEditing;

  /// No description provided for @homeSectionPlaces.
  ///
  /// In pt, this message translates to:
  /// **'Locais'**
  String get homeSectionPlaces;

  /// No description provided for @homeSectionBookmarks.
  ///
  /// In pt, this message translates to:
  /// **'Favoritos'**
  String get homeSectionBookmarks;

  /// No description provided for @homeSectionLibrary.
  ///
  /// In pt, this message translates to:
  /// **'Biblioteca'**
  String get homeSectionLibrary;

  /// No description provided for @homeSectionNetwork.
  ///
  /// In pt, this message translates to:
  /// **'Rede'**
  String get homeSectionNetwork;

  /// No description provided for @homeSectionTools.
  ///
  /// In pt, this message translates to:
  /// **'Ferramentas'**
  String get homeSectionTools;

  /// No description provided for @homeServers.
  ///
  /// In pt, this message translates to:
  /// **'Servidores (SFTP, WebDAV, SMB, FTP)'**
  String get homeServers;

  /// No description provided for @homeMenu.
  ///
  /// In pt, this message translates to:
  /// **'Menu'**
  String get homeMenu;

  /// No description provided for @homeSearchAll.
  ///
  /// In pt, this message translates to:
  /// **'Buscar em todo o armazenamento'**
  String get homeSearchAll;

  /// No description provided for @searchIn.
  ///
  /// In pt, this message translates to:
  /// **'Buscar em {folder}'**
  String searchIn(String folder);

  /// No description provided for @searchRecent.
  ///
  /// In pt, this message translates to:
  /// **'Últimas buscas'**
  String get searchRecent;

  /// No description provided for @searchForget.
  ///
  /// In pt, this message translates to:
  /// **'Esquecer \"{query}\"'**
  String searchForget(String query);

  /// No description provided for @searchStart.
  ///
  /// In pt, this message translates to:
  /// **'O que você procura?'**
  String get searchStart;

  /// No description provided for @searchStartHint.
  ///
  /// In pt, this message translates to:
  /// **'Digite parte do nome. Acentos e a ordem das palavras não importam.'**
  String get searchStartHint;

  /// No description provided for @settingsSearchHistory.
  ///
  /// In pt, this message translates to:
  /// **'Lembrar as últimas buscas'**
  String get settingsSearchHistory;

  /// No description provided for @settingsSearchHistoryHint.
  ///
  /// In pt, this message translates to:
  /// **'Ficam só neste aparelho. Desligar apaga as que existem.'**
  String get settingsSearchHistoryHint;

  /// No description provided for @homeSearch.
  ///
  /// In pt, this message translates to:
  /// **'Buscar'**
  String get homeSearch;

  /// No description provided for @homeAllTools.
  ///
  /// In pt, this message translates to:
  /// **'Todas as ferramentas'**
  String get homeAllTools;

  /// No description provided for @homeCheckUpdate.
  ///
  /// In pt, this message translates to:
  /// **'Verificar atualização'**
  String get homeCheckUpdate;

  /// No description provided for @homeAll.
  ///
  /// In pt, this message translates to:
  /// **'Todas'**
  String get homeAll;

  /// No description provided for @homeLibPhotos.
  ///
  /// In pt, this message translates to:
  /// **'Fotos'**
  String get homeLibPhotos;

  /// No description provided for @homeLibVideos.
  ///
  /// In pt, this message translates to:
  /// **'Vídeos'**
  String get homeLibVideos;

  /// No description provided for @homeLibDocuments.
  ///
  /// In pt, this message translates to:
  /// **'Documentos'**
  String get homeLibDocuments;

  /// No description provided for @homeLibMusic.
  ///
  /// In pt, this message translates to:
  /// **'Música'**
  String get homeLibMusic;

  /// No description provided for @homeLibPrograms.
  ///
  /// In pt, this message translates to:
  /// **'Programas'**
  String get homeLibPrograms;

  /// No description provided for @homeStorage.
  ///
  /// In pt, this message translates to:
  /// **'Armazenamento'**
  String get homeStorage;

  /// No description provided for @homeLowSpace.
  ///
  /// In pt, this message translates to:
  /// **'Pouco espaço'**
  String get homeLowSpace;

  /// No description provided for @homeAnalyzeSpace.
  ///
  /// In pt, this message translates to:
  /// **'Analisar espaço'**
  String get homeAnalyzeSpace;

  /// No description provided for @homeLowSpaceHint.
  ///
  /// In pt, this message translates to:
  /// **'veja o que limpar'**
  String get homeLowSpaceHint;

  /// No description provided for @homeAnalyzeSpaceHint.
  ///
  /// In pt, this message translates to:
  /// **'o que ocupa mais'**
  String get homeAnalyzeSpaceHint;

  /// No description provided for @homeMinutesAgo.
  ///
  /// In pt, this message translates to:
  /// **'há {minutes} min'**
  String homeMinutesAgo(int minutes);

  /// No description provided for @homeHoursAgo.
  ///
  /// In pt, this message translates to:
  /// **'há {hours} h'**
  String homeHoursAgo(int hours);

  /// No description provided for @homeRecent.
  ///
  /// In pt, this message translates to:
  /// **'Recentes'**
  String get homeRecent;

  /// No description provided for @homeHide.
  ///
  /// In pt, this message translates to:
  /// **'Ocultar'**
  String get homeHide;

  /// No description provided for @homeShow.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar'**
  String get homeShow;

  /// No description provided for @homeSeeAll.
  ///
  /// In pt, this message translates to:
  /// **'Ver tudo'**
  String get homeSeeAll;

  /// No description provided for @homeNothingRecent.
  ///
  /// In pt, this message translates to:
  /// **'Nada alterado nos últimos 3 dias.'**
  String get homeNothingRecent;

  /// No description provided for @homeBookmarks.
  ///
  /// In pt, this message translates to:
  /// **'Favoritos'**
  String get homeBookmarks;

  /// No description provided for @homeBookmarksEmpty.
  ///
  /// In pt, this message translates to:
  /// **'No menu ⋮ de uma pasta ou arquivo, toque em \"Adicionar aos favoritos\".'**
  String get homeBookmarksEmpty;

  /// No description provided for @toolsDefaultBaseName.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo'**
  String get toolsDefaultBaseName;

  /// No description provided for @toolsItemsRenamed.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} itens renomeados} =1{{count} item renomeado} other{{count} itens renomeados}}'**
  String toolsItemsRenamed(int count);

  /// No description provided for @toolsRenameFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível renomear: {error}'**
  String toolsRenameFailed(String error);

  /// No description provided for @toolsTemplateLabel.
  ///
  /// In pt, this message translates to:
  /// **'Modelo do nome'**
  String get toolsTemplateLabel;

  /// No description provided for @toolsTokenName.
  ///
  /// In pt, this message translates to:
  /// **'Nome original'**
  String get toolsTokenName;

  /// No description provided for @toolsTokenCounter.
  ///
  /// In pt, this message translates to:
  /// **'Contador'**
  String get toolsTokenCounter;

  /// No description provided for @toolsTokenDate.
  ///
  /// In pt, this message translates to:
  /// **'Data'**
  String get toolsTokenDate;

  /// No description provided for @toolsTokenExt.
  ///
  /// In pt, this message translates to:
  /// **'Extensão'**
  String get toolsTokenExt;

  /// No description provided for @toolsStart.
  ///
  /// In pt, this message translates to:
  /// **'Início'**
  String get toolsStart;

  /// No description provided for @toolsDigits.
  ///
  /// In pt, this message translates to:
  /// **'Dígitos (0 = auto)'**
  String get toolsDigits;

  /// No description provided for @toolsLetterCase.
  ///
  /// In pt, this message translates to:
  /// **'Letras'**
  String get toolsLetterCase;

  /// No description provided for @toolsChangeExt.
  ///
  /// In pt, this message translates to:
  /// **'Trocar extensão'**
  String get toolsChangeExt;

  /// No description provided for @toolsExtHint.
  ///
  /// In pt, this message translates to:
  /// **'ex.: jpg (vazio tira)'**
  String get toolsExtHint;

  /// No description provided for @toolsModeNumber.
  ///
  /// In pt, this message translates to:
  /// **'Numerar'**
  String get toolsModeNumber;

  /// No description provided for @toolsModeTemplate.
  ///
  /// In pt, this message translates to:
  /// **'Modelo'**
  String get toolsModeTemplate;

  /// No description provided for @toolsBaseName.
  ///
  /// In pt, this message translates to:
  /// **'Nome base'**
  String get toolsBaseName;

  /// No description provided for @toolsFind.
  ///
  /// In pt, this message translates to:
  /// **'Localizar'**
  String get toolsFind;

  /// No description provided for @toolsReplaceWith.
  ///
  /// In pt, this message translates to:
  /// **'Substituir por'**
  String get toolsReplaceWith;

  /// No description provided for @toolsFixNames.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Corrija {count} nomes} =1{Corrija {count} nome} other{Corrija {count} nomes}}'**
  String toolsFixNames(int count);

  /// No description provided for @toolsRenameItems.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Renomear {count} itens} =1{Renomear {count} item} other{Renomear {count} itens}}'**
  String toolsRenameItems(int count);

  /// No description provided for @toolsUrlInvalid.
  ///
  /// In pt, this message translates to:
  /// **'Digite um link http:// ou https://'**
  String get toolsUrlInvalid;

  /// No description provided for @toolsSaveDownloadsTo.
  ///
  /// In pt, this message translates to:
  /// **'Salvar downloads em'**
  String get toolsSaveDownloadsTo;

  /// No description provided for @toolsUrlHint.
  ///
  /// In pt, this message translates to:
  /// **'https://exemplo.com/arquivo.zip'**
  String get toolsUrlHint;

  /// No description provided for @toolsFileNameHint.
  ///
  /// In pt, this message translates to:
  /// **'Nome do arquivo (opcional, senão vem do link)'**
  String get toolsFileNameHint;

  /// No description provided for @toolsDestination.
  ///
  /// In pt, this message translates to:
  /// **'Destino'**
  String get toolsDestination;

  /// No description provided for @toolsChange.
  ///
  /// In pt, this message translates to:
  /// **'Alterar'**
  String get toolsChange;

  /// No description provided for @toolsDownloadTo.
  ///
  /// In pt, this message translates to:
  /// **'Baixar para {folder}'**
  String toolsDownloadTo(String folder);

  /// No description provided for @toolsNoDownloads.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum download ainda'**
  String get toolsNoDownloads;

  /// No description provided for @toolsLinkCopied.
  ///
  /// In pt, this message translates to:
  /// **'Link copiado'**
  String get toolsLinkCopied;

  /// No description provided for @toolsDownloadProgress.
  ///
  /// In pt, this message translates to:
  /// **'{received} de {total}'**
  String toolsDownloadProgress(String received, String total);

  /// No description provided for @toolsDownloadDone.
  ///
  /// In pt, this message translates to:
  /// **'Concluído · {size}'**
  String toolsDownloadDone(String size);

  /// No description provided for @toolsDownloadFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falhou: {error}'**
  String toolsDownloadFailed(String error);

  /// No description provided for @toolsDownloadCanceled.
  ///
  /// In pt, this message translates to:
  /// **'Cancelado'**
  String get toolsDownloadCanceled;

  /// No description provided for @toolsDownloadOptions.
  ///
  /// In pt, this message translates to:
  /// **'Opções do download'**
  String get toolsDownloadOptions;

  /// No description provided for @toolsDownloadAgain.
  ///
  /// In pt, this message translates to:
  /// **'Baixar de novo'**
  String get toolsDownloadAgain;

  /// No description provided for @toolsCopyLink.
  ///
  /// In pt, this message translates to:
  /// **'Copiar o link'**
  String get toolsCopyLink;

  /// No description provided for @toolsPdfFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível concluir: {error}'**
  String toolsPdfFailed(String error);

  /// No description provided for @toolsPdfSavedTo.
  ///
  /// In pt, this message translates to:
  /// **'PDF salvo em {path}'**
  String toolsPdfSavedTo(String path);

  /// No description provided for @toolsMergePdfsTitle.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Juntar {count} PDFs} =1{Juntar {count} PDF} other{Juntar {count} PDFs}}'**
  String toolsMergePdfsTitle(int count);

  /// No description provided for @toolsMergedPdfName.
  ///
  /// In pt, this message translates to:
  /// **'PDFs juntos.pdf'**
  String get toolsMergedPdfName;

  /// No description provided for @toolsMerge.
  ///
  /// In pt, this message translates to:
  /// **'Juntar'**
  String get toolsMerge;

  /// No description provided for @toolsMergingPdfs.
  ///
  /// In pt, this message translates to:
  /// **'Juntando PDFs…'**
  String get toolsMergingPdfs;

  /// No description provided for @toolsCreatePdfTitle.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Criar PDF com {count} imagens} =1{Criar PDF com {count} imagem} other{Criar PDF com {count} imagens}}'**
  String toolsCreatePdfTitle(int count);

  /// No description provided for @toolsNewPdfName.
  ///
  /// In pt, this message translates to:
  /// **'Documento.pdf'**
  String get toolsNewPdfName;

  /// No description provided for @toolsCreate.
  ///
  /// In pt, this message translates to:
  /// **'Criar'**
  String get toolsCreate;

  /// No description provided for @toolsPreparingImages.
  ///
  /// In pt, this message translates to:
  /// **'Preparando imagens…'**
  String get toolsPreparingImages;

  /// No description provided for @toolsCreatingPdf.
  ///
  /// In pt, this message translates to:
  /// **'Criando PDF…'**
  String get toolsCreatingPdf;

  /// No description provided for @toolsExtractTitle.
  ///
  /// In pt, this message translates to:
  /// **'Extrair páginas ({count} no total)'**
  String toolsExtractTitle(int count);

  /// No description provided for @toolsPagesLabel.
  ///
  /// In pt, this message translates to:
  /// **'Páginas, ex.: 1-3, 5, 8-'**
  String get toolsPagesLabel;

  /// No description provided for @toolsExtract.
  ///
  /// In pt, this message translates to:
  /// **'Extrair'**
  String get toolsExtract;

  /// No description provided for @toolsPagesFileName.
  ///
  /// In pt, this message translates to:
  /// **'{name} (páginas).pdf'**
  String toolsPagesFileName(String name);

  /// No description provided for @toolsExtractingPages.
  ///
  /// In pt, this message translates to:
  /// **'Extraindo páginas…'**
  String get toolsExtractingPages;

  /// No description provided for @toolsVideoReadFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível ler o vídeo'**
  String get toolsVideoReadFailed;

  /// No description provided for @toolsCreatingGif.
  ///
  /// In pt, this message translates to:
  /// **'Criando o GIF…'**
  String get toolsCreatingGif;

  /// No description provided for @toolsGifSaved.
  ///
  /// In pt, this message translates to:
  /// **'GIF salvo: {name}'**
  String toolsGifSaved(String name);

  /// No description provided for @toolsGifFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao criar o GIF: {error}'**
  String toolsGifFailed(String error);

  /// No description provided for @toolsGifTitle.
  ///
  /// In pt, this message translates to:
  /// **'Vídeo para GIF'**
  String get toolsGifTitle;

  /// No description provided for @toolsGifStart.
  ///
  /// In pt, this message translates to:
  /// **'Início: {time}'**
  String toolsGifStart(String time);

  /// No description provided for @toolsGifDuration.
  ///
  /// In pt, this message translates to:
  /// **'Duração: {seconds} s'**
  String toolsGifDuration(int seconds);

  /// No description provided for @toolsGifSmoothness.
  ///
  /// In pt, this message translates to:
  /// **'Fluidez'**
  String get toolsGifSmoothness;

  /// No description provided for @toolsGifFps.
  ///
  /// In pt, this message translates to:
  /// **'{fps} qps'**
  String toolsGifFps(int fps);

  /// No description provided for @toolsGifWidth.
  ///
  /// In pt, this message translates to:
  /// **'Largura'**
  String get toolsGifWidth;

  /// No description provided for @toolsGifCreate.
  ///
  /// In pt, this message translates to:
  /// **'Criar GIF'**
  String get toolsGifCreate;

  /// No description provided for @editorEditedFileName.
  ///
  /// In pt, this message translates to:
  /// **'{name} (editado)'**
  String editorEditedFileName(String name);

  /// No description provided for @editorEditedImageName.
  ///
  /// In pt, this message translates to:
  /// **'{name} (editada)'**
  String editorEditedImageName(String name);

  /// No description provided for @settingsSectionAppearance.
  ///
  /// In pt, this message translates to:
  /// **'Aparência'**
  String get settingsSectionAppearance;

  /// No description provided for @settingsSectionDisplay.
  ///
  /// In pt, this message translates to:
  /// **'Exibição'**
  String get settingsSectionDisplay;

  /// No description provided for @settingsSectionFolders.
  ///
  /// In pt, this message translates to:
  /// **'Pastas'**
  String get settingsSectionFolders;

  /// No description provided for @settingsSectionVideoPlayer.
  ///
  /// In pt, this message translates to:
  /// **'Player de vídeo'**
  String get settingsSectionVideoPlayer;

  /// No description provided for @settingsSectionArchives.
  ///
  /// In pt, this message translates to:
  /// **'Compactação'**
  String get settingsSectionArchives;

  /// No description provided for @settingsSectionTextEditor.
  ///
  /// In pt, this message translates to:
  /// **'Editor de texto'**
  String get settingsSectionTextEditor;

  /// No description provided for @settingsSectionNetwork.
  ///
  /// In pt, this message translates to:
  /// **'Rede'**
  String get settingsSectionNetwork;

  /// No description provided for @settingsSectionApps.
  ///
  /// In pt, this message translates to:
  /// **'Apps'**
  String get settingsSectionApps;

  /// No description provided for @settingsSectionSecurity.
  ///
  /// In pt, this message translates to:
  /// **'Segurança'**
  String get settingsSectionSecurity;

  /// No description provided for @settingsSectionCleanup.
  ///
  /// In pt, this message translates to:
  /// **'Limpeza'**
  String get settingsSectionCleanup;

  /// No description provided for @settingsSectionBackup.
  ///
  /// In pt, this message translates to:
  /// **'Backup das configurações'**
  String get settingsSectionBackup;

  /// No description provided for @settingsSectionAbout.
  ///
  /// In pt, this message translates to:
  /// **'Sobre'**
  String get settingsSectionAbout;

  /// No description provided for @settingsUseTrash.
  ///
  /// In pt, this message translates to:
  /// **'Usar a lixeira'**
  String get settingsUseTrash;

  /// No description provided for @settingsUseTrashHint.
  ///
  /// In pt, this message translates to:
  /// **'Excluir move para a Lixeira do Nexa Files, de onde dá para restaurar'**
  String get settingsUseTrashHint;

  /// No description provided for @settingsAppLock.
  ///
  /// In pt, this message translates to:
  /// **'Bloquear o app'**
  String get settingsAppLock;

  /// No description provided for @settingsAppLockHint.
  ///
  /// In pt, this message translates to:
  /// **'Pede digital, rosto ou PIN do aparelho ao abrir o Nexa Files'**
  String get settingsAppLockHint;

  /// No description provided for @settingsAppLockConfirmReason.
  ///
  /// In pt, this message translates to:
  /// **'Confirmar o bloqueio do Nexa Files'**
  String get settingsAppLockConfirmReason;

  /// No description provided for @settingsAppLockNoCredential.
  ///
  /// In pt, this message translates to:
  /// **'Configure uma digital ou PIN no aparelho antes.'**
  String get settingsAppLockNoCredential;

  /// No description provided for @settingsLockServers.
  ///
  /// In pt, this message translates to:
  /// **'Pedir desbloqueio para abrir servidores'**
  String get settingsLockServers;

  /// No description provided for @settingsLockServersHint.
  ///
  /// In pt, this message translates to:
  /// **'Digital, rosto ou PIN antes de conectar a um servidor salvo'**
  String get settingsLockServersHint;

  /// No description provided for @settingsExportSettings.
  ///
  /// In pt, this message translates to:
  /// **'Salvar configurações'**
  String get settingsExportSettings;

  /// No description provided for @settingsExportSettingsHint.
  ///
  /// In pt, this message translates to:
  /// **'Favoritos, servidores e preferências (senhas não vão junto)'**
  String get settingsExportSettingsHint;

  /// No description provided for @settingsImportSettings.
  ///
  /// In pt, this message translates to:
  /// **'Restaurar configurações'**
  String get settingsImportSettings;

  /// No description provided for @settingsRestoreDefaults.
  ///
  /// In pt, this message translates to:
  /// **'Restaurar configurações padrão'**
  String get settingsRestoreDefaults;

  /// No description provided for @settingsRestoreDefaultsHint.
  ///
  /// In pt, this message translates to:
  /// **'Mantém favoritos, servidores, senhas e o bloqueio do app'**
  String get settingsRestoreDefaultsHint;

  /// No description provided for @settingsAboutVersion.
  ///
  /// In pt, this message translates to:
  /// **'Nexa Files {version}'**
  String settingsAboutVersion(String version);

  /// No description provided for @settingsAboutLegal.
  ///
  /// In pt, this message translates to:
  /// **'© 2026 Salientekill. Sem anúncios nem rastreamento; uso comercial proibido. Nada sai do aparelho sem você pedir.'**
  String get settingsAboutLegal;

  /// No description provided for @settingsCheckUpdates.
  ///
  /// In pt, this message translates to:
  /// **'Verificar atualizações ao abrir'**
  String get settingsCheckUpdates;

  /// No description provided for @settingsCheckUpdatesHint.
  ///
  /// In pt, this message translates to:
  /// **'Consulta o GitHub do Nexa no máximo a cada 12 horas'**
  String get settingsCheckUpdatesHint;

  /// No description provided for @settingsCheckUpdatesNow.
  ///
  /// In pt, this message translates to:
  /// **'Verificar atualizações'**
  String get settingsCheckUpdatesNow;

  /// No description provided for @settingsExportDiagnostics.
  ///
  /// In pt, this message translates to:
  /// **'Exportar diagnóstico'**
  String get settingsExportDiagnostics;

  /// No description provided for @settingsExportDiagnosticsHint.
  ///
  /// In pt, this message translates to:
  /// **'Registros de lentidão e travamentos para Download (sem conteúdo de arquivos)'**
  String get settingsExportDiagnosticsHint;

  /// No description provided for @settingsDevMode.
  ///
  /// In pt, this message translates to:
  /// **'Modo desenvolvedor'**
  String get settingsDevMode;

  /// No description provided for @settingsDevModeHint.
  ///
  /// In pt, this message translates to:
  /// **'Grava um registro detalhado (erros, player de vídeo e logs do sistema) que vai junto no diagnóstico. Pode incluir nomes de arquivos. Deixe desligado no uso normal'**
  String get settingsDevModeHint;

  /// No description provided for @galleryNoDate.
  ///
  /// In pt, this message translates to:
  /// **'Sem data'**
  String get galleryNoDate;

  /// No description provided for @settingsDiagnosticsSaved.
  ///
  /// In pt, this message translates to:
  /// **'Diagnóstico salvo em {path}'**
  String settingsDiagnosticsSaved(String path);

  /// No description provided for @settingsDiagnosticsFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível exportar o diagnóstico: {error}'**
  String settingsDiagnosticsFailed(String error);

  /// No description provided for @settingsAutoCleanScheduleFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível agendar: {error}'**
  String settingsAutoCleanScheduleFailed(String error);

  /// No description provided for @settingsAutoCleanHint.
  ///
  /// In pt, this message translates to:
  /// **'{days, plural, =0{Apaga sozinho miniaturas em cache, arquivos temporários e o que está há mais de {days} dias na lixeira.} =1{Apaga sozinho miniaturas em cache, arquivos temporários e o que está há mais de {days} dias na lixeira.} other{Apaga sozinho miniaturas em cache, arquivos temporários e o que está há mais de {days} dias na lixeira.}}'**
  String settingsAutoCleanHint(int days);

  /// No description provided for @settingsAutoCleanOff.
  ///
  /// In pt, this message translates to:
  /// **'Desligada'**
  String get settingsAutoCleanOff;

  /// No description provided for @settingsAutoCleanDaily.
  ///
  /// In pt, this message translates to:
  /// **'Diária'**
  String get settingsAutoCleanDaily;

  /// No description provided for @settingsAutoCleanWeekly.
  ///
  /// In pt, this message translates to:
  /// **'Semanal'**
  String get settingsAutoCleanWeekly;

  /// No description provided for @settingsAutoCleanMonthly.
  ///
  /// In pt, this message translates to:
  /// **'Mensal'**
  String get settingsAutoCleanMonthly;

  /// No description provided for @settingsAutoCleanLast.
  ///
  /// In pt, this message translates to:
  /// **'Última: {date} · {freed} liberados ({items})'**
  String settingsAutoCleanLast(String date, String freed, String items);

  /// No description provided for @settingsAutoCleanWindowsNote.
  ///
  /// In pt, this message translates to:
  /// **'No Windows, roda ao abrir o app.'**
  String get settingsAutoCleanWindowsNote;

  /// No description provided for @settingsSavedTo.
  ///
  /// In pt, this message translates to:
  /// **'Salvo em {path}'**
  String settingsSavedTo(String path);

  /// No description provided for @settingsSaveFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível salvar: {error}'**
  String settingsSaveFailed(String error);

  /// No description provided for @settingsPickBackup.
  ///
  /// In pt, this message translates to:
  /// **'Escolha o backup (.json)'**
  String get settingsPickBackup;

  /// No description provided for @settingsRestored.
  ///
  /// In pt, this message translates to:
  /// **'Configurações restauradas'**
  String get settingsRestored;

  /// No description provided for @settingsInvalidFile.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo inválido'**
  String get settingsInvalidFile;

  /// No description provided for @settingsDynamicColor.
  ///
  /// In pt, this message translates to:
  /// **'Cores do papel de parede'**
  String get settingsDynamicColor;

  /// No description provided for @settingsShowHidden.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar arquivos ocultos'**
  String get settingsShowHidden;

  /// No description provided for @settingsShowHiddenHint.
  ///
  /// In pt, this message translates to:
  /// **'Itens que começam com \".\"'**
  String get settingsShowHiddenHint;

  /// No description provided for @settingsHiddenItems.
  ///
  /// In pt, this message translates to:
  /// **'Itens ocultos'**
  String get settingsHiddenItems;

  /// No description provided for @settingsHiddenItemsEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Escondidos com \"Ocultar da lista\"'**
  String get settingsHiddenItemsEmpty;

  /// No description provided for @settingsHiddenItemsCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} itens fora da lista do navegador} =1{{count} item fora da lista do navegador} other{{count} itens fora da lista do navegador}}'**
  String settingsHiddenItemsCount(int count);

  /// No description provided for @settingsHiddenItemsAuthReason.
  ///
  /// In pt, this message translates to:
  /// **'Abrir os itens ocultos'**
  String get settingsHiddenItemsAuthReason;

  /// No description provided for @settingsThumbnails.
  ///
  /// In pt, this message translates to:
  /// **'Miniaturas de fotos, vídeos e APKs'**
  String get settingsThumbnails;

  /// No description provided for @settingsThumbnailsHint.
  ///
  /// In pt, this message translates to:
  /// **'Mostra a prévia no lugar do ícone'**
  String get settingsThumbnailsHint;

  /// No description provided for @settingsFolderAppIcons.
  ///
  /// In pt, this message translates to:
  /// **'Ícone do app nas pastas'**
  String get settingsFolderAppIcons;

  /// No description provided for @settingsFolderAppIconsHint.
  ///
  /// In pt, this message translates to:
  /// **'WhatsApp, Telegram e outras pastas criadas por apps'**
  String get settingsFolderAppIconsHint;

  /// No description provided for @settingsFolderCounts.
  ///
  /// In pt, this message translates to:
  /// **'Quantidade de itens nas pastas'**
  String get settingsFolderCounts;

  /// No description provided for @settingsFolderCountsHint.
  ///
  /// In pt, this message translates to:
  /// **'Mostra \"12 itens\" embaixo do nome'**
  String get settingsFolderCountsHint;

  /// No description provided for @settingsVolumeAlerts.
  ///
  /// In pt, this message translates to:
  /// **'Aviso ao conectar pendrive ou cartão'**
  String get settingsVolumeAlerts;

  /// No description provided for @settingsVolumeAlertsHint.
  ///
  /// In pt, this message translates to:
  /// **'Com atalho para abrir'**
  String get settingsVolumeAlertsHint;

  /// No description provided for @settingsRespectNomedia.
  ///
  /// In pt, this message translates to:
  /// **'Respeitar .nomedia'**
  String get settingsRespectNomedia;

  /// No description provided for @settingsRespectNomediaHint.
  ///
  /// In pt, this message translates to:
  /// **'Imagens, Vídeos e Áudio ignoram pastas marcadas, como nas galerias'**
  String get settingsRespectNomediaHint;

  /// No description provided for @settingsHomeDir.
  ///
  /// In pt, this message translates to:
  /// **'Pasta inicial'**
  String get settingsHomeDir;

  /// No description provided for @settingsDownloadDir.
  ///
  /// In pt, this message translates to:
  /// **'Pasta de downloads'**
  String get settingsDownloadDir;

  /// No description provided for @settingsReceiveDir.
  ///
  /// In pt, this message translates to:
  /// **'Pasta para arquivos recebidos'**
  String get settingsReceiveDir;

  /// No description provided for @settingsFolderDefault.
  ///
  /// In pt, this message translates to:
  /// **'{path} (padrão)'**
  String settingsFolderDefault(String path);

  /// No description provided for @settingsResetToDefault.
  ///
  /// In pt, this message translates to:
  /// **'Voltar ao padrão'**
  String get settingsResetToDefault;

  /// No description provided for @settingsUseThisFolder.
  ///
  /// In pt, this message translates to:
  /// **'Usar esta pasta'**
  String get settingsUseThisFolder;

  /// No description provided for @settingsResumePlayback.
  ///
  /// In pt, this message translates to:
  /// **'Continuar de onde parou'**
  String get settingsResumePlayback;

  /// No description provided for @settingsResumePlaybackHint.
  ///
  /// In pt, this message translates to:
  /// **'Reabre vídeos e áudios longos (10 min ou mais) no ponto em que você saiu'**
  String get settingsResumePlaybackHint;

  /// No description provided for @settingsHwDecoder.
  ///
  /// In pt, this message translates to:
  /// **'Decodificação por hardware'**
  String get settingsHwDecoder;

  /// No description provided for @settingsHwDecoderHint.
  ///
  /// In pt, this message translates to:
  /// **'Mais leve na bateria; desligue se o vídeo travar'**
  String get settingsHwDecoderHint;

  /// No description provided for @settingsPlayInBackground.
  ///
  /// In pt, this message translates to:
  /// **'Tocar em segundo plano'**
  String get settingsPlayInBackground;

  /// No description provided for @settingsPlayInBackgroundHint.
  ///
  /// In pt, this message translates to:
  /// **'O áudio continua ao sair do app'**
  String get settingsPlayInBackgroundHint;

  /// No description provided for @settingsSubtitles.
  ///
  /// In pt, this message translates to:
  /// **'Legendas'**
  String get settingsSubtitles;

  /// No description provided for @settingsSubtitlesSummary.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho {percent}%'**
  String settingsSubtitlesSummary(int percent);

  /// No description provided for @settingsSubtitlesSummaryBox.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho {percent}%, com fundo escuro'**
  String settingsSubtitlesSummaryBox(int percent);

  /// No description provided for @settingsDefaultSpeed.
  ///
  /// In pt, this message translates to:
  /// **'Velocidade padrão'**
  String get settingsDefaultSpeed;

  /// No description provided for @settingsDefaultSpeedHint.
  ///
  /// In pt, this message translates to:
  /// **'No player, o menu de velocidade muda só o vídeo aberto'**
  String get settingsDefaultSpeedHint;

  /// No description provided for @settingsDoubleTapSeek.
  ///
  /// In pt, this message translates to:
  /// **'Avanço do toque duplo'**
  String get settingsDoubleTapSeek;

  /// No description provided for @settingsDoubleTapSeekHint.
  ///
  /// In pt, this message translates to:
  /// **'Toque duas vezes nas laterais do vídeo'**
  String get settingsDoubleTapSeekHint;

  /// No description provided for @settingsVideoEnd.
  ///
  /// In pt, this message translates to:
  /// **'Ao terminar o vídeo'**
  String get settingsVideoEnd;

  /// No description provided for @settingsPlayerGestures.
  ///
  /// In pt, this message translates to:
  /// **'Gestos de brilho e volume'**
  String get settingsPlayerGestures;

  /// No description provided for @settingsPlayerGesturesHint.
  ///
  /// In pt, this message translates to:
  /// **'Arrastar na vertical: esquerda brilho, direita volume'**
  String get settingsPlayerGesturesHint;

  /// No description provided for @settingsOpenLandscape.
  ///
  /// In pt, this message translates to:
  /// **'Abrir na horizontal'**
  String get settingsOpenLandscape;

  /// No description provided for @settingsOpenLandscapeHint.
  ///
  /// In pt, this message translates to:
  /// **'Gira a tela conforme o vídeo; desligado, abre em pé'**
  String get settingsOpenLandscapeHint;

  /// No description provided for @settingsPauseOnNoisy.
  ///
  /// In pt, this message translates to:
  /// **'Pausar ao desconectar o fone'**
  String get settingsPauseOnNoisy;

  /// No description provided for @settingsPauseOnNoisyHint.
  ///
  /// In pt, this message translates to:
  /// **'Vale para fone com fio e Bluetooth'**
  String get settingsPauseOnNoisyHint;

  /// No description provided for @settingsDefaultPackFormat.
  ///
  /// In pt, this message translates to:
  /// **'Formato padrão ao compactar'**
  String get settingsDefaultPackFormat;

  /// No description provided for @settingsDefaultZipLevel.
  ///
  /// In pt, this message translates to:
  /// **'Compressão padrão do ZIP'**
  String get settingsDefaultZipLevel;

  /// No description provided for @settingsBackupBeforeUninstall.
  ///
  /// In pt, this message translates to:
  /// **'Copiar o APK antes de desinstalar'**
  String get settingsBackupBeforeUninstall;

  /// No description provided for @settingsBackupBeforeUninstallHint.
  ///
  /// In pt, this message translates to:
  /// **'Dá para reinstalar depois, mesmo sem a loja'**
  String get settingsBackupBeforeUninstallHint;

  /// No description provided for @settingsAppBackupDir.
  ///
  /// In pt, this message translates to:
  /// **'Pasta de backup de apps'**
  String get settingsAppBackupDir;

  /// No description provided for @settingsOfferCleanAppFolders.
  ///
  /// In pt, this message translates to:
  /// **'Oferecer limpar as pastas do app ao desinstalar'**
  String get settingsOfferCleanAppFolders;

  /// No description provided for @settingsOfferCleanAppFoldersHint.
  ///
  /// In pt, this message translates to:
  /// **'Android/data, media e obb que o app deixou para trás'**
  String get settingsOfferCleanAppFoldersHint;

  /// No description provided for @settingsEditorFontSize.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho da fonte do editor'**
  String get settingsEditorFontSize;

  /// No description provided for @settingsEditorWrap.
  ///
  /// In pt, this message translates to:
  /// **'Quebrar linhas'**
  String get settingsEditorWrap;

  /// No description provided for @settingsEditorWrapHint.
  ///
  /// In pt, this message translates to:
  /// **'Linhas longas continuam embaixo, sem rolar para o lado'**
  String get settingsEditorWrapHint;

  /// No description provided for @settingsEditorLineNumbers.
  ///
  /// In pt, this message translates to:
  /// **'Números de linha'**
  String get settingsEditorLineNumbers;

  /// No description provided for @settingsEditorAutoSave.
  ///
  /// In pt, this message translates to:
  /// **'Salvar automaticamente'**
  String get settingsEditorAutoSave;

  /// No description provided for @settingsEditorAutoSaveHint.
  ///
  /// In pt, this message translates to:
  /// **'Grava o arquivo alguns segundos depois de cada mudança'**
  String get settingsEditorAutoSaveHint;

  /// No description provided for @settingsFtpPort.
  ///
  /// In pt, this message translates to:
  /// **'Porta do servidor FTP'**
  String get settingsFtpPort;

  /// No description provided for @settingsFtpPortLabel.
  ///
  /// In pt, this message translates to:
  /// **'Porta (vazio = automática)'**
  String get settingsFtpPortLabel;

  /// No description provided for @settingsFtpPortInvalid.
  ///
  /// In pt, this message translates to:
  /// **'Use um número de 1025 a 65534'**
  String get settingsFtpPortInvalid;

  /// No description provided for @settingsFtpPortAuto.
  ///
  /// In pt, this message translates to:
  /// **'Automática (2121 ou outra livre)'**
  String get settingsFtpPortAuto;

  /// No description provided for @settingsFtpPortReset.
  ///
  /// In pt, this message translates to:
  /// **'Voltar à automática'**
  String get settingsFtpPortReset;

  /// No description provided for @settingsSyncEdited.
  ///
  /// In pt, this message translates to:
  /// **'Enviar de volta arquivos editados'**
  String get settingsSyncEdited;

  /// No description provided for @settingsSyncEditedHint.
  ///
  /// In pt, this message translates to:
  /// **'Ao voltar de outro app, oferece enviar ao servidor o arquivo remoto alterado'**
  String get settingsSyncEditedHint;

  /// No description provided for @settingsFtpPasswordRandom.
  ///
  /// In pt, this message translates to:
  /// **'Senha aleatória a cada início'**
  String get settingsFtpPasswordRandom;

  /// No description provided for @settingsFtpPasswordSaved.
  ///
  /// In pt, this message translates to:
  /// **'Senha fixa salva'**
  String get settingsFtpPasswordSaved;

  /// No description provided for @settingsFtpPasswordSaveFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível salvar a senha: {error}'**
  String settingsFtpPasswordSaveFailed(String error);

  /// No description provided for @settingsFtpPassword.
  ///
  /// In pt, this message translates to:
  /// **'Senha fixa do FTP'**
  String get settingsFtpPassword;

  /// No description provided for @settingsFtpPasswordLabel.
  ///
  /// In pt, this message translates to:
  /// **'Senha (vazio = aleatória)'**
  String get settingsFtpPasswordLabel;

  /// No description provided for @settingsFtpPasswordTooShort.
  ///
  /// In pt, this message translates to:
  /// **'Use pelo menos 4 caracteres'**
  String get settingsFtpPasswordTooShort;

  /// No description provided for @settingsFtpPasswordSet.
  ///
  /// In pt, this message translates to:
  /// **'Definida (o usuário continua \"nexa\")'**
  String get settingsFtpPasswordSet;

  /// No description provided for @settingsFtpPasswordNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma: muda a cada início'**
  String get settingsFtpPasswordNone;

  /// No description provided for @settingsFtpPasswordReset.
  ///
  /// In pt, this message translates to:
  /// **'Voltar à senha aleatória'**
  String get settingsFtpPasswordReset;

  /// No description provided for @settingsCleaning.
  ///
  /// In pt, this message translates to:
  /// **'Limpando…'**
  String get settingsCleaning;

  /// No description provided for @settingsFreed.
  ///
  /// In pt, this message translates to:
  /// **'{size} liberados'**
  String settingsFreed(String size);

  /// No description provided for @settingsCleanFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível limpar: {error}'**
  String settingsCleanFailed(String error);

  /// No description provided for @settingsRescheduleFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível reagendar: {error}'**
  String settingsRescheduleFailed(String error);

  /// No description provided for @settingsClearCache.
  ///
  /// In pt, this message translates to:
  /// **'Limpar cache agora'**
  String get settingsClearCache;

  /// No description provided for @settingsClearCacheHint.
  ///
  /// In pt, this message translates to:
  /// **'Miniaturas e arquivos temporários'**
  String get settingsClearCacheHint;

  /// No description provided for @settingsTrashDays.
  ///
  /// In pt, this message translates to:
  /// **'Dias na lixeira'**
  String get settingsTrashDays;

  /// No description provided for @settingsTrashDaysHint.
  ///
  /// In pt, this message translates to:
  /// **'Depois disso, a limpeza automática apaga de vez'**
  String get settingsTrashDaysHint;

  /// No description provided for @settingsClearHistory.
  ///
  /// In pt, this message translates to:
  /// **'Limpar histórico de reprodução'**
  String get settingsClearHistory;

  /// No description provided for @settingsClearHistoryHint.
  ///
  /// In pt, this message translates to:
  /// **'Esquece onde você parou em cada vídeo'**
  String get settingsClearHistoryHint;

  /// No description provided for @settingsHistoryAlreadyEmpty.
  ///
  /// In pt, this message translates to:
  /// **'O histórico já estava vazio'**
  String get settingsHistoryAlreadyEmpty;

  /// No description provided for @settingsHistoryCleared.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Histórico limpo: {count} vídeos} =1{Histórico limpo: {count} vídeo} other{Histórico limpo: {count} vídeos}}'**
  String settingsHistoryCleared(int count);

  /// No description provided for @settingsRestoreDefaultsTitle.
  ///
  /// In pt, this message translates to:
  /// **'Restaurar configurações padrão?'**
  String get settingsRestoreDefaultsTitle;

  /// No description provided for @settingsRestoreDefaultsBody.
  ///
  /// In pt, this message translates to:
  /// **'Tema, exibição, player e limpeza voltam ao original. Favoritos, servidores, senhas e o bloqueio do app continuam como estão.'**
  String get settingsRestoreDefaultsBody;

  /// No description provided for @settingsRestore.
  ///
  /// In pt, this message translates to:
  /// **'Restaurar'**
  String get settingsRestore;

  /// No description provided for @settingsUnscheduleFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível desagendar a limpeza: {error}'**
  String settingsUnscheduleFailed(String error);

  /// No description provided for @settingsRestoredDefaults.
  ///
  /// In pt, this message translates to:
  /// **'Configurações restauradas ao padrão'**
  String get settingsRestoredDefaults;

  /// No description provided for @commonConfirm.
  ///
  /// In pt, this message translates to:
  /// **'Confirmar'**
  String get commonConfirm;

  /// No description provided for @commonChecksumReadFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível ler o arquivo: {error}'**
  String commonChecksumReadFailed(String error);

  /// No description provided for @commonChecksumCompareTitle.
  ///
  /// In pt, this message translates to:
  /// **'Comparar com hash'**
  String get commonChecksumCompareTitle;

  /// No description provided for @commonChecksumCompareLabel.
  ///
  /// In pt, this message translates to:
  /// **'MD5, SHA-1 ou SHA-256'**
  String get commonChecksumCompareLabel;

  /// No description provided for @commonChecksumMatch.
  ///
  /// In pt, this message translates to:
  /// **'✓ Confere ({algorithm}): arquivo íntegro'**
  String commonChecksumMatch(String algorithm);

  /// No description provided for @commonChecksumMismatch.
  ///
  /// In pt, this message translates to:
  /// **'✗ Não confere: arquivo diferente ou corrompido'**
  String get commonChecksumMismatch;

  /// No description provided for @commonChecksumVerify.
  ///
  /// In pt, this message translates to:
  /// **'Verificar integridade (MD5/SHA)'**
  String get commonChecksumVerify;

  /// No description provided for @commonChecksumComputing.
  ///
  /// In pt, this message translates to:
  /// **'Calculando hashes…'**
  String get commonChecksumComputing;

  /// No description provided for @commonChecksumCopied.
  ///
  /// In pt, this message translates to:
  /// **'{algorithm} copiado'**
  String commonChecksumCopied(String algorithm);

  /// No description provided for @commonChecksumCompareButton.
  ///
  /// In pt, this message translates to:
  /// **'Comparar com um hash'**
  String get commonChecksumCompareButton;

  /// No description provided for @commonPickKind.
  ///
  /// In pt, this message translates to:
  /// **'Escolher {kind}'**
  String commonPickKind(String kind);

  /// No description provided for @commonFilterByName.
  ///
  /// In pt, this message translates to:
  /// **'Filtrar por nome'**
  String get commonFilterByName;

  /// No description provided for @commonUseCount.
  ///
  /// In pt, this message translates to:
  /// **'Usar {count}'**
  String commonUseCount(int count);

  /// No description provided for @commonNothingFound.
  ///
  /// In pt, this message translates to:
  /// **'Nada encontrado'**
  String get commonNothingFound;

  /// No description provided for @commonChoose.
  ///
  /// In pt, this message translates to:
  /// **'Escolher'**
  String get commonChoose;

  /// No description provided for @commonUse.
  ///
  /// In pt, this message translates to:
  /// **'Usar'**
  String get commonUse;

  /// No description provided for @commonLabelWithCount.
  ///
  /// In pt, this message translates to:
  /// **'{label} {count}'**
  String commonLabelWithCount(int count, String label);

  /// No description provided for @commonNoFolderPermission.
  ///
  /// In pt, this message translates to:
  /// **'Sem permissão para abrir esta pasta.'**
  String get commonNoFolderPermission;

  /// No description provided for @commonNewFolder.
  ///
  /// In pt, this message translates to:
  /// **'Nova pasta'**
  String get commonNewFolder;

  /// No description provided for @commonCreate.
  ///
  /// In pt, this message translates to:
  /// **'Criar'**
  String get commonCreate;

  /// No description provided for @commonEmptyFolder.
  ///
  /// In pt, this message translates to:
  /// **'Pasta vazia'**
  String get commonEmptyFolder;

  /// No description provided for @commonNoSubfolders.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma subpasta'**
  String get commonNoSubfolders;

  /// No description provided for @commonThemeLight.
  ///
  /// In pt, this message translates to:
  /// **'Claro'**
  String get commonThemeLight;

  /// No description provided for @commonThemeDark.
  ///
  /// In pt, this message translates to:
  /// **'Escuro'**
  String get commonThemeDark;

  /// No description provided for @commonThemeOled.
  ///
  /// In pt, this message translates to:
  /// **'Preto OLED'**
  String get commonThemeOled;

  /// No description provided for @commonTheme.
  ///
  /// In pt, this message translates to:
  /// **'Tema'**
  String get commonTheme;

  /// No description provided for @commonThemeOledHint.
  ///
  /// In pt, this message translates to:
  /// **'Em telas OLED/AMOLED, pixel preto fica apagado e gasta menos bateria.'**
  String get commonThemeOledHint;

  /// No description provided for @commonThemeSystemHintOled.
  ///
  /// In pt, this message translates to:
  /// **'Segue o aparelho; no modo escuro usa preto OLED.'**
  String get commonThemeSystemHintOled;

  /// No description provided for @commonThemeSystemHintGray.
  ///
  /// In pt, this message translates to:
  /// **'Segue o aparelho; no modo escuro usa cinza escuro.'**
  String get commonThemeSystemHintGray;

  /// No description provided for @commonAppColor.
  ///
  /// In pt, this message translates to:
  /// **'Cor do app'**
  String get commonAppColor;

  /// No description provided for @commonAppColorSemantics.
  ///
  /// In pt, this message translates to:
  /// **'Cor {name}'**
  String commonAppColorSemantics(String name);

  /// No description provided for @commonSeedTeal.
  ///
  /// In pt, this message translates to:
  /// **'Verde-água'**
  String get commonSeedTeal;

  /// No description provided for @commonSeedGreen.
  ///
  /// In pt, this message translates to:
  /// **'Verde'**
  String get commonSeedGreen;

  /// No description provided for @commonSeedAmber.
  ///
  /// In pt, this message translates to:
  /// **'Âmbar'**
  String get commonSeedAmber;

  /// No description provided for @commonSeedOrange.
  ///
  /// In pt, this message translates to:
  /// **'Laranja'**
  String get commonSeedOrange;

  /// No description provided for @commonSeedPink.
  ///
  /// In pt, this message translates to:
  /// **'Rosa'**
  String get commonSeedPink;

  /// No description provided for @commonSeedPurple.
  ///
  /// In pt, this message translates to:
  /// **'Roxo'**
  String get commonSeedPurple;

  /// No description provided for @settingsNoDownloadFolder.
  ///
  /// In pt, this message translates to:
  /// **'pasta Download não encontrada'**
  String get settingsNoDownloadFolder;

  /// No description provided for @uiUnlockReason.
  ///
  /// In pt, this message translates to:
  /// **'Desbloquear o Nexa Files'**
  String get uiUnlockReason;

  /// No description provided for @uiLocked.
  ///
  /// In pt, this message translates to:
  /// **'Nexa Files está bloqueado'**
  String get uiLocked;

  /// No description provided for @uiUnlock.
  ///
  /// In pt, this message translates to:
  /// **'Desbloquear'**
  String get uiUnlock;

  /// No description provided for @uiHiddenNotice.
  ///
  /// In pt, this message translates to:
  /// **'Só somem da lista do Nexa. Não é proteção: para isso use o Cofre.'**
  String get uiHiddenNotice;

  /// No description provided for @uiHiddenEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum item oculto'**
  String get uiHiddenEmpty;

  /// No description provided for @uiHiddenEmptyHint.
  ///
  /// In pt, this message translates to:
  /// **'Use \"Ocultar da lista\" no menu de um arquivo ou pasta.'**
  String get uiHiddenEmptyHint;

  /// No description provided for @uiOptions.
  ///
  /// In pt, this message translates to:
  /// **'Opções'**
  String get uiOptions;

  /// No description provided for @uiShowAgain.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar de novo'**
  String get uiShowAgain;

  /// No description provided for @uiOpenLocation.
  ///
  /// In pt, this message translates to:
  /// **'Abrir local'**
  String get uiOpenLocation;

  /// No description provided for @uiUnhidden.
  ///
  /// In pt, this message translates to:
  /// **'\"{name}\" voltou para a lista'**
  String uiUnhidden(String name);

  /// No description provided for @uiUnnamedFile.
  ///
  /// In pt, this message translates to:
  /// **'arquivo'**
  String get uiUnnamedFile;

  /// No description provided for @uiReceiving.
  ///
  /// In pt, this message translates to:
  /// **'Recebendo {what}…'**
  String uiReceiving(String what);

  /// No description provided for @uiReceivingSize.
  ///
  /// In pt, this message translates to:
  /// **'Recebendo {what} ({size})…'**
  String uiReceivingSize(String size, String what);

  /// No description provided for @uiReadFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível ler: {error}'**
  String uiReadFailed(String error);

  /// No description provided for @uiSaveIn.
  ///
  /// In pt, this message translates to:
  /// **'Salvar em'**
  String get uiSaveIn;

  /// No description provided for @uiSaveHere.
  ///
  /// In pt, this message translates to:
  /// **'Salvar aqui'**
  String get uiSaveHere;

  /// No description provided for @uiSavingTo.
  ///
  /// In pt, this message translates to:
  /// **'Salvando em {path}'**
  String uiSavingTo(String path);

  /// No description provided for @uiNothingShared.
  ///
  /// In pt, this message translates to:
  /// **'Nada que dê para salvar foi compartilhado'**
  String get uiNothingShared;

  /// No description provided for @uiReceivedText.
  ///
  /// In pt, this message translates to:
  /// **'Texto recebido'**
  String get uiReceivedText;

  /// No description provided for @uiReceivedFiles.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} arquivos recebidos} =1{{count} arquivo recebido} other{{count} arquivos recebidos}}'**
  String uiReceivedFiles(int count);

  /// No description provided for @uiAndMore.
  ///
  /// In pt, this message translates to:
  /// **'e mais {count}…'**
  String uiAndMore(int count);

  /// No description provided for @uiSaveToNexa.
  ///
  /// In pt, this message translates to:
  /// **'Salvar no Nexa'**
  String get uiSaveToNexa;

  /// No description provided for @uiLastFolder.
  ///
  /// In pt, this message translates to:
  /// **'Última pasta: {path}'**
  String uiLastFolder(String path);

  /// No description provided for @uiSendToDevice.
  ///
  /// In pt, this message translates to:
  /// **'Enviar para aparelho'**
  String get uiSendToDevice;

  /// No description provided for @uiSaveAsText.
  ///
  /// In pt, this message translates to:
  /// **'Salvar como texto (.txt)'**
  String get uiSaveAsText;

  /// No description provided for @uiDownloadWithDownloader.
  ///
  /// In pt, this message translates to:
  /// **'Baixar com o Downloader'**
  String get uiDownloadWithDownloader;

  /// No description provided for @uiPickFiles.
  ///
  /// In pt, this message translates to:
  /// **'Escolher arquivos'**
  String get uiPickFiles;

  /// No description provided for @uiPickFile.
  ///
  /// In pt, this message translates to:
  /// **'Escolher arquivo'**
  String get uiPickFile;

  /// No description provided for @uiWelcome.
  ///
  /// In pt, this message translates to:
  /// **'Bem-vindo ao Nexa Files'**
  String get uiWelcome;

  /// No description provided for @uiPermissionBody.
  ///
  /// In pt, this message translates to:
  /// **'Para navegar, copiar, analisar e limpar seus arquivos, o Nexa Files precisa de acesso ao armazenamento. Nada sai do seu aparelho sem você pedir.'**
  String get uiPermissionBody;

  /// No description provided for @uiAllowAccess.
  ///
  /// In pt, this message translates to:
  /// **'Permitir acesso'**
  String get uiAllowAccess;

  /// No description provided for @uiTabHome.
  ///
  /// In pt, this message translates to:
  /// **'Início'**
  String get uiTabHome;

  /// No description provided for @uiTabFiles.
  ///
  /// In pt, this message translates to:
  /// **'Arquivos'**
  String get uiTabFiles;

  /// No description provided for @uiTabAnalysis.
  ///
  /// In pt, this message translates to:
  /// **'Análise'**
  String get uiTabAnalysis;

  /// No description provided for @uiTabNetwork.
  ///
  /// In pt, this message translates to:
  /// **'Rede'**
  String get uiTabNetwork;

  /// No description provided for @uiTaskPreparing.
  ///
  /// In pt, this message translates to:
  /// **'Preparando…'**
  String get uiTaskPreparing;

  /// No description provided for @uiTaskMoved.
  ///
  /// In pt, this message translates to:
  /// **'Movido'**
  String get uiTaskMoved;

  /// No description provided for @uiTaskQueued.
  ///
  /// In pt, this message translates to:
  /// **'Na fila'**
  String get uiTaskQueued;

  /// No description provided for @uiTaskPaused.
  ///
  /// In pt, this message translates to:
  /// **'Pausado'**
  String get uiTaskPaused;

  /// No description provided for @uiTaskPausing.
  ///
  /// In pt, this message translates to:
  /// **'Pausando…'**
  String get uiTaskPausing;

  /// No description provided for @uiTaskPause.
  ///
  /// In pt, this message translates to:
  /// **'Pausar'**
  String get uiTaskPause;

  /// No description provided for @uiTaskResume.
  ///
  /// In pt, this message translates to:
  /// **'Continuar'**
  String get uiTaskResume;

  /// No description provided for @uiTaskStartNow.
  ///
  /// In pt, this message translates to:
  /// **'Começar agora'**
  String get uiTaskStartNow;

  /// No description provided for @uiTaskQueueTo.
  ///
  /// In pt, this message translates to:
  /// **'{what} para {folder}'**
  String uiTaskQueueTo(String what, String folder);

  /// No description provided for @uiTaskQueueMore.
  ///
  /// In pt, this message translates to:
  /// **'Mais {count} na fila'**
  String uiTaskQueueMore(int count);

  /// No description provided for @uiTaskUndone.
  ///
  /// In pt, this message translates to:
  /// **'Desfeito'**
  String get uiTaskUndone;

  /// No description provided for @coreUndoing.
  ///
  /// In pt, this message translates to:
  /// **'Desfazendo'**
  String get coreUndoing;

  /// No description provided for @uiTaskCopied.
  ///
  /// In pt, this message translates to:
  /// **'Copiado'**
  String get uiTaskCopied;

  /// No description provided for @uiTaskFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falhou'**
  String get uiTaskFailed;

  /// No description provided for @uiTaskCancelled.
  ///
  /// In pt, this message translates to:
  /// **'Cancelado'**
  String get uiTaskCancelled;

  /// No description provided for @uiProgress.
  ///
  /// In pt, this message translates to:
  /// **'{done} de {total}'**
  String uiProgress(String done, String total);

  /// No description provided for @uiErrorWith.
  ///
  /// In pt, this message translates to:
  /// **'Erro: {error}'**
  String uiErrorWith(String error);

  /// No description provided for @uiTrashEmptyTitle.
  ///
  /// In pt, this message translates to:
  /// **'Esvaziar a lixeira?'**
  String get uiTrashEmptyTitle;

  /// No description provided for @uiTrashEmptyBody.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} itens serão apagados para sempre.} =1{{count} item será apagado para sempre.} other{{count} itens serão apagados para sempre.}}'**
  String uiTrashEmptyBody(int count);

  /// No description provided for @uiTrashEmptyAction.
  ///
  /// In pt, this message translates to:
  /// **'Esvaziar'**
  String get uiTrashEmptyAction;

  /// No description provided for @uiTrashEmptied.
  ///
  /// In pt, this message translates to:
  /// **'Lixeira esvaziada'**
  String get uiTrashEmptied;

  /// No description provided for @uiTrash.
  ///
  /// In pt, this message translates to:
  /// **'Lixeira'**
  String get uiTrash;

  /// No description provided for @uiTrashIsEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Lixeira vazia'**
  String get uiTrashIsEmpty;

  /// No description provided for @uiTrashIsEmptyHint.
  ///
  /// In pt, this message translates to:
  /// **'Itens excluídos ficam aqui até você restaurar ou esvaziar.'**
  String get uiTrashIsEmptyHint;

  /// No description provided for @uiTrashDeletedAt.
  ///
  /// In pt, this message translates to:
  /// **'{size} · excluído {date}'**
  String uiTrashDeletedAt(String date, String size);

  /// No description provided for @uiTrashRestored.
  ///
  /// In pt, this message translates to:
  /// **'Restaurado'**
  String get uiTrashRestored;

  /// No description provided for @uiTrashDeleteForever.
  ///
  /// In pt, this message translates to:
  /// **'Apagar para sempre'**
  String get uiTrashDeleteForever;

  /// No description provided for @uiTrashDeleteForeverTitle.
  ///
  /// In pt, this message translates to:
  /// **'Apagar para sempre?'**
  String get uiTrashDeleteForeverTitle;

  /// No description provided for @uiTrashDeleteAction.
  ///
  /// In pt, this message translates to:
  /// **'Apagar'**
  String get uiTrashDeleteAction;

  /// No description provided for @uiTrashDeleted.
  ///
  /// In pt, this message translates to:
  /// **'Apagado'**
  String get uiTrashDeleted;

  /// No description provided for @uiUpdateCheckFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível verificar: {error}'**
  String uiUpdateCheckFailed(String error);

  /// No description provided for @uiUpdateNone.
  ///
  /// In pt, this message translates to:
  /// **'Você já está na versão mais recente.'**
  String get uiUpdateNone;

  /// No description provided for @uiUpdateAvailable.
  ///
  /// In pt, this message translates to:
  /// **'Nexa Files {version} disponível'**
  String uiUpdateAvailable(String version);

  /// No description provided for @uiUpdateNoNotes.
  ///
  /// In pt, this message translates to:
  /// **'Há uma nova versão no GitHub.'**
  String get uiUpdateNoNotes;

  /// No description provided for @uiUpdateSkip.
  ///
  /// In pt, this message translates to:
  /// **'Ignorar esta versão'**
  String get uiUpdateSkip;

  /// No description provided for @uiUpdateLater.
  ///
  /// In pt, this message translates to:
  /// **'Agora não'**
  String get uiUpdateLater;

  /// No description provided for @uiUpdateNow.
  ///
  /// In pt, this message translates to:
  /// **'Atualizar'**
  String get uiUpdateNow;

  /// No description provided for @uiUpdateDownloading.
  ///
  /// In pt, this message translates to:
  /// **'Baixando {version}'**
  String uiUpdateDownloading(String version);

  /// No description provided for @uiUpdateInstallerFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir o instalador: {error}'**
  String uiUpdateInstallerFailed(String error);

  /// No description provided for @uiUpdateDownloadFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao baixar a atualização: {error}'**
  String uiUpdateDownloadFailed(String error);

  /// No description provided for @uiVolumeConnected.
  ///
  /// In pt, this message translates to:
  /// **'{name} conectado'**
  String uiVolumeConnected(String name);

  /// No description provided for @coreViewList.
  ///
  /// In pt, this message translates to:
  /// **'Lista'**
  String get coreViewList;

  /// No description provided for @coreViewCompact.
  ///
  /// In pt, this message translates to:
  /// **'Lista compacta'**
  String get coreViewCompact;

  /// No description provided for @coreViewGrid.
  ///
  /// In pt, this message translates to:
  /// **'Grade'**
  String get coreViewGrid;

  /// No description provided for @coreViewGallery.
  ///
  /// In pt, this message translates to:
  /// **'Grade grande'**
  String get coreViewGallery;

  /// No description provided for @coreVideoEndNext.
  ///
  /// In pt, this message translates to:
  /// **'Próximo da pasta'**
  String get coreVideoEndNext;

  /// No description provided for @coreVideoEndStop.
  ///
  /// In pt, this message translates to:
  /// **'Parar'**
  String get coreVideoEndStop;

  /// No description provided for @coreVideoEndClose.
  ///
  /// In pt, this message translates to:
  /// **'Fechar o player'**
  String get coreVideoEndClose;

  /// No description provided for @coreVideoEndRepeat.
  ///
  /// In pt, this message translates to:
  /// **'Repetir'**
  String get coreVideoEndRepeat;

  /// No description provided for @coreNotSettingsBackup.
  ///
  /// In pt, this message translates to:
  /// **'Não é um backup de configurações do Nexa Files'**
  String get coreNotSettingsBackup;

  /// No description provided for @coreKeepOldest.
  ///
  /// In pt, this message translates to:
  /// **'Mais antiga'**
  String get coreKeepOldest;

  /// No description provided for @coreKeepNewest.
  ///
  /// In pt, this message translates to:
  /// **'Mais nova'**
  String get coreKeepNewest;

  /// No description provided for @coreKeepShortestPath.
  ///
  /// In pt, this message translates to:
  /// **'Caminho mais curto'**
  String get coreKeepShortestPath;

  /// No description provided for @coreKeepInFolder.
  ///
  /// In pt, this message translates to:
  /// **'Numa pasta…'**
  String get coreKeepInFolder;

  /// No description provided for @coreJunkLeftoversTitle.
  ///
  /// In pt, this message translates to:
  /// **'Restos de apps desinstalados'**
  String get coreJunkLeftoversTitle;

  /// No description provided for @coreJunkLeftoversDesc.
  ///
  /// In pt, this message translates to:
  /// **'Pastas que apps já removidos deixaram. Revise antes de marcar; vão para a lixeira.'**
  String get coreJunkLeftoversDesc;

  /// No description provided for @coreJunkThumbsTitle.
  ///
  /// In pt, this message translates to:
  /// **'Miniaturas em cache'**
  String get coreJunkThumbsTitle;

  /// No description provided for @coreJunkThumbsDesc.
  ///
  /// In pt, this message translates to:
  /// **'Prévias geradas pela galeria; são recriadas quando necessário.'**
  String get coreJunkThumbsDesc;

  /// No description provided for @coreJunkCacheTitle.
  ///
  /// In pt, this message translates to:
  /// **'Cache temporário'**
  String get coreJunkCacheTitle;

  /// No description provided for @coreJunkCacheDesc.
  ///
  /// In pt, this message translates to:
  /// **'Pastas temporárias do sistema e deste app, sem uso há mais de um dia.'**
  String get coreJunkCacheDesc;

  /// No description provided for @coreJunkLooseTitle.
  ///
  /// In pt, this message translates to:
  /// **'Logs e temporários soltos'**
  String get coreJunkLooseTitle;

  /// No description provided for @coreJunkLooseDesc.
  ///
  /// In pt, this message translates to:
  /// **'Arquivos .tmp e .log fora das pastas de apps. Revise antes de marcar.'**
  String get coreJunkLooseDesc;

  /// No description provided for @coreJunkApksTitle.
  ///
  /// In pt, this message translates to:
  /// **'Instaladores APK'**
  String get coreJunkApksTitle;

  /// No description provided for @coreJunkApksDesc.
  ///
  /// In pt, this message translates to:
  /// **'APKs baixados. Depois de instalar o app, o arquivo não é mais necessário.'**
  String get coreJunkApksDesc;

  /// No description provided for @coreArchiveTooManyItems.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo com itens demais'**
  String get coreArchiveTooManyItems;

  /// No description provided for @coreArchiveNoSpace.
  ///
  /// In pt, this message translates to:
  /// **'O conteúdo não cabe no espaço livre'**
  String get coreArchiveNoSpace;

  /// No description provided for @corePackLevelFast.
  ///
  /// In pt, this message translates to:
  /// **'Rápida'**
  String get corePackLevelFast;

  /// No description provided for @corePackLevelNormal.
  ///
  /// In pt, this message translates to:
  /// **'Normal'**
  String get corePackLevelNormal;

  /// No description provided for @corePackLevelMax.
  ///
  /// In pt, this message translates to:
  /// **'Máxima'**
  String get corePackLevelMax;

  /// No description provided for @coreZipNoEntries.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma entrada ZIP encontrada'**
  String get coreZipNoEntries;

  /// No description provided for @coreEqNormal.
  ///
  /// In pt, this message translates to:
  /// **'Normal'**
  String get coreEqNormal;

  /// No description provided for @coreEqBass.
  ///
  /// In pt, this message translates to:
  /// **'Graves'**
  String get coreEqBass;

  /// No description provided for @coreEqVocal.
  ///
  /// In pt, this message translates to:
  /// **'Vocal'**
  String get coreEqVocal;

  /// No description provided for @coreEqTreble.
  ///
  /// In pt, this message translates to:
  /// **'Agudos'**
  String get coreEqTreble;

  /// No description provided for @coreEqRock.
  ///
  /// In pt, this message translates to:
  /// **'Rock'**
  String get coreEqRock;

  /// No description provided for @coreEqPop.
  ///
  /// In pt, this message translates to:
  /// **'Pop'**
  String get coreEqPop;

  /// No description provided for @coreEqClassical.
  ///
  /// In pt, this message translates to:
  /// **'Clássico'**
  String get coreEqClassical;

  /// No description provided for @coreEqNight.
  ///
  /// In pt, this message translates to:
  /// **'Noite (menos graves)'**
  String get coreEqNight;

  /// No description provided for @coreCaseKeep.
  ///
  /// In pt, this message translates to:
  /// **'Manter'**
  String get coreCaseKeep;

  /// No description provided for @coreCaseLower.
  ///
  /// In pt, this message translates to:
  /// **'minúsculas'**
  String get coreCaseLower;

  /// No description provided for @coreCaseUpper.
  ///
  /// In pt, this message translates to:
  /// **'MAIÚSCULAS'**
  String get coreCaseUpper;

  /// No description provided for @coreCaseTitle.
  ///
  /// In pt, this message translates to:
  /// **'Iniciais Maiúsculas'**
  String get coreCaseTitle;

  /// No description provided for @coreRenameDuplicate.
  ///
  /// In pt, this message translates to:
  /// **'Nome repetido'**
  String get coreRenameDuplicate;

  /// No description provided for @coreRenameExists.
  ///
  /// In pt, this message translates to:
  /// **'Já existe \"{name}\" na pasta'**
  String coreRenameExists(String name);

  /// No description provided for @coreDocxTooLarge.
  ///
  /// In pt, this message translates to:
  /// **'Documento grande demais para abrir'**
  String get coreDocxTooLarge;

  /// No description provided for @coreDocxNotWord.
  ///
  /// In pt, this message translates to:
  /// **'Não é um documento do Word (.docx)'**
  String get coreDocxNotWord;

  /// No description provided for @coreDocxNoBody.
  ///
  /// In pt, this message translates to:
  /// **'Documento sem corpo'**
  String get coreDocxNoBody;

  /// No description provided for @coreServerResponded.
  ///
  /// In pt, this message translates to:
  /// **'Servidor respondeu {code}'**
  String coreServerResponded(String code);

  /// No description provided for @coreKindImages.
  ///
  /// In pt, this message translates to:
  /// **'Imagens'**
  String get coreKindImages;

  /// No description provided for @coreKindVideos.
  ///
  /// In pt, this message translates to:
  /// **'Vídeos'**
  String get coreKindVideos;

  /// No description provided for @coreKindAudio.
  ///
  /// In pt, this message translates to:
  /// **'Áudio'**
  String get coreKindAudio;

  /// No description provided for @coreKindDocuments.
  ///
  /// In pt, this message translates to:
  /// **'Documentos'**
  String get coreKindDocuments;

  /// No description provided for @coreKindArchives.
  ///
  /// In pt, this message translates to:
  /// **'Compactados'**
  String get coreKindArchives;

  /// No description provided for @coreKindApps.
  ///
  /// In pt, this message translates to:
  /// **'APKs e programas'**
  String get coreKindApps;

  /// No description provided for @coreKindCode.
  ///
  /// In pt, this message translates to:
  /// **'Código e dados'**
  String get coreKindCode;

  /// No description provided for @coreKindOther.
  ///
  /// In pt, this message translates to:
  /// **'Outros'**
  String get coreKindOther;

  /// No description provided for @coreNameEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Digite um nome'**
  String get coreNameEmpty;

  /// No description provided for @coreNameInvalid.
  ///
  /// In pt, this message translates to:
  /// **'Nome inválido'**
  String get coreNameInvalid;

  /// No description provided for @coreNameTrailing.
  ///
  /// In pt, this message translates to:
  /// **'O nome não pode terminar com ponto ou espaço'**
  String get coreNameTrailing;

  /// No description provided for @coreNameReserved.
  ///
  /// In pt, this message translates to:
  /// **'Nome reservado pelo sistema'**
  String get coreNameReserved;

  /// No description provided for @coreNameTooLong.
  ///
  /// In pt, this message translates to:
  /// **'Nome muito longo'**
  String get coreNameTooLong;

  /// No description provided for @coreNameExists.
  ///
  /// In pt, this message translates to:
  /// **'Já existe um item com esse nome'**
  String get coreNameExists;

  /// No description provided for @coreGifNoFrames.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum quadro válido para o GIF'**
  String get coreGifNoFrames;

  /// No description provided for @coreImageUnreadable.
  ///
  /// In pt, this message translates to:
  /// **'Imagem ilegível'**
  String get coreImageUnreadable;

  /// No description provided for @corePagesEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Digite as páginas, ex.: 1-3, 5'**
  String get corePagesEmpty;

  /// No description provided for @corePageNotNumber.
  ///
  /// In pt, this message translates to:
  /// **'\"{text}\" não é um número de página'**
  String corePageNotNumber(String text);

  /// No description provided for @corePageMissing.
  ///
  /// In pt, this message translates to:
  /// **'A página {page} não existe (o PDF tem {total})'**
  String corePageMissing(String page, String total);

  /// No description provided for @corePageRangeReversed.
  ///
  /// In pt, this message translates to:
  /// **'Intervalo invertido: {range}'**
  String corePageRangeReversed(String range);

  /// No description provided for @corePdfImageUnsupported.
  ///
  /// In pt, this message translates to:
  /// **'Imagem não suportada: {name}'**
  String corePdfImageUnsupported(String name);

  /// No description provided for @coreVolumeSystem.
  ///
  /// In pt, this message translates to:
  /// **'Sistema'**
  String get coreVolumeSystem;

  /// No description provided for @coreVolumeInternal.
  ///
  /// In pt, this message translates to:
  /// **'Armazenamento interno'**
  String get coreVolumeInternal;

  /// No description provided for @coreVolumeSdCard.
  ///
  /// In pt, this message translates to:
  /// **'Cartão SD'**
  String get coreVolumeSdCard;

  /// No description provided for @coreVolumeDisk.
  ///
  /// In pt, this message translates to:
  /// **'Disco {root}'**
  String coreVolumeDisk(String root);

  /// No description provided for @coreSharedTextName.
  ///
  /// In pt, this message translates to:
  /// **'Texto {date}'**
  String coreSharedTextName(String date);

  /// No description provided for @coreEncodingNoChar.
  ///
  /// In pt, this message translates to:
  /// **'\"{char}\" não existe em {encoding}'**
  String coreEncodingNoChar(String char, String encoding);

  /// No description provided for @coreMoving.
  ///
  /// In pt, this message translates to:
  /// **'Movendo'**
  String get coreMoving;

  /// No description provided for @coreCopying.
  ///
  /// In pt, this message translates to:
  /// **'Copiando'**
  String get coreCopying;

  /// No description provided for @coreCopyIntoItself.
  ///
  /// In pt, this message translates to:
  /// **'Não é possível copiar uma pasta para dentro dela mesma'**
  String get coreCopyIntoItself;

  /// No description provided for @coreAlreadyInTrash.
  ///
  /// In pt, this message translates to:
  /// **'O item já está na lixeira'**
  String get coreAlreadyInTrash;

  /// No description provided for @coreGithubResponded.
  ///
  /// In pt, this message translates to:
  /// **'GitHub respondeu {code}'**
  String coreGithubResponded(String code);

  /// No description provided for @coreUpdateNoSums.
  ///
  /// In pt, this message translates to:
  /// **'A release não traz as somas SHA-256'**
  String get coreUpdateNoSums;

  /// No description provided for @coreUpdateNoSumFor.
  ///
  /// In pt, this message translates to:
  /// **'Sem soma SHA-256 para {name}'**
  String coreUpdateNoSumFor(String name);

  /// No description provided for @coreDownloadCancelled.
  ///
  /// In pt, this message translates to:
  /// **'Download cancelado'**
  String get coreDownloadCancelled;

  /// No description provided for @coreUpdateSumMismatch.
  ///
  /// In pt, this message translates to:
  /// **'O arquivo baixado não confere com a soma SHA-256 da release'**
  String get coreUpdateSumMismatch;

  /// No description provided for @coreVaultCorrupt.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo do cofre corrompido ou alterado'**
  String get coreVaultCorrupt;

  /// No description provided for @coreVaultExists.
  ///
  /// In pt, this message translates to:
  /// **'O cofre já existe'**
  String get coreVaultExists;

  /// No description provided for @coreVaultKeyDamaged.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo de chave do cofre danificado'**
  String get coreVaultKeyDamaged;

  /// No description provided for @coreVaultWrongPassword.
  ///
  /// In pt, this message translates to:
  /// **'Senha incorreta'**
  String get coreVaultWrongPassword;

  /// No description provided for @coreVaultNotVaultFile.
  ///
  /// In pt, this message translates to:
  /// **'Não é um arquivo do cofre'**
  String get coreVaultNotVaultFile;

  /// No description provided for @coreVaultIncomplete.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo do cofre incompleto'**
  String get coreVaultIncomplete;

  /// No description provided for @coreVaultOwnItems.
  ///
  /// In pt, this message translates to:
  /// **'Itens do próprio cofre não podem ir para o cofre'**
  String get coreVaultOwnItems;

  /// No description provided for @coreVaultVerifyFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao conferir \"{name}\"'**
  String coreVaultVerifyFailed(String name);

  /// No description provided for @coreTaskDone.
  ///
  /// In pt, this message translates to:
  /// **'{title}: concluído'**
  String coreTaskDone(String title);

  /// No description provided for @coreTaskFailed.
  ///
  /// In pt, this message translates to:
  /// **'{title}: falhou'**
  String coreTaskFailed(String title);

  /// No description provided for @coreBytesOf.
  ///
  /// In pt, this message translates to:
  /// **'{done} de {total}'**
  String coreBytesOf(String done, String total);

  /// No description provided for @coreDownloadingName.
  ///
  /// In pt, this message translates to:
  /// **'Baixando {name}'**
  String coreDownloadingName(String name);

  /// No description provided for @coreNameBadChars.
  ///
  /// In pt, this message translates to:
  /// **'Não use < > : \" / \\ | ? *'**
  String get coreNameBadChars;

  /// No description provided for @coreIndexStopped.
  ///
  /// In pt, this message translates to:
  /// **'O isolate do índice terminou'**
  String get coreIndexStopped;

  /// No description provided for @coreIndexClosed.
  ///
  /// In pt, this message translates to:
  /// **'Encerrado'**
  String get coreIndexClosed;

  /// No description provided for @coreCancelled.
  ///
  /// In pt, this message translates to:
  /// **'Cancelado'**
  String get coreCancelled;

  /// No description provided for @networkBackupNothingNew.
  ///
  /// In pt, this message translates to:
  /// **'Nada novo para enviar'**
  String get networkBackupNothingNew;

  /// No description provided for @networkBackupSent.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} arquivos enviados} =1{{count} arquivo enviado} other{{count} arquivos enviados}}'**
  String networkBackupSent(int count);

  /// No description provided for @networkBackupWithFailures.
  ///
  /// In pt, this message translates to:
  /// **'{sent}, {failed} com falha'**
  String networkBackupWithFailures(String sent, int failed);

  /// No description provided for @networkBackupFailedNoPassword.
  ///
  /// In pt, this message translates to:
  /// **'Falhou: abra o servidor uma vez no app para salvar a senha'**
  String get networkBackupFailedNoPassword;

  /// No description provided for @networkBackupFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falhou: {error}'**
  String networkBackupFailed(String error);

  /// No description provided for @networkSyncUpload.
  ///
  /// In pt, this message translates to:
  /// **'Enviar ao servidor'**
  String get networkSyncUpload;

  /// No description provided for @networkSyncDownload.
  ///
  /// In pt, this message translates to:
  /// **'Baixar do servidor'**
  String get networkSyncDownload;

  /// No description provided for @networkSyncBoth.
  ///
  /// In pt, this message translates to:
  /// **'Nos dois sentidos'**
  String get networkSyncBoth;

  /// No description provided for @networkResponseTooLarge.
  ///
  /// In pt, this message translates to:
  /// **'Resposta grande demais'**
  String get networkResponseTooLarge;

  /// No description provided for @networkDriveNotFound.
  ///
  /// In pt, this message translates to:
  /// **'Não encontrado no Drive'**
  String get networkDriveNotFound;

  /// No description provided for @networkDriveCannotDownload.
  ///
  /// In pt, this message translates to:
  /// **'Este tipo de item do Google não pode ser baixado'**
  String get networkDriveCannotDownload;

  /// No description provided for @networkDriveUploadNotStarted.
  ///
  /// In pt, this message translates to:
  /// **'Google Drive não abriu o envio'**
  String get networkDriveUploadNotStarted;

  /// No description provided for @networkGoogleNoKey.
  ///
  /// In pt, this message translates to:
  /// **'Build sem a chave do Google Drive'**
  String get networkGoogleNoKey;

  /// No description provided for @networkGoogleLoginIncomplete.
  ///
  /// In pt, this message translates to:
  /// **'O login no Google não foi concluído'**
  String get networkGoogleLoginIncomplete;

  /// No description provided for @networkGoogleNoAuthorization.
  ///
  /// In pt, this message translates to:
  /// **'O Google não devolveu a autorização'**
  String get networkGoogleNoAuthorization;

  /// No description provided for @networkGoogleLoginDonePage.
  ///
  /// In pt, this message translates to:
  /// **'Pronto! Pode fechar esta janela e voltar ao Nexa Files.'**
  String get networkGoogleLoginDonePage;

  /// No description provided for @networkGoogleLoginCanceledPage.
  ///
  /// In pt, this message translates to:
  /// **'Login cancelado.'**
  String get networkGoogleLoginCanceledPage;

  /// No description provided for @networkGoogleLoginCanceled.
  ///
  /// In pt, this message translates to:
  /// **'Login cancelado ({error})'**
  String networkGoogleLoginCanceled(String error);

  /// No description provided for @networkGoogleNoCode.
  ///
  /// In pt, this message translates to:
  /// **'sem código'**
  String get networkGoogleNoCode;

  /// No description provided for @networkGoogleSignInAgain.
  ///
  /// In pt, this message translates to:
  /// **'Entre de novo na conta Google'**
  String get networkGoogleSignInAgain;

  /// No description provided for @networkNearbyDefaultSender.
  ///
  /// In pt, this message translates to:
  /// **'Aparelho'**
  String get networkNearbyDefaultSender;

  /// No description provided for @networkNearbyNothingToSend.
  ///
  /// In pt, this message translates to:
  /// **'Nada para enviar'**
  String get networkNearbyNothingToSend;

  /// No description provided for @networkNearbyDeclined.
  ///
  /// In pt, this message translates to:
  /// **'O outro aparelho recusou'**
  String get networkNearbyDeclined;

  /// No description provided for @networkNearbyBusy.
  ///
  /// In pt, this message translates to:
  /// **'O outro aparelho está ocupado'**
  String get networkNearbyBusy;

  /// No description provided for @networkNearbyOutdated.
  ///
  /// In pt, this message translates to:
  /// **'O outro aparelho usa uma versão antiga do Nexa: atualize os dois para enviar com criptografia'**
  String get networkNearbyOutdated;

  /// No description provided for @networkNearbyFailedCode.
  ///
  /// In pt, this message translates to:
  /// **'Falha ({code})'**
  String networkNearbyFailedCode(String code);

  /// No description provided for @networkNearbySendFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao enviar {name}'**
  String networkNearbySendFailed(String name);

  /// No description provided for @networkPrivateKeyNotFound.
  ///
  /// In pt, this message translates to:
  /// **'Chave privada não encontrada. Edite o servidor e escolha a chave.'**
  String get networkPrivateKeyNotFound;

  /// No description provided for @networkFtpLoginFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível entrar no servidor FTP'**
  String get networkFtpLoginFailed;

  /// No description provided for @networkFolderInaccessible.
  ///
  /// In pt, this message translates to:
  /// **'Pasta inacessível'**
  String get networkFolderInaccessible;

  /// No description provided for @networkDownloadFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao baixar'**
  String get networkDownloadFailed;

  /// No description provided for @networkUploadFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao enviar'**
  String get networkUploadFailed;

  /// No description provided for @networkMkdirFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao criar pasta'**
  String get networkMkdirFailed;

  /// No description provided for @networkDeleteFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao excluir'**
  String get networkDeleteFailed;

  /// No description provided for @networkRenameFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao renomear'**
  String get networkRenameFailed;

  /// No description provided for @networkS3OpenBucket.
  ///
  /// In pt, this message translates to:
  /// **'Abra um bucket para enviar arquivos'**
  String get networkS3OpenBucket;

  /// No description provided for @networkS3RenameFilesOnly.
  ///
  /// In pt, this message translates to:
  /// **'No S3 só é possível renomear arquivos'**
  String get networkS3RenameFilesOnly;

  /// No description provided for @networkS3CopyFailed.
  ///
  /// In pt, this message translates to:
  /// **'S3: falha ao copiar'**
  String get networkS3CopyFailed;

  /// No description provided for @networkWrongCredentials.
  ///
  /// In pt, this message translates to:
  /// **'Usuário ou senha incorretos'**
  String get networkWrongCredentials;

  /// No description provided for @networkServerResponded.
  ///
  /// In pt, this message translates to:
  /// **'Servidor respondeu {code}'**
  String networkServerResponded(String code);

  /// No description provided for @networkWebFolder.
  ///
  /// In pt, this message translates to:
  /// **'Pasta'**
  String get networkWebFolder;

  /// No description provided for @networkWebUpload.
  ///
  /// In pt, this message translates to:
  /// **'Enviar para esta pasta'**
  String get networkWebUpload;

  /// No description provided for @networkWebError.
  ///
  /// In pt, this message translates to:
  /// **'Erro ao processar o pedido.'**
  String get networkWebError;

  /// No description provided for @networkBackupDifferent.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{{count} diferente no servidor, mantido} other{{count} diferentes no servidor, mantidos}}'**
  String networkBackupDifferent(int count);

  /// No description provided for @networkFolderSameName.
  ///
  /// In pt, this message translates to:
  /// **'Já existe uma pasta com esse nome no servidor'**
  String get networkFolderSameName;

  /// No description provided for @uiTaskUploaded.
  ///
  /// In pt, this message translates to:
  /// **'Enviado'**
  String get uiTaskUploaded;

  /// No description provided for @uiTaskDownloaded.
  ///
  /// In pt, this message translates to:
  /// **'Baixado'**
  String get uiTaskDownloaded;

  /// No description provided for @coreLinkNotCopied.
  ///
  /// In pt, this message translates to:
  /// **'Atalho (link) não copiado: {path}'**
  String coreLinkNotCopied(String path);

  /// No description provided for @networkUploading.
  ///
  /// In pt, this message translates to:
  /// **'Enviando'**
  String get networkUploading;

  /// No description provided for @networkDownloading.
  ///
  /// In pt, this message translates to:
  /// **'Baixando'**
  String get networkDownloading;

  /// No description provided for @networkConnectionLost.
  ///
  /// In pt, this message translates to:
  /// **'Conexão perdida: {cause}'**
  String networkConnectionLost(String cause);

  /// No description provided for @networkNameUnsupported.
  ///
  /// In pt, this message translates to:
  /// **'Nome não suportado: {name}'**
  String networkNameUnsupported(String name);

  /// No description provided for @netDownloadTo.
  ///
  /// In pt, this message translates to:
  /// **'Baixar para'**
  String get netDownloadTo;

  /// No description provided for @netDownloadHere.
  ///
  /// In pt, this message translates to:
  /// **'Baixar aqui'**
  String get netDownloadHere;

  /// No description provided for @netUploadFiles.
  ///
  /// In pt, this message translates to:
  /// **'Enviar arquivos'**
  String get netUploadFiles;

  /// No description provided for @netUploadFolder.
  ///
  /// In pt, this message translates to:
  /// **'Enviar uma pasta'**
  String get netUploadFolder;

  /// No description provided for @netUploadThis.
  ///
  /// In pt, this message translates to:
  /// **'Enviar esta'**
  String get netUploadThis;

  /// No description provided for @netUploadCopiedItems.
  ///
  /// In pt, this message translates to:
  /// **'Enviar os itens copiados'**
  String get netUploadCopiedItems;

  /// No description provided for @coreJobKilled.
  ///
  /// In pt, this message translates to:
  /// **'A tarefa foi interrompida pelo sistema'**
  String get coreJobKilled;

  /// No description provided for @coreVolumeHome.
  ///
  /// In pt, this message translates to:
  /// **'Pasta pessoal'**
  String get coreVolumeHome;

  /// No description provided for @networkDownloadIncomplete.
  ///
  /// In pt, this message translates to:
  /// **'O download terminou incompleto'**
  String get networkDownloadIncomplete;

  /// No description provided for @timelineAdd.
  ///
  /// In pt, this message translates to:
  /// **'Adicionar'**
  String get timelineAdd;

  /// No description provided for @timelineAddVideos.
  ///
  /// In pt, this message translates to:
  /// **'Vídeos'**
  String get timelineAddVideos;

  /// No description provided for @timelineAddPhotos.
  ///
  /// In pt, this message translates to:
  /// **'Fotos'**
  String get timelineAddPhotos;

  /// No description provided for @timelineUndo.
  ///
  /// In pt, this message translates to:
  /// **'Desfazer'**
  String get timelineUndo;

  /// No description provided for @timelineRedo.
  ///
  /// In pt, this message translates to:
  /// **'Refazer'**
  String get timelineRedo;

  /// No description provided for @timelinePlay.
  ///
  /// In pt, this message translates to:
  /// **'Reproduzir'**
  String get timelinePlay;

  /// No description provided for @timelinePause.
  ///
  /// In pt, this message translates to:
  /// **'Pausar'**
  String get timelinePause;

  /// No description provided for @timelineZoomIn.
  ///
  /// In pt, this message translates to:
  /// **'Aproximar'**
  String get timelineZoomIn;

  /// No description provided for @timelineZoomOut.
  ///
  /// In pt, this message translates to:
  /// **'Afastar'**
  String get timelineZoomOut;

  /// No description provided for @timelineSplit.
  ///
  /// In pt, this message translates to:
  /// **'Dividir'**
  String get timelineSplit;

  /// No description provided for @timelineSplitHint.
  ///
  /// In pt, this message translates to:
  /// **'Coloque a linha no meio de um trecho para dividir'**
  String get timelineSplitHint;

  /// No description provided for @timelineVolume.
  ///
  /// In pt, this message translates to:
  /// **'Volume'**
  String get timelineVolume;

  /// No description provided for @timelineDuplicate.
  ///
  /// In pt, this message translates to:
  /// **'Duplicar'**
  String get timelineDuplicate;

  /// No description provided for @timelineText.
  ///
  /// In pt, this message translates to:
  /// **'Texto'**
  String get timelineText;

  /// No description provided for @timelineMusic.
  ///
  /// In pt, this message translates to:
  /// **'Música'**
  String get timelineMusic;

  /// No description provided for @timelineFormat.
  ///
  /// In pt, this message translates to:
  /// **'Formato'**
  String get timelineFormat;

  /// No description provided for @timelineFormatOriginal.
  ///
  /// In pt, this message translates to:
  /// **'Original'**
  String get timelineFormatOriginal;

  /// No description provided for @timelineDuck.
  ///
  /// In pt, this message translates to:
  /// **'Abaixar durante os sons do vídeo'**
  String get timelineDuck;

  /// No description provided for @timelineDuckHint.
  ///
  /// In pt, this message translates to:
  /// **'A música diminui quando alguém fala e volta depois. Só no vídeo exportado.'**
  String get timelineDuckHint;

  /// No description provided for @timelineTransition.
  ///
  /// In pt, this message translates to:
  /// **'Transição'**
  String get timelineTransition;

  /// No description provided for @timelineTransitionNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma'**
  String get timelineTransitionNone;

  /// No description provided for @timelineTransitionDissolve.
  ///
  /// In pt, this message translates to:
  /// **'Dissolver'**
  String get timelineTransitionDissolve;

  /// No description provided for @timelineTransitionBlack.
  ///
  /// In pt, this message translates to:
  /// **'Escurecer'**
  String get timelineTransitionBlack;

  /// No description provided for @timelineTransitionWhite.
  ///
  /// In pt, this message translates to:
  /// **'Clarear'**
  String get timelineTransitionWhite;

  /// No description provided for @timelineTransitionSlide.
  ///
  /// In pt, this message translates to:
  /// **'Deslizar'**
  String get timelineTransitionSlide;

  /// No description provided for @timelineTransitionPush.
  ///
  /// In pt, this message translates to:
  /// **'Empurrar'**
  String get timelineTransitionPush;

  /// No description provided for @timelineTransitionWipe.
  ///
  /// In pt, this message translates to:
  /// **'Cortina'**
  String get timelineTransitionWipe;

  /// No description provided for @timelineTransitionZoomIn.
  ///
  /// In pt, this message translates to:
  /// **'Aproximar'**
  String get timelineTransitionZoomIn;

  /// No description provided for @timelineTransitionZoomOut.
  ///
  /// In pt, this message translates to:
  /// **'Afastar'**
  String get timelineTransitionZoomOut;

  /// No description provided for @timelineTransitionSpin.
  ///
  /// In pt, this message translates to:
  /// **'Girar'**
  String get timelineTransitionSpin;

  /// No description provided for @timelineTransitionBlur.
  ///
  /// In pt, this message translates to:
  /// **'Desfocar'**
  String get timelineTransitionBlur;

  /// No description provided for @timelineTransitionCircle.
  ///
  /// In pt, this message translates to:
  /// **'Círculo'**
  String get timelineTransitionCircle;

  /// No description provided for @timelineTransitionLength.
  ///
  /// In pt, this message translates to:
  /// **'Duração'**
  String get timelineTransitionLength;

  /// No description provided for @timelineTransitionHint.
  ///
  /// In pt, this message translates to:
  /// **'A transição aparece no vídeo exportado; a prévia mostra um corte simples.'**
  String get timelineTransitionHint;

  /// No description provided for @timelineTool.
  ///
  /// In pt, this message translates to:
  /// **'Criar vídeo'**
  String get timelineTool;

  /// No description provided for @timelineToolHint.
  ///
  /// In pt, this message translates to:
  /// **'Cortes, transições, textos e música'**
  String get timelineToolHint;

  /// No description provided for @timelineOpenFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir: {name}'**
  String timelineOpenFailed(String name);

  /// No description provided for @linkTitle.
  ///
  /// In pt, this message translates to:
  /// **'Conectar a um aparelho'**
  String get linkTitle;

  /// No description provided for @linkSubtitle.
  ///
  /// In pt, this message translates to:
  /// **'Abra os arquivos do PC ou de outro celular com o Nexa.'**
  String get linkSubtitle;

  /// No description provided for @linkDevices.
  ///
  /// In pt, this message translates to:
  /// **'Aparelhos com o Nexa'**
  String get linkDevices;

  /// No description provided for @linkOtherServers.
  ///
  /// In pt, this message translates to:
  /// **'Outros servidores da rede'**
  String get linkOtherServers;

  /// No description provided for @linkTapToConnect.
  ///
  /// In pt, this message translates to:
  /// **'Toque para conectar'**
  String get linkTapToConnect;

  /// No description provided for @linkNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum aparelho com o Nexa por perto'**
  String get linkNone;

  /// No description provided for @linkNoneHint.
  ///
  /// In pt, this message translates to:
  /// **'Abra o Nexa no outro aparelho, na mesma rede Wi-Fi, e procure de novo.'**
  String get linkNoneHint;

  /// No description provided for @linkSearchAgain.
  ///
  /// In pt, this message translates to:
  /// **'Procurar de novo'**
  String get linkSearchAgain;

  /// No description provided for @linkWaiting.
  ///
  /// In pt, this message translates to:
  /// **'Agora toque em Permitir em {name}'**
  String linkWaiting(String name);

  /// No description provided for @linkDenied.
  ///
  /// In pt, this message translates to:
  /// **'{name} não permitiu o acesso'**
  String linkDenied(String name);

  /// No description provided for @linkBusy.
  ///
  /// In pt, this message translates to:
  /// **'{name} já está respondendo a outro pedido'**
  String linkBusy(String name);

  /// No description provided for @linkAskTitle.
  ///
  /// In pt, this message translates to:
  /// **'Permitir acesso?'**
  String get linkAskTitle;

  /// No description provided for @linkAskBody.
  ///
  /// In pt, this message translates to:
  /// **'{name} ({host}) quer abrir os arquivos deste aparelho.'**
  String linkAskBody(String name, String host);

  /// No description provided for @linkCanWrite.
  ///
  /// In pt, this message translates to:
  /// **'Pode alterar e apagar'**
  String get linkCanWrite;

  /// No description provided for @linkCanWriteHint.
  ///
  /// In pt, this message translates to:
  /// **'Desligado, só vê e copia.'**
  String get linkCanWriteHint;

  /// No description provided for @linkFolder.
  ///
  /// In pt, this message translates to:
  /// **'Pasta liberada'**
  String get linkFolder;

  /// No description provided for @linkAllow.
  ///
  /// In pt, this message translates to:
  /// **'Permitir'**
  String get linkAllow;

  /// No description provided for @linkDeny.
  ///
  /// In pt, this message translates to:
  /// **'Recusar'**
  String get linkDeny;

  /// No description provided for @linkSharingWith.
  ///
  /// In pt, this message translates to:
  /// **'{name} está com acesso aos seus arquivos'**
  String linkSharingWith(String name);

  /// No description provided for @linkVisible.
  ///
  /// In pt, this message translates to:
  /// **'Visível para outros aparelhos'**
  String get linkVisible;

  /// No description provided for @linkVisibleHint.
  ///
  /// In pt, this message translates to:
  /// **'Com o Nexa aberto. Ninguém abre nada sem você permitir.'**
  String get linkVisibleHint;

  /// No description provided for @linkFirewall.
  ///
  /// In pt, this message translates to:
  /// **'O celular não acha este PC?'**
  String get linkFirewall;

  /// No description provided for @linkFirewallHint.
  ///
  /// In pt, this message translates to:
  /// **'Libera o Nexa no Firewall do Windows, em redes privadas.'**
  String get linkFirewallHint;

  /// No description provided for @linkFirewallDone.
  ///
  /// In pt, this message translates to:
  /// **'Nexa liberado no firewall'**
  String get linkFirewallDone;

  /// No description provided for @linkFirewallFailed.
  ///
  /// In pt, this message translates to:
  /// **'O firewall não foi alterado'**
  String get linkFirewallFailed;

  /// No description provided for @networkNotSftp.
  ///
  /// In pt, this message translates to:
  /// **'O servidor não respondeu como SFTP. Confira o tipo (FTP ou SFTP) e a porta'**
  String get networkNotSftp;

  /// No description provided for @linkAskBack.
  ///
  /// In pt, this message translates to:
  /// **'Ver também os arquivos de {name}'**
  String linkAskBack(String name);

  /// No description provided for @linkAskBackHint.
  ///
  /// In pt, this message translates to:
  /// **'A permissão aparece na tela do outro aparelho.'**
  String get linkAskBackHint;

  /// No description provided for @linkSeeTheirs.
  ///
  /// In pt, this message translates to:
  /// **'Ver os arquivos dele também'**
  String get linkSeeTheirs;

  /// No description provided for @linkRadarTap.
  ///
  /// In pt, this message translates to:
  /// **'Toque para abrir os arquivos'**
  String get linkRadarTap;

  /// No description provided for @linkRadarNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum aparelho por perto'**
  String get linkRadarNone;

  /// No description provided for @linkRadarHint.
  ///
  /// In pt, this message translates to:
  /// **'Abra o Nexa no PC ou em outro celular, no mesmo Wi-Fi. Ele aparece aqui sozinho.'**
  String get linkRadarHint;

  /// No description provided for @linkVisibleAs.
  ///
  /// In pt, this message translates to:
  /// **'Visível como {name}'**
  String linkVisibleAs(String name);

  /// No description provided for @linkHidden.
  ///
  /// In pt, this message translates to:
  /// **'Invisível para outros aparelhos'**
  String get linkHidden;

  /// No description provided for @netAddShort.
  ///
  /// In pt, this message translates to:
  /// **'Adicionar'**
  String get netAddShort;

  /// No description provided for @netInBrowser.
  ///
  /// In pt, this message translates to:
  /// **'No navegador'**
  String get netInBrowser;

  /// No description provided for @netBackupShort.
  ///
  /// In pt, this message translates to:
  /// **'Backup'**
  String get netBackupShort;

  /// No description provided for @docCannotOpen.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para mostrar este arquivo aqui'**
  String get docCannotOpen;

  /// No description provided for @docCannotOpenHint.
  ///
  /// In pt, this message translates to:
  /// **'Ele pode estar danificado, protegido por senha ou em um formato mais antigo.'**
  String get docCannotOpenHint;

  /// No description provided for @docEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nada para mostrar'**
  String get docEmpty;

  /// No description provided for @docSmaller.
  ///
  /// In pt, this message translates to:
  /// **'Diminuir a letra'**
  String get docSmaller;

  /// No description provided for @docLarger.
  ///
  /// In pt, this message translates to:
  /// **'Aumentar a letra'**
  String get docLarger;

  /// No description provided for @docPrevious.
  ///
  /// In pt, this message translates to:
  /// **'Anterior'**
  String get docPrevious;

  /// No description provided for @docNext.
  ///
  /// In pt, this message translates to:
  /// **'Próximo'**
  String get docNext;

  /// No description provided for @docSlidesHint.
  ///
  /// In pt, this message translates to:
  /// **'Prévia com textos e imagens, sem as cores, os gráficos e as animações.'**
  String get docSlidesHint;

  /// No description provided for @docPart.
  ///
  /// In pt, this message translates to:
  /// **'Parte {number}'**
  String docPart(int number);

  /// No description provided for @docSheetCut.
  ///
  /// In pt, this message translates to:
  /// **'Planilha grande: só aparecem as primeiras {rows} linhas e 200 colunas.'**
  String docSheetCut(int rows);

  /// No description provided for @vaultPasswordWeak.
  ///
  /// In pt, this message translates to:
  /// **'Fácil de adivinhar. Use uma frase ou misture palavras e números'**
  String get vaultPasswordWeak;

  /// No description provided for @vaultCurrentPassword.
  ///
  /// In pt, this message translates to:
  /// **'Senha atual'**
  String get vaultCurrentPassword;

  /// No description provided for @vaultChangePassword.
  ///
  /// In pt, this message translates to:
  /// **'Trocar senha'**
  String get vaultChangePassword;

  /// No description provided for @vaultPasswordChanged.
  ///
  /// In pt, this message translates to:
  /// **'Senha trocada'**
  String get vaultPasswordChanged;

  /// No description provided for @vaultPasswordChangedFingerprint.
  ///
  /// In pt, this message translates to:
  /// **'Senha trocada. Ative a digital de novo para usá-la.'**
  String get vaultPasswordChangedFingerprint;

  /// No description provided for @homeFree.
  ///
  /// In pt, this message translates to:
  /// **'{size} livres'**
  String homeFree(String size);

  /// No description provided for @homeCanFree.
  ///
  /// In pt, this message translates to:
  /// **'libere {size}'**
  String homeCanFree(String size);

  /// No description provided for @vaultDeleteFromList.
  ///
  /// In pt, this message translates to:
  /// **'Para apagar do cofre, volte e use o menu ⋮ do arquivo'**
  String get vaultDeleteFromList;

  /// No description provided for @vaultFolderDeleteTitle.
  ///
  /// In pt, this message translates to:
  /// **'Isto apaga arquivos do seu cofre'**
  String get vaultFolderDeleteTitle;

  /// No description provided for @vaultFolderDeleteMessage.
  ///
  /// In pt, this message translates to:
  /// **'A seleção inclui a pasta do cofre ou arquivos dele. Sem ela, nem a senha recupera o que está guardado.'**
  String get vaultFolderDeleteMessage;

  /// No description provided for @vaultFolderDeleteAction.
  ///
  /// In pt, this message translates to:
  /// **'Apagar mesmo assim'**
  String get vaultFolderDeleteAction;

  /// No description provided for @vaultEditNotSaved.
  ///
  /// In pt, this message translates to:
  /// **'A edição não foi guardada no cofre: {error}'**
  String vaultEditNotSaved(String error);

  /// No description provided for @networkTvRefused.
  ///
  /// In pt, this message translates to:
  /// **'A TV recusou ({detail})'**
  String networkTvRefused(String detail);

  /// No description provided for @settingsLicenses.
  ///
  /// In pt, this message translates to:
  /// **'Licenças de terceiros'**
  String get settingsLicenses;

  /// No description provided for @browserTabInternal.
  ///
  /// In pt, this message translates to:
  /// **'Interno'**
  String get browserTabInternal;

  /// No description provided for @linkRename.
  ///
  /// In pt, this message translates to:
  /// **'Nome deste aparelho'**
  String get linkRename;

  /// No description provided for @linkRenameHint.
  ///
  /// In pt, this message translates to:
  /// **'Vazio = nome do sistema'**
  String get linkRenameHint;

  /// No description provided for @netStreamImageError.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir esta imagem daqui. Use Baixar no menu dela.'**
  String get netStreamImageError;

  /// No description provided for @netStreamMeteredTitle.
  ///
  /// In pt, this message translates to:
  /// **'Você está nos dados móveis'**
  String get netStreamMeteredTitle;

  /// No description provided for @netStreamMeteredBody.
  ///
  /// In pt, this message translates to:
  /// **'Abrir sem baixar usa a internet do seu plano, até {size} neste arquivo. Continuar?'**
  String netStreamMeteredBody(String size);

  /// No description provided for @netStreamNoSeek.
  ///
  /// In pt, this message translates to:
  /// **'Este servidor não deixa abrir sem baixar.'**
  String get netStreamNoSeek;

  /// No description provided for @networkFtpCertUntrusted.
  ///
  /// In pt, this message translates to:
  /// **'A identidade do servidor não foi confirmada. A senha não foi enviada.'**
  String get networkFtpCertUntrusted;

  /// No description provided for @wormSendTitle.
  ///
  /// In pt, this message translates to:
  /// **'Enviar por código'**
  String get wormSendTitle;

  /// No description provided for @wormReceiveTitle.
  ///
  /// In pt, this message translates to:
  /// **'Receber por código'**
  String get wormReceiveTitle;

  /// No description provided for @wormSendHint.
  ///
  /// In pt, this message translates to:
  /// **'Para quem está em outra rede ou longe'**
  String get wormSendHint;

  /// No description provided for @wormReceiveHint.
  ///
  /// In pt, this message translates to:
  /// **'De quem está em outra rede ou longe'**
  String get wormReceiveHint;

  /// No description provided for @wormByCode.
  ///
  /// In pt, this message translates to:
  /// **'Por código'**
  String get wormByCode;

  /// No description provided for @wormGettingCode.
  ///
  /// In pt, this message translates to:
  /// **'Pedindo um código…'**
  String get wormGettingCode;

  /// No description provided for @wormWaiting.
  ///
  /// In pt, this message translates to:
  /// **'Esperando a outra pessoa digitar o código. Deixe o app aberto.'**
  String get wormWaiting;

  /// No description provided for @wormConnected.
  ///
  /// In pt, this message translates to:
  /// **'Conectando os dois aparelhos…'**
  String get wormConnected;

  /// No description provided for @wormTellCode.
  ///
  /// In pt, this message translates to:
  /// **'Na outra ponta, abra Receber > Receber por código e digite:'**
  String get wormTellCode;

  /// No description provided for @wormCodeLabel.
  ///
  /// In pt, this message translates to:
  /// **'Código'**
  String get wormCodeLabel;

  /// No description provided for @wormNewCode.
  ///
  /// In pt, this message translates to:
  /// **'Gerar outro código'**
  String get wormNewCode;

  /// No description provided for @wormSent.
  ///
  /// In pt, this message translates to:
  /// **'Enviado. A outra pessoa já recebeu tudo.'**
  String get wormSent;

  /// No description provided for @wormReceiveAsk.
  ///
  /// In pt, this message translates to:
  /// **'Receber este arquivo?'**
  String get wormReceiveAsk;

  /// No description provided for @wormWrongCode.
  ///
  /// In pt, this message translates to:
  /// **'O código não bate. Por segurança ele foi cancelado: peça um novo.'**
  String get wormWrongCode;

  /// No description provided for @wormNotFound.
  ///
  /// In pt, this message translates to:
  /// **'Ninguém está enviando com esse código. Confira e tente de novo.'**
  String get wormNotFound;

  /// No description provided for @wormDeclined.
  ///
  /// In pt, this message translates to:
  /// **'O envio foi recusado.'**
  String get wormDeclined;

  /// No description provided for @wormUnreachable.
  ///
  /// In pt, this message translates to:
  /// **'Os dois aparelhos não conseguiram se conectar. Tente de novo em outra rede.'**
  String get wormUnreachable;

  /// No description provided for @wormService.
  ///
  /// In pt, this message translates to:
  /// **'O serviço de códigos não respondeu. Confira a internet e tente mais tarde.'**
  String get wormService;

  /// No description provided for @wormInterrupted.
  ///
  /// In pt, this message translates to:
  /// **'A conexão caiu no meio. Peça um código novo e tente outra vez.'**
  String get wormInterrupted;

  /// No description provided for @wormLeaveTitle.
  ///
  /// In pt, this message translates to:
  /// **'Cancelar a transferência?'**
  String get wormLeaveTitle;

  /// No description provided for @wormLeaveBody.
  ///
  /// In pt, this message translates to:
  /// **'Sair desta tela interrompe o envio ou o recebimento.'**
  String get wormLeaveBody;

  /// No description provided for @wormPrivacy.
  ///
  /// In pt, this message translates to:
  /// **'Os arquivos vão cifrados de ponta a ponta. Os servidores públicos do projeto Magic Wormhole só ligam os dois aparelhos e, quando não há caminho direto, repassam os dados sem poder ler. Funciona também com outros apps do Magic Wormhole.'**
  String get wormPrivacy;

  /// No description provided for @wormMetered.
  ///
  /// In pt, this message translates to:
  /// **'Enviar por código usa a internet do seu plano: {size}. Continuar?'**
  String wormMetered(String size);

  /// No description provided for @wormReceived.
  ///
  /// In pt, this message translates to:
  /// **'Recebido: {name}'**
  String wormReceived(String name);

  /// No description provided for @wormShareText.
  ///
  /// In pt, this message translates to:
  /// **'Abra o Nexa Files, toque em Receber > Receber por código e digite: {code}'**
  String wormShareText(String code);

  /// No description provided for @greenTitle.
  ///
  /// In pt, this message translates to:
  /// **'Fundo verde'**
  String get greenTitle;

  /// No description provided for @greenNotFound.
  ///
  /// In pt, this message translates to:
  /// **'Não achei uma cor lisa nas bordas do vídeo. Escolha a cor do fundo abaixo.'**
  String get greenNotFound;

  /// No description provided for @greenColor.
  ///
  /// In pt, this message translates to:
  /// **'Cor a remover'**
  String get greenColor;

  /// No description provided for @greenDetected.
  ///
  /// In pt, this message translates to:
  /// **'Encontrada'**
  String get greenDetected;

  /// No description provided for @greenGreen.
  ///
  /// In pt, this message translates to:
  /// **'Verde'**
  String get greenGreen;

  /// No description provided for @greenBlue.
  ///
  /// In pt, this message translates to:
  /// **'Azul'**
  String get greenBlue;

  /// No description provided for @greenStrength.
  ///
  /// In pt, this message translates to:
  /// **'Força'**
  String get greenStrength;

  /// No description provided for @greenStrengthHint.
  ///
  /// In pt, this message translates to:
  /// **'Aumente se sobrar fundo; diminua se a pessoa começar a sumir.'**
  String get greenStrengthHint;

  /// No description provided for @greenBackdrop.
  ///
  /// In pt, this message translates to:
  /// **'Novo fundo'**
  String get greenBackdrop;

  /// No description provided for @greenBlack.
  ///
  /// In pt, this message translates to:
  /// **'Preto'**
  String get greenBlack;

  /// No description provided for @greenWhite.
  ///
  /// In pt, this message translates to:
  /// **'Branco'**
  String get greenWhite;

  /// No description provided for @greenGray.
  ///
  /// In pt, this message translates to:
  /// **'Cinza'**
  String get greenGray;

  /// No description provided for @greenPhoto.
  ///
  /// In pt, this message translates to:
  /// **'Foto'**
  String get greenPhoto;

  /// No description provided for @greenVideo.
  ///
  /// In pt, this message translates to:
  /// **'Vídeo'**
  String get greenVideo;

  /// No description provided for @greenVideoHint.
  ///
  /// In pt, this message translates to:
  /// **'Na prévia o vídeo de fundo fica parado. No arquivo exportado ele se move, sem som, e recomeça se for curto.'**
  String get greenVideoHint;

  /// No description provided for @greenRemove.
  ///
  /// In pt, this message translates to:
  /// **'Tirar'**
  String get greenRemove;

  /// No description provided for @photoAiTitle.
  ///
  /// In pt, this message translates to:
  /// **'Foto com IA'**
  String get photoAiTitle;

  /// No description provided for @photoAiErase.
  ///
  /// In pt, this message translates to:
  /// **'Apagar objeto'**
  String get photoAiErase;

  /// No description provided for @photoAiBack.
  ///
  /// In pt, this message translates to:
  /// **'Tirar fundo'**
  String get photoAiBack;

  /// No description provided for @photoAiEraseHint.
  ///
  /// In pt, this message translates to:
  /// **'Pinte por cima do que quer apagar, passando um pouco da borda. Funciona melhor em objetos pequenos. Dois dedos dão zoom.'**
  String get photoAiEraseHint;

  /// No description provided for @photoAiEraseRun.
  ///
  /// In pt, this message translates to:
  /// **'Apagar'**
  String get photoAiEraseRun;

  /// No description provided for @photoAiBackRun.
  ///
  /// In pt, this message translates to:
  /// **'Tirar o fundo'**
  String get photoAiBackRun;

  /// No description provided for @photoAiBackNone.
  ///
  /// In pt, this message translates to:
  /// **'Transparente'**
  String get photoAiBackNone;

  /// No description provided for @photoAiBackBlur.
  ///
  /// In pt, this message translates to:
  /// **'Desfocado'**
  String get photoAiBackBlur;

  /// No description provided for @photoAiModelTitle.
  ///
  /// In pt, this message translates to:
  /// **'Baixar o recurso?'**
  String get photoAiModelTitle;

  /// No description provided for @photoAiModelGet.
  ///
  /// In pt, this message translates to:
  /// **'Baixar'**
  String get photoAiModelGet;

  /// No description provided for @photoAiDownloading.
  ///
  /// In pt, this message translates to:
  /// **'Baixando…'**
  String get photoAiDownloading;

  /// No description provided for @photoAiWorking.
  ///
  /// In pt, this message translates to:
  /// **'Processando…'**
  String get photoAiWorking;

  /// No description provided for @photoAiFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu certo. Tente de novo.'**
  String get photoAiFailed;

  /// No description provided for @photoAiLeaveTitle.
  ///
  /// In pt, this message translates to:
  /// **'Sair sem salvar?'**
  String get photoAiLeaveTitle;

  /// No description provided for @photoAiLeaveBody.
  ///
  /// In pt, this message translates to:
  /// **'As mudanças nesta foto serão perdidas.'**
  String get photoAiLeaveBody;

  /// No description provided for @photoAiModelBody.
  ///
  /// In pt, this message translates to:
  /// **'São {size}, só na primeira vez. Depois funciona sem internet, e suas fotos não saem do aparelho.'**
  String photoAiModelBody(String size);

  /// No description provided for @photoAiBrush.
  ///
  /// In pt, this message translates to:
  /// **'Pincel {percent}%'**
  String photoAiBrush(int percent);

  /// No description provided for @photoAiRemoveTitle.
  ///
  /// In pt, this message translates to:
  /// **'Remover o recurso baixado'**
  String get photoAiRemoveTitle;

  /// No description provided for @photoAiNothingDownloaded.
  ///
  /// In pt, this message translates to:
  /// **'Nada foi baixado ainda.'**
  String get photoAiNothingDownloaded;

  /// No description provided for @photoAiRemoveBody.
  ///
  /// In pt, this message translates to:
  /// **'Libera {size}. Suas fotos não mudam, e dá para baixar de novo quando quiser.'**
  String photoAiRemoveBody(String size);

  /// No description provided for @coreKeepLargest.
  ///
  /// In pt, this message translates to:
  /// **'A maior'**
  String get coreKeepLargest;

  /// No description provided for @coreKeepSmallest.
  ///
  /// In pt, this message translates to:
  /// **'A menor'**
  String get coreKeepSmallest;

  /// No description provided for @analysisSelectExcept.
  ///
  /// In pt, this message translates to:
  /// **'Em cada grupo, marcar todas menos:'**
  String get analysisSelectExcept;

  /// No description provided for @analysisStageEdges.
  ///
  /// In pt, this message translates to:
  /// **'Procurando arquivos parecidos'**
  String get analysisStageEdges;

  /// No description provided for @analysisStageContent.
  ///
  /// In pt, this message translates to:
  /// **'Comparando o conteúdo inteiro'**
  String get analysisStageContent;

  /// No description provided for @analysisStagePhotos.
  ///
  /// In pt, this message translates to:
  /// **'Comparando as fotos'**
  String get analysisStagePhotos;

  /// No description provided for @analysisStageOf.
  ///
  /// In pt, this message translates to:
  /// **'Etapa {stage} de {stages}'**
  String analysisStageOf(int stage, int stages);

  /// No description provided for @analysisDoneOf.
  ///
  /// In pt, this message translates to:
  /// **'{done} de {total}'**
  String analysisDoneOf(String done, String total);

  /// No description provided for @analysisTimeLeftSeconds.
  ///
  /// In pt, this message translates to:
  /// **'cerca de {count} s restantes'**
  String analysisTimeLeftSeconds(int count);

  /// No description provided for @analysisTimeLeftMinutes.
  ///
  /// In pt, this message translates to:
  /// **'cerca de {count} min restantes'**
  String analysisTimeLeftMinutes(int count);

  /// No description provided for @analysisLeaveHint.
  ///
  /// In pt, this message translates to:
  /// **'Se sair desta tela, a busca para, mas o que já foi lido fica guardado.'**
  String get analysisLeaveHint;

  /// No description provided for @showPassword.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar senha'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In pt, this message translates to:
  /// **'Ocultar senha'**
  String get hidePassword;

  /// No description provided for @vaultForgetWarning.
  ///
  /// In pt, this message translates to:
  /// **'Se esquecer a senha, não há como recuperar os arquivos.'**
  String get vaultForgetWarning;

  /// No description provided for @netFtpPlainWarning.
  ///
  /// In pt, this message translates to:
  /// **'A senha e os arquivos trafegam sem criptografia.'**
  String get netFtpPlainWarning;

  /// No description provided for @sortLargest.
  ///
  /// In pt, this message translates to:
  /// **'Maiores primeiro'**
  String get sortLargest;

  /// No description provided for @sortSmallest.
  ///
  /// In pt, this message translates to:
  /// **'Menores primeiro'**
  String get sortSmallest;

  /// No description provided for @sortOldest.
  ///
  /// In pt, this message translates to:
  /// **'Mais antigos primeiro'**
  String get sortOldest;

  /// No description provided for @deleteRunning.
  ///
  /// In pt, this message translates to:
  /// **'Excluindo…'**
  String get deleteRunning;

  /// No description provided for @progressOf.
  ///
  /// In pt, this message translates to:
  /// **'{done} de {total}'**
  String progressOf(String done, String total);

  /// No description provided for @analysisCleanTrashNote.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} itens vão para a lixeira e podem ser restaurados.} =1{{count} item vai para a lixeira e pode ser restaurado.} other{{count} itens vão para a lixeira e podem ser restaurados.}}'**
  String analysisCleanTrashNote(int count);

  /// No description provided for @analysisCleanTrashed.
  ///
  /// In pt, this message translates to:
  /// **'{size} na lixeira'**
  String analysisCleanTrashed(String size);

  /// No description provided for @analysisLeftoversWarning.
  ///
  /// In pt, this message translates to:
  /// **'Podem guardar conversas, fotos e backups que só existem aqui, como os do WhatsApp.'**
  String get analysisLeftoversWarning;

  /// No description provided for @analysisAllCopiesTitle.
  ///
  /// In pt, this message translates to:
  /// **'Apagar todas as cópias?'**
  String get analysisAllCopiesTitle;

  /// No description provided for @analysisAllCopiesMessage.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Em {count} grupos você marcou todas as cópias: não vai sobrar nenhuma.} =1{Em {count} grupo você marcou todas as cópias: não vai sobrar nenhuma.} other{Em {count} grupos você marcou todas as cópias: não vai sobrar nenhuma.}}'**
  String analysisAllCopiesMessage(int count);

  /// No description provided for @analysisAllCopiesAction.
  ///
  /// In pt, this message translates to:
  /// **'Apagar todas'**
  String get analysisAllCopiesAction;

  /// No description provided for @analysisChangedSkipped.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{{count} itens mudaram desde a análise e ficaram} =1{{count} item mudou desde a análise e ficou} other{{count} itens mudaram desde a análise e ficaram}}'**
  String analysisChangedSkipped(int count);

  /// No description provided for @analysisSelectedFirst.
  ///
  /// In pt, this message translates to:
  /// **'Marcados os primeiros {shown} de {total}. Depois de excluir, marque de novo.'**
  String analysisSelectedFirst(String shown, String total);

  /// No description provided for @compareUnreadable.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para ler {path}. O cartão ou pendrive foi removido?'**
  String compareUnreadable(String path);

  /// No description provided for @compareCheckingContentCount.
  ///
  /// In pt, this message translates to:
  /// **'Conferindo o conteúdo byte a byte: {done} de {total}'**
  String compareCheckingContentCount(int done, int total);

  /// No description provided for @compareIsFolder.
  ///
  /// In pt, this message translates to:
  /// **'pasta'**
  String get compareIsFolder;

  /// No description provided for @netCheckCodeTitle.
  ///
  /// In pt, this message translates to:
  /// **'Confira o código'**
  String get netCheckCodeTitle;

  /// No description provided for @netCheckCodeBody.
  ///
  /// In pt, this message translates to:
  /// **'Confira se o outro aparelho ({peer}, {host}) mostra este código:\n\n{code}\n\nSe for diferente, cancele: outro aparelho pode estar se passando por ele.'**
  String netCheckCodeBody(String peer, String host, String code);

  /// No description provided for @settingsQuick.
  ///
  /// In pt, this message translates to:
  /// **'Rápidas'**
  String get settingsQuick;

  /// No description provided for @settingsAllTopics.
  ///
  /// In pt, this message translates to:
  /// **'Todas as configurações'**
  String get settingsAllTopics;

  /// No description provided for @settingsTopicAppearanceHint.
  ///
  /// In pt, this message translates to:
  /// **'Tema, cor, ícones, pastas e barra'**
  String get settingsTopicAppearanceHint;

  /// No description provided for @settingsTopicDisplayHint.
  ///
  /// In pt, this message translates to:
  /// **'Arquivos ocultos, miniaturas e contagem nas pastas'**
  String get settingsTopicDisplayHint;

  /// No description provided for @settingsTopicFoldersHint.
  ///
  /// In pt, this message translates to:
  /// **'Pasta inicial, de downloads e de recebidos'**
  String get settingsTopicFoldersHint;

  /// No description provided for @settingsTopicPlayerHint.
  ///
  /// In pt, this message translates to:
  /// **'Retomar, legendas, velocidade e gestos'**
  String get settingsTopicPlayerHint;

  /// No description provided for @settingsTopicArchivesHint.
  ///
  /// In pt, this message translates to:
  /// **'Formato e nível de compactação padrão'**
  String get settingsTopicArchivesHint;

  /// No description provided for @settingsTopicEditorHint.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho da letra, quebra de linha e salvamento'**
  String get settingsTopicEditorHint;

  /// No description provided for @settingsTopicNetworkHint.
  ///
  /// In pt, this message translates to:
  /// **'Servidor FTP e envio de arquivos editados'**
  String get settingsTopicNetworkHint;

  /// No description provided for @settingsTopicAppsHint.
  ///
  /// In pt, this message translates to:
  /// **'Backup antes de desinstalar e restos de apps'**
  String get settingsTopicAppsHint;

  /// No description provided for @settingsTopicSecurityHint.
  ///
  /// In pt, this message translates to:
  /// **'Lixeira, bloqueio do app e dos servidores'**
  String get settingsTopicSecurityHint;

  /// No description provided for @settingsTopicCleanupHint.
  ///
  /// In pt, this message translates to:
  /// **'Limpeza automática, cache, lixeira e histórico'**
  String get settingsTopicCleanupHint;

  /// No description provided for @settingsTopicBackupHint.
  ///
  /// In pt, this message translates to:
  /// **'Exportar, importar ou restaurar as configurações'**
  String get settingsTopicBackupHint;

  /// No description provided for @settingsTopicAboutHint.
  ///
  /// In pt, this message translates to:
  /// **'Versão, atualizações, licenças e diagnóstico'**
  String get settingsTopicAboutHint;

  /// No description provided for @settingsHideStickers.
  ///
  /// In pt, this message translates to:
  /// **'Ocultar figurinhas'**
  String get settingsHideStickers;

  /// No description provided for @settingsHideStickersHint.
  ///
  /// In pt, this message translates to:
  /// **'Imagens não mostra as pastas de figurinhas do WhatsApp, Telegram e outros'**
  String get settingsHideStickersHint;

  /// No description provided for @analysisShowStickers.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar figurinhas'**
  String get analysisShowStickers;

  /// No description provided for @analysisHideStickers.
  ///
  /// In pt, this message translates to:
  /// **'Ocultar figurinhas'**
  String get analysisHideStickers;

  /// No description provided for @analysisStickersShown.
  ///
  /// In pt, this message translates to:
  /// **'Figurinhas visíveis em Imagens'**
  String get analysisStickersShown;

  /// No description provided for @analysisStickersHidden.
  ///
  /// In pt, this message translates to:
  /// **'Figurinhas ocultas de Imagens'**
  String get analysisStickersHidden;

  /// No description provided for @errorNoSpace.
  ///
  /// In pt, this message translates to:
  /// **'Sem espaço livre no armazenamento'**
  String get errorNoSpace;

  /// No description provided for @errorNoPermission.
  ///
  /// In pt, this message translates to:
  /// **'Sem permissão para acessar este local'**
  String get errorNoPermission;

  /// No description provided for @errorNotFound.
  ///
  /// In pt, this message translates to:
  /// **'O arquivo ou a pasta não existe mais'**
  String get errorNotFound;

  /// No description provided for @errorAlreadyExists.
  ///
  /// In pt, this message translates to:
  /// **'Já existe um item com esse nome'**
  String get errorAlreadyExists;

  /// No description provided for @errorReadOnly.
  ///
  /// In pt, this message translates to:
  /// **'O armazenamento está protegido contra gravação'**
  String get errorReadOnly;

  /// No description provided for @errorInUse.
  ///
  /// In pt, this message translates to:
  /// **'O arquivo está em uso por outro programa'**
  String get errorInUse;

  /// No description provided for @errorNameTooLong.
  ///
  /// In pt, this message translates to:
  /// **'Nome ou caminho longo demais'**
  String get errorNameTooLong;

  /// No description provided for @errorNetwork.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível falar com o outro aparelho ou servidor'**
  String get errorNetwork;

  /// No description provided for @errorTimeout.
  ///
  /// In pt, this message translates to:
  /// **'Demorou demais para responder'**
  String get errorTimeout;

  /// No description provided for @browserUndoRenamed.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{{count} item voltou com outro nome} other{{count} itens voltaram com outro nome}}'**
  String browserUndoRenamed(int count);

  /// No description provided for @browserUpFolder.
  ///
  /// In pt, this message translates to:
  /// **'Pasta acima'**
  String get browserUpFolder;

  /// No description provided for @browserCloseSearch.
  ///
  /// In pt, this message translates to:
  /// **'Fechar busca'**
  String get browserCloseSearch;

  /// No description provided for @browserClearSelection.
  ///
  /// In pt, this message translates to:
  /// **'Limpar seleção'**
  String get browserClearSelection;

  /// No description provided for @browserSelectHint.
  ///
  /// In pt, this message translates to:
  /// **'selecionar'**
  String get browserSelectHint;

  /// No description provided for @browserFailedWithReason.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{{count} item falhou: {reason}} other{{count} itens falharam: {reason}}}'**
  String browserFailedWithReason(int count, String reason);

  /// No description provided for @viewerSleepEndOfTrack.
  ///
  /// In pt, this message translates to:
  /// **'No fim desta música'**
  String get viewerSleepEndOfTrack;

  /// No description provided for @viewerStopMusic.
  ///
  /// In pt, this message translates to:
  /// **'Parar música'**
  String get viewerStopMusic;

  /// No description provided for @viewerLyrics.
  ///
  /// In pt, this message translates to:
  /// **'Letra'**
  String get viewerLyrics;

  /// No description provided for @viewerMediaInfo.
  ///
  /// In pt, this message translates to:
  /// **'Informações do arquivo'**
  String get viewerMediaInfo;

  /// No description provided for @viewerInfoFile.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo'**
  String get viewerInfoFile;

  /// No description provided for @viewerInfoFormat.
  ///
  /// In pt, this message translates to:
  /// **'Formato'**
  String get viewerInfoFormat;

  /// No description provided for @viewerInfoVideo.
  ///
  /// In pt, this message translates to:
  /// **'Vídeo'**
  String get viewerInfoVideo;

  /// No description provided for @viewerInfoAudio.
  ///
  /// In pt, this message translates to:
  /// **'Áudio'**
  String get viewerInfoAudio;

  /// No description provided for @viewerInfoSubtitle.
  ///
  /// In pt, this message translates to:
  /// **'Legenda'**
  String get viewerInfoSubtitle;

  /// No description provided for @editorProblems.
  ///
  /// In pt, this message translates to:
  /// **'Problemas'**
  String get editorProblems;

  /// No description provided for @editorNoProblems.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum problema encontrado'**
  String get editorNoProblems;

  /// No description provided for @editorUnclosed.
  ///
  /// In pt, this message translates to:
  /// **'“{bracket}” aberto e nunca fechado'**
  String editorUnclosed(String bracket);

  /// No description provided for @editorUnexpected.
  ///
  /// In pt, this message translates to:
  /// **'“{bracket}” fecha algo que não foi aberto'**
  String editorUnexpected(String bracket);

  /// No description provided for @editorProblemsHint.
  ///
  /// In pt, this message translates to:
  /// **'Confere colchetes, parênteses e chaves; em JSON, XML e YAML, a sintaxe completa; em JavaScript e TypeScript (Android), os erros e sugestões do compilador do TypeScript.'**
  String get editorProblemsHint;

  /// No description provided for @editorProject.
  ///
  /// In pt, this message translates to:
  /// **'Pasta do projeto'**
  String get editorProject;

  /// No description provided for @editorParentFolder.
  ///
  /// In pt, this message translates to:
  /// **'Usar a pasta de cima'**
  String get editorParentFolder;

  /// No description provided for @editorSearchInFiles.
  ///
  /// In pt, this message translates to:
  /// **'Buscar em todos os arquivos'**
  String get editorSearchInFiles;

  /// No description provided for @editorQuickOpen.
  ///
  /// In pt, this message translates to:
  /// **'Abrir arquivo do projeto'**
  String get editorQuickOpen;

  /// No description provided for @editorNoMatches.
  ///
  /// In pt, this message translates to:
  /// **'Nada encontrado'**
  String get editorNoMatches;

  /// No description provided for @editorCloseTab.
  ///
  /// In pt, this message translates to:
  /// **'Fechar aba'**
  String get editorCloseTab;

  /// No description provided for @editorShortcuts.
  ///
  /// In pt, this message translates to:
  /// **'Atalhos'**
  String get editorShortcuts;

  /// No description provided for @editorToggleComment.
  ///
  /// In pt, this message translates to:
  /// **'Comentar/descomentar linhas'**
  String get editorToggleComment;

  /// No description provided for @editorDeleteLine.
  ///
  /// In pt, this message translates to:
  /// **'Apagar linha'**
  String get editorDeleteLine;

  /// No description provided for @editorDuplicateLine.
  ///
  /// In pt, this message translates to:
  /// **'Copiar linha para baixo'**
  String get editorDuplicateLine;

  /// No description provided for @editorSelectLine.
  ///
  /// In pt, this message translates to:
  /// **'Selecionar linha'**
  String get editorSelectLine;

  /// No description provided for @editorShortcutsHint.
  ///
  /// In pt, this message translates to:
  /// **'No celular: toque em CTRL na barra acima do teclado e depois na letra. Arraste a barra para ver os símbolos.'**
  String get editorShortcutsHint;

  /// No description provided for @settingsShareLogs.
  ///
  /// In pt, this message translates to:
  /// **'Compartilhar logs'**
  String get settingsShareLogs;

  /// No description provided for @settingsShareLogsHint.
  ///
  /// In pt, this message translates to:
  /// **'Envia o diagnóstico com o log do modo desenvolvedor pelo WhatsApp, e-mail… Pode conter nomes de pastas e arquivos, mas não o conteúdo deles.'**
  String get settingsShareLogsHint;

  /// No description provided for @settingsShareLogsHintOff.
  ///
  /// In pt, this message translates to:
  /// **'Envia o diagnóstico pelo WhatsApp, e-mail… Ligue o modo desenvolvedor, repita o problema e compartilhe de novo para um log completo.'**
  String get settingsShareLogsHintOff;

  /// No description provided for @editorAnalyzing.
  ///
  /// In pt, this message translates to:
  /// **'analisando…'**
  String get editorAnalyzing;

  /// No description provided for @safTitle.
  ///
  /// In pt, this message translates to:
  /// **'Pasta protegida pelo Android'**
  String get safTitle;

  /// No description provided for @safBodyRoot.
  ///
  /// In pt, this message translates to:
  /// **'O Android só deixa ver o que tem aqui com a sua permissão. Toque em Permitir acesso e depois em \"Usar esta pasta\". Se o sistema não deixar, abra a pasta de um app abaixo e libere só ela.'**
  String get safBodyRoot;

  /// No description provided for @safBody.
  ///
  /// In pt, this message translates to:
  /// **'Para ver e mexer nesta pasta, toque em Permitir acesso e depois em \"Usar esta pasta\".'**
  String get safBody;

  /// No description provided for @safAllow.
  ///
  /// In pt, this message translates to:
  /// **'Permitir acesso'**
  String get safAllow;

  /// No description provided for @safDeniedRoot.
  ///
  /// In pt, this message translates to:
  /// **'O acesso não foi liberado. Abra a pasta de um app aqui e libere só ela.'**
  String get safDeniedRoot;

  /// No description provided for @safDenied.
  ///
  /// In pt, this message translates to:
  /// **'O acesso não foi liberado. Este aparelho pode não permitir liberar esta pasta.'**
  String get safDenied;

  /// No description provided for @homeVersion.
  ///
  /// In pt, this message translates to:
  /// **'versão {v}'**
  String homeVersion(String v);

  /// No description provided for @browserSlowFolder.
  ///
  /// In pt, this message translates to:
  /// **'Abrindo uma pasta grande…'**
  String get browserSlowFolder;

  /// No description provided for @appearanceThemeAuto.
  ///
  /// In pt, this message translates to:
  /// **'Automático'**
  String get appearanceThemeAuto;

  /// No description provided for @appearanceNexaBlue.
  ///
  /// In pt, this message translates to:
  /// **'Azul do Nexa'**
  String get appearanceNexaBlue;

  /// No description provided for @appearanceIcons.
  ///
  /// In pt, this message translates to:
  /// **'Estilo dos ícones'**
  String get appearanceIcons;

  /// No description provided for @appearanceIconsSquare.
  ///
  /// In pt, this message translates to:
  /// **'Quadrado'**
  String get appearanceIconsSquare;

  /// No description provided for @appearanceIconsCircle.
  ///
  /// In pt, this message translates to:
  /// **'Círculo'**
  String get appearanceIconsCircle;

  /// No description provided for @appearanceIconsOutline.
  ///
  /// In pt, this message translates to:
  /// **'Contorno'**
  String get appearanceIconsOutline;

  /// No description provided for @appearanceFolders.
  ///
  /// In pt, this message translates to:
  /// **'Cor das pastas'**
  String get appearanceFolders;

  /// No description provided for @appearanceFoldersBlue.
  ///
  /// In pt, this message translates to:
  /// **'Azul'**
  String get appearanceFoldersBlue;

  /// No description provided for @appearanceFoldersYellow.
  ///
  /// In pt, this message translates to:
  /// **'Amarela'**
  String get appearanceFoldersYellow;

  /// No description provided for @appearanceBar.
  ///
  /// In pt, this message translates to:
  /// **'Barra de baixo'**
  String get appearanceBar;

  /// No description provided for @appearanceBarFloating.
  ///
  /// In pt, this message translates to:
  /// **'Flutuante'**
  String get appearanceBarFloating;

  /// No description provided for @appearanceBarFixed.
  ///
  /// In pt, this message translates to:
  /// **'Fixa'**
  String get appearanceBarFixed;

  /// No description provided for @appearanceDensity.
  ///
  /// In pt, this message translates to:
  /// **'Lista de arquivos'**
  String get appearanceDensity;

  /// No description provided for @appearanceDensityNormal.
  ///
  /// In pt, this message translates to:
  /// **'Normal'**
  String get appearanceDensityNormal;

  /// No description provided for @appearanceDensityCompact.
  ///
  /// In pt, this message translates to:
  /// **'Compacta'**
  String get appearanceDensityCompact;

  /// No description provided for @appearanceWidget.
  ///
  /// In pt, this message translates to:
  /// **'Tela inicial do celular'**
  String get appearanceWidget;

  /// No description provided for @appearanceWidgetAdd.
  ///
  /// In pt, this message translates to:
  /// **'Adicionar o widget'**
  String get appearanceWidgetAdd;

  /// No description provided for @appearanceWidgetHint.
  ///
  /// In pt, this message translates to:
  /// **'Espaço livre e atalhos do Nexa'**
  String get appearanceWidgetHint;

  /// No description provided for @appearanceReset.
  ///
  /// In pt, this message translates to:
  /// **'Voltar ao visual do Nexa'**
  String get appearanceReset;

  /// No description provided for @browserRenamedTo.
  ///
  /// In pt, this message translates to:
  /// **'Renomeado para {name}'**
  String browserRenamedTo(String name);

  /// No description provided for @scanTool.
  ///
  /// In pt, this message translates to:
  /// **'Escanear'**
  String get scanTool;

  /// No description provided for @scanDocument.
  ///
  /// In pt, this message translates to:
  /// **'Escanear documento'**
  String get scanDocument;

  /// No description provided for @scanDocumentHint.
  ///
  /// In pt, this message translates to:
  /// **'Fotografe e salve em PDF'**
  String get scanDocumentHint;

  /// No description provided for @scanPickPhotos.
  ///
  /// In pt, this message translates to:
  /// **'Escolher fotos'**
  String get scanPickPhotos;

  /// No description provided for @scanPhotoFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para usar a foto: {error}'**
  String scanPhotoFailed(String error);

  /// No description provided for @scanFileName.
  ///
  /// In pt, this message translates to:
  /// **'Documento {date}'**
  String scanFileName(String date);

  /// No description provided for @scanDiscardTitle.
  ///
  /// In pt, this message translates to:
  /// **'Descartar as páginas?'**
  String get scanDiscardTitle;

  /// No description provided for @scanDiscard.
  ///
  /// In pt, this message translates to:
  /// **'Descartar'**
  String get scanDiscard;

  /// No description provided for @scanDiscardMessage.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{{count} página ainda não foi salva.} other{{count} páginas ainda não foram salvas.}}'**
  String scanDiscardMessage(int count);

  /// No description provided for @scanTorch.
  ///
  /// In pt, this message translates to:
  /// **'Lanterna'**
  String get scanTorch;

  /// No description provided for @scanAuto.
  ///
  /// In pt, this message translates to:
  /// **'Automático'**
  String get scanAuto;

  /// No description provided for @scanManual.
  ///
  /// In pt, this message translates to:
  /// **'Manual'**
  String get scanManual;

  /// No description provided for @scanTake.
  ///
  /// In pt, this message translates to:
  /// **'Tirar foto'**
  String get scanTake;

  /// No description provided for @scanLooking.
  ///
  /// In pt, this message translates to:
  /// **'Aponte para a folha'**
  String get scanLooking;

  /// No description provided for @scanHold.
  ///
  /// In pt, this message translates to:
  /// **'Segure firme…'**
  String get scanHold;

  /// No description provided for @scanPermissionTitle.
  ///
  /// In pt, this message translates to:
  /// **'O scanner precisa da câmera'**
  String get scanPermissionTitle;

  /// No description provided for @scanPermissionMessage.
  ///
  /// In pt, this message translates to:
  /// **'As fotos ficam só no seu aparelho.'**
  String get scanPermissionMessage;

  /// No description provided for @scanPermissionAllow.
  ///
  /// In pt, this message translates to:
  /// **'Permitir câmera'**
  String get scanPermissionAllow;

  /// No description provided for @scanNoCamera.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para abrir a câmera'**
  String get scanNoCamera;

  /// No description provided for @scanNoCameraHint.
  ///
  /// In pt, this message translates to:
  /// **'Feche outros apps que estejam usando a câmera ou use fotos prontas.'**
  String get scanNoCameraHint;

  /// No description provided for @scanAdjust.
  ///
  /// In pt, this message translates to:
  /// **'Ajustar'**
  String get scanAdjust;

  /// No description provided for @scanRotate.
  ///
  /// In pt, this message translates to:
  /// **'Girar'**
  String get scanRotate;

  /// No description provided for @scanWhole.
  ///
  /// In pt, this message translates to:
  /// **'Folha inteira'**
  String get scanWhole;

  /// No description provided for @scanDetected.
  ///
  /// In pt, this message translates to:
  /// **'Folha detectada'**
  String get scanDetected;

  /// No description provided for @scanDone.
  ///
  /// In pt, this message translates to:
  /// **'Pronto'**
  String get scanDone;

  /// No description provided for @scanCorners.
  ///
  /// In pt, this message translates to:
  /// **'Cantos'**
  String get scanCorners;

  /// No description provided for @scanRetake.
  ///
  /// In pt, this message translates to:
  /// **'Refazer'**
  String get scanRetake;

  /// No description provided for @scanPagesCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhuma página} =1{{count} página} other{{count} páginas}}'**
  String scanPagesCount(int count);

  /// No description provided for @scanPageOf.
  ///
  /// In pt, this message translates to:
  /// **'Página {page} de {total}'**
  String scanPageOf(int page, int total);

  /// No description provided for @scanPageRemoved.
  ///
  /// In pt, this message translates to:
  /// **'Página {page} excluída'**
  String scanPageRemoved(int page);

  /// No description provided for @scanMoveBack.
  ///
  /// In pt, this message translates to:
  /// **'Mover para antes'**
  String get scanMoveBack;

  /// No description provided for @scanMoveNext.
  ///
  /// In pt, this message translates to:
  /// **'Mover para depois'**
  String get scanMoveNext;

  /// No description provided for @scanAddPage.
  ///
  /// In pt, this message translates to:
  /// **'Outra página'**
  String get scanAddPage;

  /// No description provided for @scanFilterAll.
  ///
  /// In pt, this message translates to:
  /// **'Filtro de todas as páginas'**
  String get scanFilterAll;

  /// No description provided for @scanFilterDocument.
  ///
  /// In pt, this message translates to:
  /// **'Documento'**
  String get scanFilterDocument;

  /// No description provided for @scanFilterOriginal.
  ///
  /// In pt, this message translates to:
  /// **'Original'**
  String get scanFilterOriginal;

  /// No description provided for @scanFilterGray.
  ///
  /// In pt, this message translates to:
  /// **'Cinza'**
  String get scanFilterGray;

  /// No description provided for @scanFilterBw.
  ///
  /// In pt, this message translates to:
  /// **'P&B'**
  String get scanFilterBw;

  /// No description provided for @scanSaveTitle.
  ///
  /// In pt, this message translates to:
  /// **'Salvar documento'**
  String get scanSaveTitle;

  /// No description provided for @scanSaveWhere.
  ///
  /// In pt, this message translates to:
  /// **'Salvar em…'**
  String get scanSaveWhere;

  /// No description provided for @scanFormatJpg.
  ///
  /// In pt, this message translates to:
  /// **'Imagens JPG'**
  String get scanFormatJpg;

  /// No description provided for @scanSaveFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para salvar: {error}'**
  String scanSaveFailed(String error);

  /// No description provided for @scanSavedTo.
  ///
  /// In pt, this message translates to:
  /// **'Salvo em {path}'**
  String scanSavedTo(String path);

  /// No description provided for @browserCreateIn.
  ///
  /// In pt, this message translates to:
  /// **'Criar em {folder}'**
  String browserCreateIn(String folder);

  /// No description provided for @scanQuality.
  ///
  /// In pt, this message translates to:
  /// **'Qualidade'**
  String get scanQuality;

  /// No description provided for @scanQualityHigh.
  ///
  /// In pt, this message translates to:
  /// **'Alta'**
  String get scanQualityHigh;

  /// No description provided for @scanQualityMedium.
  ///
  /// In pt, this message translates to:
  /// **'Média'**
  String get scanQualityMedium;

  /// No description provided for @scanQualitySmall.
  ///
  /// In pt, this message translates to:
  /// **'Arquivo pequeno'**
  String get scanQualitySmall;

  /// No description provided for @scanSize.
  ///
  /// In pt, this message translates to:
  /// **'{quality} · cerca de {size}'**
  String scanSize(String quality, String size);

  /// No description provided for @scanSizeWorking.
  ///
  /// In pt, this message translates to:
  /// **'{quality} · calculando o tamanho…'**
  String scanSizeWorking(String quality);

  /// No description provided for @signTool.
  ///
  /// In pt, this message translates to:
  /// **'Assinar PDF'**
  String get signTool;

  /// No description provided for @signTitle.
  ///
  /// In pt, this message translates to:
  /// **'Assinar'**
  String get signTitle;

  /// No description provided for @signNew.
  ///
  /// In pt, this message translates to:
  /// **'Nova assinatura'**
  String get signNew;

  /// No description provided for @signHere.
  ///
  /// In pt, this message translates to:
  /// **'Assine acima da linha'**
  String get signHere;

  /// No description provided for @signInkColor.
  ///
  /// In pt, this message translates to:
  /// **'Cor da tinta'**
  String get signInkColor;

  /// No description provided for @signBlack.
  ///
  /// In pt, this message translates to:
  /// **'Preto'**
  String get signBlack;

  /// No description provided for @signBlue.
  ///
  /// In pt, this message translates to:
  /// **'Azul'**
  String get signBlue;

  /// No description provided for @signKeep.
  ///
  /// In pt, this message translates to:
  /// **'Guardar para usar de novo'**
  String get signKeep;

  /// No description provided for @signKeepHint.
  ///
  /// In pt, this message translates to:
  /// **'Protegida, só neste aparelho'**
  String get signKeepHint;

  /// No description provided for @signKeepFailed.
  ///
  /// In pt, this message translates to:
  /// **'Assinatura usada, mas não ficou guardada: {error}'**
  String signKeepFailed(String error);

  /// No description provided for @signClear.
  ///
  /// In pt, this message translates to:
  /// **'Limpar'**
  String get signClear;

  /// No description provided for @signUse.
  ///
  /// In pt, this message translates to:
  /// **'Usar'**
  String get signUse;

  /// No description provided for @signSignature.
  ///
  /// In pt, this message translates to:
  /// **'Assinatura'**
  String get signSignature;

  /// No description provided for @signInitials.
  ///
  /// In pt, this message translates to:
  /// **'Rubrica'**
  String get signInitials;

  /// No description provided for @signDate.
  ///
  /// In pt, this message translates to:
  /// **'Data'**
  String get signDate;

  /// No description provided for @signText.
  ///
  /// In pt, this message translates to:
  /// **'Texto'**
  String get signText;

  /// No description provided for @signTextHint.
  ///
  /// In pt, this message translates to:
  /// **'Nome, CPF, cidade…'**
  String get signTextHint;

  /// No description provided for @signTextEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Escreva o texto'**
  String get signTextEmpty;

  /// No description provided for @signPut.
  ///
  /// In pt, this message translates to:
  /// **'Colocar'**
  String get signPut;

  /// No description provided for @signPutTitle.
  ///
  /// In pt, this message translates to:
  /// **'Colocar no PDF'**
  String get signPutTitle;

  /// No description provided for @signNewEither.
  ///
  /// In pt, this message translates to:
  /// **'Nova assinatura ou rubrica'**
  String get signNewEither;

  /// No description provided for @signToday.
  ///
  /// In pt, this message translates to:
  /// **'Data de hoje'**
  String get signToday;

  /// No description provided for @signForgetTitle.
  ///
  /// In pt, this message translates to:
  /// **'Excluir a assinatura guardada?'**
  String get signForgetTitle;

  /// No description provided for @signForgetMessage.
  ///
  /// In pt, this message translates to:
  /// **'Os PDFs já assinados não mudam.'**
  String get signForgetMessage;

  /// No description provided for @signRepeat.
  ///
  /// In pt, this message translates to:
  /// **'Repetir'**
  String get signRepeat;

  /// No description provided for @signSelectFirst.
  ///
  /// In pt, this message translates to:
  /// **'Toque na assinatura que quer repetir'**
  String get signSelectFirst;

  /// No description provided for @signRepeatTitle.
  ///
  /// In pt, this message translates to:
  /// **'Repetir nas páginas'**
  String get signRepeatTitle;

  /// No description provided for @signRepeatHint.
  ///
  /// In pt, this message translates to:
  /// **'No mesmo lugar, em:'**
  String get signRepeatHint;

  /// No description provided for @signOnlyThis.
  ///
  /// In pt, this message translates to:
  /// **'Só esta'**
  String get signOnlyThis;

  /// No description provided for @signAllPages.
  ///
  /// In pt, this message translates to:
  /// **'Todas'**
  String get signAllPages;

  /// No description provided for @signPickPages.
  ///
  /// In pt, this message translates to:
  /// **'Escolher'**
  String get signPickPages;

  /// No description provided for @signApply.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{Aplicar em {count} página} other{Aplicar em {count} páginas}}'**
  String signApply(int count);

  /// No description provided for @signFinish.
  ///
  /// In pt, this message translates to:
  /// **'Concluir'**
  String get signFinish;

  /// No description provided for @signResize.
  ///
  /// In pt, this message translates to:
  /// **'Mudar o tamanho'**
  String get signResize;

  /// No description provided for @signDiscardTitle.
  ///
  /// In pt, this message translates to:
  /// **'Sair sem salvar?'**
  String get signDiscardTitle;

  /// No description provided for @signDiscardMessage.
  ///
  /// In pt, this message translates to:
  /// **'O que você colocou no PDF vai se perder.'**
  String get signDiscardMessage;

  /// No description provided for @signSaveTitle.
  ///
  /// In pt, this message translates to:
  /// **'Salvar PDF assinado'**
  String get signSaveTitle;

  /// No description provided for @signFileName.
  ///
  /// In pt, this message translates to:
  /// **'{name} - assinado'**
  String signFileName(String name);

  /// No description provided for @signCopy.
  ///
  /// In pt, this message translates to:
  /// **'Salvar cópia'**
  String get signCopy;

  /// No description provided for @signReplace.
  ///
  /// In pt, this message translates to:
  /// **'Trocar o original'**
  String get signReplace;

  /// No description provided for @signReplaced.
  ///
  /// In pt, this message translates to:
  /// **'Original trocado pelo assinado'**
  String get signReplaced;

  /// No description provided for @signNotCertificate.
  ///
  /// In pt, this message translates to:
  /// **'É a imagem da sua assinatura, como no papel. Não é certificado digital (ICP-Brasil ou gov.br).'**
  String get signNotCertificate;

  /// No description provided for @signWrongPassword.
  ///
  /// In pt, this message translates to:
  /// **'A senha do PDF não confere.'**
  String get signWrongPassword;

  /// No description provided for @signCannot.
  ///
  /// In pt, this message translates to:
  /// **'Este PDF não aceita alterações. O original não foi mexido.'**
  String get signCannot;

  /// No description provided for @tag.
  ///
  /// In pt, this message translates to:
  /// **'Etiqueta'**
  String get tag;

  /// No description provided for @tags.
  ///
  /// In pt, this message translates to:
  /// **'Etiquetas'**
  String get tags;

  /// No description provided for @tagsEdit.
  ///
  /// In pt, this message translates to:
  /// **'Editar'**
  String get tagsEdit;

  /// No description provided for @tagsDone.
  ///
  /// In pt, this message translates to:
  /// **'Pronto'**
  String get tagsDone;

  /// No description provided for @tagsNames.
  ///
  /// In pt, this message translates to:
  /// **'Etiquetas: {names}'**
  String tagsNames(String names);

  /// No description provided for @tagsOfItems.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{Etiquetas de {count} item} other{Etiquetas de {count} itens}}'**
  String tagsOfItems(int count);

  /// No description provided for @tagNew.
  ///
  /// In pt, this message translates to:
  /// **'Nova etiqueta'**
  String get tagNew;

  /// No description provided for @tagEdit.
  ///
  /// In pt, this message translates to:
  /// **'Editar etiqueta'**
  String get tagEdit;

  /// No description provided for @tagDelete.
  ///
  /// In pt, this message translates to:
  /// **'Excluir etiqueta'**
  String get tagDelete;

  /// No description provided for @tagName.
  ///
  /// In pt, this message translates to:
  /// **'Nome'**
  String get tagName;

  /// No description provided for @tagColor.
  ///
  /// In pt, this message translates to:
  /// **'Cor'**
  String get tagColor;

  /// No description provided for @tagAny.
  ///
  /// In pt, this message translates to:
  /// **'Qualquer etiqueta'**
  String get tagAny;

  /// No description provided for @tagImportant.
  ///
  /// In pt, this message translates to:
  /// **'Importante'**
  String get tagImportant;

  /// No description provided for @tagWork.
  ///
  /// In pt, this message translates to:
  /// **'Trabalho'**
  String get tagWork;

  /// No description provided for @tagPersonal.
  ///
  /// In pt, this message translates to:
  /// **'Pessoal'**
  String get tagPersonal;

  /// No description provided for @tagNameEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Dê um nome à etiqueta'**
  String get tagNameEmpty;

  /// No description provided for @tagNameTaken.
  ///
  /// In pt, this message translates to:
  /// **'Já existe uma etiqueta com esse nome'**
  String get tagNameTaken;

  /// No description provided for @tagDeleteTitle.
  ///
  /// In pt, this message translates to:
  /// **'Excluir \"{name}\"?'**
  String tagDeleteTitle(String name);

  /// No description provided for @tagDeleteMessage.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{{count} item perde esta etiqueta. O arquivo não é apagado.} other{{count} itens perdem esta etiqueta. Os arquivos não são apagados.}}'**
  String tagDeleteMessage(int count);

  /// No description provided for @tagDeleted.
  ///
  /// In pt, this message translates to:
  /// **'Etiqueta \"{name}\" excluída'**
  String tagDeleted(String name);

  /// No description provided for @tagUndo.
  ///
  /// In pt, this message translates to:
  /// **'Desfazer'**
  String get tagUndo;

  /// No description provided for @tagTakeOff.
  ///
  /// In pt, this message translates to:
  /// **'Tirar desta etiqueta'**
  String get tagTakeOff;

  /// No description provided for @tagRemovedFrom.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{Etiqueta tirada de {count} item} other{Etiqueta tirada de {count} itens}}'**
  String tagRemovedFrom(int count);

  /// No description provided for @tagCopyAll.
  ///
  /// In pt, this message translates to:
  /// **'Copiar todos'**
  String get tagCopyAll;

  /// No description provided for @tagCopied.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{{count} item copiado. Abra a pasta de destino e toque em Colar.} other{{count} itens copiados. Abra a pasta de destino e toque em Colar.}}'**
  String tagCopied(int count);

  /// No description provided for @tagEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Nada com esta etiqueta'**
  String get tagEmpty;

  /// No description provided for @tagEmptyHint.
  ///
  /// In pt, this message translates to:
  /// **'Selecione arquivos ou pastas, abra Mais e toque em Etiquetas.'**
  String get tagEmptyHint;

  /// No description provided for @tagsNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma etiqueta'**
  String get tagsNone;

  /// No description provided for @tagsNoneHint.
  ///
  /// In pt, this message translates to:
  /// **'Crie uma para juntar arquivos de pastas diferentes.'**
  String get tagsNoneHint;

  /// No description provided for @tagColorRed.
  ///
  /// In pt, this message translates to:
  /// **'Vermelho'**
  String get tagColorRed;

  /// No description provided for @tagColorOrange.
  ///
  /// In pt, this message translates to:
  /// **'Laranja'**
  String get tagColorOrange;

  /// No description provided for @tagColorYellow.
  ///
  /// In pt, this message translates to:
  /// **'Amarelo'**
  String get tagColorYellow;

  /// No description provided for @tagColorGreen.
  ///
  /// In pt, this message translates to:
  /// **'Verde'**
  String get tagColorGreen;

  /// No description provided for @tagColorTeal.
  ///
  /// In pt, this message translates to:
  /// **'Turquesa'**
  String get tagColorTeal;

  /// No description provided for @tagColorBlue.
  ///
  /// In pt, this message translates to:
  /// **'Azul'**
  String get tagColorBlue;

  /// No description provided for @tagColorPurple.
  ///
  /// In pt, this message translates to:
  /// **'Roxo'**
  String get tagColorPurple;

  /// No description provided for @tagColorGray.
  ///
  /// In pt, this message translates to:
  /// **'Cinza'**
  String get tagColorGray;

  /// No description provided for @readerCopyText.
  ///
  /// In pt, this message translates to:
  /// **'Copiar texto'**
  String get readerCopyText;

  /// No description provided for @readerCopyPages.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{Copiar texto da página} other{Copiar texto das páginas}}'**
  String readerCopyPages(int count);

  /// No description provided for @readerGetTitle.
  ///
  /// In pt, this message translates to:
  /// **'Baixar o leitor de texto?'**
  String get readerGetTitle;

  /// No description provided for @readerNotNow.
  ///
  /// In pt, this message translates to:
  /// **'Agora não'**
  String get readerNotNow;

  /// No description provided for @readerReading.
  ///
  /// In pt, this message translates to:
  /// **'Lendo o texto…'**
  String get readerReading;

  /// No description provided for @readerLines.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{{count} linha} other{{count} linhas}}'**
  String readerLines(int count);

  /// No description provided for @readerSeeText.
  ///
  /// In pt, this message translates to:
  /// **'Ver como texto'**
  String get readerSeeText;

  /// No description provided for @readerTextTitle.
  ///
  /// In pt, this message translates to:
  /// **'Texto da foto'**
  String get readerTextTitle;

  /// No description provided for @readerPagesTitle.
  ///
  /// In pt, this message translates to:
  /// **'Texto das páginas'**
  String get readerPagesTitle;

  /// No description provided for @readerCopyAll.
  ///
  /// In pt, this message translates to:
  /// **'Copiar tudo'**
  String get readerCopyAll;

  /// No description provided for @readerSaveTxt.
  ///
  /// In pt, this message translates to:
  /// **'Salvar .txt'**
  String get readerSaveTxt;

  /// No description provided for @readerCopied.
  ///
  /// In pt, this message translates to:
  /// **'Texto copiado'**
  String get readerCopied;

  /// No description provided for @readerCopyBoleto.
  ///
  /// In pt, this message translates to:
  /// **'Copiar código do boleto'**
  String get readerCopyBoleto;

  /// No description provided for @readerBoletoCopied.
  ///
  /// In pt, this message translates to:
  /// **'Código do boleto copiado'**
  String get readerBoletoCopied;

  /// No description provided for @readerSaved.
  ///
  /// In pt, this message translates to:
  /// **'Salvo: {name}'**
  String readerSaved(String name);

  /// No description provided for @readerNothing.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum texto encontrado'**
  String get readerNothing;

  /// No description provided for @readerNothingHint.
  ///
  /// In pt, this message translates to:
  /// **'Tente uma foto mais de perto, com luz e sem tremer. Letra de mão pode não ser lida.'**
  String get readerNothingHint;

  /// No description provided for @readerLeave.
  ///
  /// In pt, this message translates to:
  /// **'Sair'**
  String get readerLeave;

  /// No description provided for @readerLeaveBody.
  ///
  /// In pt, this message translates to:
  /// **'O que você mudou no texto será perdido.'**
  String get readerLeaveBody;

  /// No description provided for @tilesTitle.
  ///
  /// In pt, this message translates to:
  /// **'Painel rápido'**
  String get tilesTitle;

  /// No description provided for @tilesRow.
  ///
  /// In pt, this message translates to:
  /// **'Botões no painel rápido'**
  String get tilesRow;

  /// No description provided for @tilesRowHint.
  ///
  /// In pt, this message translates to:
  /// **'Escanear, Ver no PC, Limpar e Enviar'**
  String get tilesRowHint;

  /// No description provided for @tilesIntro.
  ///
  /// In pt, this message translates to:
  /// **'Botões do Nexa ao lado do Wi-Fi e da lanterna, na barra que você puxa do topo da tela.'**
  String get tilesIntro;

  /// No description provided for @tilesClean.
  ///
  /// In pt, this message translates to:
  /// **'Limpar'**
  String get tilesClean;

  /// No description provided for @tilesScanHint.
  ///
  /// In pt, this message translates to:
  /// **'Abre a câmera do scanner'**
  String get tilesScanHint;

  /// No description provided for @tilesPcHint.
  ///
  /// In pt, this message translates to:
  /// **'Abre já ligado, com o endereço'**
  String get tilesPcHint;

  /// No description provided for @tilesCleanHint.
  ///
  /// In pt, this message translates to:
  /// **'Abre a limpeza'**
  String get tilesCleanHint;

  /// No description provided for @tilesSendHint.
  ///
  /// In pt, this message translates to:
  /// **'Abre o envio para outro aparelho'**
  String get tilesSendHint;

  /// No description provided for @tilesAdd.
  ///
  /// In pt, this message translates to:
  /// **'Pôr no painel'**
  String get tilesAdd;

  /// No description provided for @tilesAdded.
  ///
  /// In pt, this message translates to:
  /// **'No painel'**
  String get tilesAdded;

  /// No description provided for @tilesNotAdded.
  ///
  /// In pt, this message translates to:
  /// **'O botão não foi posto. Você também pode arrastá-lo na edição do painel rápido.'**
  String get tilesNotAdded;

  /// No description provided for @tilesRemoveHow.
  ///
  /// In pt, this message translates to:
  /// **'O Android põe o botão no fim do painel. Para trazê-lo para a frente ou tirá-lo, puxe a barra duas vezes e toque em editar (lápis).'**
  String get tilesRemoveHow;

  /// No description provided for @tilesByHand.
  ///
  /// In pt, this message translates to:
  /// **'Nesta versão do Android, quem põe o botão é você: puxe a barra duas vezes, toque em editar (lápis) e arraste os botões do Nexa para cima.'**
  String get tilesByHand;

  /// No description provided for @splitOpen.
  ///
  /// In pt, this message translates to:
  /// **'Dois painéis'**
  String get splitOpen;

  /// No description provided for @splitClose.
  ///
  /// In pt, this message translates to:
  /// **'Um painel só'**
  String get splitClose;

  /// No description provided for @splitSwap.
  ///
  /// In pt, this message translates to:
  /// **'Trocar os lados'**
  String get splitSwap;

  /// No description provided for @splitCopy.
  ///
  /// In pt, this message translates to:
  /// **'Copiar para o outro lado'**
  String get splitCopy;

  /// No description provided for @splitMove.
  ///
  /// In pt, this message translates to:
  /// **'Mover para o outro lado'**
  String get splitMove;

  /// No description provided for @splitDropMove.
  ///
  /// In pt, this message translates to:
  /// **'Solte para mover para {name}'**
  String splitDropMove(String name);

  /// No description provided for @splitDropCopy.
  ///
  /// In pt, this message translates to:
  /// **'Solte para copiar para {name}'**
  String splitDropCopy(String name);

  /// No description provided for @splitKeyOther.
  ///
  /// In pt, this message translates to:
  /// **'Ir para o outro painel'**
  String get splitKeyOther;

  /// No description provided for @photoIndexTitle.
  ///
  /// In pt, this message translates to:
  /// **'Busca no texto das fotos'**
  String get photoIndexTitle;

  /// No description provided for @photoIndexRowHint.
  ///
  /// In pt, this message translates to:
  /// **'Achar uma foto pelo que está escrito nela'**
  String get photoIndexRowHint;

  /// No description provided for @photoIndexOn.
  ///
  /// In pt, this message translates to:
  /// **'Ler o texto das fotos'**
  String get photoIndexOn;

  /// No description provided for @photoIndexOnHint.
  ///
  /// In pt, this message translates to:
  /// **'Para achar uma foto pelo que está escrito nela. Tudo fica no aparelho.'**
  String get photoIndexOnHint;

  /// No description provided for @photoIndexFolders.
  ///
  /// In pt, this message translates to:
  /// **'Pastas'**
  String get photoIndexFolders;

  /// No description provided for @photoIndexAddFolder.
  ///
  /// In pt, this message translates to:
  /// **'Escolher outra pasta'**
  String get photoIndexAddFolder;

  /// No description provided for @photoIndexPick.
  ///
  /// In pt, this message translates to:
  /// **'Ler as fotos de qual pasta?'**
  String get photoIndexPick;

  /// No description provided for @photoIndexProgress.
  ///
  /// In pt, this message translates to:
  /// **'{done} de {total} fotos lidas'**
  String photoIndexProgress(int done, int total);

  /// No description provided for @photoIndexNoPhotos.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma foto nestas pastas'**
  String get photoIndexNoPhotos;

  /// No description provided for @photoIndexAllRead.
  ///
  /// In pt, this message translates to:
  /// **'Tudo lido. Fotos novas são lidas com o celular carregando e parado.'**
  String get photoIndexAllRead;

  /// No description provided for @photoIndexReading.
  ///
  /// In pt, this message translates to:
  /// **'Lendo agora. Pode sair do app: a leitura continua por alguns minutos.'**
  String get photoIndexReading;

  /// No description provided for @photoIndexWhen.
  ///
  /// In pt, this message translates to:
  /// **'Continua quando o celular estiver carregando e parado.'**
  String get photoIndexWhen;

  /// No description provided for @photoIndexReadNow.
  ///
  /// In pt, this message translates to:
  /// **'Ler agora'**
  String get photoIndexReadNow;

  /// No description provided for @photoIndexStop.
  ///
  /// In pt, this message translates to:
  /// **'Parar'**
  String get photoIndexStop;

  /// No description provided for @photoIndexForget.
  ///
  /// In pt, this message translates to:
  /// **'Apagar o que foi lido'**
  String get photoIndexForget;

  /// No description provided for @photoIndexForgetHint.
  ///
  /// In pt, this message translates to:
  /// **'Libera {size}. As fotos ficam.'**
  String photoIndexForgetHint(String size);

  /// No description provided for @photoIndexForgetBody.
  ///
  /// In pt, this message translates to:
  /// **'A busca no texto das fotos é desligada, e o texto lido é apagado. Suas fotos não mudam.'**
  String get photoIndexForgetBody;

  /// No description provided for @photoIndexInNames.
  ///
  /// In pt, this message translates to:
  /// **'No nome'**
  String get photoIndexInNames;

  /// No description provided for @photoIndexInPhotos.
  ///
  /// In pt, this message translates to:
  /// **'No texto das fotos'**
  String get photoIndexInPhotos;

  /// No description provided for @photoIndexTip.
  ///
  /// In pt, this message translates to:
  /// **'Dá para buscar também no que está escrito nas fotos. Ligue em Configurações.'**
  String get photoIndexTip;

  /// No description provided for @pdfPagesTool.
  ///
  /// In pt, this message translates to:
  /// **'Organizar páginas'**
  String get pdfPagesTool;

  /// No description provided for @pdfPagesHint.
  ///
  /// In pt, this message translates to:
  /// **'Segure uma página e arraste para mudar a ordem.'**
  String get pdfPagesHint;

  /// No description provided for @pdfSelected.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 selecionada} other{{n} selecionadas}}'**
  String pdfSelected(int n);

  /// No description provided for @pdfSelectAll.
  ///
  /// In pt, this message translates to:
  /// **'Todas'**
  String get pdfSelectAll;

  /// No description provided for @pdfRotate.
  ///
  /// In pt, this message translates to:
  /// **'Girar'**
  String get pdfRotate;

  /// No description provided for @pdfExtract.
  ///
  /// In pt, this message translates to:
  /// **'Extrair'**
  String get pdfExtract;

  /// No description provided for @pdfDuplicate.
  ///
  /// In pt, this message translates to:
  /// **'Duplicar'**
  String get pdfDuplicate;

  /// No description provided for @pdfRemove.
  ///
  /// In pt, this message translates to:
  /// **'Apagar'**
  String get pdfRemove;

  /// No description provided for @pdfKeepOne.
  ///
  /// In pt, this message translates to:
  /// **'O PDF precisa de pelo menos uma página.'**
  String get pdfKeepOne;

  /// No description provided for @pdfInsert.
  ///
  /// In pt, this message translates to:
  /// **'Inserir páginas'**
  String get pdfInsert;

  /// No description provided for @pdfFromPdf.
  ///
  /// In pt, this message translates to:
  /// **'De outro PDF'**
  String get pdfFromPdf;

  /// No description provided for @pdfFromPdfHint.
  ///
  /// In pt, this message translates to:
  /// **'Escolha todas ou só algumas'**
  String get pdfFromPdfHint;

  /// No description provided for @pdfFromPhotos.
  ///
  /// In pt, this message translates to:
  /// **'Fotos'**
  String get pdfFromPhotos;

  /// No description provided for @pdfFromPhotosHint.
  ///
  /// In pt, this message translates to:
  /// **'Cada foto vira uma página'**
  String get pdfFromPhotosHint;

  /// No description provided for @pdfFromScan.
  ///
  /// In pt, this message translates to:
  /// **'Escanear agora'**
  String get pdfFromScan;

  /// No description provided for @pdfFromScanHint.
  ///
  /// In pt, this message translates to:
  /// **'Com a câmera'**
  String get pdfFromScanHint;

  /// No description provided for @pdfBlank.
  ///
  /// In pt, this message translates to:
  /// **'Página em branco'**
  String get pdfBlank;

  /// No description provided for @pdfPickPages.
  ///
  /// In pt, this message translates to:
  /// **'Quais páginas?'**
  String get pdfPickPages;

  /// No description provided for @pdfInsertCount.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{Inserir 1 página} other{Inserir {n} páginas}}'**
  String pdfInsertCount(int n);

  /// No description provided for @pdfOrganizedName.
  ///
  /// In pt, this message translates to:
  /// **'{name} (organizado)'**
  String pdfOrganizedName(String name);

  /// No description provided for @pdfSaveNew.
  ///
  /// In pt, this message translates to:
  /// **'Como um novo PDF'**
  String get pdfSaveNew;

  /// No description provided for @pdfSaveNewHint.
  ///
  /// In pt, this message translates to:
  /// **'O original não muda'**
  String get pdfSaveNewHint;

  /// No description provided for @pdfSaveReplace.
  ///
  /// In pt, this message translates to:
  /// **'No lugar do original'**
  String get pdfSaveReplace;

  /// No description provided for @pdfSaveReplaceHint.
  ///
  /// In pt, this message translates to:
  /// **'O antigo vai para a lixeira'**
  String get pdfSaveReplaceHint;

  /// No description provided for @pdfReplaced.
  ///
  /// In pt, this message translates to:
  /// **'PDF trocado. O antigo está na lixeira.'**
  String get pdfReplaced;

  /// No description provided for @pdfDiscardTitle.
  ///
  /// In pt, this message translates to:
  /// **'Sair sem salvar?'**
  String get pdfDiscardTitle;

  /// No description provided for @pdfDiscardMessage.
  ///
  /// In pt, this message translates to:
  /// **'As mudanças nas páginas serão perdidas.'**
  String get pdfDiscardMessage;

  /// No description provided for @pdfDiscard.
  ///
  /// In pt, this message translates to:
  /// **'Sair sem salvar'**
  String get pdfDiscard;

  /// No description provided for @pdfSignedTitle.
  ///
  /// In pt, this message translates to:
  /// **'PDF com assinatura digital'**
  String get pdfSignedTitle;

  /// No description provided for @pdfSignedMessage.
  ///
  /// In pt, this message translates to:
  /// **'Mudar as páginas invalida a assinatura com certificado. O original só muda se você escolher trocá-lo ao salvar.'**
  String get pdfSignedMessage;

  /// No description provided for @pdfSignedGo.
  ///
  /// In pt, this message translates to:
  /// **'Continuar'**
  String get pdfSignedGo;

  /// No description provided for @shrinkTool.
  ///
  /// In pt, this message translates to:
  /// **'Reduzir tamanho'**
  String get shrinkTool;

  /// No description provided for @shrinkPdfTool.
  ///
  /// In pt, this message translates to:
  /// **'Reduzir PDF'**
  String get shrinkPdfTool;

  /// No description provided for @shrinkPhotosTool.
  ///
  /// In pt, this message translates to:
  /// **'Reduzir fotos'**
  String get shrinkPhotosTool;

  /// No description provided for @shrinkLight.
  ///
  /// In pt, this message translates to:
  /// **'Leve'**
  String get shrinkLight;

  /// No description provided for @shrinkMedium.
  ///
  /// In pt, this message translates to:
  /// **'Média'**
  String get shrinkMedium;

  /// No description provided for @shrinkStrong.
  ///
  /// In pt, this message translates to:
  /// **'Forte'**
  String get shrinkStrong;

  /// No description provided for @shrinkLightHint.
  ///
  /// In pt, this message translates to:
  /// **'Quase não se nota a diferença.'**
  String get shrinkLightHint;

  /// No description provided for @shrinkMediumHint.
  ///
  /// In pt, this message translates to:
  /// **'Boa para ler na tela e imprimir.'**
  String get shrinkMediumHint;

  /// No description provided for @shrinkStrongHint.
  ///
  /// In pt, this message translates to:
  /// **'Para enviar rápido; perde detalhes ao ampliar.'**
  String get shrinkStrongHint;

  /// No description provided for @shrinkCompare.
  ///
  /// In pt, this message translates to:
  /// **'Comparar antes e depois'**
  String get shrinkCompare;

  /// No description provided for @shrinkBefore.
  ///
  /// In pt, this message translates to:
  /// **'Antes'**
  String get shrinkBefore;

  /// No description provided for @shrinkAfter.
  ///
  /// In pt, this message translates to:
  /// **'Depois'**
  String get shrinkAfter;

  /// No description provided for @shrinkAmount.
  ///
  /// In pt, this message translates to:
  /// **'Redução'**
  String get shrinkAmount;

  /// No description provided for @shrinkFit.
  ///
  /// In pt, this message translates to:
  /// **'Ou caber em'**
  String get shrinkFit;

  /// No description provided for @shrinkFitLabel.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho em MB'**
  String get shrinkFitLabel;

  /// No description provided for @shrinkFitInvalid.
  ///
  /// In pt, this message translates to:
  /// **'Digite um tamanho em MB, como 3 ou 1,5.'**
  String get shrinkFitInvalid;

  /// No description provided for @shrinkFitOther.
  ///
  /// In pt, this message translates to:
  /// **'Outro tamanho'**
  String get shrinkFitOther;

  /// No description provided for @shrinkFits.
  ///
  /// In pt, this message translates to:
  /// **'Cabe em {size}'**
  String shrinkFits(String size);

  /// No description provided for @shrinkSmallest.
  ///
  /// In pt, this message translates to:
  /// **'Não chega a {size}. Este é o menor possível.'**
  String shrinkSmallest(String size);

  /// No description provided for @shrinkPercent.
  ///
  /// In pt, this message translates to:
  /// **'{n}% menor'**
  String shrinkPercent(int n);

  /// No description provided for @shrinkSmall.
  ///
  /// In pt, this message translates to:
  /// **'Este PDF já está pequeno. Não vale a pena reduzir.'**
  String get shrinkSmall;

  /// No description provided for @shrinkSmallPhotos.
  ///
  /// In pt, this message translates to:
  /// **'Já estão pequenas. Não vale a pena reduzir.'**
  String get shrinkSmallPhotos;

  /// No description provided for @shrinkLocked.
  ///
  /// In pt, this message translates to:
  /// **'PDF com senha'**
  String get shrinkLocked;

  /// No description provided for @shrinkLockedHint.
  ///
  /// In pt, this message translates to:
  /// **'Reduzir tiraria a senha do arquivo. Por isso o Nexa não reduz PDFs protegidos.'**
  String get shrinkLockedHint;

  /// No description provided for @shrinkFileName.
  ///
  /// In pt, this message translates to:
  /// **'{name} (reduzido)'**
  String shrinkFileName(String name);

  /// No description provided for @shrinkPhotoCount.
  ///
  /// In pt, this message translates to:
  /// **'{n} fotos'**
  String shrinkPhotoCount(int n);

  /// No description provided for @shrinkAsIs.
  ///
  /// In pt, this message translates to:
  /// **'Já pequena'**
  String get shrinkAsIs;

  /// No description provided for @shrinkSaved.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 foto salva em {place}} other{{n} fotos salvas em {place}}}'**
  String shrinkSaved(int n, String place);

  /// No description provided for @shrinkFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível reduzir: {error}'**
  String shrinkFailed(String error);

  /// No description provided for @shrinkFitHint.
  ///
  /// In pt, this message translates to:
  /// **'A melhor qualidade que couber no limite.'**
  String get shrinkFitHint;

  /// No description provided for @shrinkPhotoName.
  ///
  /// In pt, this message translates to:
  /// **'{name} (reduzida)'**
  String shrinkPhotoName(String name);

  /// No description provided for @locationTitle.
  ///
  /// In pt, this message translates to:
  /// **'Localização nas fotos'**
  String get locationTitle;

  /// No description provided for @locationRowHint.
  ///
  /// In pt, this message translates to:
  /// **'Tirar o lugar da foto ao enviar'**
  String get locationRowHint;

  /// No description provided for @locationAskTitle.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{Esta foto mostra onde foi tirada} other{{n} fotos mostram onde foram tiradas}}'**
  String locationAskTitle(int n);

  /// No description provided for @locationAskBody.
  ///
  /// In pt, this message translates to:
  /// **'Quem receber o arquivo pode ver o lugar exato no mapa.'**
  String get locationAskBody;

  /// No description provided for @locationSendWithout.
  ///
  /// In pt, this message translates to:
  /// **'Enviar sem localização'**
  String get locationSendWithout;

  /// No description provided for @locationSendAsIs.
  ///
  /// In pt, this message translates to:
  /// **'Enviar como está'**
  String get locationSendAsIs;

  /// No description provided for @locationRemember.
  ///
  /// In pt, this message translates to:
  /// **'Não perguntar de novo'**
  String get locationRemember;

  /// No description provided for @locationFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível tirar a localização. Nada foi enviado. {error}'**
  String locationFailed(String error);

  /// No description provided for @locationIntro.
  ///
  /// In pt, this message translates to:
  /// **'Ao enviar uma foto que mostra onde foi tirada:'**
  String get locationIntro;

  /// No description provided for @locationAsk.
  ///
  /// In pt, this message translates to:
  /// **'Perguntar'**
  String get locationAsk;

  /// No description provided for @locationAskHint.
  ///
  /// In pt, this message translates to:
  /// **'Você decide em cada envio'**
  String get locationAskHint;

  /// No description provided for @locationRemove.
  ///
  /// In pt, this message translates to:
  /// **'Sempre tirar a localização'**
  String get locationRemove;

  /// No description provided for @locationRemoveHint.
  ///
  /// In pt, this message translates to:
  /// **'Envia uma cópia sem o lugar, sem perguntar'**
  String get locationRemoveHint;

  /// No description provided for @locationKeep.
  ///
  /// In pt, this message translates to:
  /// **'Enviar como está'**
  String get locationKeep;

  /// No description provided for @locationKeepHint.
  ///
  /// In pt, this message translates to:
  /// **'Não avisa nem muda nada'**
  String get locationKeepHint;

  /// No description provided for @locationBackupNote.
  ///
  /// In pt, this message translates to:
  /// **'Vale para fotos escolhidas uma a uma, ao compartilhar, enviar por código ou para outro aparelho. Pastas, vídeos, backup e sincronização vão completos.'**
  String get locationBackupNote;

  /// No description provided for @locationClean.
  ///
  /// In pt, this message translates to:
  /// **'Remover a localização'**
  String get locationClean;

  /// No description provided for @locationCleanAll.
  ///
  /// In pt, this message translates to:
  /// **'Remover todos os dados'**
  String get locationCleanAll;

  /// No description provided for @locationCleanTitle.
  ///
  /// In pt, this message translates to:
  /// **'Remover a localização desta foto?'**
  String get locationCleanTitle;

  /// No description provided for @locationCleanBody.
  ///
  /// In pt, this message translates to:
  /// **'A imagem não muda. O lugar não volta depois.'**
  String get locationCleanBody;

  /// No description provided for @locationCleanAllTitle.
  ///
  /// In pt, this message translates to:
  /// **'Remover todos os dados desta foto?'**
  String get locationCleanAllTitle;

  /// No description provided for @locationCleanAllBody.
  ///
  /// In pt, this message translates to:
  /// **'Saem o lugar, a data em que foi tirada, a câmera e o vídeo da foto com movimento. Fotos em HDR passam a normais. Não dá para desfazer.'**
  String get locationCleanAllBody;

  /// No description provided for @locationCleanOk.
  ///
  /// In pt, this message translates to:
  /// **'Remover'**
  String get locationCleanOk;

  /// No description provided for @locationCleaned.
  ///
  /// In pt, this message translates to:
  /// **'Dados removidos.'**
  String get locationCleaned;

  /// No description provided for @statusTitle.
  ///
  /// In pt, this message translates to:
  /// **'Status'**
  String get statusTitle;

  /// No description provided for @statusTool.
  ///
  /// In pt, this message translates to:
  /// **'Status'**
  String get statusTool;

  /// No description provided for @statusFolderName.
  ///
  /// In pt, this message translates to:
  /// **'Status do WhatsApp'**
  String get statusFolderName;

  /// No description provided for @statusAll.
  ///
  /// In pt, this message translates to:
  /// **'Todos'**
  String get statusAll;

  /// No description provided for @statusPhotos.
  ///
  /// In pt, this message translates to:
  /// **'Fotos'**
  String get statusPhotos;

  /// No description provided for @statusVideos.
  ///
  /// In pt, this message translates to:
  /// **'Vídeos'**
  String get statusVideos;

  /// No description provided for @statusPhoto.
  ///
  /// In pt, this message translates to:
  /// **'Foto'**
  String get statusPhoto;

  /// No description provided for @statusVideo.
  ///
  /// In pt, this message translates to:
  /// **'Vídeo'**
  String get statusVideo;

  /// No description provided for @statusPlay.
  ///
  /// In pt, this message translates to:
  /// **'Tocar'**
  String get statusPlay;

  /// No description provided for @statusSavedTag.
  ///
  /// In pt, this message translates to:
  /// **'Salvo'**
  String get statusSavedTag;

  /// No description provided for @statusHint.
  ///
  /// In pt, this message translates to:
  /// **'{n} status. Para ver mais, abra-os antes no WhatsApp.'**
  String statusHint(int n);

  /// No description provided for @statusPicked.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 marcado} other{{n} marcados}}'**
  String statusPicked(int n);

  /// No description provided for @statusPickAll.
  ///
  /// In pt, this message translates to:
  /// **'Marcar todos'**
  String get statusPickAll;

  /// No description provided for @statusSaveN.
  ///
  /// In pt, this message translates to:
  /// **'Salvar {n}'**
  String statusSaveN(int n);

  /// No description provided for @statusSaved.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{Status salvo na galeria.} other{{n} status salvos na galeria.}}'**
  String statusSaved(int n);

  /// No description provided for @statusAlreadySaved.
  ///
  /// In pt, this message translates to:
  /// **'Já estava salvo.'**
  String get statusAlreadySaved;

  /// No description provided for @statusOpenFolder.
  ///
  /// In pt, this message translates to:
  /// **'Ver'**
  String get statusOpenFolder;

  /// No description provided for @statusSavedFolder.
  ///
  /// In pt, this message translates to:
  /// **'Ver os salvos'**
  String get statusSavedFolder;

  /// No description provided for @statusSaveFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível salvar. {error}'**
  String statusSaveFailed(String error);

  /// No description provided for @statusOpenWhatsApp.
  ///
  /// In pt, this message translates to:
  /// **'Abrir o WhatsApp'**
  String get statusOpenWhatsApp;

  /// No description provided for @statusNoWhatsApp.
  ///
  /// In pt, this message translates to:
  /// **'O WhatsApp não está instalado.'**
  String get statusNoWhatsApp;

  /// No description provided for @statusEmptyTitle.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum status por aqui'**
  String get statusEmptyTitle;

  /// No description provided for @statusEmptyBody.
  ///
  /// In pt, this message translates to:
  /// **'Veja os status no WhatsApp e volte: eles aparecem aqui, prontos para guardar. Somem em cerca de 24 horas; o que você salvar fica.'**
  String get statusEmptyBody;

  /// No description provided for @statusRetry.
  ///
  /// In pt, this message translates to:
  /// **'Procurar de novo'**
  String get statusRetry;

  /// No description provided for @statusGone.
  ///
  /// In pt, this message translates to:
  /// **'Este status não está mais no aparelho.'**
  String get statusGone;

  /// No description provided for @waCleanTitle.
  ///
  /// In pt, this message translates to:
  /// **'Faxina do WhatsApp'**
  String get waCleanTitle;

  /// No description provided for @waReading.
  ///
  /// In pt, this message translates to:
  /// **'Somando os arquivos…'**
  String get waReading;

  /// No description provided for @waNothing.
  ///
  /// In pt, this message translates to:
  /// **'O WhatsApp ainda não guardou arquivos neste aparelho.'**
  String get waNothing;

  /// No description provided for @waOfStorage.
  ///
  /// In pt, this message translates to:
  /// **'de {total} do celular'**
  String waOfStorage(String total);

  /// No description provided for @waVideos.
  ///
  /// In pt, this message translates to:
  /// **'Vídeos'**
  String get waVideos;

  /// No description provided for @waPhotos.
  ///
  /// In pt, this message translates to:
  /// **'Fotos'**
  String get waPhotos;

  /// No description provided for @waAudios.
  ///
  /// In pt, this message translates to:
  /// **'Áudios'**
  String get waAudios;

  /// No description provided for @waStickers.
  ///
  /// In pt, this message translates to:
  /// **'Figurinhas e GIFs'**
  String get waStickers;

  /// No description provided for @waDocuments.
  ///
  /// In pt, this message translates to:
  /// **'Documentos'**
  String get waDocuments;

  /// No description provided for @waOthers.
  ///
  /// In pt, this message translates to:
  /// **'Outros'**
  String get waOthers;

  /// No description provided for @waVoice.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 áudio} other{{n} áudios}}'**
  String waVoice(int n);

  /// No description provided for @waSent.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 enviado por você} other{{n} enviados por você}}'**
  String waSent(int n);

  /// No description provided for @waStart.
  ///
  /// In pt, this message translates to:
  /// **'Bom começo'**
  String get waStart;

  /// No description provided for @waCopies.
  ///
  /// In pt, this message translates to:
  /// **'Repetidos'**
  String get waCopies;

  /// No description provided for @waCopiesHint.
  ///
  /// In pt, this message translates to:
  /// **'O mesmo arquivo recebido mais de uma vez'**
  String get waCopiesHint;

  /// No description provided for @waOld.
  ///
  /// In pt, this message translates to:
  /// **'Com mais de 1 ano'**
  String get waOld;

  /// No description provided for @waOldHint.
  ///
  /// In pt, this message translates to:
  /// **'Você revê antes de apagar'**
  String get waOldHint;

  /// No description provided for @stickerTitle.
  ///
  /// In pt, this message translates to:
  /// **'Nova figurinha'**
  String get stickerTitle;

  /// No description provided for @stickerTool.
  ///
  /// In pt, this message translates to:
  /// **'Criar figurinha'**
  String get stickerTool;

  /// No description provided for @stickerPick.
  ///
  /// In pt, this message translates to:
  /// **'Escolha a foto da figurinha'**
  String get stickerPick;

  /// No description provided for @stickerCut.
  ///
  /// In pt, this message translates to:
  /// **'Recorte'**
  String get stickerCut;

  /// No description provided for @stickerText.
  ///
  /// In pt, this message translates to:
  /// **'Texto'**
  String get stickerText;

  /// No description provided for @stickerDraw.
  ///
  /// In pt, this message translates to:
  /// **'Desenhar'**
  String get stickerDraw;

  /// No description provided for @stickerOutline.
  ///
  /// In pt, this message translates to:
  /// **'Sem fundo, com contorno'**
  String get stickerOutline;

  /// No description provided for @stickerOutlineHint.
  ///
  /// In pt, this message translates to:
  /// **'A borda branca destaca em qualquer conversa'**
  String get stickerOutlineHint;

  /// No description provided for @stickerPlain.
  ///
  /// In pt, this message translates to:
  /// **'Sem fundo'**
  String get stickerPlain;

  /// No description provided for @stickerPlainHint.
  ///
  /// In pt, this message translates to:
  /// **'Só o recorte'**
  String get stickerPlainHint;

  /// No description provided for @stickerWhole.
  ///
  /// In pt, this message translates to:
  /// **'Foto inteira'**
  String get stickerWhole;

  /// No description provided for @stickerWholeHint.
  ///
  /// In pt, this message translates to:
  /// **'Com o fundo e os cantos arredondados'**
  String get stickerWholeHint;

  /// No description provided for @stickerCutNote.
  ///
  /// In pt, this message translates to:
  /// **'Mudar o recorte recomeça a figurinha. Dá para desfazer.'**
  String get stickerCutNote;

  /// No description provided for @stickerPackName.
  ///
  /// In pt, this message translates to:
  /// **'Meu pacote'**
  String get stickerPackName;

  /// No description provided for @stickerPackNameN.
  ///
  /// In pt, this message translates to:
  /// **'Meu pacote {n}'**
  String stickerPackNameN(int n);

  /// No description provided for @stickerCount.
  ///
  /// In pt, this message translates to:
  /// **'{n} de {total}'**
  String stickerCount(int n, int total);

  /// No description provided for @stickerNew.
  ///
  /// In pt, this message translates to:
  /// **'Nova figurinha'**
  String get stickerNew;

  /// No description provided for @stickerSaving.
  ///
  /// In pt, this message translates to:
  /// **'Guardando…'**
  String get stickerSaving;

  /// No description provided for @stickerMissing.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{Guardada no pacote. O WhatsApp pede 3: falta 1.} other{Guardada no pacote. O WhatsApp pede 3: faltam {n}.}}'**
  String stickerMissing(int n);

  /// No description provided for @stickerAdded.
  ///
  /// In pt, this message translates to:
  /// **'Pacote adicionado ao WhatsApp.'**
  String get stickerAdded;

  /// No description provided for @stickerFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu certo. {error}'**
  String stickerFailed(String error);

  /// No description provided for @stickerRemoveTitle.
  ///
  /// In pt, this message translates to:
  /// **'Tirar do pacote?'**
  String get stickerRemoveTitle;

  /// No description provided for @stickerRemoveBody.
  ///
  /// In pt, this message translates to:
  /// **'A figurinha é apagada daqui. As que você já enviou continuam nas conversas.'**
  String get stickerRemoveBody;

  /// No description provided for @stickerLeaveTitle.
  ///
  /// In pt, this message translates to:
  /// **'Sair sem guardar?'**
  String get stickerLeaveTitle;

  /// No description provided for @stickerLeaveBody.
  ///
  /// In pt, this message translates to:
  /// **'O que você mudou nesta figurinha se perde.'**
  String get stickerLeaveBody;

  /// No description provided for @speechTitle.
  ///
  /// In pt, this message translates to:
  /// **'Áudio em texto'**
  String get speechTitle;

  /// No description provided for @speechAction.
  ///
  /// In pt, this message translates to:
  /// **'Transformar em texto'**
  String get speechAction;

  /// No description provided for @speechPick.
  ///
  /// In pt, this message translates to:
  /// **'Escolha o áudio'**
  String get speechPick;

  /// No description provided for @speechPreparing.
  ///
  /// In pt, this message translates to:
  /// **'Abrindo o áudio…'**
  String get speechPreparing;

  /// No description provided for @speechReading.
  ///
  /// In pt, this message translates to:
  /// **'Escrevendo…'**
  String get speechReading;

  /// No description provided for @speechStop.
  ///
  /// In pt, this message translates to:
  /// **'Parar'**
  String get speechStop;

  /// No description provided for @speechStart.
  ///
  /// In pt, this message translates to:
  /// **'Transformar em texto'**
  String get speechStart;

  /// No description provided for @speechStopped.
  ///
  /// In pt, this message translates to:
  /// **'O texto deste áudio aparece aqui.'**
  String get speechStopped;

  /// No description provided for @speechNothing.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma fala encontrada neste áudio.'**
  String get speechNothing;

  /// No description provided for @speechFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível ler este áudio. {error}'**
  String speechFailed(String error);

  /// No description provided for @speechRetry.
  ///
  /// In pt, this message translates to:
  /// **'Tentar de novo'**
  String get speechRetry;

  /// No description provided for @speechAgain.
  ///
  /// In pt, this message translates to:
  /// **'Ler de novo'**
  String get speechAgain;

  /// No description provided for @speechNote.
  ///
  /// In pt, this message translates to:
  /// **'Pode conter erros. Toque em uma frase para ouvi-la. Nada sai do aparelho.'**
  String get speechNote;

  /// No description provided for @speechCopy.
  ///
  /// In pt, this message translates to:
  /// **'Copiar texto'**
  String get speechCopy;

  /// No description provided for @speechCopied.
  ///
  /// In pt, this message translates to:
  /// **'Texto copiado.'**
  String get speechCopied;

  /// No description provided for @speechPause.
  ///
  /// In pt, this message translates to:
  /// **'Pausar'**
  String get speechPause;

  /// No description provided for @speechBadFile.
  ///
  /// In pt, this message translates to:
  /// **'O arquivo pode estar danificado ou não ter som.'**
  String get speechBadFile;

  /// No description provided for @mediaNoSound.
  ///
  /// In pt, this message translates to:
  /// **'Este arquivo não tem som.'**
  String get mediaNoSound;

  /// No description provided for @mediaBadFile.
  ///
  /// In pt, this message translates to:
  /// **'O arquivo pode estar danificado ou em um formato que este aparelho não abre.'**
  String get mediaBadFile;

  /// No description provided for @mediaBadVideo.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir este vídeo.'**
  String get mediaBadVideo;

  /// No description provided for @mediaFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu certo. {text}'**
  String mediaFailed(String text);

  /// No description provided for @mediaStopTitle.
  ///
  /// In pt, this message translates to:
  /// **'Parar agora?'**
  String get mediaStopTitle;

  /// No description provided for @mediaStopBody.
  ///
  /// In pt, this message translates to:
  /// **'O que já foi feito se perde. O original continua como está.'**
  String get mediaStopBody;

  /// No description provided for @mediaStop.
  ///
  /// In pt, this message translates to:
  /// **'Parar'**
  String get mediaStop;

  /// No description provided for @mediaKeep.
  ///
  /// In pt, this message translates to:
  /// **'Continuar'**
  String get mediaKeep;

  /// No description provided for @videoShrinkTool.
  ///
  /// In pt, this message translates to:
  /// **'Reduzir vídeo'**
  String get videoShrinkTool;

  /// No description provided for @videoShrinkAction.
  ///
  /// In pt, this message translates to:
  /// **'Reduzir'**
  String get videoShrinkAction;

  /// No description provided for @videoShrinking.
  ///
  /// In pt, this message translates to:
  /// **'Reduzindo…'**
  String get videoShrinking;

  /// No description provided for @videoQuality.
  ///
  /// In pt, this message translates to:
  /// **'Qualidade'**
  String get videoQuality;

  /// No description provided for @videoHigh.
  ///
  /// In pt, this message translates to:
  /// **'Alta'**
  String get videoHigh;

  /// No description provided for @videoMedium.
  ///
  /// In pt, this message translates to:
  /// **'Média'**
  String get videoMedium;

  /// No description provided for @videoLow.
  ///
  /// In pt, this message translates to:
  /// **'Baixa'**
  String get videoLow;

  /// No description provided for @videoHighHint.
  ///
  /// In pt, this message translates to:
  /// **'Boa também para a TV.'**
  String get videoHighHint;

  /// No description provided for @videoMediumHint.
  ///
  /// In pt, this message translates to:
  /// **'Boa para ver no celular.'**
  String get videoMediumHint;

  /// No description provided for @videoLowHint.
  ///
  /// In pt, this message translates to:
  /// **'Para enviar rápido; perde detalhes.'**
  String get videoLowHint;

  /// No description provided for @videoSmall.
  ///
  /// In pt, this message translates to:
  /// **'Este vídeo já está pequeno. Não vale a pena reduzir assim.'**
  String get videoSmall;

  /// No description provided for @splitTool.
  ///
  /// In pt, this message translates to:
  /// **'Dividir vídeo'**
  String get splitTool;

  /// No description provided for @splitAction.
  ///
  /// In pt, this message translates to:
  /// **'Dividir em partes'**
  String get splitAction;

  /// No description provided for @splitEach.
  ///
  /// In pt, this message translates to:
  /// **'Cada parte com'**
  String get splitEach;

  /// No description provided for @splitSeconds.
  ///
  /// In pt, this message translates to:
  /// **'Segundos'**
  String get splitSeconds;

  /// No description provided for @splitOther.
  ///
  /// In pt, this message translates to:
  /// **'Outra duração'**
  String get splitOther;

  /// No description provided for @splitInvalid.
  ///
  /// In pt, this message translates to:
  /// **'Digite de 3 a {n} segundos.'**
  String splitInvalid(int n);

  /// No description provided for @splitReading.
  ///
  /// In pt, this message translates to:
  /// **'Calculando as partes…'**
  String get splitReading;

  /// No description provided for @splitParts.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 parte} other{{n} partes}}'**
  String splitParts(int n);

  /// No description provided for @splitShortEnd.
  ///
  /// In pt, this message translates to:
  /// **'A última parte tem só {n} s.'**
  String splitShortEnd(int n);

  /// No description provided for @splitJoin.
  ///
  /// In pt, this message translates to:
  /// **'Juntar com a anterior'**
  String get splitJoin;

  /// No description provided for @splitUnjoin.
  ///
  /// In pt, this message translates to:
  /// **'Separar a última de novo'**
  String get splitUnjoin;

  /// No description provided for @splitPlayPart.
  ///
  /// In pt, this message translates to:
  /// **'Tocar a parte {n}'**
  String splitPlayPart(int n);

  /// No description provided for @splitting.
  ///
  /// In pt, this message translates to:
  /// **'Dividindo…'**
  String get splitting;

  /// No description provided for @splitSave.
  ///
  /// In pt, this message translates to:
  /// **'Salvar partes'**
  String get splitSave;

  /// No description provided for @splitName.
  ///
  /// In pt, this message translates to:
  /// **'{text} - parte {n}'**
  String splitName(String text, int n);

  /// No description provided for @splitSaved.
  ///
  /// In pt, this message translates to:
  /// **'{n} partes salvas em {text}'**
  String splitSaved(int n, String text);

  /// No description provided for @splitShort.
  ///
  /// In pt, this message translates to:
  /// **'Este vídeo é curto demais para dividir.'**
  String get splitShort;

  /// No description provided for @turnTool.
  ///
  /// In pt, this message translates to:
  /// **'Girar vídeo'**
  String get turnTool;

  /// No description provided for @turnLeft.
  ///
  /// In pt, this message translates to:
  /// **'Esquerda'**
  String get turnLeft;

  /// No description provided for @turnRight.
  ///
  /// In pt, this message translates to:
  /// **'Direita'**
  String get turnRight;

  /// No description provided for @turning.
  ///
  /// In pt, this message translates to:
  /// **'Girando…'**
  String get turning;

  /// No description provided for @turnName.
  ///
  /// In pt, this message translates to:
  /// **'{text} (girado)'**
  String turnName(String text);

  /// No description provided for @soundTool.
  ///
  /// In pt, this message translates to:
  /// **'Tirar o áudio'**
  String get soundTool;

  /// No description provided for @soundPart.
  ///
  /// In pt, this message translates to:
  /// **'Trecho'**
  String get soundPart;

  /// No description provided for @soundWhole.
  ///
  /// In pt, this message translates to:
  /// **'Áudio inteiro · {text}'**
  String soundWhole(String text);

  /// No description provided for @soundLength.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 segundo} other{{n} segundos}}'**
  String soundLength(int n);

  /// No description provided for @soundStartAt.
  ///
  /// In pt, this message translates to:
  /// **'Começa em'**
  String get soundStartAt;

  /// No description provided for @soundEndAt.
  ///
  /// In pt, this message translates to:
  /// **'Termina em'**
  String get soundEndAt;

  /// No description provided for @soundRingtone.
  ///
  /// In pt, this message translates to:
  /// **'Usar como toque'**
  String get soundRingtone;

  /// No description provided for @soundSave.
  ///
  /// In pt, this message translates to:
  /// **'Salvar áudio'**
  String get soundSave;

  /// No description provided for @soundSaving.
  ///
  /// In pt, this message translates to:
  /// **'Salvando o áudio…'**
  String get soundSaving;

  /// No description provided for @ringtoneTool.
  ///
  /// In pt, this message translates to:
  /// **'Cortar para toque'**
  String get ringtoneTool;

  /// No description provided for @ringtoneListen.
  ///
  /// In pt, this message translates to:
  /// **'Ouvir'**
  String get ringtoneListen;

  /// No description provided for @ringtoneSet.
  ///
  /// In pt, this message translates to:
  /// **'Definir'**
  String get ringtoneSet;

  /// No description provided for @ringtoneFadeIn.
  ///
  /// In pt, this message translates to:
  /// **'Começar devagar'**
  String get ringtoneFadeIn;

  /// No description provided for @ringtoneFadeOut.
  ///
  /// In pt, this message translates to:
  /// **'Terminar devagar'**
  String get ringtoneFadeOut;

  /// No description provided for @ringtoneUse.
  ///
  /// In pt, this message translates to:
  /// **'Usar em'**
  String get ringtoneUse;

  /// No description provided for @ringtoneCall.
  ///
  /// In pt, this message translates to:
  /// **'Chamada'**
  String get ringtoneCall;

  /// No description provided for @ringtoneAlarm.
  ///
  /// In pt, this message translates to:
  /// **'Alarme'**
  String get ringtoneAlarm;

  /// No description provided for @ringtoneNotice.
  ///
  /// In pt, this message translates to:
  /// **'Notificação'**
  String get ringtoneNotice;

  /// No description provided for @ringtoneMaking.
  ///
  /// In pt, this message translates to:
  /// **'Cortando…'**
  String get ringtoneMaking;

  /// No description provided for @songTool.
  ///
  /// In pt, this message translates to:
  /// **'Editar música'**
  String get songTool;

  /// No description provided for @songArtist.
  ///
  /// In pt, this message translates to:
  /// **'Artista'**
  String get songArtist;

  /// No description provided for @songAlbum.
  ///
  /// In pt, this message translates to:
  /// **'Álbum'**
  String get songAlbum;

  /// No description provided for @songTrack.
  ///
  /// In pt, this message translates to:
  /// **'Faixa'**
  String get songTrack;

  /// No description provided for @songChangeCover.
  ///
  /// In pt, this message translates to:
  /// **'Trocar a capa'**
  String get songChangeCover;

  /// No description provided for @songPickCover.
  ///
  /// In pt, this message translates to:
  /// **'Escolha a capa'**
  String get songPickCover;

  /// No description provided for @songBadCover.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir esta foto.'**
  String get songBadCover;

  /// No description provided for @songAll.
  ///
  /// In pt, this message translates to:
  /// **'Aplicar artista, álbum e capa às {n} músicas da pasta'**
  String songAll(int n);

  /// No description provided for @songAllTitle.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{Mudar mais 1 música?} other{Mudar mais {n} músicas?}}'**
  String songAllTitle(int n);

  /// No description provided for @songAllBody.
  ///
  /// In pt, this message translates to:
  /// **'O artista, o álbum e a capa delas são trocados pelos desta música. Não dá para desfazer.'**
  String get songAllBody;

  /// No description provided for @songAllOk.
  ///
  /// In pt, this message translates to:
  /// **'Mudar'**
  String get songAllOk;

  /// No description provided for @songSaving.
  ///
  /// In pt, this message translates to:
  /// **'Salvando…'**
  String get songSaving;

  /// No description provided for @songSaved.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{Música atualizada.} other{{n} músicas atualizadas.}}'**
  String songSaved(int n);

  /// No description provided for @songSavedSome.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 música atualizada} other{{n} músicas atualizadas}}; {m} não puderam ser mudadas.'**
  String songSavedSome(int n, int m);

  /// No description provided for @songUnsupported.
  ///
  /// In pt, this message translates to:
  /// **'Não dá para editar os dados deste arquivo.'**
  String get songUnsupported;

  /// No description provided for @homeCategoryDocs.
  ///
  /// In pt, this message translates to:
  /// **'Documentos'**
  String get homeCategoryDocs;

  /// No description provided for @videoSoundLost.
  ///
  /// In pt, this message translates to:
  /// **'Este aparelho não consegue ler o som deste vídeo. A cópia sairia sem som.'**
  String get videoSoundLost;

  /// No description provided for @photoFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu certo com esta foto. {text}'**
  String photoFailed(String text);

  /// No description provided for @photoSavedTo.
  ///
  /// In pt, this message translates to:
  /// **'Foto salva em {text}'**
  String photoSavedTo(String text);

  /// No description provided for @photoSee.
  ///
  /// In pt, this message translates to:
  /// **'Ver'**
  String get photoSee;

  /// No description provided for @nPhotos.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 foto} other{{n} fotos}}'**
  String nPhotos(int n);

  /// No description provided for @print.
  ///
  /// In pt, this message translates to:
  /// **'Imprimir'**
  String get print;

  /// No description provided for @connect.
  ///
  /// In pt, this message translates to:
  /// **'Conectar'**
  String get connect;

  /// No description provided for @colorCream.
  ///
  /// In pt, this message translates to:
  /// **'Creme'**
  String get colorCream;

  /// No description provided for @colorBlue.
  ///
  /// In pt, this message translates to:
  /// **'Azul'**
  String get colorBlue;

  /// No description provided for @colorPink.
  ///
  /// In pt, this message translates to:
  /// **'Rosa'**
  String get colorPink;

  /// No description provided for @colorIce.
  ///
  /// In pt, this message translates to:
  /// **'Gelo'**
  String get colorIce;

  /// No description provided for @colorGrey.
  ///
  /// In pt, this message translates to:
  /// **'Cinza'**
  String get colorGrey;

  /// No description provided for @collageTitle.
  ///
  /// In pt, this message translates to:
  /// **'Montagem'**
  String get collageTitle;

  /// No description provided for @collageTool.
  ///
  /// In pt, this message translates to:
  /// **'Montagem de fotos'**
  String get collageTool;

  /// No description provided for @collagePick.
  ///
  /// In pt, this message translates to:
  /// **'Escolha de 2 a 9 fotos'**
  String get collagePick;

  /// No description provided for @collageTooFew.
  ///
  /// In pt, this message translates to:
  /// **'Escolha pelo menos 2 fotos.'**
  String get collageTooFew;

  /// No description provided for @collageTooMany.
  ///
  /// In pt, this message translates to:
  /// **'A montagem leva até {n} fotos.'**
  String collageTooMany(int n);

  /// No description provided for @collageReset.
  ///
  /// In pt, this message translates to:
  /// **'Voltar ao começo'**
  String get collageReset;

  /// No description provided for @collageHint.
  ///
  /// In pt, this message translates to:
  /// **'Arraste uma foto para trocar de lugar. Toque nela para ajustar.'**
  String get collageHint;

  /// No description provided for @collageAdjustHint.
  ///
  /// In pt, this message translates to:
  /// **'Arraste para mover e use dois dedos para ampliar.'**
  String get collageAdjustHint;

  /// No description provided for @collageAdd.
  ///
  /// In pt, this message translates to:
  /// **'Adicionar'**
  String get collageAdd;

  /// No description provided for @collageChange.
  ///
  /// In pt, this message translates to:
  /// **'Trocar foto'**
  String get collageChange;

  /// No description provided for @collagePhotoOf.
  ///
  /// In pt, this message translates to:
  /// **'Foto {a} de {n}'**
  String collagePhotoOf(int a, int n);

  /// No description provided for @collageModel.
  ///
  /// In pt, this message translates to:
  /// **'Modelo'**
  String get collageModel;

  /// No description provided for @collageModelN.
  ///
  /// In pt, this message translates to:
  /// **'Modelo {n}'**
  String collageModelN(int n);

  /// No description provided for @collageFormat.
  ///
  /// In pt, this message translates to:
  /// **'Formato'**
  String get collageFormat;

  /// No description provided for @collageSquare.
  ///
  /// In pt, this message translates to:
  /// **'Quadrado'**
  String get collageSquare;

  /// No description provided for @collageStatus.
  ///
  /// In pt, this message translates to:
  /// **'Status'**
  String get collageStatus;

  /// No description provided for @collageFree.
  ///
  /// In pt, this message translates to:
  /// **'Livre'**
  String get collageFree;

  /// No description provided for @collageProportion.
  ///
  /// In pt, this message translates to:
  /// **'Proporção'**
  String get collageProportion;

  /// No description provided for @collageBorders.
  ///
  /// In pt, this message translates to:
  /// **'Bordas'**
  String get collageBorders;

  /// No description provided for @collageGap.
  ///
  /// In pt, this message translates to:
  /// **'Largura'**
  String get collageGap;

  /// No description provided for @collageRound.
  ///
  /// In pt, this message translates to:
  /// **'Cantos'**
  String get collageRound;

  /// No description provided for @collageName.
  ///
  /// In pt, this message translates to:
  /// **'Montagem {text}'**
  String collageName(String text);

  /// No description provided for @heicTool.
  ///
  /// In pt, this message translates to:
  /// **'HEIC para JPG'**
  String get heicTool;

  /// No description provided for @heicTitle.
  ///
  /// In pt, this message translates to:
  /// **'Converter para JPG'**
  String get heicTitle;

  /// No description provided for @heicCount.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 foto HEIC selecionada} other{{n} fotos HEIC selecionadas}}'**
  String heicCount(int n);

  /// No description provided for @heicBest.
  ///
  /// In pt, this message translates to:
  /// **'Máxima'**
  String get heicBest;

  /// No description provided for @heicSmall.
  ///
  /// In pt, this message translates to:
  /// **'Menor arquivo'**
  String get heicSmall;

  /// No description provided for @heicTrash.
  ///
  /// In pt, this message translates to:
  /// **'Mandar os HEIC para a lixeira depois'**
  String get heicTrash;

  /// No description provided for @heicWorking.
  ///
  /// In pt, this message translates to:
  /// **'Convertendo…'**
  String get heicWorking;

  /// No description provided for @heicConvert.
  ///
  /// In pt, this message translates to:
  /// **'Converter {n}'**
  String heicConvert(int n);

  /// No description provided for @heicDone.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 foto salva em {text}.} other{{n} fotos salvas em {text}.}}'**
  String heicDone(int n, String text);

  /// No description provided for @heicTrashed.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 HEIC na lixeira.} other{{n} HEIC na lixeira.}}'**
  String heicTrashed(int n);

  /// No description provided for @heicFailed.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 não abriu.} other{{n} não abriram.}}'**
  String heicFailed(int n);

  /// No description provided for @idTitle.
  ///
  /// In pt, this message translates to:
  /// **'Foto 3×4'**
  String get idTitle;

  /// No description provided for @idBack.
  ///
  /// In pt, this message translates to:
  /// **'Fundo'**
  String get idBack;

  /// No description provided for @idBackOriginal.
  ///
  /// In pt, this message translates to:
  /// **'Original'**
  String get idBackOriginal;

  /// No description provided for @idSize.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho'**
  String get idSize;

  /// No description provided for @idInches.
  ///
  /// In pt, this message translates to:
  /// **'2×2 pol.'**
  String get idInches;

  /// No description provided for @idSheet.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{Folha 10×15 com 1 foto} other{Folha 10×15 com {n} fotos}}'**
  String idSheet(int n);

  /// No description provided for @idSaveSheet.
  ///
  /// In pt, this message translates to:
  /// **'Salvar folha'**
  String get idSaveSheet;

  /// No description provided for @idSaveOne.
  ///
  /// In pt, this message translates to:
  /// **'Salvar só a foto'**
  String get idSaveOne;

  /// No description provided for @idHint.
  ///
  /// In pt, this message translates to:
  /// **'Arraste para enquadrar e use dois dedos para ampliar.'**
  String get idHint;

  /// No description provided for @idNoFace.
  ///
  /// In pt, this message translates to:
  /// **'Não achei um rosto. Enquadre com os dedos: a cabeça dentro da linha.'**
  String get idNoFace;

  /// No description provided for @idFrame.
  ///
  /// In pt, this message translates to:
  /// **'Enquadramento da foto'**
  String get idFrame;

  /// No description provided for @idSheetName.
  ///
  /// In pt, this message translates to:
  /// **'{text} (folha {b})'**
  String idSheetName(String text, String b);

  /// No description provided for @idPhotoName.
  ///
  /// In pt, this message translates to:
  /// **'{text} ({b})'**
  String idPhotoName(String text, String b);

  /// No description provided for @facesTitle.
  ///
  /// In pt, this message translates to:
  /// **'Esconder rostos'**
  String get facesTitle;

  /// No description provided for @facesLooking.
  ///
  /// In pt, this message translates to:
  /// **'Procurando rostos…'**
  String get facesLooking;

  /// No description provided for @facesFound.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 rosto achado} other{{n} rostos achados}}'**
  String facesFound(int n);

  /// No description provided for @facesHidden.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =0{nenhum escondido} =1{1 escondido} other{{n} escondidos}}'**
  String facesHidden(int n);

  /// No description provided for @facesNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum rosto achado. Cubra com o dedo o que quiser esconder.'**
  String get facesNone;

  /// No description provided for @facesSquares.
  ///
  /// In pt, this message translates to:
  /// **'Quadradinhos'**
  String get facesSquares;

  /// No description provided for @facesBlur.
  ///
  /// In pt, this message translates to:
  /// **'Desfoque'**
  String get facesBlur;

  /// No description provided for @facesEmoji.
  ///
  /// In pt, this message translates to:
  /// **'Emoji'**
  String get facesEmoji;

  /// No description provided for @facesMark.
  ///
  /// In pt, this message translates to:
  /// **'Cobrir outra parte com o dedo'**
  String get facesMark;

  /// No description provided for @facesMarkDone.
  ///
  /// In pt, this message translates to:
  /// **'Pronto'**
  String get facesMarkDone;

  /// No description provided for @facesMarkHint.
  ///
  /// In pt, this message translates to:
  /// **'Arraste sobre o que quer cobrir.'**
  String get facesMarkHint;

  /// No description provided for @facesCheck.
  ///
  /// In pt, this message translates to:
  /// **'Confira antes de enviar: algum rosto pode passar.'**
  String get facesCheck;

  /// No description provided for @facesFace.
  ///
  /// In pt, this message translates to:
  /// **'Rosto {n}'**
  String facesFace(int n);

  /// No description provided for @facesArea.
  ///
  /// In pt, this message translates to:
  /// **'Parte coberta'**
  String get facesArea;

  /// No description provided for @facesName.
  ///
  /// In pt, this message translates to:
  /// **'{text} (rostos escondidos)'**
  String facesName(String text);

  /// No description provided for @qrTool.
  ///
  /// In pt, this message translates to:
  /// **'Ler QR Code de foto'**
  String get qrTool;

  /// No description provided for @qrMenu.
  ///
  /// In pt, this message translates to:
  /// **'Ler QR Code'**
  String get qrMenu;

  /// No description provided for @qrLooking.
  ///
  /// In pt, this message translates to:
  /// **'Procurando o código…'**
  String get qrLooking;

  /// No description provided for @qrNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum QR Code achado nesta foto. Se ele estiver pequeno ou torto, corte a foto em volta dele e tente de novo.'**
  String get qrNone;

  /// No description provided for @qrCannotOpen.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir esta foto.'**
  String get qrCannotOpen;

  /// No description provided for @qrMany.
  ///
  /// In pt, this message translates to:
  /// **'{n} códigos nesta foto. Toque em outro para vê-lo.'**
  String qrMany(int n);

  /// No description provided for @qrCopied.
  ///
  /// In pt, this message translates to:
  /// **'Copiado'**
  String get qrCopied;

  /// No description provided for @qrCopyAll.
  ///
  /// In pt, this message translates to:
  /// **'Copiar o texto do código'**
  String get qrCopyAll;

  /// No description provided for @qrText.
  ///
  /// In pt, this message translates to:
  /// **'Texto'**
  String get qrText;

  /// No description provided for @qrOpen.
  ///
  /// In pt, this message translates to:
  /// **'Abrir'**
  String get qrOpen;

  /// No description provided for @qrWifi.
  ///
  /// In pt, this message translates to:
  /// **'Rede Wi-Fi'**
  String get qrWifi;

  /// No description provided for @qrWifiOpen.
  ///
  /// In pt, this message translates to:
  /// **'sem senha'**
  String get qrWifiOpen;

  /// No description provided for @qrWifiSecret.
  ///
  /// In pt, this message translates to:
  /// **'senha oculta'**
  String get qrWifiSecret;

  /// No description provided for @qrCopyName.
  ///
  /// In pt, this message translates to:
  /// **'Copiar nome'**
  String get qrCopyName;

  /// No description provided for @qrCopyPassword.
  ///
  /// In pt, this message translates to:
  /// **'Copiar senha'**
  String get qrCopyPassword;

  /// No description provided for @qrPasswordCopied.
  ///
  /// In pt, this message translates to:
  /// **'Senha copiada'**
  String get qrPasswordCopied;

  /// No description provided for @qrWifiPaste.
  ///
  /// In pt, this message translates to:
  /// **'Escolha a rede na lista e cole a senha, que já foi copiada.'**
  String get qrWifiPaste;

  /// No description provided for @qrPix.
  ///
  /// In pt, this message translates to:
  /// **'Pix para {text}'**
  String qrPix(String text);

  /// No description provided for @qrPixAnyAmount.
  ///
  /// In pt, this message translates to:
  /// **'valor a escolher'**
  String get qrPixAnyAmount;

  /// No description provided for @qrPixCopy.
  ///
  /// In pt, this message translates to:
  /// **'Copiar código Pix'**
  String get qrPixCopy;

  /// No description provided for @qrPixCopied.
  ///
  /// In pt, this message translates to:
  /// **'Código copiado. Cole em Pix Copia e Cola no app do banco.'**
  String get qrPixCopied;

  /// No description provided for @qrPixNote.
  ///
  /// In pt, this message translates to:
  /// **'Confira o nome e o valor no app do banco antes de pagar.'**
  String get qrPixNote;

  /// No description provided for @qrPixBad.
  ///
  /// In pt, this message translates to:
  /// **'Este código parece alterado ou incompleto. Peça outro a quem enviou.'**
  String get qrPixBad;

  /// No description provided for @qrContact.
  ///
  /// In pt, this message translates to:
  /// **'Contato'**
  String get qrContact;

  /// No description provided for @qrCopyPhone.
  ///
  /// In pt, this message translates to:
  /// **'Copiar número'**
  String get qrCopyPhone;

  /// No description provided for @qrSaveContact.
  ///
  /// In pt, this message translates to:
  /// **'Salvar contato'**
  String get qrSaveContact;

  /// No description provided for @qrLinkWarning.
  ///
  /// In pt, this message translates to:
  /// **'Confira o endereço antes de abrir: ele não usa conexão segura ou tem letras que imitam outras.'**
  String get qrLinkWarning;

  /// No description provided for @memoryTitle.
  ///
  /// In pt, this message translates to:
  /// **'Neste dia'**
  String get memoryTitle;

  /// No description provided for @memoryYearsAgo.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{Há 1 ano} other{Há {n} anos}}'**
  String memoryYearsAgo(int n);

  /// No description provided for @memoryShare.
  ///
  /// In pt, this message translates to:
  /// **'Compartilhar lembrança'**
  String get memoryShare;

  /// No description provided for @memoryAsCollage.
  ///
  /// In pt, this message translates to:
  /// **'Fazer uma montagem'**
  String get memoryAsCollage;

  /// No description provided for @memoryCollageSome.
  ///
  /// In pt, this message translates to:
  /// **'Com {n} das fotos'**
  String memoryCollageSome(int n);

  /// No description provided for @memoryAsPhotos.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{Enviar a foto} other{Enviar as {n} fotos}}'**
  String memoryAsPhotos(int n);

  /// No description provided for @memoryNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma foto deste dia'**
  String get memoryNone;

  /// No description provided for @memoryNoneHint.
  ///
  /// In pt, this message translates to:
  /// **'Quando houver fotos desta data em outros anos, elas aparecem aqui.'**
  String get memoryNoneHint;

  /// No description provided for @memoryNotice.
  ///
  /// In pt, this message translates to:
  /// **'Avisar de manhã'**
  String get memoryNotice;

  /// No description provided for @memoryNoticeOn.
  ///
  /// In pt, this message translates to:
  /// **'Você recebe um aviso por volta das 9h nos dias com lembranças.'**
  String get memoryNoticeOn;

  /// No description provided for @memoryNoticeOff.
  ///
  /// In pt, this message translates to:
  /// **'Aviso desligado'**
  String get memoryNoticeOff;

  /// No description provided for @memoryNeedsNotice.
  ///
  /// In pt, this message translates to:
  /// **'Permita as notificações do Nexa nas configurações do Android.'**
  String get memoryNeedsNotice;

  /// No description provided for @memoryWidget.
  ///
  /// In pt, this message translates to:
  /// **'Colocar na tela inicial'**
  String get memoryWidget;

  /// No description provided for @photoWidgetAdd.
  ///
  /// In pt, this message translates to:
  /// **'Widget de fotos'**
  String get photoWidgetAdd;

  /// No description provided for @photoWidgetHint.
  ///
  /// In pt, this message translates to:
  /// **'Neste dia, favoritas ou um álbum, trocando sozinho'**
  String get photoWidgetHint;

  /// No description provided for @mapTitle.
  ///
  /// In pt, this message translates to:
  /// **'Mapa das fotos'**
  String get mapTitle;

  /// No description provided for @mapAskTitle.
  ///
  /// In pt, this message translates to:
  /// **'Usar o mapa da internet?'**
  String get mapAskTitle;

  /// No description provided for @mapAskBody.
  ///
  /// In pt, this message translates to:
  /// **'O desenho do mapa vem do OpenStreetMap. Ele recebe o endereço de internet do aparelho e a região que você está olhando. As fotos não são enviadas.'**
  String get mapAskBody;

  /// No description provided for @mapAskOk.
  ///
  /// In pt, this message translates to:
  /// **'Abrir mapa'**
  String get mapAskOk;

  /// No description provided for @mapReading.
  ///
  /// In pt, this message translates to:
  /// **'Lendo onde as fotos foram tiradas…'**
  String get mapReading;

  /// No description provided for @mapNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma foto com lugar'**
  String get mapNone;

  /// No description provided for @mapNoneHint.
  ///
  /// In pt, this message translates to:
  /// **'A câmera só grava o lugar quando a localização está ligada nela.'**
  String get mapNoneHint;

  /// No description provided for @mapNoName.
  ///
  /// In pt, this message translates to:
  /// **'Lugar sem nome'**
  String get mapNoName;

  /// No description provided for @mapSeeAll.
  ///
  /// In pt, this message translates to:
  /// **'Ver todas'**
  String get mapSeeAll;

  /// No description provided for @mapCredit.
  ///
  /// In pt, this message translates to:
  /// **'© OpenStreetMap · GeoNames'**
  String get mapCredit;

  /// No description provided for @mapOffline.
  ///
  /// In pt, this message translates to:
  /// **'Sem internet: o mapa pode ficar incompleto'**
  String get mapOffline;

  /// No description provided for @badTitle.
  ///
  /// In pt, this message translates to:
  /// **'Fotos ruins'**
  String get badTitle;

  /// No description provided for @badTool.
  ///
  /// In pt, this message translates to:
  /// **'Fotos tremidas'**
  String get badTool;

  /// No description provided for @badLooking.
  ///
  /// In pt, this message translates to:
  /// **'Procurando fotos tremidas e escuras…'**
  String get badLooking;

  /// No description provided for @badProgress.
  ///
  /// In pt, this message translates to:
  /// **'{a} de {b}'**
  String badProgress(String a, String b);

  /// No description provided for @badNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma foto ruim'**
  String get badNone;

  /// No description provided for @badNoneHint.
  ///
  /// In pt, this message translates to:
  /// **'As fotos da câmera parecem boas.'**
  String get badNoneHint;

  /// No description provided for @badShaky.
  ///
  /// In pt, this message translates to:
  /// **'Tremidas'**
  String get badShaky;

  /// No description provided for @badDark.
  ///
  /// In pt, this message translates to:
  /// **'Escuras'**
  String get badDark;

  /// No description provided for @badFinger.
  ///
  /// In pt, this message translates to:
  /// **'Dedo na lente'**
  String get badFinger;

  /// No description provided for @badHint.
  ///
  /// In pt, this message translates to:
  /// **'Toque para marcar. O que apagar vai para a lixeira.'**
  String get badHint;

  /// No description provided for @badDelete.
  ///
  /// In pt, this message translates to:
  /// **'Apagar {n} · {text}'**
  String badDelete(int n, String text);

  /// No description provided for @uiOpenRefused.
  ///
  /// In pt, this message translates to:
  /// **'O outro app não deixou o Nexa ler este arquivo. Baixe-o e abra por aqui.'**
  String get uiOpenRefused;

  /// No description provided for @subFont.
  ///
  /// In pt, this message translates to:
  /// **'Letra'**
  String get subFont;

  /// No description provided for @subFontApp.
  ///
  /// In pt, this message translates to:
  /// **'Padrão'**
  String get subFontApp;

  /// No description provided for @subFontSerif.
  ///
  /// In pt, this message translates to:
  /// **'Com serifa'**
  String get subFontSerif;

  /// No description provided for @subFontMono.
  ///
  /// In pt, this message translates to:
  /// **'Máquina'**
  String get subFontMono;

  /// No description provided for @subFontNarrow.
  ///
  /// In pt, this message translates to:
  /// **'Estreita'**
  String get subFontNarrow;

  /// No description provided for @subFontHand.
  ///
  /// In pt, this message translates to:
  /// **'À mão'**
  String get subFontHand;

  /// No description provided for @subBold.
  ///
  /// In pt, this message translates to:
  /// **'Negrito'**
  String get subBold;

  /// No description provided for @subColor.
  ///
  /// In pt, this message translates to:
  /// **'Cor'**
  String get subColor;

  /// No description provided for @subEdge.
  ///
  /// In pt, this message translates to:
  /// **'Borda'**
  String get subEdge;

  /// No description provided for @subEdgeNone.
  ///
  /// In pt, this message translates to:
  /// **'Sem'**
  String get subEdgeNone;

  /// No description provided for @subEdgeShadow.
  ///
  /// In pt, this message translates to:
  /// **'Sombra'**
  String get subEdgeShadow;

  /// No description provided for @subEdgeThin.
  ///
  /// In pt, this message translates to:
  /// **'Fina'**
  String get subEdgeThin;

  /// No description provided for @subEdgeMedium.
  ///
  /// In pt, this message translates to:
  /// **'Média'**
  String get subEdgeMedium;

  /// No description provided for @subEdgeThick.
  ///
  /// In pt, this message translates to:
  /// **'Grossa'**
  String get subEdgeThick;

  /// No description provided for @subEdgeColor.
  ///
  /// In pt, this message translates to:
  /// **'Cor da borda'**
  String get subEdgeColor;

  /// No description provided for @subBack.
  ///
  /// In pt, this message translates to:
  /// **'Fundo'**
  String get subBack;

  /// No description provided for @subBackNone.
  ///
  /// In pt, this message translates to:
  /// **'Sem'**
  String get subBackNone;

  /// No description provided for @subBackLight.
  ///
  /// In pt, this message translates to:
  /// **'Leve'**
  String get subBackLight;

  /// No description provided for @subBackDark.
  ///
  /// In pt, this message translates to:
  /// **'Escuro'**
  String get subBackDark;

  /// No description provided for @subBackFull.
  ///
  /// In pt, this message translates to:
  /// **'Preto'**
  String get subBackFull;

  /// No description provided for @subHeight.
  ///
  /// In pt, this message translates to:
  /// **'Altura na tela'**
  String get subHeight;

  /// No description provided for @netCastWithSubtitle.
  ///
  /// In pt, this message translates to:
  /// **'Com a legenda {name}'**
  String netCastWithSubtitle(String name);

  /// No description provided for @netCastSubtitleHint.
  ///
  /// In pt, this message translates to:
  /// **'Se a TV não mostrar, ligue a legenda no controle dela. Alguns modelos não aceitam legenda enviada pelo celular.'**
  String get netCastSubtitleHint;

  /// No description provided for @netCastNotice.
  ///
  /// In pt, this message translates to:
  /// **'Transmitindo para {name}'**
  String netCastNotice(String name);

  /// No description provided for @netCastSilent.
  ///
  /// In pt, this message translates to:
  /// **'A TV não está respondendo. Tentando de novo…'**
  String get netCastSilent;

  /// No description provided for @netCastTimeout.
  ///
  /// In pt, this message translates to:
  /// **'A TV demorou demais para responder. Veja se ela está ligada e na mesma rede Wi-Fi.'**
  String get netCastTimeout;

  /// No description provided for @netCastReconnecting.
  ///
  /// In pt, this message translates to:
  /// **'A conexão com a TV caiu. Reconectando…'**
  String get netCastReconnecting;

  /// No description provided for @netCastReconnectFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível voltar à TV. Veja se ela continua ligada e na mesma rede.'**
  String get netCastReconnectFailed;

  /// No description provided for @orgTitle.
  ///
  /// In pt, this message translates to:
  /// **'Organizar Downloads'**
  String get orgTitle;

  /// No description provided for @orgDocuments.
  ///
  /// In pt, this message translates to:
  /// **'Documentos'**
  String get orgDocuments;

  /// No description provided for @orgImages.
  ///
  /// In pt, this message translates to:
  /// **'Imagens'**
  String get orgImages;

  /// No description provided for @orgInstallers.
  ///
  /// In pt, this message translates to:
  /// **'Instaladores'**
  String get orgInstallers;

  /// No description provided for @orgVideos.
  ///
  /// In pt, this message translates to:
  /// **'Vídeos'**
  String get orgVideos;

  /// No description provided for @orgMusic.
  ///
  /// In pt, this message translates to:
  /// **'Músicas'**
  String get orgMusic;

  /// No description provided for @orgArchives.
  ///
  /// In pt, this message translates to:
  /// **'Compactados'**
  String get orgArchives;

  /// No description provided for @orgOthers.
  ///
  /// In pt, this message translates to:
  /// **'Outros'**
  String get orgOthers;

  /// No description provided for @orgLoose.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 arquivo solto} other{{n} arquivos soltos}}'**
  String orgLoose(int n);

  /// No description provided for @orgByType.
  ///
  /// In pt, this message translates to:
  /// **'Por tipo'**
  String get orgByType;

  /// No description provided for @orgByMonth.
  ///
  /// In pt, this message translates to:
  /// **'Por mês'**
  String get orgByMonth;

  /// No description provided for @orgByBoth.
  ///
  /// In pt, this message translates to:
  /// **'Os dois'**
  String get orgByBoth;

  /// No description provided for @orgStay.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 fica onde está} other{{n} ficam onde estão}}'**
  String orgStay(int n);

  /// No description provided for @orgHint.
  ///
  /// In pt, this message translates to:
  /// **'Cada grupo vai para uma pasta dentro de Downloads.'**
  String get orgHint;

  /// No description provided for @orgHintBoth.
  ///
  /// In pt, this message translates to:
  /// **'Cada grupo vai para uma pasta dentro de Downloads, separada por mês.'**
  String get orgHintBoth;

  /// No description provided for @orgTapHint.
  ///
  /// In pt, this message translates to:
  /// **'Toque em um grupo para ver os arquivos.'**
  String get orgTapHint;

  /// No description provided for @orgPick.
  ///
  /// In pt, this message translates to:
  /// **'Escolha o que organizar'**
  String get orgPick;

  /// No description provided for @orgRun.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{Organizar 1 arquivo} other{Organizar {n} arquivos}}'**
  String orgRun(int n);

  /// No description provided for @orgDone.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 arquivo organizado.} other{{n} arquivos organizados.}}'**
  String orgDone(int n);

  /// No description provided for @orgFailed.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 não pôde ser movido.} other{{n} não puderam ser movidos.}}'**
  String orgFailed(int n);

  /// No description provided for @orgUndone.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 arquivo voltou para o lugar.} other{{n} arquivos voltaram para o lugar.}}'**
  String orgUndone(int n);

  /// No description provided for @orgGone.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 já não estava lá.} other{{n} já não estavam lá.}}'**
  String orgGone(int n);

  /// No description provided for @orgUndoLast.
  ///
  /// In pt, this message translates to:
  /// **'Desfazer a última organização'**
  String get orgUndoLast;

  /// No description provided for @orgNothing.
  ///
  /// In pt, this message translates to:
  /// **'Nada para organizar'**
  String get orgNothing;

  /// No description provided for @orgNothingHint.
  ///
  /// In pt, this message translates to:
  /// **'Não há arquivos soltos na pasta de downloads.'**
  String get orgNothingHint;

  /// No description provided for @orgCannotRead.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível ler a pasta de downloads'**
  String get orgCannotRead;

  /// No description provided for @printsTitle.
  ///
  /// In pt, this message translates to:
  /// **'Prints antigos'**
  String get printsTitle;

  /// No description provided for @prints30.
  ///
  /// In pt, this message translates to:
  /// **'Mais de 30 dias'**
  String get prints30;

  /// No description provided for @prints6m.
  ///
  /// In pt, this message translates to:
  /// **'6 meses'**
  String get prints6m;

  /// No description provided for @prints1y.
  ///
  /// In pt, this message translates to:
  /// **'1 ano'**
  String get prints1y;

  /// No description provided for @printsCount.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 print} other{{n} prints}}'**
  String printsCount(int n);

  /// No description provided for @printsNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum print antigo'**
  String get printsNone;

  /// No description provided for @printsNoneHint.
  ///
  /// In pt, this message translates to:
  /// **'Os prints com favorito ou etiqueta não aparecem aqui.'**
  String get printsNoneHint;

  /// No description provided for @appsAll.
  ///
  /// In pt, this message translates to:
  /// **'Todos'**
  String get appsAll;

  /// No description provided for @appsUnused.
  ///
  /// In pt, this message translates to:
  /// **'Sem uso'**
  String get appsUnused;

  /// No description provided for @appsLargest.
  ///
  /// In pt, this message translates to:
  /// **'Maiores'**
  String get appsLargest;

  /// No description provided for @appsUnusedCount.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 app parado há mais de 3 meses} other{{n} apps parados há mais de 3 meses}}'**
  String appsUnusedCount(int n);

  /// No description provided for @appsUnusedNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum app esquecido'**
  String get appsUnusedNone;

  /// No description provided for @appsUnusedNoneHint.
  ///
  /// In pt, this message translates to:
  /// **'Você abriu todos os seus apps nos últimos 3 meses.'**
  String get appsUnusedNoneHint;

  /// No description provided for @appsOpenedMonths.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{Aberto há 1 mês} other{Aberto há {n} meses}}'**
  String appsOpenedMonths(int n);

  /// No description provided for @appsOpenedYear.
  ///
  /// In pt, this message translates to:
  /// **'Aberto há mais de 1 ano'**
  String get appsOpenedYear;

  /// No description provided for @appsNeverOpened.
  ///
  /// In pt, this message translates to:
  /// **'Nunca aberto'**
  String get appsNeverOpened;

  /// No description provided for @appsNoRecord.
  ///
  /// In pt, this message translates to:
  /// **'Sem registro de uso'**
  String get appsNoRecord;

  /// No description provided for @appsUsageTitle.
  ///
  /// In pt, this message translates to:
  /// **'Permita ver o uso dos apps'**
  String get appsUsageTitle;

  /// No description provided for @appsUsageBody.
  ///
  /// In pt, this message translates to:
  /// **'Para saber quais apps você não abre há meses, o Android pede a permissão \"Acesso ao uso\". O Nexa só olha a data em que cada app foi aberto, e nada sai do aparelho.'**
  String get appsUsageBody;

  /// No description provided for @appsUsageGrant.
  ///
  /// In pt, this message translates to:
  /// **'Abrir a permissão'**
  String get appsUsageGrant;

  /// No description provided for @appsSaveApk.
  ///
  /// In pt, this message translates to:
  /// **'Salvar APK'**
  String get appsSaveApk;

  /// No description provided for @appsUninstallN.
  ///
  /// In pt, this message translates to:
  /// **'Desinstalar {n}'**
  String appsUninstallN(int n);

  /// No description provided for @spaceNotice.
  ///
  /// In pt, this message translates to:
  /// **'Avisar quando o espaço acabar'**
  String get spaceNotice;

  /// No description provided for @spaceNoticeHint.
  ///
  /// In pt, this message translates to:
  /// **'Uma notificação ao chegar em 90%, no máximo uma por semana'**
  String get spaceNoticeHint;

  /// No description provided for @vaultTries.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 tentativa com a senha errada} other{{n} tentativas com a senha errada}}'**
  String vaultTries(int n);

  /// No description provided for @vaultTriesAt.
  ///
  /// In pt, this message translates to:
  /// **'{day}, às {time}.'**
  String vaultTriesAt(String day, String time);

  /// No description provided for @vaultTriesBetween.
  ///
  /// In pt, this message translates to:
  /// **'{day}, entre {from} e {to}.'**
  String vaultTriesBetween(String day, String from, String to);

  /// No description provided for @vaultTriesDays.
  ///
  /// In pt, this message translates to:
  /// **'De {from} a {to}.'**
  String vaultTriesDays(String from, String to);

  /// No description provided for @vaultTriesAll.
  ///
  /// In pt, this message translates to:
  /// **'Ver todas'**
  String get vaultTriesAll;

  /// No description provided for @vaultTriesOk.
  ///
  /// In pt, this message translates to:
  /// **'Entendi'**
  String get vaultTriesOk;

  /// No description provided for @vaultTriesTitle.
  ///
  /// In pt, this message translates to:
  /// **'Senha errada no cofre'**
  String get vaultTriesTitle;

  /// No description provided for @vaultTriesNote.
  ///
  /// In pt, this message translates to:
  /// **'O Nexa sabe quando erraram, mas não quem foi.'**
  String get vaultTriesNote;

  /// No description provided for @dayToday.
  ///
  /// In pt, this message translates to:
  /// **'Hoje'**
  String get dayToday;

  /// No description provided for @dayYesterday.
  ///
  /// In pt, this message translates to:
  /// **'Ontem'**
  String get dayYesterday;

  /// No description provided for @appsUnusedTool.
  ///
  /// In pt, this message translates to:
  /// **'Apps sem uso'**
  String get appsUnusedTool;

  /// No description provided for @whenTitle.
  ///
  /// In pt, this message translates to:
  /// **'Quando'**
  String get whenTitle;

  /// No description provided for @whenWeek.
  ///
  /// In pt, this message translates to:
  /// **'Esta semana'**
  String get whenWeek;

  /// No description provided for @whenLastMonth.
  ///
  /// In pt, this message translates to:
  /// **'Mês passado'**
  String get whenLastMonth;

  /// No description provided for @whenPick.
  ///
  /// In pt, this message translates to:
  /// **'Escolha um dia no calendário'**
  String get whenPick;

  /// No description provided for @whenRange.
  ///
  /// In pt, this message translates to:
  /// **'{from} a {to}'**
  String whenRange(String from, String to);

  /// No description provided for @whenSearchRange.
  ///
  /// In pt, this message translates to:
  /// **'Buscar de {from} a {to}'**
  String whenSearchRange(String from, String to);

  /// No description provided for @whenSearchDay.
  ///
  /// In pt, this message translates to:
  /// **'Buscar em {day}'**
  String whenSearchDay(String day);

  /// No description provided for @printTitle.
  ///
  /// In pt, this message translates to:
  /// **'Imprimir'**
  String get printTitle;

  /// No description provided for @printTool.
  ///
  /// In pt, this message translates to:
  /// **'Imprimir fotos'**
  String get printTool;

  /// No description provided for @printPick.
  ///
  /// In pt, this message translates to:
  /// **'Escolha as fotos'**
  String get printPick;

  /// No description provided for @printTooMany.
  ///
  /// In pt, this message translates to:
  /// **'Só as primeiras {n} fotos foram abertas.'**
  String printTooMany(int n);

  /// No description provided for @printPerSheet.
  ///
  /// In pt, this message translates to:
  /// **'Fotos por folha'**
  String get printPerSheet;

  /// No description provided for @printPaper.
  ///
  /// In pt, this message translates to:
  /// **'Papel'**
  String get printPaper;

  /// No description provided for @printLetter.
  ///
  /// In pt, this message translates to:
  /// **'Carta'**
  String get printLetter;

  /// No description provided for @printFill.
  ///
  /// In pt, this message translates to:
  /// **'Preencher o espaço'**
  String get printFill;

  /// No description provided for @printFillHint.
  ///
  /// In pt, this message translates to:
  /// **'Corta um pouco as bordas da foto'**
  String get printFillHint;

  /// No description provided for @printCount.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 foto} other{{n} fotos}}'**
  String printCount(int n);

  /// No description provided for @printSheets.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{em 1 folha.} other{em {n} folhas.}}'**
  String printSheets(int n);

  /// No description provided for @printNext.
  ///
  /// In pt, this message translates to:
  /// **'A impressora é escolhida na próxima tela, do Android.'**
  String get printNext;

  /// No description provided for @printSheetOf.
  ///
  /// In pt, this message translates to:
  /// **'Folha {n} de {total}'**
  String printSheetOf(int n, int total);

  /// No description provided for @printGo.
  ///
  /// In pt, this message translates to:
  /// **'Continuar'**
  String get printGo;

  /// No description provided for @printPreparing.
  ///
  /// In pt, this message translates to:
  /// **'Preparando a impressão…'**
  String get printPreparing;

  /// No description provided for @printJob.
  ///
  /// In pt, this message translates to:
  /// **'Fotos'**
  String get printJob;

  /// No description provided for @printCannotOpen.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir as fotos'**
  String get printCannotOpen;

  /// No description provided for @printTextTooBig.
  ///
  /// In pt, this message translates to:
  /// **'Este texto é grande demais para imprimir.'**
  String get printTextTooBig;

  /// No description provided for @printEmpty.
  ///
  /// In pt, this message translates to:
  /// **'Não há nada para imprimir.'**
  String get printEmpty;

  /// No description provided for @printLocked.
  ///
  /// In pt, this message translates to:
  /// **'Este PDF tem senha e não pode ser impresso por aqui.'**
  String get printLocked;

  /// No description provided for @printFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível imprimir. {reason}'**
  String printFailed(String reason);

  /// No description provided for @simpleTitle.
  ///
  /// In pt, this message translates to:
  /// **'Modo simples'**
  String get simpleTitle;

  /// No description provided for @simpleHint.
  ///
  /// In pt, this message translates to:
  /// **'Letras e botões grandes, só com o essencial'**
  String get simpleHint;

  /// No description provided for @simpleLeave.
  ///
  /// In pt, this message translates to:
  /// **'Voltar ao modo normal'**
  String get simpleLeave;

  /// No description provided for @simpleLeaveHint.
  ///
  /// In pt, this message translates to:
  /// **'Com todas as ferramentas'**
  String get simpleLeaveHint;

  /// No description provided for @simpleWhatsApp.
  ///
  /// In pt, this message translates to:
  /// **'Fotos e vídeos recebidos'**
  String get simpleWhatsApp;

  /// No description provided for @simpleClean.
  ///
  /// In pt, this message translates to:
  /// **'Limpar'**
  String get simpleClean;

  /// No description provided for @simpleCleanHint.
  ///
  /// In pt, this message translates to:
  /// **'Ver o que ocupa espaço'**
  String get simpleCleanHint;

  /// No description provided for @simpleCanFree.
  ///
  /// In pt, this message translates to:
  /// **'Liberar {size}'**
  String simpleCanFree(String size);

  /// No description provided for @simplePhotos.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{{text} foto} other{{text} fotos}}'**
  String simplePhotos(int n, String text);

  /// No description provided for @simpleVideos.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{{text} vídeo} other{{text} vídeos}}'**
  String simpleVideos(int n, String text);

  /// No description provided for @simpleFiles.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{{text} arquivo} other{{text} arquivos}}'**
  String simpleFiles(int n, String text);

  /// No description provided for @introSkip.
  ///
  /// In pt, this message translates to:
  /// **'Pular'**
  String get introSkip;

  /// No description provided for @introNext.
  ///
  /// In pt, this message translates to:
  /// **'Continuar'**
  String get introNext;

  /// No description provided for @introStart.
  ///
  /// In pt, this message translates to:
  /// **'Começar'**
  String get introStart;

  /// No description provided for @introFilesTitle.
  ///
  /// In pt, this message translates to:
  /// **'Seus arquivos num lugar só'**
  String get introFilesTitle;

  /// No description provided for @introFilesText.
  ///
  /// In pt, this message translates to:
  /// **'Fotos, vídeos, documentos e músicas separados por tipo. A lupa acha qualquer um pelo nome, pelo tipo ou pela data.'**
  String get introFilesText;

  /// No description provided for @introStatusTitle.
  ///
  /// In pt, this message translates to:
  /// **'Salve status antes que sumam'**
  String get introStatusTitle;

  /// No description provided for @introStatusText.
  ///
  /// In pt, this message translates to:
  /// **'Veja o status no WhatsApp e volte aqui: ele estará na tela, pronto para guardar.'**
  String get introStatusText;

  /// No description provided for @introSendTitle.
  ///
  /// In pt, this message translates to:
  /// **'Passe arquivos para o celular'**
  String get introSendTitle;

  /// No description provided for @introSendText.
  ///
  /// In pt, this message translates to:
  /// **'Com os dois na mesma rede, sem cabo e sem depender da internet.'**
  String get introSendText;

  /// No description provided for @introCleanTitle.
  ///
  /// In pt, this message translates to:
  /// **'Libere espaço sem medo'**
  String get introCleanTitle;

  /// No description provided for @introCleanText.
  ///
  /// In pt, this message translates to:
  /// **'Veja o que ocupa mais espaço. Nada é apagado sem você conferir.'**
  String get introCleanText;

  /// No description provided for @tipsTitle.
  ///
  /// In pt, this message translates to:
  /// **'Dicas'**
  String get tipsTitle;

  /// No description provided for @tipsHint.
  ///
  /// In pt, this message translates to:
  /// **'Uma dica curta de vez em quando, no lugar em que ela serve'**
  String get tipsHint;

  /// No description provided for @tipNoMore.
  ///
  /// In pt, this message translates to:
  /// **'Não mostrar dicas'**
  String get tipNoMore;

  /// No description provided for @tipTools.
  ///
  /// In pt, this message translates to:
  /// **'Toque em \"Todas\" para ver as outras ferramentas e escolher quais ficam aqui.'**
  String get tipTools;

  /// No description provided for @tipSelect.
  ///
  /// In pt, this message translates to:
  /// **'Segure um arquivo e deslize o dedo para marcar vários de uma vez.'**
  String get tipSelect;

  /// No description provided for @tipPhotos.
  ///
  /// In pt, this message translates to:
  /// **'Junte ou afaste dois dedos na tela para mudar o tamanho das fotos.'**
  String get tipPhotos;

  /// No description provided for @tipDates.
  ///
  /// In pt, this message translates to:
  /// **'Lembra só de quando foi? Toque em \"Quando\" e escolha os dias, sem digitar nada.'**
  String get tipDates;

  /// No description provided for @recTitle.
  ///
  /// In pt, this message translates to:
  /// **'Gravador'**
  String get recTitle;

  /// No description provided for @recTool.
  ///
  /// In pt, this message translates to:
  /// **'Gravador de voz'**
  String get recTool;

  /// No description provided for @recName.
  ///
  /// In pt, this message translates to:
  /// **'Gravação'**
  String get recName;

  /// No description provided for @recReady.
  ///
  /// In pt, this message translates to:
  /// **'Toque no microfone para gravar'**
  String get recReady;

  /// No description provided for @recOn.
  ///
  /// In pt, this message translates to:
  /// **'Gravando'**
  String get recOn;

  /// No description provided for @recPaused.
  ///
  /// In pt, this message translates to:
  /// **'Em pausa'**
  String get recPaused;

  /// No description provided for @recSaving.
  ///
  /// In pt, this message translates to:
  /// **'Salvando…'**
  String get recSaving;

  /// No description provided for @recSaved.
  ///
  /// In pt, this message translates to:
  /// **'Gravação salva.'**
  String get recSaved;

  /// No description provided for @recStart.
  ///
  /// In pt, this message translates to:
  /// **'Gravar'**
  String get recStart;

  /// No description provided for @recStop.
  ///
  /// In pt, this message translates to:
  /// **'Terminar e salvar'**
  String get recStop;

  /// No description provided for @recPause.
  ///
  /// In pt, this message translates to:
  /// **'Pausar'**
  String get recPause;

  /// No description provided for @recResume.
  ///
  /// In pt, this message translates to:
  /// **'Continuar gravando'**
  String get recResume;

  /// No description provided for @recListen.
  ///
  /// In pt, this message translates to:
  /// **'Ouvir'**
  String get recListen;

  /// No description provided for @recMarkNow.
  ///
  /// In pt, this message translates to:
  /// **'Marcar este momento'**
  String get recMarkNow;

  /// No description provided for @recMark.
  ///
  /// In pt, this message translates to:
  /// **'Marca {n}'**
  String recMark(int n);

  /// No description provided for @recMarkName.
  ///
  /// In pt, this message translates to:
  /// **'Nome da marca'**
  String get recMarkName;

  /// No description provided for @recMarks.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 marca} other{{n} marcas}}'**
  String recMarks(int n);

  /// No description provided for @recList.
  ///
  /// In pt, this message translates to:
  /// **'Gravações'**
  String get recList;

  /// No description provided for @recNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma gravação ainda'**
  String get recNone;

  /// No description provided for @recNoneHint.
  ///
  /// In pt, this message translates to:
  /// **'O que você gravar fica em {path}.'**
  String recNoneHint(String path);

  /// No description provided for @recCannotList.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível abrir as gravações'**
  String get recCannotList;

  /// No description provided for @recToText.
  ///
  /// In pt, this message translates to:
  /// **'Transformar em texto'**
  String get recToText;

  /// No description provided for @recNeedMic.
  ///
  /// In pt, this message translates to:
  /// **'Para gravar, permita o uso do microfone.'**
  String get recNeedMic;

  /// No description provided for @recFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível gravar. Outro app pode estar usando o microfone.'**
  String get recFailed;

  /// No description provided for @recRecovered.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{Uma gravação interrompida foi recuperada.} other{{n} gravações interrompidas foram recuperadas.}}'**
  String recRecovered(int n);

  /// No description provided for @netCloudHint.
  ///
  /// In pt, this message translates to:
  /// **'Ao salvar, abre no navegador a entrada na sua conta {name}.'**
  String netCloudHint(String name);

  /// No description provided for @netCloudLoginFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível entrar no {name}: {error}'**
  String netCloudLoginFailed(String name, String error);

  /// No description provided for @netCloudFailed.
  ///
  /// In pt, this message translates to:
  /// **'Falha ao acessar o {name}: {error}'**
  String netCloudFailed(String name, String error);

  /// No description provided for @networkCloudNoKey.
  ///
  /// In pt, this message translates to:
  /// **'Esta versão do Nexa não tem a chave do {name}'**
  String networkCloudNoKey(String name);

  /// No description provided for @networkCloudPortBusy.
  ///
  /// In pt, this message translates to:
  /// **'Outro app está usando o endereço de que o login do {name} precisa. Feche-o e tente de novo'**
  String networkCloudPortBusy(String name);

  /// No description provided for @networkCloudLoginIncomplete.
  ///
  /// In pt, this message translates to:
  /// **'A entrada no {name} não foi concluída'**
  String networkCloudLoginIncomplete(String name);

  /// No description provided for @networkCloudNoAuthorization.
  ///
  /// In pt, this message translates to:
  /// **'O {name} não devolveu a autorização'**
  String networkCloudNoAuthorization(String name);

  /// No description provided for @networkCloudLoginCanceled.
  ///
  /// In pt, this message translates to:
  /// **'A entrada no {name} foi cancelada'**
  String networkCloudLoginCanceled(String name);

  /// No description provided for @networkCloudSignInAgain.
  ///
  /// In pt, this message translates to:
  /// **'Entre de novo na conta {name}'**
  String networkCloudSignInAgain(String name);

  /// No description provided for @networkCloudSigningIn.
  ///
  /// In pt, this message translates to:
  /// **'Entrando no {name}'**
  String networkCloudSigningIn(String name);

  /// No description provided for @networkCloudUseBrowser.
  ///
  /// In pt, this message translates to:
  /// **'Termine no navegador e volte ao Nexa'**
  String get networkCloudUseBrowser;

  /// No description provided for @trashMoving.
  ///
  /// In pt, this message translates to:
  /// **'Movendo para a lixeira…'**
  String get trashMoving;

  /// No description provided for @trashRestoring.
  ///
  /// In pt, this message translates to:
  /// **'Restaurando…'**
  String get trashRestoring;

  /// No description provided for @trashEmptying.
  ///
  /// In pt, this message translates to:
  /// **'Esvaziando a lixeira…'**
  String get trashEmptying;

  /// No description provided for @cleanRunning.
  ///
  /// In pt, this message translates to:
  /// **'Limpando…'**
  String get cleanRunning;

  /// No description provided for @trashItemsBack.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{{text} item de volta} other{{text} itens de volta}}'**
  String trashItemsBack(int n, String text);

  /// No description provided for @trashMerged.
  ///
  /// In pt, this message translates to:
  /// **'Restaurado. O conteúdo voltou para a pasta que já existia, sem trocar nada.'**
  String get trashMerged;

  /// No description provided for @trashPartly.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 item não pôde voltar e continua na Lixeira} other{{n} itens não puderam voltar e continuam na Lixeira}}'**
  String trashPartly(int n);

  /// No description provided for @browserUndoFailedWhy.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{1 item não foi restaurado: {reason}} other{{n} itens não foram restaurados: {reason}}}'**
  String browserUndoFailedWhy(int n, String reason);

  /// No description provided for @trashRestoreStopped.
  ///
  /// In pt, this message translates to:
  /// **'Restauração interrompida. O que falta continua na Lixeira.'**
  String get trashRestoreStopped;

  /// No description provided for @trashEmptyStopped.
  ///
  /// In pt, this message translates to:
  /// **'Parado. O que falta continua na Lixeira.'**
  String get trashEmptyStopped;

  /// No description provided for @trashFreeing.
  ///
  /// In pt, this message translates to:
  /// **'Liberando espaço'**
  String get trashFreeing;

  /// No description provided for @trashFreeingHint.
  ///
  /// In pt, this message translates to:
  /// **'Apagando o que saiu da lixeira'**
  String get trashFreeingHint;

  /// No description provided for @trashMeasuring.
  ///
  /// In pt, this message translates to:
  /// **'calculando'**
  String get trashMeasuring;

  /// No description provided for @workStopping.
  ///
  /// In pt, this message translates to:
  /// **'Parando…'**
  String get workStopping;

  /// No description provided for @workShrink.
  ///
  /// In pt, this message translates to:
  /// **'Encolher'**
  String get workShrink;

  /// No description provided for @workShow.
  ///
  /// In pt, this message translates to:
  /// **'Mostrar o andamento'**
  String get workShow;

  /// No description provided for @deleteAlready.
  ///
  /// In pt, this message translates to:
  /// **'Já está sendo excluído.'**
  String get deleteAlready;

  /// No description provided for @deleteItemsGone.
  ///
  /// In pt, this message translates to:
  /// **'{n, plural, =1{{text} arquivo apagado} other{{text} arquivos apagados}}'**
  String deleteItemsGone(int n, String text);

  /// No description provided for @apkInstalledTitle.
  ///
  /// In pt, this message translates to:
  /// **'{app} foi instalado'**
  String apkInstalledTitle(String app);

  /// No description provided for @apkInstalledBody.
  ///
  /// In pt, this message translates to:
  /// **'O APK continua no aparelho e ocupa {size}. Quer apagar?'**
  String apkInstalledBody(String size);

  /// No description provided for @apkToTrash.
  ///
  /// In pt, this message translates to:
  /// **'Mover para a lixeira'**
  String get apkToTrash;

  /// No description provided for @apkDelete.
  ///
  /// In pt, this message translates to:
  /// **'Apagar'**
  String get apkDelete;

  /// No description provided for @apkKeep.
  ///
  /// In pt, this message translates to:
  /// **'Manter'**
  String get apkKeep;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'pt'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
