// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Nexa Files';

  @override
  String get ok => 'OK';

  @override
  String get cancel => 'Cancel';

  @override
  String get close => 'Close';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Delete';

  @override
  String get remove => 'Remove';

  @override
  String get rename => 'Rename';

  @override
  String get replace => 'Replace';

  @override
  String get details => 'Properties';

  @override
  String get clear => 'Clear';

  @override
  String get share => 'Share';

  @override
  String get open => 'Open';

  @override
  String get openFolder => 'Open folder';

  @override
  String get refresh => 'Refresh';

  @override
  String get settings => 'Settings';

  @override
  String get copy => 'Copy';

  @override
  String get copyTo => 'Copy to…';

  @override
  String get moveTo => 'Move to…';

  @override
  String get compress => 'Compress';

  @override
  String get retry => 'Try again';

  @override
  String get back => 'Back';

  @override
  String get size => 'Size';

  @override
  String get name => 'Name';

  @override
  String get no => 'No';

  @override
  String get done => 'Done';

  @override
  String get error => 'Error';

  @override
  String today(String time) {
    return 'Today $time';
  }

  @override
  String get yesterday => 'Yesterday';

  @override
  String nFiles(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString files',
      one: '$countString file',
      zero: '$countString files',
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
      other: '$countString items',
      one: '$countString item',
      zero: '$countString items',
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
      other: '$countString folders',
      one: '$countString folder',
      zero: '$countString folders',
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
      other: '$countString subfolders',
      one: '$countString subfolder',
      zero: '$countString subfolders',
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
      other: '$countString selected',
      one: '$countString selected',
      zero: '$countString selected',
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
      other: '$countString images',
      one: '$countString image',
      zero: '$countString images',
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
      other: '$countString videos',
      one: '$countString video',
      zero: '$countString videos',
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
      other: '$countString tracks',
      one: '$countString track',
      zero: '$countString tracks',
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
      other: '$countString days',
      one: '$countString day',
      zero: '$countString days',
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
      other: '$countString groups',
      one: '$countString group',
      zero: '$countString groups',
    );
    return '$_temp0';
  }

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLanguageAuto => 'Automatic';

  @override
  String get settingsLanguageAutoHint => 'Follows the system language';

  @override
  String get analysisAlbumsImages => 'Image albums';

  @override
  String get analysisAlbumsVideos => 'Video albums';

  @override
  String get analysisAlbumsFailed => 'Couldn’t build the albums';

  @override
  String get analysisAlbumsEmpty => 'No albums found';

  @override
  String get analysisTitle => 'Analysis';

  @override
  String get analysisFreeableHeader => 'What you can free up';

  @override
  String get analysisAppStorageHeader => 'Storage by app';

  @override
  String get analysisHistoryHeader => 'History';

  @override
  String get analysisToolsHeader => 'Tools';

  @override
  String get analysisToolCleaner => 'Cleanup';

  @override
  String get analysisToolCleanerHint => 'Junk and temporary files';

  @override
  String get analysisToolDuplicates => 'Duplicates';

  @override
  String get analysisToolDuplicatesHint => 'Identical copies';

  @override
  String get analysisToolSimilar => 'Similar images';

  @override
  String get analysisToolSimilarHint => 'Nearly identical photos';

  @override
  String get analysisToolLarge => 'Large files';

  @override
  String get analysisToolLargeHint => 'Over 100 MB';

  @override
  String get analysisToolTrash => 'Trash';

  @override
  String get analysisToolTrashHint => 'Restore or empty';

  @override
  String get analysisAppStorageSee => 'See storage by app';

  @override
  String get analysisLoading => 'Loading…';

  @override
  String get analysisAppStorageInvite => 'How much each app takes with app, data and cache';

  @override
  String analysisAppsUse(String size) {
    return 'Apps use $size';
  }

  @override
  String get analysisTheLargest => 'The largest';

  @override
  String get analysisAnalyzedNow => 'analyzed just now';

  @override
  String analysisAnalyzedMinutes(int minutes) {
    final intl.NumberFormat minutesNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String minutesString = minutesNumberFormat.format(minutes);

    return 'analyzed $minutesString min ago';
  }

  @override
  String analysisAnalyzedHours(int hours) {
    final intl.NumberFormat hoursNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String hoursString = hoursNumberFormat.format(hours);

    return 'analyzed $hoursString h ago';
  }

  @override
  String analysisAnalyzedDays(int days) {
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String daysString = daysNumberFormat.format(days);

    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'analyzed $daysString days ago',
      one: 'analyzed $daysString day ago',
      zero: 'analyzed $daysString days ago',
    );
    return '$_temp0';
  }

  @override
  String analysisScanFailed(String error) {
    return 'Analysis failed: $error';
  }

  @override
  String get analysisRefreshIncrementalHint => 'Only folders that changed';

  @override
  String get analysisRescanAll => 'Analyze everything again';

  @override
  String get analysisRescanAllHint => 'Full scan';

  @override
  String get analysisPartApp => 'App';

  @override
  String get analysisPartData => 'Data';

  @override
  String get analysisPartCache => 'Cache';

  @override
  String get analysisPartTotal => 'Total';

  @override
  String analysisOpenSettingsFailed(String error) {
    return 'Couldn’t open settings: $error';
  }

  @override
  String get analysisUnavailableDevice => 'Unavailable on this device';

  @override
  String get analysisAppStorageNeedsAndroid8 => 'Storage by app requires Android 8 or newer.';

  @override
  String get analysisAppStorageReadFailed => 'Couldn’t read app storage';

  @override
  String get analysisShowSystemApps => 'Show system apps';

  @override
  String get analysisNoAppsToShow => 'No apps to show';

  @override
  String get analysisExternalCache => 'External cache';

  @override
  String get analysisOpenAppInfo => 'Open app info';

  @override
  String analysisOpenFailed(String error) {
    return 'Couldn’t open: $error';
  }

  @override
  String get analysisClearCacheHint => 'Clear cache: open the app info';

  @override
  String get analysisClearCacheExplain => 'Android doesn’t let other apps clear an app’s cache.';

  @override
  String get analysisUsageAccessExplain =>
      'Android only shows each app’s storage with the Usage access permission. Nexa uses only the sizes; nothing leaves the device.';

  @override
  String get analysisGrantAccess => 'Grant access';

  @override
  String analysisNAppsUse(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString apps use',
      one: '$countString app uses',
      zero: '$countString apps use',
    );
    return '$_temp0';
  }

  @override
  String analysisAppParts(String app, String data, String cache) {
    return 'App $app · Data $data · Cache $cache';
  }

  @override
  String analysisCleanConfirmTitle(String size) {
    return 'Clean up $size?';
  }

  @override
  String analysisCleanConfirmMessage(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString files will be permanently deleted.',
      one: '$countString file will be permanently deleted.',
      zero: '$countString files will be permanently deleted.',
    );
    return '$_temp0';
  }

  @override
  String analysisFreed(String size) {
    return '$size freed';
  }

  @override
  String analysisInUseSkipped(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString in use were skipped',
      one: '$countString in use was skipped',
      zero: '$countString in use were skipped',
    );
    return '$_temp0';
  }

  @override
  String analysisCleanButton(String size) {
    return 'Clean up $size';
  }

  @override
  String get analysisSearchingJunk => 'Looking for junk…';

  @override
  String analysisNFilesChecked(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString files checked',
      one: '$countString file checked',
      zero: '$countString files checked',
    );
    return '$_temp0';
  }

  @override
  String get analysisAllClean => 'All clean!';

  @override
  String get analysisNoJunk => 'No junk found.';

  @override
  String get analysisSelectRangeHint => 'Select the first and last items of the range';

  @override
  String get analysisAllFiles => 'All files';

  @override
  String get analysisSelectRange => 'Select range';

  @override
  String get analysisSelectAll => 'Select all';

  @override
  String get analysisCouldNotAnalyze => 'Couldn’t analyze';

  @override
  String get analysisMeasuringFolders => 'Measuring folders…';

  @override
  String get analysisEmptyFolder => 'Empty folder';

  @override
  String get analysisPercentOfTotal => '% of total';

  @override
  String get analysisFilesFoldersColumn => 'Files/folders';

  @override
  String get analysisMoveTo => 'Move to';

  @override
  String get analysisMore => 'More';

  @override
  String get analysisUsed => 'Used';

  @override
  String get analysisFree => 'Free';

  @override
  String get analysisHistoryStartsToday => 'History starts today. Come back in a few days to see how usage changes.';

  @override
  String analysisGrewLast30(String size) {
    return 'Grew $size in the last 30 days';
  }

  @override
  String analysisShrankLast30(String size) {
    return 'Shrank $size in the last 30 days';
  }

  @override
  String analysisGrowthTopFolder(String summary, String folder, String delta) {
    return '$summary; fastest growing: $folder ($delta).';
  }

  @override
  String get analysisOneYear => '1 year';

  @override
  String analysisDayUsed(String day, String size) {
    return '$day: $size used';
  }

  @override
  String get analysisNoRecordsPeriod => 'No records in this period';

  @override
  String get analysisUsedSpaceHint => 'Used space · touch and hold to see a day';

  @override
  String analysisHistoryChartLabel(String fromSize, String fromDay, String toSize, String toDay) {
    return 'Used space chart: from $fromSize on $fromDay to $toSize on $toDay';
  }

  @override
  String get analysisSeeAll => 'See all';

  @override
  String get analysisAllFilesWhy => 'Folders and files by the space they take. Open folders to see what’s heavy.';

  @override
  String analysisShareOfStorage(String share) {
    return '$share of storage';
  }

  @override
  String get analysisRecentlyCreated => 'Recently created';

  @override
  String analysisRecentWhy(int count, int days) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String daysString = daysNumberFormat.format(days);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString new or changed files in the last $daysString days.',
      one: '$countString new or changed file in the last $daysString days.',
      zero: '$countString new or changed files in the last $daysString days.',
    );
    return '$_temp0';
  }

  @override
  String get analysisAppFolders => 'App folders';

  @override
  String get analysisAppFoldersWhy => 'Folders created by your apps. Review them and delete what you no longer use.';

  @override
  String get analysisRecJunk => 'Junk and cache';

  @override
  String get analysisRecJunkWhy => 'Thumbnails, temporary files, logs and leftovers from uninstalled apps.';

  @override
  String get analysisRecDuplicatesEstimateWhy => 'Files with the same size. Tap to check their contents.';

  @override
  String get analysisRecDuplicatesWhy => 'Identical copies; the oldest in each group is kept.';

  @override
  String get analysisCheck => 'Check';

  @override
  String analysisRecLargeWhy(String size) {
    return 'Files of $size or more.';
  }

  @override
  String get analysisRecVideos => 'Large videos';

  @override
  String analysisRecVideosWhy(String size) {
    return 'Videos of $size or more.';
  }

  @override
  String get analysisRecOldDownloads => 'Old downloads';

  @override
  String analysisRecOldDownloadsWhy(int days) {
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String daysString = daysNumberFormat.format(days);

    return 'In the Download folder and unchanged for over $daysString days.';
  }

  @override
  String get analysisRecInstalledApks => 'Already installed APKs';

  @override
  String get analysisRecInstalledApksWhy => 'The app is already on the device; the installer is no longer needed.';

  @override
  String get analysisRecScreenshots => 'Screenshots';

  @override
  String get analysisRecScreenshotsWhy => 'Accumulated screenshots and screen recordings.';

  @override
  String get analysisRecMessengers => 'WhatsApp and Telegram media';

  @override
  String get analysisRecMessengersWhy => 'Photos, videos, audio and documents received and sent.';

  @override
  String get analysisRecOldFiles => 'Old files';

  @override
  String analysisRecOldFilesWhy(String size) {
    return 'Over $size and unchanged for more than a year.';
  }

  @override
  String get analysisRecTrash => 'Nexa trash';

  @override
  String get analysisRecTrashWhy => 'Deleted items still take up space until the trash is emptied.';

  @override
  String analysisUpTo(String size) {
    return 'up to $size';
  }

  @override
  String analysisDeletedAgo(String when) {
    return 'Deleted $when';
  }

  @override
  String analysisSent(String size) {
    return '$size sent';
  }

  @override
  String analysisSentByYou(String size) {
    return '$size sent by you';
  }

  @override
  String get analysisReceived => 'Received';

  @override
  String get analysisNewestFirst => 'Newest first';

  @override
  String analysisContentTitle(String query) {
    return 'Contents: \"$query\"';
  }

  @override
  String analysisTextFilesIn(String folder) {
    return 'Text files in $folder';
  }

  @override
  String get analysisRecent => 'Recent';

  @override
  String analysisChangedInDays(int days) {
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String daysString = daysNumberFormat.format(days);

    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Changed in the last $daysString days',
      one: 'Changed in the last $daysString day',
      zero: 'Changed in the last $daysString days',
    );
    return '$_temp0';
  }

  @override
  String analysisSizeOrMore(String size) {
    return '$size or larger';
  }

  @override
  String get analysisIdenticalContent => 'Identical content';

  @override
  String get analysisSimilarSubtitle => 'Nearly identical photos';

  @override
  String get analysisKeepCopiesInFolder => 'Keep the copies in this folder';

  @override
  String analysisLoadMoreFailed(String error) {
    return 'Couldn’t load more: $error';
  }

  @override
  String get analysisNothingToRemove => 'Nothing to remove: the copy marked Original in each group is always kept.';

  @override
  String analysisTrashCopiesTitle(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Move $countString copies to trash?',
      one: 'Move $countString copy to trash?',
      zero: 'Move $countString copies to trash?',
    );
    return '$_temp0';
  }

  @override
  String analysisTrashCopiesMessage(String size) {
    return 'Moves $size to the Trash: the space is freed when it is emptied. One copy from each group is kept.';
  }

  @override
  String get analysisMove => 'Move';

  @override
  String analysisCopiesTrashed(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString copies moved to trash',
      one: '$countString copy moved to trash',
      zero: '$countString copies moved to trash',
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
      other: '$countString skipped because they changed since the scan',
      one: '$countString skipped because it changed since the scan',
      zero: '$countString skipped because they changed since the scan',
    );
    return '$_temp0';
  }

  @override
  String get analysisAlbums => 'Albums';

  @override
  String get galleryFavorites => 'Favorites';

  @override
  String get galleryFavoriteAdd => 'Add to favorites';

  @override
  String get galleryFavoriteRemove => 'Remove from favorites';

  @override
  String get galleryFavoritesHint => 'Tap the heart while viewing a photo';

  @override
  String get analysisWhichCopyToKeep => 'Which copy to keep';

  @override
  String get analysisKeepInEachGroup => 'Keep in each group';

  @override
  String get analysisClearSelection => 'Clear selection';

  @override
  String get analysisRemoveSelectedCopies => 'Remove selected copies';

  @override
  String get analysisRemoveExtraCopies => 'Remove extra copies';

  @override
  String get analysisFailedTitle => 'Analysis failed';

  @override
  String get analysisAnalyzing => 'Analyzing…';

  @override
  String get analysisNothingFound => 'Nothing found';

  @override
  String analysisLargeSummary(int count, String minSize, String total) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString files of $minSize or larger · $total total',
      one: '$countString file of $minSize or larger · $total total',
      zero: '$countString files of $minSize or larger · $total total',
    );
    return '$_temp0';
  }

  @override
  String analysisCanBeFreed(String size) {
    return '$size can be freed';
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
      other: 'Group $group · $countString similar images',
      one: 'Group $group · $countString similar image',
      zero: 'Group $group · $countString similar images',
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
      other: 'Group $group · $countString copies of $size',
      one: 'Group $group · $countString copy of $size',
      zero: 'Group $group · $countString copies of $size',
    );
    return '$_temp0';
  }

  @override
  String get analysisType => 'Type';

  @override
  String get analysisModified => 'Modified';

  @override
  String get analysisAnyType => 'Any type';

  @override
  String get analysisMinMb => 'Minimum (MB)';

  @override
  String get analysisNoMin => 'No minimum';

  @override
  String get analysisMaxMb => 'Maximum (MB)';

  @override
  String get analysisNoMax => 'No maximum';

  @override
  String get analysisApply => 'Apply';

  @override
  String analysisUsedOfTotal(String used, String total) {
    return '$used of $total used';
  }

  @override
  String get analysisAnalyzingStorage => 'Analyzing storage…';

  @override
  String get analysisNotAnalyzedYet => 'Not analyzed yet. Tap refresh to start.';

  @override
  String analysisFirstScanProgress(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'First scan: $countString files',
      one: 'First scan: $countString file',
      zero: 'First scan: $countString files',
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
      other: 'Updating: $countString files',
      one: 'Updating: $countString file',
      zero: 'Updating: $countString files',
    );
    return '$_temp0';
  }

  @override
  String get analysisCalculatingFreeable => 'Working out what you can free up…';

  @override
  String get analysisNothingToFree => 'Nothing to free up right now. All good!';

  @override
  String get analysisYouCanFree => 'You can free up';

  @override
  String get analysisReview => 'Review';

  @override
  String get analysisCurrentFolder => 'Current folder';

  @override
  String get analysisCurrentFolderHint => 'Analyze the folder open in the Files tab';

  @override
  String analysisDonutLabel(String share, String breakdown) {
    return '$share used. $breakdown';
  }

  @override
  String get analysisUsedLower => 'used';

  @override
  String get analysisSystem => 'System';

  @override
  String get analysisStorageAnalysis => 'Storage analysis';

  @override
  String analysisNFilesAnalyzed(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString files analyzed…',
      one: '$countString file analyzed…',
      zero: '$countString files analyzed…',
    );
    return '$_temp0';
  }

  @override
  String get analysisRecentFiles => 'Recently created files';

  @override
  String analysisRecentSummary(int count, int days, String size) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String daysString = daysNumberFormat.format(days);

    return '$countString in the last $daysString days · $size';
  }

  @override
  String get analysisJunkFiles => 'Junk files';

  @override
  String analysisJunkSummary(String size) {
    return 'Cached thumbnails and temporary files · $size';
  }

  @override
  String get analysisCleanNow => 'Clean up now';

  @override
  String get analysisDuplicateFiles => 'Duplicate files';

  @override
  String get analysisDuplicateFilesHint => 'Compares file contents (may take a while)';

  @override
  String analysisLargeCardSummary(int count, String minSize, String total) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString of $minSize or larger · $total';
  }

  @override
  String get analysisRedundantFiles => 'Redundant files';

  @override
  String analysisRedundantSummary(int count, String size) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items (.tmp, .log, empty files and folders) · $size',
      one: '$countString item (.tmp, .log, empty files and folders) · $size',
      zero: '$countString items (.tmp, .log, empty files and folders) · $size',
    );
    return '$_temp0';
  }

  @override
  String get analysisRedundantHint => 'Temporary files, logs, empty files and folders';

  @override
  String get analysisAppLinkedFolders => 'Folders linked to apps';

  @override
  String get analysisIdentifying => 'Identifying…';

  @override
  String get analysisAppFoldersTitle => 'App folders';

  @override
  String get analysisShowInFolder => 'Show in folder';

  @override
  String analysisSizeInItems(int count, String size) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$size in $countString items',
      one: '$size in $countString item',
      zero: '$size in $countString items',
    );
    return '$_temp0';
  }

  @override
  String get analysisViewBlocks => 'View as blocks';

  @override
  String get analysisViewList => 'View as list';

  @override
  String analysisSmallerItems(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '+$countString smaller';
  }

  @override
  String get viewerMoreOptions => 'More options';

  @override
  String get viewerUndo => 'Undo';

  @override
  String get viewerEdit => 'Edit';

  @override
  String get viewerPlay => 'Play';

  @override
  String get viewerPause => 'Pause';

  @override
  String get viewerPrevious => 'Previous';

  @override
  String get viewerPassword => 'Password';

  @override
  String viewerEnterNumberRange(int max) {
    return 'Enter a number from 1 to $max';
  }

  @override
  String get viewerApkTitle => 'Install app';

  @override
  String get viewerApkUnreadable => 'Couldn’t read this APK (it may be corrupted).';

  @override
  String get viewerApkVersion => 'Version';

  @override
  String get viewerApkPackage => 'Package';

  @override
  String get viewerApkInstalled => 'Installed';

  @override
  String get viewerApkNotInstalled => 'Not installed';

  @override
  String viewerApkInstallerError(String error) {
    return 'Couldn’t open the installer: $error';
  }

  @override
  String get viewerApkReinstall => 'Update / reinstall';

  @override
  String get viewerApkInstall => 'Install';

  @override
  String get viewerApkViewContents => 'View contents';

  @override
  String viewerImageRotateError(String error) {
    return 'Couldn’t rotate: $error';
  }

  @override
  String viewerImageDeleteError(String error) {
    return 'Couldn’t delete: $error';
  }

  @override
  String viewerImageMovedToTrash(String name) {
    return '\"$name\" moved to trash';
  }

  @override
  String get viewerSlideshow => 'Slideshow';

  @override
  String viewerSlideshowEvery(int seconds) {
    final intl.NumberFormat secondsNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return 'Slideshow every $secondsString s';
  }

  @override
  String get viewerImageRotateSave => 'Rotate 90° and save';

  @override
  String get viewerSetAs => 'Set as…';

  @override
  String viewerTrackOf(int current, int total) {
    final intl.NumberFormat currentNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Track $currentString of $totalString';
  }

  @override
  String get viewerUnsupportedFormat => 'Format not supported by the built-in player.';

  @override
  String get viewerNowPlaying => 'Now playing';

  @override
  String get viewerQueue => 'Queue';

  @override
  String get viewerPlaylists => 'Playlists';

  @override
  String get viewerAddToPlaylist => 'Add to playlist';

  @override
  String get viewerSetAsRingtone => 'Set as ringtone';

  @override
  String get viewerShuffleOn => 'Shuffle: on';

  @override
  String get viewerShuffleOff => 'Shuffle: off';

  @override
  String viewerSeekBack(int seconds) {
    final intl.NumberFormat secondsNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return 'Back $secondsString s';
  }

  @override
  String viewerSeekForward(int seconds) {
    final intl.NumberFormat secondsNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return 'Forward $secondsString s';
  }

  @override
  String get viewerNextTrack => 'Next';

  @override
  String get viewerRepeatOff => 'Repeat: off';

  @override
  String get viewerRepeatAll => 'Repeat: all';

  @override
  String get viewerRepeatOne => 'Repeat: this track';

  @override
  String viewerPlaylistEmpty(String name) {
    return 'No songs from \"$name\" were found.';
  }

  @override
  String viewerQueueTitle(String tracks) {
    return 'Queue · $tracks';
  }

  @override
  String get viewerEnterName => 'Enter a name';

  @override
  String get viewerNewPlaylistItem => 'New playlist…';

  @override
  String get viewerNewPlaylist => 'New playlist';

  @override
  String viewerAddedTo(String name) {
    return 'Added to $name';
  }

  @override
  String viewerPlaylistSaveError(String error) {
    return 'Couldn’t save the playlist: $error';
  }

  @override
  String get viewerNoPlaylists => 'No playlists yet';

  @override
  String get viewerNoPlaylistsHint => 'Use \"Add to playlist\" in a song’s menu or save the player queue.';

  @override
  String get viewerOptions => 'Options';

  @override
  String get viewerRenamePlaylist => 'Rename playlist';

  @override
  String viewerDeleteNamed(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get viewerSongsStay => 'The songs stay on the device.';

  @override
  String get viewerAndroidOnly => 'Available on Android only.';

  @override
  String viewerSetNamedAs(String name) {
    return 'Set \"$name\" as';
  }

  @override
  String get viewerRingtonePhone => 'Phone ringtone';

  @override
  String get viewerRingtoneNotification => 'Notification sound';

  @override
  String get viewerRingtoneAlarm => 'Alarm';

  @override
  String get viewerRingtonePermTitle => 'Allow changing the ringtone';

  @override
  String get viewerRingtonePermBody =>
      'Android requires you to allow \"Modify system settings\" for Nexa Files. Turn it on in the next screen, come back and tap \"Set as ringtone\" again.';

  @override
  String get viewerOpenSettings => 'Open settings';

  @override
  String get viewerRingtoneSetNotification => 'Notification sound set';

  @override
  String get viewerRingtoneSetAlarm => 'Alarm set';

  @override
  String get viewerRingtoneSetPhone => 'Ringtone set';

  @override
  String viewerSetError(String error) {
    return 'Couldn’t set it: $error';
  }

  @override
  String get viewerPdfProtected => 'Protected PDF';

  @override
  String get viewerGoToPage => 'Go to page';

  @override
  String viewerRangeLabel(int max) {
    return '1 to $max';
  }

  @override
  String get viewerGo => 'Go';

  @override
  String get viewerCloseSearch => 'Close search';

  @override
  String get viewerSearchPdf => 'Search in PDF';

  @override
  String get viewerNextMatch => 'Next';

  @override
  String viewerPageOf(int current, int total) {
    final intl.NumberFormat currentNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Page $currentString of $totalString';
  }

  @override
  String get viewerSearch => 'Search';

  @override
  String get viewerNormalMode => 'Normal mode';

  @override
  String get viewerNightMode => 'Night mode';

  @override
  String get viewerExtractPages => 'Extract pages';

  @override
  String get viewerPdfOpenError => 'Couldn’t open the PDF';

  @override
  String get viewerPdfOpenErrorHint => 'The file may be corrupted or password-protected.';

  @override
  String get viewerReset => 'Reset';

  @override
  String get viewerSubtitleStyle => 'Subtitle style';

  @override
  String get viewerSubtitleSample => 'Sample subtitle';

  @override
  String viewerSizePercent(int percent) {
    final intl.NumberFormat percentNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return 'Size: $percentString%';
  }

  @override
  String get viewerEqualizer => 'Equalizer';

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

    return 'Volume: $percentString% (boosted)';
  }

  @override
  String get viewerVideoColors => 'Video colors';

  @override
  String get viewerBrightness => 'Brightness';

  @override
  String get viewerContrast => 'Contrast';

  @override
  String get viewerSaturation => 'Saturation';

  @override
  String get viewerRestore => 'Restore';

  @override
  String viewerNMinutes(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString minutes',
      one: '$countString minute',
      zero: '$countString minutes',
    );
    return '$_temp0';
  }

  @override
  String get viewerSleepEndOfThisVideo => 'At the end of this video';

  @override
  String get viewerSleepTurnOff => 'Turn off timer';

  @override
  String get viewerFileTooLarge => 'File too large for the editor (max 5 MB).';

  @override
  String viewerOpenError(String error) {
    return 'Couldn’t open: $error';
  }

  @override
  String get viewerEncoding => 'Encoding';

  @override
  String viewerWillSaveAs(String encoding) {
    return 'Will be saved as $encoding';
  }

  @override
  String get viewerGoToLine => 'Go to line';

  @override
  String viewerLineRange(int max) {
    return 'Line (1 to $max)';
  }

  @override
  String get viewerNoRecent => 'No other recently opened files';

  @override
  String get viewerRecent => 'Recently opened';

  @override
  String viewerCopySaved(String path) {
    return 'Copy saved to $path';
  }

  @override
  String viewerSaveFailed(String error) {
    return 'Save failed: $error';
  }

  @override
  String get viewerSaved => 'Saved';

  @override
  String viewerNotSavedEncoding(String error) {
    return 'Not saved: $error. Choose UTF-8 under Encoding.';
  }

  @override
  String get viewerDiscardTitle => 'Discard changes?';

  @override
  String get viewerDiscardBody => 'Unsaved changes will be lost.';

  @override
  String get viewerDiscard => 'Discard';

  @override
  String get viewerPlainText => 'Text';

  @override
  String get viewerReadOnly => 'read-only';

  @override
  String get viewerWebImageBlocked => 'web image (blocked)';

  @override
  String get viewerRedo => 'Redo';

  @override
  String get viewerPreview => 'Preview';

  @override
  String get viewerSaveCopy => 'Save copy';

  @override
  String get viewerFind => 'Find';

  @override
  String get viewerUseLf => 'Use LF line endings';

  @override
  String get viewerUseCrlf => 'Use CRLF line endings';

  @override
  String get viewerNowCrlf => 'Current: CRLF (Windows)';

  @override
  String get viewerNowLf => 'Current: LF (Linux, Android)';

  @override
  String get viewerNoWrap => 'No line wrap';

  @override
  String get viewerWrap => 'Wrap lines';

  @override
  String get viewerFontBigger => 'Increase font size';

  @override
  String get viewerFontSmaller => 'Decrease font size';

  @override
  String get viewerFitFit => 'Fit';

  @override
  String get viewerFitCrop => 'Fill (crop)';

  @override
  String get viewerFitStretch => 'Stretch';

  @override
  String get viewerAudioSubtitles => 'Audio & subtitles';

  @override
  String get viewerSpeed => 'Speed';

  @override
  String get viewerEditVideo => 'Edit video';

  @override
  String get viewerRotateScreen => 'Rotate screen';

  @override
  String get viewerPip => 'Picture-in-picture';

  @override
  String get viewerMore => 'More';

  @override
  String get viewerPrevVideo => 'Previous video';

  @override
  String get viewerNextVideo => 'Next video';

  @override
  String get viewerLockControls => 'Lock controls';

  @override
  String get viewerLangPortuguese => 'Portuguese';

  @override
  String get viewerLangEnglish => 'English';

  @override
  String get viewerLangSpanish => 'Spanish';

  @override
  String get viewerLangFrench => 'French';

  @override
  String get viewerLangGerman => 'German';

  @override
  String get viewerLangItalian => 'Italian';

  @override
  String get viewerLangJapanese => 'Japanese';

  @override
  String get viewerLangKorean => 'Korean';

  @override
  String get viewerLangChinese => 'Chinese';

  @override
  String get viewerLangRussian => 'Russian';

  @override
  String viewerTrackN(int n) {
    final intl.NumberFormat nNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String nString = nNumberFormat.format(n);

    return 'Track $nString';
  }

  @override
  String get viewerMono => 'mono';

  @override
  String get viewerStereo => 'stereo';

  @override
  String get viewerAudio => 'Audio';

  @override
  String get viewerSubtitles => 'Subtitles';

  @override
  String get viewerSubtitlesOff => 'Off';

  @override
  String get viewerImportSubtitleItem => 'Import subtitle…';

  @override
  String get viewerImportSubtitleHint => '.srt or .vtt file from any folder';

  @override
  String viewerVideoOf(int current, int total) {
    final intl.NumberFormat currentNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String currentString = currentNumberFormat.format(current);
    final intl.NumberFormat totalNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Video $currentString of $totalString';
  }

  @override
  String get viewerImportSubtitle => 'Import subtitle';

  @override
  String get viewerStreamError => 'Couldn’t open the stream. Check the link and your connection.';

  @override
  String viewerResumingFrom(String time) {
    return 'Resuming from $time';
  }

  @override
  String get viewerFromStart => 'From start';

  @override
  String get viewerTimerEndReached => 'Timer: end of video';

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

    return 'Brightness $percentString%';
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
  String get viewerPipUnavailable => 'Picture-in-picture unavailable';

  @override
  String get viewerUnlock => 'Unlock';

  @override
  String get viewerControlsLocked => 'Controls locked';

  @override
  String get viewerAbMarkA => 'A-B repeat: mark A';

  @override
  String get viewerAbMarkB => 'A-B repeat: mark B';

  @override
  String get viewerAbStop => 'Stop A-B repeat';

  @override
  String get viewerSyncSubtitle => 'Subtitle sync';

  @override
  String get viewerSyncAudio => 'Audio sync';

  @override
  String get viewerEqAndVolume => 'Equalizer & volume';

  @override
  String get viewerSleepTimer => 'Sleep timer';

  @override
  String get viewerSleepAtEnd => 'At end of video';

  @override
  String get viewerActive => 'Active';

  @override
  String get viewerOff => 'Off';

  @override
  String get viewerLoopOn => 'Repeat this video: on';

  @override
  String get viewerLoop => 'Repeat this video';

  @override
  String get viewerCast => 'Cast to TV';

  @override
  String get viewerSnapshot => 'Capture frame';

  @override
  String get viewerSnapshotHint => 'Saves to Pictures/Nexa Player';

  @override
  String get viewerFrameStep => 'Next frame';

  @override
  String get viewerBackgroundOn => 'Play in background: on';

  @override
  String get viewerBackground => 'Play in background';

  @override
  String get viewerBackgroundHint => 'Keeps the sound playing with the screen off or in another app';

  @override
  String get viewerDecoderSw => 'Decoder: software (SW)';

  @override
  String get viewerDecoderHw => 'Decoder: hardware (HW)';

  @override
  String get viewerDecoderHint => 'Switch if the video stutters or the picture looks wrong';

  @override
  String get viewerSubDelayHint => 'Positive: subtitles appear later. Negative: earlier.';

  @override
  String get viewerAudioDelayHint => 'Delays the sound when it arrives before the picture.';

  @override
  String get viewerTimerPaused => 'Timer: paused';

  @override
  String get viewerTimerOff => 'Timer off';

  @override
  String get viewerStopAtEnd => 'Stops at the end of the video';

  @override
  String viewerStopInMinutes(int minutes) {
    final intl.NumberFormat minutesNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String minutesString = minutesNumberFormat.format(minutes);

    return 'Stops in $minutesString min';
  }

  @override
  String get viewerLooping => 'Repeating this video';

  @override
  String get viewerLoopOff => 'Repeat off';

  @override
  String get viewerBgPlays => 'Plays in background';

  @override
  String get viewerBgPauses => 'Pauses when leaving the app';

  @override
  String get viewerDecoderSoftware => 'Decoder: software';

  @override
  String get viewerDecoderHardware => 'Decoder: hardware';

  @override
  String viewerAbRepeating(String from, String to) {
    return 'Repeating $from → $to';
  }

  @override
  String get viewerAbOff => 'A-B repeat off';

  @override
  String get viewerSnapshotFailed => 'Couldn’t capture';

  @override
  String get viewerFrameSaved => 'Frame saved';

  @override
  String get viewerOpenStreamTitle => 'Open video or audio link';

  @override
  String get viewerStreamLabel => 'https://… (MP4, M3U8, radio)';

  @override
  String get viewerPlayAction => 'Play';

  @override
  String get viewerStreamInvalid => 'Use an http:// or https:// link';

  @override
  String get viewerArchiveProtected => 'Protected archive';

  @override
  String viewerExtractError(String error) {
    return 'Couldn’t extract: $error';
  }

  @override
  String get viewerArchivePasswordProtected => 'Password-protected archive';

  @override
  String get viewerWrongPassword => 'Wrong password';

  @override
  String get viewerExtract => 'Extract';

  @override
  String get viewerOpening => 'Opening…';

  @override
  String get viewerExtractSelectedTitle => 'Extract selected to';

  @override
  String get viewerExtractHere => 'Extract here';

  @override
  String get viewerExtracting => 'Extracting…';

  @override
  String viewerExtractingIn(String path) {
    return 'Extracting to $path';
  }

  @override
  String get viewerClearSelection => 'Clear selection';

  @override
  String get viewerExtractSelectedTo => 'Extract selected to…';

  @override
  String get viewerExtractAll => 'Extract all';

  @override
  String get viewerPasswordProtected => 'Password protected';

  @override
  String get viewerArchiveInvalid => 'Invalid or corrupted archive, or unsupported format';

  @override
  String get viewerEnterPassword => 'Enter password';

  @override
  String get viewerParentFolder => 'Parent folder';

  @override
  String viewerArchiveSummary(String files, String size) {
    return '$files · $size uncompressed';
  }

  @override
  String get viewerArchiveHint => 'Tap to open; long-press to select';

  @override
  String get vaultPasswordTooShort => 'Use at least 8 characters (it can’t be recovered)';

  @override
  String get vaultCreatePasswordTitle => 'Create vault password';

  @override
  String get vaultPasswordTitle => 'Vault password';

  @override
  String get vaultPasswordLabel => 'Password';

  @override
  String get vaultContinue => 'Continue';

  @override
  String get vaultRepeatPassword => 'Repeat the password';

  @override
  String get vaultCreateVault => 'Create vault';

  @override
  String get vaultPasswordsDontMatch => 'Passwords don’t match';

  @override
  String get vaultCreating => 'Creating vault…';

  @override
  String get vaultOpening => 'Opening vault…';

  @override
  String get vaultUseFingerprintTitle => 'Use fingerprint?';

  @override
  String get vaultUseFingerprintMessage =>
      'Unlock the vault with your fingerprint from now on. The password still works.';

  @override
  String get vaultUseFingerprint => 'Use fingerprint';

  @override
  String get vaultNotNow => 'Not now';

  @override
  String get vaultMoveTitle => 'Move to vault?';

  @override
  String vaultMoveOneMessage(String name) {
    return '\"$name\" will be encrypted (AES-256) and removed from here. Only the vault password can bring it back.';
  }

  @override
  String vaultMoveManyMessage(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$countString items will be encrypted (AES-256) and removed from here. Only the vault password can bring them back.',
      one:
          '$countString item will be encrypted (AES-256) and removed from here. Only the vault password can bring it back.',
      zero:
          '$countString items will be encrypted (AES-256) and removed from here. Only the vault password can bring them back.',
    );
    return '$_temp0';
  }

  @override
  String get vaultMove => 'Move';

  @override
  String get vaultEncrypting => 'Encrypting…';

  @override
  String vaultFilesInVault(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString files in the vault',
      one: '$countString file in the vault',
      zero: '$countString files in the vault',
    );
    return '$_temp0';
  }

  @override
  String get vaultOpeningFile => 'Opening…';

  @override
  String get vaultRestoring => 'Restoring…';

  @override
  String vaultRestoredIn(String path) {
    return 'Restored to $path';
  }

  @override
  String get vaultDeleteTitle => 'Delete from vault?';

  @override
  String vaultDeleteMessage(String name) {
    return '\"$name\" will be deleted forever.';
  }

  @override
  String get vaultDeleteAction => 'Delete';

  @override
  String get vaultRestoreOriginal => 'Restore to original location';

  @override
  String get vaultDeleteFromVault => 'Delete from vault';

  @override
  String get vaultTitle => 'Vault';

  @override
  String get vaultLock => 'Lock';

  @override
  String get vaultLocked => 'Vault locked';

  @override
  String get vaultEncrypted => 'Encrypted vault';

  @override
  String get vaultLockedMessage => 'Enter the password to see your protected files.';

  @override
  String get vaultIntroMessage => 'Keep photos and documents with AES-256 encryption.';

  @override
  String get vaultUnlock => 'Unlock';

  @override
  String get vaultEmpty => 'Vault is empty';

  @override
  String get vaultEmptyMessage => 'In Files, select items and tap More › Move to vault.';

  @override
  String get vaultFingerprintOn => 'Fingerprint enabled for the vault';

  @override
  String get vaultFingerprintOff => 'Fingerprint disabled';

  @override
  String get vaultDisableFingerprint => 'Disable fingerprint';

  @override
  String get vaultUnlockWithFingerprint => 'Unlock with fingerprint';

  @override
  String get vaultBiometricReason => 'Unlock the Nexa Files vault';

  @override
  String get netBackupNeedServer => 'Add a server in Network first (SFTP, WebDAV, S3…).';

  @override
  String get netBackupPickFolder => 'Folder to back up';

  @override
  String get netBackupScheduled => 'Backup scheduled';

  @override
  String get netBackupRemoveTitle => 'Remove this backup?';

  @override
  String get netBackupRemoveMessage => 'Files already uploaded stay on the server.';

  @override
  String netPasswordFor(String server) {
    return 'Password for $server';
  }

  @override
  String get netPassword => 'Password';

  @override
  String get netConnecting => 'Connecting…';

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

    return '$doneString of $totalString · $name';
  }

  @override
  String get netCancelled => 'Canceled';

  @override
  String netFailedWith(String error) {
    return 'Failed: $error';
  }

  @override
  String get netAutoBackupTitle => 'Auto backup';

  @override
  String get netNewBackup => 'New backup';

  @override
  String get netNoBackups => 'No backups yet';

  @override
  String get netNoBackupsMessage =>
      'Automatically upload photos, videos or documents to your own server. Only sends what isn’t there yet and never deletes anything.';

  @override
  String get netWifiOnlySuffix => ' · Wi-Fi only';

  @override
  String get netNeverRun => 'Hasn’t run yet';

  @override
  String netLastRun(String date, String result) {
    return 'Last: $date · $result';
  }

  @override
  String get netRunNow => 'Run now';

  @override
  String get netDaily => 'Daily';

  @override
  String get netWeekly => 'Weekly';

  @override
  String netEveryHours(int hours) {
    final intl.NumberFormat hoursNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String hoursString = hoursNumberFormat.format(hours);

    return 'Every $hoursString h';
  }

  @override
  String get netServer => 'Server';

  @override
  String get netServerFolder => 'Folder on server';

  @override
  String get netWifiOnly => 'Wi-Fi only';

  @override
  String netCastSearchFailed(String error) {
    return 'Search failed: $error';
  }

  @override
  String get netCastTitle => 'Cast to TV';

  @override
  String get netSearchAgain => 'Search again';

  @override
  String get netCastConnecting => 'Connecting to TV…';

  @override
  String get netCastSearching => 'Looking for TVs on the network…';

  @override
  String get netCastNoTv => 'No TV found';

  @override
  String get netCastNoTvMessage =>
      'The TV must be on, on the same Wi-Fi network, and have DLNA/\"Media sharing\" enabled.';

  @override
  String get netBack10 => 'Back 10 s';

  @override
  String get netPause => 'Pause';

  @override
  String get netPlay => 'Play';

  @override
  String get netForward30 => 'Forward 30 s';

  @override
  String get netStopCasting => 'Stop casting';

  @override
  String get netFtpNoticeTitle => 'FTP server running';

  @override
  String get netStop => 'Stop';

  @override
  String get netFtpNeedWifi => 'Connect to a Wi-Fi network to use FTP.';

  @override
  String netCouldNotStart(String error) {
    return 'Couldn’t start: $error';
  }

  @override
  String netFtpPortBusy(String port) {
    return 'Port $port is busy or unavailable. Choose another in Settings > FTP server.';
  }

  @override
  String get netFtpPickRoot => 'FTP server folder';

  @override
  String get netUseThisFolder => 'Use this folder';

  @override
  String netCopiedLabel(String label) {
    return '$label copied';
  }

  @override
  String get netFtpTitle => 'FTP server';

  @override
  String netFtpIntro(String folder) {
    return 'Access \"$folder\" from Windows File Explorer, FileZilla or another FTP client on the same network.';
  }

  @override
  String get netAddress => 'Address';

  @override
  String get netUser => 'User';

  @override
  String get netStopServer => 'Stop server';

  @override
  String get netStartServer => 'Start server';

  @override
  String get netSharedFolder => 'Shared folder';

  @override
  String get netChange => 'Change';

  @override
  String get netTrustedOnly => 'Use only on a trusted network';

  @override
  String get netFtpWarning =>
      'FTP isn’t encrypted. Without a fixed password in Settings, the password changes on every start. The server stops when you leave this screen.';

  @override
  String get netScanTitle => 'Scan network';

  @override
  String get netUnreachable => 'Couldn’t connect. Check that the device is on and on the same network.';

  @override
  String get netSendTo => 'Send to';

  @override
  String get netSearching => 'Searching…';

  @override
  String get netTapServiceToAdd => 'Tap a service to add it';

  @override
  String get netFolderGone => 'The folder no longer exists';

  @override
  String get netHistoryTitle => 'Transfer history';

  @override
  String get netHistoryEmpty => 'Nothing sent or received yet';

  @override
  String netSentTo(String peer) {
    return 'Sent to $peer';
  }

  @override
  String netReceivedFrom(String peer) {
    return 'Received from $peer';
  }

  @override
  String get netMore => 'More';

  @override
  String get netDeleteRecord => 'Delete record';

  @override
  String get netSyncTitle => 'Sync folders';

  @override
  String get netSyncLocalHint => 'Folder open in Files';

  @override
  String get netSyncRemoteHint => 'Current server folder';

  @override
  String get netSyncNote => 'Only copies what’s missing on the other side. Nothing is deleted or overwritten.';

  @override
  String get netCompare => 'Compare';

  @override
  String get netSyncComparing => 'Comparing folders…';

  @override
  String get netSyncUpToDate => 'All up to date: nothing to copy.';

  @override
  String netSyncToUpload(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString to upload';
  }

  @override
  String netSyncToDownload(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString to download';
  }

  @override
  String get netAndSeparator => ' and ';

  @override
  String netSyncConflicts(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString differ in size on each side (kept).',
      one: '$countString differs in size on each side (kept).',
      zero: '$countString differ in size on each side (kept).',
    );
    return '$_temp0';
  }

  @override
  String netSyncCompareFailed(String error) {
    return 'Compare failed: $error';
  }

  @override
  String get netSyncDone => 'Sync complete.';

  @override
  String netSyncDoneWithFailures(int count, String names) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Finished with $countString failures: $names',
      one: 'Finished with $countString failure: $names',
      zero: 'Finished with $countString failures: $names',
    );
    return '$_temp0';
  }

  @override
  String get netSync => 'Sync';

  @override
  String get netNearbyTitle => 'Send to device';

  @override
  String get netShareNexa => 'Share Nexa';

  @override
  String get netHistory => 'History';

  @override
  String get netSend => 'Send';

  @override
  String get netReceive => 'Receive';

  @override
  String netWaitingAccept(String peer) {
    return 'Waiting for $peer to accept…';
  }

  @override
  String netConfirmCode(String code) {
    return 'Confirmation code: $code\nCheck that both devices show the same code.';
  }

  @override
  String netSendingTo(String peer) {
    return 'Sending to $peer';
  }

  @override
  String netTransferProgress(String name, String done, String total) {
    return '$name · $done of $total';
  }

  @override
  String get netSendCancelled => 'Transfer canceled';

  @override
  String netSendFailed(String error) {
    return 'Transfer failed: $error';
  }

  @override
  String get netNearbyHint =>
      'On the other device, open Nexa and go to Send to device → Receive, on the same Wi-Fi network.';

  @override
  String get netNoFilesChosenHint => 'Tap a type above, or select items in Files and use More → Send to device.';

  @override
  String netAndMore(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'and $countString more…';
  }

  @override
  String get netReceivingFiles => 'Receiving files';

  @override
  String netReceivedCount(int count, String peer) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Received $countString from $peer';
  }

  @override
  String netNotVisible(String error) {
    return 'Couldn’t become visible on the network: $error';
  }

  @override
  String netReceiveTitle(String peer) {
    return 'Receive from $peer?';
  }

  @override
  String get netAccept => 'Accept';

  @override
  String get netDecline => 'Decline';

  @override
  String netReceivingFrom(String peer) {
    return 'Receiving from $peer…';
  }

  @override
  String get netPreparing => 'Getting ready…';

  @override
  String netVisibleAs(String name) {
    return 'Visible as \"$name\"';
  }

  @override
  String netReceiveHint(String folder) {
    return 'Keep this screen open. You confirm each transfer before receiving it.\nFiles go to $folder.';
  }

  @override
  String get netWifiNoticeApp => 'Sharing Nexa over Wi-Fi';

  @override
  String get netWifiNotice => 'Wi-Fi sharing is on';

  @override
  String get netApkNotFound => 'App APK not found';

  @override
  String get netWifiNeeded => 'Connect to a Wi-Fi network to share.';

  @override
  String get netWifiTitle => 'Transfer over Wi-Fi';

  @override
  String get netWifiIntroApp =>
      'Send the Nexa installer to a phone that doesn’t have the app yet. It scans the QR code on the same Wi-Fi network, downloads the APK and installs it.';

  @override
  String netWifiIntro(String folder) {
    return 'Share \"$folder\" with any computer or phone on the same network.';
  }

  @override
  String get netWifiScanQr => 'Scan the QR code or open this in the other phone’s browser:';

  @override
  String get netWifiOpenBrowser => 'Open this in the other device’s browser:';

  @override
  String get netAddressCopied => 'Address copied';

  @override
  String get netCopyAddress => 'Copy address';

  @override
  String get netStopSharing => 'Stop sharing';

  @override
  String get netStartSharing => 'Start sharing';

  @override
  String get netPrivate => 'Private by default';

  @override
  String get netPrivateHint =>
      'The address gets a new random code on every start, only works on your network, and the server stops when you leave this screen.';

  @override
  String get netNoScreenLock => 'This device has no screen lock: servers open without unlocking.';

  @override
  String get netUnlockReason => 'Unlock to open the server';

  @override
  String get netUnlockCancelled => 'Unlock canceled';

  @override
  String netConnectFailed(String error) {
    return 'Couldn’t connect: $error';
  }

  @override
  String get netTitle => 'Network';

  @override
  String get netAddServer => 'Add server';

  @override
  String get netSectionTransfer => 'Transfer and back up';

  @override
  String get netNearbySubtitle => 'To another phone or PC with Nexa, on the same Wi-Fi network.';

  @override
  String get netAutoBackupSubtitle => 'Automatically uploads photos and folders to your own server.';

  @override
  String get netFtpSubtitle => 'Open the folder in Windows Explorer or FileZilla.';

  @override
  String get netSectionServers => 'Servers and clouds';

  @override
  String get netNoServers => 'No saved servers';

  @override
  String get netNoServersHint => 'Connect a PC, NAS or cloud via SFTP, WebDAV (Nextcloud), SMB, FTP or S3.';

  @override
  String get netServerOptions => 'Server options';

  @override
  String get netPasswordForgotten => 'Password forgotten';

  @override
  String get netEdit => 'Edit';

  @override
  String get netForgetPassword => 'Forget password';

  @override
  String get netPasswordNote =>
      'After the first connection, the password is kept in the system’s encrypted storage; use \"Forget password\" to delete it. SMB support is still experimental.';

  @override
  String get netWifiSubtitle => 'Open the current Files folder in your PC’s browser, no cable needed.';

  @override
  String get netHostChangedTitle => 'The server’s identity has changed';

  @override
  String netHostChangedMessage(String expected, String received) {
    return 'The connection was blocked. This happens when a server is reinstalled, but it could also be someone impersonating it.\n\nExpected: $expected\nReceived: $received\n\nIf the change is legitimate, remove the server and add it again.';
  }

  @override
  String get netGotIt => 'Got it';

  @override
  String netFirstConnection(String host) {
    return 'First connection to $host';
  }

  @override
  String netCheckFingerprint(String fingerprint) {
    return 'Check that the fingerprint below is your server’s:\n\n$fingerprint\n\nWe only ask the first time. If it ever changes, the connection is blocked.';
  }

  @override
  String get netTrustConnect => 'Trust and connect';

  @override
  String get netPresetNextcloud => 'https://YOUR-SERVER/remote.php/dav/files/USERNAME/';

  @override
  String get netPresetR2 => 'https://ACCOUNT-ID.r2.cloudflarestorage.com/BUCKET';

  @override
  String get netNewServer => 'New server';

  @override
  String get netEditServer => 'Edit server';

  @override
  String get netSftpHint => 'Linux servers, Raspberry Pi, NAS and VPS (SSH). Encrypted.';

  @override
  String get netWebdavHint => 'Nextcloud, ownCloud, NAS and WebDAV services. Use https.';

  @override
  String get netSmbHint => 'Windows shared folders (experimental).';

  @override
  String get netFtpPlainHint => 'Plain FTP.';

  @override
  String get netFtpTlsHint => 'FTP over TLS: encrypted, but the server certificate isn’t verified.';

  @override
  String get netS3Hint => 'Amazon S3, Cloudflare R2, Backblaze B2, Wasabi or MinIO. User = access key.';

  @override
  String get netGdriveHint => 'Saving opens the sign-in page for your Google account.';

  @override
  String get netAddressWebdav => 'WebDAV address (e.g., https://cloud.com/remote.php/dav/files/user/)';

  @override
  String get netAddressS3 => 'Address (e.g., s3.us-east-1.amazonaws.com or …/my-bucket)';

  @override
  String get netAddressExample => 'Address (e.g., 192.168.0.10)';

  @override
  String netPortDefault(String port) {
    return 'Port (default $port)';
  }

  @override
  String get netAccessKey => 'Access Key ID';

  @override
  String get netEncryption => 'Encryption';

  @override
  String get netEncryptionNone => 'None';

  @override
  String get netTlsExplicit => 'Explicit TLS (FTPES)';

  @override
  String get netTlsImplicit => 'Implicit TLS (FTPS)';

  @override
  String get netActiveMode => 'Active mode';

  @override
  String get netActiveModeHint => 'Use only if passive mode (default) doesn’t list the folders.';

  @override
  String get netDomain => 'Domain or workgroup (optional)';

  @override
  String get netKeyLogin => 'Sign in with a private key';

  @override
  String get netKeyLoginHint => 'PEM or OpenSSH file (id_rsa, id_ed25519…).';

  @override
  String get netKeyChosen => 'Key selected';

  @override
  String get netKeySaved => 'Key saved in secure storage';

  @override
  String get netKeyNone => 'No key selected';

  @override
  String get netChoose => 'Choose…';

  @override
  String get netNickname => 'Nickname (optional)';

  @override
  String netKeySaveFailed(String error) {
    return 'Couldn’t save the key in secure storage: $error';
  }

  @override
  String get netKeyFileTitle => 'Private key file';

  @override
  String get netKeyTooLarge => 'too large to be a key';

  @override
  String netKeyInvalid(String error) {
    return 'This file isn’t an SSH private key (PEM or OpenSSH): $error';
  }

  @override
  String netGoogleLoginFailed(String error) {
    return 'Couldn’t sign in to Google: $error';
  }

  @override
  String get netGoogleOneAccount =>
      'On Android, Nexa uses one Google account at a time. Remove the current one to switch.';

  @override
  String netDriveFailed(String error) {
    return 'Couldn’t access Google Drive: $error';
  }

  @override
  String get netKeyPasswordTitle => 'Private key passphrase';

  @override
  String get netKeyPassword => 'Key passphrase';

  @override
  String get netConnect => 'Connect';

  @override
  String get netSecretKey => 'Secret key';

  @override
  String get netAccessPassword => 'Access password';

  @override
  String get netPasswordOptional => 'Password (leave blank if none)';

  @override
  String netErrorWith(String error) {
    return 'Error: $error';
  }

  @override
  String netDownloadedTo(String folder) {
    return 'Downloaded to $folder';
  }

  @override
  String netOpeningName(String name) {
    return 'Opening $name';
  }

  @override
  String get netFileChangedTitle => 'The file was changed. Upload the new version to the server?';

  @override
  String netFileChangedMessage(String name, String folder) {
    return '$name will be replaced in $folder.';
  }

  @override
  String get netUpload => 'Upload';

  @override
  String get netNewVersionSent => 'New version uploaded';

  @override
  String get netCopyFirst => 'Copy files in the Files tab and come back here to upload them.';

  @override
  String netFilesUploaded(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString files uploaded',
      one: '$countString file uploaded',
      zero: '$countString files uploaded',
    );
    return '$_temp0';
  }

  @override
  String get netNewRemoteFolder => 'New remote folder';

  @override
  String get netCreate => 'Create';

  @override
  String get netFolderCreated => 'Folder created';

  @override
  String get netRenamed => 'Renamed';

  @override
  String get netDeleteRemoteTitle => 'Delete from server?';

  @override
  String get netDeleted => 'Deleted';

  @override
  String get netUploadCopied => 'Upload copied files';

  @override
  String get netSyncWithOpen => 'Sync with the folder open in Files';

  @override
  String get netServerError => 'Server error';

  @override
  String get netOpenInOther => 'Open in another app';

  @override
  String get netDownload => 'Download';

  @override
  String get browserNoPermission => 'No permission to open this folder.';

  @override
  String browserCannotOpen(String message) {
    return 'Couldn’t open: $message';
  }

  @override
  String get browserCreate => 'Create';

  @override
  String get browserFilterHint => 'Filter this folder…';

  @override
  String get browserSearchSubfolders => 'Search name in subfolders';

  @override
  String get browserSearchContent => 'Search inside text files';

  @override
  String get browserSearch => 'Search';

  @override
  String get browserViewMode => 'View mode';

  @override
  String get browserMoreOptions => 'More options';

  @override
  String get browserForward => 'Forward';

  @override
  String get browserRecentFolders => 'Recent folders';

  @override
  String get browserNewWindow => 'New window';

  @override
  String browserWindowsCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Windows ($countString)';
  }

  @override
  String get browserRemoveBookmark => 'Remove from bookmarks';

  @override
  String get browserAddBookmark => 'Add to bookmarks';

  @override
  String get browserShowHidden => 'Show hidden';

  @override
  String get browserClipboard => 'Clipboard';

  @override
  String get browserSelectAll => 'Select all';

  @override
  String get browserInvertSelection => 'Invert selection';

  @override
  String get browserNoRecentFolders => 'No folders visited yet';

  @override
  String get browserNewFolder => 'New folder';

  @override
  String get browserNewTextFile => 'New text file';

  @override
  String get browserNewWordDoc => 'New Word document (.docx)';

  @override
  String get browserNewDocument => 'New document';

  @override
  String get browserNewDocumentFileName => 'Document.docx';

  @override
  String get browserGoToParent => 'Go to parent folder';

  @override
  String get browserEmptyFolder => 'Empty folder';

  @override
  String get browserNothingFound => 'Nothing found in this folder';

  @override
  String get browserWindows => 'Windows';

  @override
  String browserPasteToMove(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items to move',
      one: '$countString item to move',
      zero: '$countString items to move',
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
      other: '$countString items to copy',
      one: '$countString item to copy',
      zero: '$countString items to copy',
    );
    return '$_temp0';
  }

  @override
  String get browserPasteHere => 'Paste here';

  @override
  String get browserSortDate => 'Date';

  @override
  String get browserSortType => 'Type';

  @override
  String get browserSort => 'Sort';

  @override
  String get browserSortDescending => 'Descending order';

  @override
  String get browserCut => 'Cut';

  @override
  String get browserSend => 'Send';

  @override
  String get browserMore => 'More';

  @override
  String get browserPlayInOrder => 'Play in order';

  @override
  String get videoNewBadge => 'NEW';

  @override
  String get musicArtists => 'Artists';

  @override
  String get musicAlbums => 'Music albums';

  @override
  String get musicUnknown => 'Unknown';

  @override
  String get musicPlayAll => 'Play all';

  @override
  String get musicEmpty => 'No music found';

  @override
  String musicSongs(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count songs', one: '1 song');
    return '$_temp0';
  }

  @override
  String get browserSelectRange => 'Select range';

  @override
  String get browserSelectRangeHint => 'Selects everything between the first and last selected';

  @override
  String get browserSendToDevice => 'Send to device';

  @override
  String get browserBatchRename => 'Batch rename';

  @override
  String get browserCompressZip7z => 'Compress (ZIP/7z)';

  @override
  String get browserMergePdfs => 'Merge PDFs';

  @override
  String get browserMergeVideos => 'Merge videos';

  @override
  String get browserInListOrder => 'In list order';

  @override
  String get browserImagesToPdf => 'Create PDF from images';

  @override
  String get browserMoveToVault => 'Move to vault';

  @override
  String get browserHideFromList => 'Hide from list';

  @override
  String get browserHideFromListHint => 'Hides it from the browser without renaming';

  @override
  String get browserPinned => 'Pinned';

  @override
  String get browserOptions => 'Options';

  @override
  String get browserFullStorageAnalysis => 'Full storage analysis';

  @override
  String get browserClipboardHint => 'Tap a set to paste it into this folder';

  @override
  String get browserClipCut => 'Cut';

  @override
  String get browserClipCopied => 'Copied';

  @override
  String get browserClipGone => 'These items no longer exist in their original location';

  @override
  String get browserPasteIntoItself => 'Can’t paste a folder into itself';

  @override
  String get browserMoveToTitle => 'Move to';

  @override
  String get browserCopyToTitle => 'Copy to';

  @override
  String get browserMoveHere => 'Move here';

  @override
  String get browserCopyHere => 'Copy here';

  @override
  String get browserPutIntoItself => 'Can’t put a folder inside itself';

  @override
  String get browserAlreadyHere => 'Already in this folder';

  @override
  String browserHiddenMarked(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items marked — hidden when \"Show hidden\" is off',
      one: '$countString item marked — hidden when \"Show hidden\" is off',
      zero: '$countString items marked — hidden when \"Show hidden\" is off',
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
      other: '$countString items hidden from the list · Settings › Hidden items',
      one: '$countString item hidden from the list · Settings › Hidden items',
      zero: '$countString items hidden from the list · Settings › Hidden items',
    );
    return '$_temp0';
  }

  @override
  String get browserPathCopied => 'Path copied';

  @override
  String get browserExtractTo => 'Extract to';

  @override
  String get browserExtractHere => 'Extract here';

  @override
  String browserSetAsFailed(String message) {
    return 'Couldn’t open \"Set as\": $message';
  }

  @override
  String get browserNoShortcuts => 'This device’s launcher doesn’t support shortcuts';

  @override
  String get browserOpenAsText => 'Text';

  @override
  String get browserOpenAsImage => 'Image';

  @override
  String get browserOpenAsVideo => 'Video';

  @override
  String get browserOpenAsAudio => 'Audio';

  @override
  String get browserOpenAsOtherApp => 'Another app…';

  @override
  String get browserApkNotInstalled => 'Not installed';

  @override
  String get browserApkInstalled => 'Installed';

  @override
  String browserApkInstalledVersion(String version) {
    return 'Installed ($version)';
  }

  @override
  String get browserCloseOthers => 'Close others';

  @override
  String get browserStartupWindows => 'Windows at startup';

  @override
  String get browserStartupKeepSnack => 'These windows open when the app starts';

  @override
  String get browserStartupLastSnack => 'On startup, reopens the windows from last time';

  @override
  String get browserStartupKeep => 'Open these windows at startup';

  @override
  String get browserStartupLast => 'Reopen last session’s windows at startup';

  @override
  String get browserCloseWindow => 'Close window';

  @override
  String get browserKeyboardShortcuts => 'Keyboard shortcuts';

  @override
  String get browserKeyDeleteForever => 'Delete without using the trash';

  @override
  String get browserKeySwitchWindow => 'Next / previous window';

  @override
  String get browserKeyClearSelection => 'Clear selection or close search';

  @override
  String get browserKeyOpenSelected => 'Open the selected item';

  @override
  String get browserKeyClickSelect => 'Ctrl+click selects one by one; Shift+click selects a range';

  @override
  String get browserKeyMouseButtons => 'Mouse side buttons: back and forward';

  @override
  String get browserKeyDrop => 'Drag files from your system here to copy them';

  @override
  String get browserDropHere => 'Drop to copy into this folder';

  @override
  String get browserDetailType => 'Type';

  @override
  String get browserDetailFolder => 'Folder';

  @override
  String get browserDetailContains => 'Contains';

  @override
  String browserAndJoin(String first, String second) {
    return '$first and $second';
  }

  @override
  String browserFilesInSubfolders(String files, String subfolders) {
    return '$files in $subfolders';
  }

  @override
  String get browserDetailModified => 'Modified';

  @override
  String get browserAnalyzeFolder => 'Analyze folder';

  @override
  String get browserDetailSelected => 'Selected';

  @override
  String get browserDetailTotalSize => 'Total size';

  @override
  String get browserDetailInTotal => 'In total';

  @override
  String get browserDetailPath => 'Path';

  @override
  String get browserCalculating => 'Calculating…';

  @override
  String get browserUnavailable => 'Unavailable';

  @override
  String get browserDetailCreated => 'Created';

  @override
  String get browserDetailAccessed => 'Last accessed';

  @override
  String get browserPermRead => 'Read';

  @override
  String get browserPermNoRead => 'No read';

  @override
  String get browserPermWrite => 'write';

  @override
  String get browserPermReadOnly => 'read-only';

  @override
  String get browserPermHidden => 'hidden';

  @override
  String get browserDetailPermissions => 'Permissions';

  @override
  String get browserChecking => 'Checking…';

  @override
  String get browserDetailPhoto => 'Photo';

  @override
  String get browserDetailResolution => 'Resolution';

  @override
  String get browserDetailPhotoDate => 'Date taken';

  @override
  String get browserDetailMake => 'Make';

  @override
  String get browserDetailModel => 'Model';

  @override
  String get browserDetailLocation => 'Location';

  @override
  String get browserPhotoLocationWarning =>
      'This photo contains the location where it was taken. Anyone who gets the file can see it.';

  @override
  String get browserDetailDuration => 'Duration';

  @override
  String get browserDetailVideoCodec => 'Video codec';

  @override
  String get browserDetailAudioCodec => 'Audio codec';

  @override
  String get browserDetailApp => 'App';

  @override
  String get browserDetailVersion => 'Version';

  @override
  String get browserDetailPackage => 'Package';

  @override
  String browserDetailYesVersion(String version) {
    return 'Yes (version $version)';
  }

  @override
  String get browserNoAppToOpen => 'No installed app can open this file type';

  @override
  String browserCannotReadFolder(String message) {
    return 'Couldn’t read the folder: $message';
  }

  @override
  String get browserNothingToShare => 'Nothing to share: the folder is empty';

  @override
  String browserTooManyToShare(int limit) {
    return 'More than $limit files is too many to share at once. Compress the folder or use \"Send to device\".';
  }

  @override
  String get browserNewNoteFileName => 'note.txt';

  @override
  String browserQuotedName(String name) {
    return '\"$name\"';
  }

  @override
  String get browserTrashConfirmTitle => 'Move to trash?';

  @override
  String get browserDeleteConfirmTitle => 'Delete permanently?';

  @override
  String browserTrashConfirmBody(String what) {
    return '$what can be restored from the Trash.';
  }

  @override
  String browserDeleteConfirmBody(String what) {
    return '$what will be deleted forever.';
  }

  @override
  String get browserMove => 'Move';

  @override
  String browserMovedToTrash(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items moved to trash',
      one: '$countString item moved to trash',
      zero: '$countString items moved to trash',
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
      other: '$countString items deleted',
      one: '$countString item deleted',
      zero: '$countString items deleted',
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
      other: '$countString items already exist here',
      one: '$countString item already exists here',
      zero: '$countString items already exist here',
    );
    return '$_temp0';
  }

  @override
  String get browserKeepBoth => 'Keep both';

  @override
  String get browserKeepBothHint => 'New ones get \" (1)\" added to the name';

  @override
  String get browserSkipDuplicates => 'Skip duplicates';

  @override
  String get browserArchiveDefaultName => 'Files';

  @override
  String get browserCompressing => 'Compressing…';

  @override
  String browserPasswordArchiveCreated(String format) {
    return 'Password-protected $format (AES-256) created';
  }

  @override
  String get browserPasswordTooShort => 'The password needs at least 4 characters';

  @override
  String get browserPasswordsMismatch => 'Passwords don’t match';

  @override
  String get browserZipHint => 'Opens on any device, no extra app needed.';

  @override
  String get browser7zHint => 'Smaller files (LZMA2). Needs 7-Zip or similar to open.';

  @override
  String get browserTarHint => 'Bundles without compressing; common on Linux and in backups.';

  @override
  String get browserCompression => 'Compression';

  @override
  String get browserProtectWithPassword => 'Protect with password';

  @override
  String get browserAesEncryption => 'AES-256 encryption';

  @override
  String get browserPassword => 'Password';

  @override
  String get browserRepeatPassword => 'Repeat password';

  @override
  String get browserExtracting => 'Extracting…';

  @override
  String browserExtractedTo(String path) {
    return 'Extracted to $path';
  }

  @override
  String browserCannotExtract(String error) {
    return 'Couldn’t extract: $error';
  }

  @override
  String get browserPasswordProtected => 'Password-protected archive';

  @override
  String get browserWrongPassword => 'Wrong password';

  @override
  String get browserExtract => 'Extract';

  @override
  String get browserInProgress => 'In progress…';

  @override
  String browserErrorWith(String error) {
    return 'Error: $error';
  }

  @override
  String get browserOpenInNewTab => 'Open in new tab';

  @override
  String get browserOpenWith => 'Open with…';

  @override
  String get browserCopyPath => 'Copy path';

  @override
  String get compareTitle => 'Compare folders';

  @override
  String get compareWith => 'Compare with…';

  @override
  String get compareWithHint => 'See what\'s missing or changed in the other folder';

  @override
  String get comparePickTitle => 'Compare with which folder?';

  @override
  String get compareNested => 'One folder is inside the other. Pick two separate folders.';

  @override
  String compareReading(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Reading the folders… $countString items',
      one: 'Reading the folders… $countString item',
      zero: 'Reading the folders…',
    );
    return '$_temp0';
  }

  @override
  String get compareCheckingContent => 'Checking contents byte by byte. Large folders can take a while.';

  @override
  String get compareIdentical => 'The folders match';

  @override
  String compareSame(int count, String size) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString matching files ($size)',
      one: '$countString matching file ($size)',
      zero: 'No matching files',
    );
    return '$_temp0';
  }

  @override
  String get compareBySize => 'Compared by name and size. To be sure no copy is corrupted, check the contents.';

  @override
  String get compareByContent => 'Contents checked byte by byte.';

  @override
  String get compareCheckContent => 'Check contents';

  @override
  String compareOnlyIn(String name) {
    return 'Only in $name';
  }

  @override
  String get compareDifferent => 'Same name, different content';

  @override
  String get compareDifferentHint =>
      'These are never copied or replaced. Tap to open the folder and decide which to keep.';

  @override
  String compareCopyTo(String name) {
    return 'Copy to $name';
  }

  @override
  String get compareCopyConfirmTitle => 'Copy what\'s missing?';

  @override
  String compareCopyConfirm(int count, String size, String name) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString files ($size) go to $name. Nothing is replaced or deleted.',
      one: '$countString file ($size) goes to $name. Nothing is replaced or deleted.',
      zero: 'Nothing to copy.',
    );
    return '$_temp0';
  }

  @override
  String compareNoSpace(String need, String free) {
    return 'Not enough space: needs $need, $free free';
  }

  @override
  String get compareCopyStarted => 'Copying. The comparison refreshes when it\'s done.';

  @override
  String compareFailed(String error) {
    return 'Couldn\'t compare: $error';
  }

  @override
  String compareTargetGone(String path) {
    return 'This folder no longer exists: $path';
  }

  @override
  String get browserOpenAs => 'Open as…';

  @override
  String get browserAddToPlaylist => 'Add to playlist';

  @override
  String get browserSetAsRingtone => 'Set as ringtone';

  @override
  String get browserAddToHomeScreen => 'Add to home screen';

  @override
  String get browserSearchWeb => 'Search the web';

  @override
  String get browserEditImage => 'Edit image';

  @override
  String get browserSetAs => 'Set as…';

  @override
  String get browserSetAsHint => 'Wallpaper, contact photo';

  @override
  String get browserEditVideo => 'Edit video';

  @override
  String get browserCastToTv => 'Cast to TV';

  @override
  String get browserViewContents => 'View contents';

  @override
  String get browserExtractToEllipsis => 'Extract to…';

  @override
  String get browserUnpinFromTop => 'Unpin from top';

  @override
  String get browserPinToTop => 'Pin to top';

  @override
  String browserNotFound(String path) {
    return 'Not found: $path';
  }

  @override
  String appsCannotInstall(String error) {
    return 'Couldn’t install: $error';
  }

  @override
  String get appsNoBackups => 'No backups';

  @override
  String appsNoBackupsHint(String path) {
    return 'Saved APKs are kept in $path';
  }

  @override
  String appsBackupsIn(int count, String path) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString backups in $path',
      one: '$countString backup in $path',
      zero: '$countString backups in $path',
    );
    return '$_temp0';
  }

  @override
  String get appsInstall => 'Install';

  @override
  String appsLeftoverTitle(String name) {
    return 'Delete folders left by $name?';
  }

  @override
  String appsLeftoverBody(String folders) {
    return 'The app was removed but left behind:\n$folders';
  }

  @override
  String get appsErase => 'Delete';

  @override
  String appsFoldersDeleted(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString folders deleted',
      one: '$countString folder deleted',
      zero: '$countString folders deleted',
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
      other: '$countString folders deleted; Android blocked deleting $failedString',
      one: '$countString folder deleted; Android blocked deleting $failedString',
      zero: '$countString folders deleted; Android blocked deleting $failedString',
    );
    return '$_temp0';
  }

  @override
  String get appsRemovedApps => 'removed apps';

  @override
  String appsSaving(String name) {
    return 'Saving $name…';
  }

  @override
  String appsBackupSavedTo(String path) {
    return 'Backup saved to $path';
  }

  @override
  String get appsOpenFolder => 'Open folder';

  @override
  String appsCannotSaveApk(String error) {
    return 'Couldn’t save the APK: $error';
  }

  @override
  String appsCannotUninstall(String error) {
    return 'Couldn’t uninstall: $error';
  }

  @override
  String appsBackupsSavedTo(int count, String path) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString backups saved to $path',
      one: '$countString backup saved to $path',
      zero: '$countString backups saved to $path',
    );
    return '$_temp0';
  }

  @override
  String get appsSystemCannotUninstall => 'System apps can’t be uninstalled.';

  @override
  String appsUninstallTitle(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Uninstall $countString apps?',
      one: 'Uninstall $countString app?',
      zero: 'Uninstall $countString apps?',
    );
    return '$_temp0';
  }

  @override
  String get appsUninstallBody => 'Android will ask you to confirm each one.';

  @override
  String get appsUninstall => 'Uninstall';

  @override
  String appsVersion(String version) {
    return 'Version $version';
  }

  @override
  String appsParts(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString parts',
      one: '$countString part',
      zero: '$countString parts',
    );
    return '$_temp0';
  }

  @override
  String get appsBackupApk => 'Back up APK';

  @override
  String appsSavesTo(String path) {
    return 'Saves to $path';
  }

  @override
  String get appsSplitHint => 'Split app: saves an .apks file';

  @override
  String get appsShareApk => 'Share APK';

  @override
  String get appsSystemDetails => 'System app info';

  @override
  String get appsSystemDetailsHint => 'Permissions, storage, force stop';

  @override
  String get appsClearSelection => 'Clear selection';

  @override
  String get appsTitle => 'Apps';

  @override
  String get appsBackupApks => 'Back up APKs';

  @override
  String get appsSortFilter => 'Sort and filter';

  @override
  String get appsRecentlyUpdated => 'Recently updated';

  @override
  String get appsShowSystem => 'Show system apps';

  @override
  String get appsTabInstalled => 'Installed';

  @override
  String get appsTabBackups => 'Backups';

  @override
  String get appsSearch => 'Search apps';

  @override
  String get appsCannotList => 'Couldn’t list apps';

  @override
  String appsSummary(int count, String size) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString apps · $size in APKs',
      one: '$countString app · $size in APKs',
      zero: '$countString apps · $size in APKs',
    );
    return '$_temp0';
  }

  @override
  String get appsSystem => 'System';

  @override
  String get editorCut => 'Cut';

  @override
  String get editorPaste => 'Paste';

  @override
  String get editorSelectAll => 'Select all';

  @override
  String get editorFind => 'Find';

  @override
  String get editorFindRegex => 'Find (regex)';

  @override
  String get editorMatchCase => 'Match case';

  @override
  String get editorRegex => 'Regular expression';

  @override
  String get editorPrevious => 'Previous';

  @override
  String get editorNext => 'Next';

  @override
  String get editorReplaceWith => 'Replace with';

  @override
  String get editorReplaceWithRegex => 'Replace with (\$1, \$&)';

  @override
  String get editorReplaceAll => 'All';

  @override
  String editorOpenDocFailed(String error) {
    return 'Couldn’t open the document: $error';
  }

  @override
  String editorSavedTo(String path) {
    return 'Saved to $path';
  }

  @override
  String editorSaveFailed(String error) {
    return 'Couldn’t save: $error';
  }

  @override
  String get editorDiscardTitle => 'Discard changes?';

  @override
  String get editorDiscardMessage => 'Unsaved changes will be lost.';

  @override
  String get editorDiscard => 'Discard';

  @override
  String get editorDocxLossy =>
      'This document has tables or images, which this editor doesn’t keep. Saving will create a copy — the original stays intact.';

  @override
  String get editorStartWriting => 'Start writing…';

  @override
  String get editorSaveEditTitle => 'Save edit';

  @override
  String get editorSaveEditMessage => 'Replace the original or save as a new copy?';

  @override
  String get editorReplaceOriginal => 'Replace original';

  @override
  String get editorSaveCopy => 'Save copy';

  @override
  String get editorWholeVideoMarked => 'The marked section is the whole video: nothing would be left';

  @override
  String editorVideoSavedTo(String path) {
    return 'Video saved to $path';
  }

  @override
  String get editorExportVideo => 'Export video';

  @override
  String get editorKeepSegment => 'Keep section';

  @override
  String get editorRemoveSegment => 'Remove section';

  @override
  String get editorRemoveSegmentHint => 'Joins the start and end, without the marked section';

  @override
  String get editorKeepSegmentHint => 'Exports only the marked section';

  @override
  String get editorSpeed => 'Speed';

  @override
  String get editorSpeedNormal => 'Normal';

  @override
  String get editorBackgroundMusic => 'Background music';

  @override
  String get editorNoMusicHint => 'None — tap to choose';

  @override
  String get editorTapToChange => 'Tap to change';

  @override
  String get editorRemoveMusic => 'Remove music';

  @override
  String get editorKeepOriginalAudio => 'Keep original sound';

  @override
  String get editorKeepOriginalAudioHint => 'Quieter, under the music';

  @override
  String get editorExport => 'Export';

  @override
  String editorMergeVideosTitle(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Merge $countString videos',
      one: 'Merge $countString video',
      zero: 'Merge $countString videos',
    );
    return '$_temp0';
  }

  @override
  String get editorMergedVideosName => 'Merged videos.mp4';

  @override
  String get editorMerge => 'Merge';

  @override
  String get editorExportingVideo => 'Exporting video…';

  @override
  String editorExportFailed(String error) {
    return 'Couldn’t export: $error';
  }

  @override
  String get editorVideoOpenFailed => 'Couldn’t open this video in the editor.';

  @override
  String get homeCategoryFiles => 'Manage files';

  @override
  String get homeCategoryClean => 'Cleanup & analysis';

  @override
  String get homeCategoryNetwork => 'Network & cloud';

  @override
  String get homeCategoryTransfer => 'Transfer';

  @override
  String get homeCategoryMedia => 'Photo, video & sound';

  @override
  String get homeCategorySystem => 'System';

  @override
  String get homeToolRecent => 'Recent';

  @override
  String get homeToolTrash => 'Trash';

  @override
  String get homeToolVault => 'Vault';

  @override
  String get homeToolEditor => 'Editor';

  @override
  String get homeToolWindows => 'Windows';

  @override
  String get homeToolClean => 'Cleaner';

  @override
  String get homeToolReport => 'Analysis';

  @override
  String get homeToolDupes => 'Duplicates';

  @override
  String get homeToolLarge => 'Large files';

  @override
  String get homeToolCloud => 'Cloud';

  @override
  String get homeToolScan => 'Scan network';

  @override
  String get homeToolCast => 'Cast';

  @override
  String get homeToolSend => 'Send';

  @override
  String get homeToolPc => 'View on PC';

  @override
  String get homeToolGif => 'Video to GIF';

  @override
  String get homeToolMergeVideos => 'Merge videos';

  @override
  String get homeToolEditVideo => 'Edit video';

  @override
  String get homeToolEditImage => 'Edit image';

  @override
  String get homeToolImagesToPdf => 'Images to PDF';

  @override
  String get homeToolMergePdfs => 'Merge PDFs';

  @override
  String get homePickVideoForTv => 'Video for the TV';

  @override
  String get homePickVideoForGif => 'Video to GIF';

  @override
  String get homePickVideosInOrder => 'Pick the videos in order';

  @override
  String get homePickImagesInOrder => 'Pick the images in order';

  @override
  String get homePickPdfsInOrder => 'Pick the PDFs in order';

  @override
  String homeNoteFileName(String date) {
    return 'Note $date.txt';
  }

  @override
  String homeNoteCreateFailed(String error) {
    return 'Couldn’t create the note: $error';
  }

  @override
  String get homeToolbox => 'Toolbox';

  @override
  String get homeToolsDefault => 'Default';

  @override
  String get homeToolsDone => 'Done';

  @override
  String get homeToolsEdit => 'Edit';

  @override
  String get homeMyTools => 'My tools';

  @override
  String get homeMyToolsEditing => 'My tools (tap to remove from home)';

  @override
  String get homeSectionPlaces => 'Locations';

  @override
  String get homeSectionBookmarks => 'Bookmarks';

  @override
  String get homeSectionLibrary => 'Library';

  @override
  String get homeSectionNetwork => 'Network';

  @override
  String get homeSectionTools => 'Tools';

  @override
  String get homeServers => 'Servers (SFTP, WebDAV, SMB, FTP)';

  @override
  String get homeMenu => 'Menu';

  @override
  String get homeSearchAll => 'Search all storage';

  @override
  String searchIn(String folder) {
    return 'Search in $folder';
  }

  @override
  String get searchRecent => 'Recent searches';

  @override
  String searchForget(String query) {
    return 'Forget \"$query\"';
  }

  @override
  String get searchStart => 'What are you looking for?';

  @override
  String get searchStartHint => 'Type part of the name. Accents and word order don\'t matter.';

  @override
  String get settingsSearchHistory => 'Remember recent searches';

  @override
  String get settingsSearchHistoryHint => 'Kept only on this device. Turning it off erases them.';

  @override
  String get homeSearch => 'Search';

  @override
  String get homeAllTools => 'All tools';

  @override
  String get homeCheckUpdate => 'Check for updates';

  @override
  String get homeAll => 'All';

  @override
  String get homeLibPhotos => 'Photos';

  @override
  String get homeLibVideos => 'Videos';

  @override
  String get homeLibDocuments => 'Documents';

  @override
  String get homeLibMusic => 'Music';

  @override
  String get homeLibPrograms => 'Programs';

  @override
  String get homeStorage => 'Storage';

  @override
  String get homeLowSpace => 'Low on space';

  @override
  String get homeAnalyzeSpace => 'Analyze space';

  @override
  String get homeLowSpaceHint => 'see what to clean';

  @override
  String get homeAnalyzeSpaceHint => 'what uses most';

  @override
  String homeMinutesAgo(int minutes) {
    final intl.NumberFormat minutesNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String minutesString = minutesNumberFormat.format(minutes);

    return '$minutesString min ago';
  }

  @override
  String homeHoursAgo(int hours) {
    final intl.NumberFormat hoursNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String hoursString = hoursNumberFormat.format(hours);

    return '$hoursString h ago';
  }

  @override
  String get homeRecent => 'Recent';

  @override
  String get homeHide => 'Hide';

  @override
  String get homeShow => 'Show';

  @override
  String get homeSeeAll => 'See all';

  @override
  String get homeNothingRecent => 'Nothing changed in the last 3 days.';

  @override
  String get homeBookmarks => 'Bookmarks';

  @override
  String get homeBookmarksEmpty => 'In the ⋮ menu of a folder or file, tap \"Add to bookmarks\".';

  @override
  String get toolsDefaultBaseName => 'File';

  @override
  String toolsItemsRenamed(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items renamed',
      one: '$countString item renamed',
      zero: '$countString items renamed',
    );
    return '$_temp0';
  }

  @override
  String toolsRenameFailed(String error) {
    return 'Couldn’t rename: $error';
  }

  @override
  String get toolsTemplateLabel => 'Name template';

  @override
  String get toolsTokenName => 'Original name';

  @override
  String get toolsTokenCounter => 'Counter';

  @override
  String get toolsTokenDate => 'Date';

  @override
  String get toolsTokenExt => 'Extension';

  @override
  String get toolsStart => 'Start';

  @override
  String get toolsDigits => 'Digits (0 = auto)';

  @override
  String get toolsLetterCase => 'Letter case';

  @override
  String get toolsChangeExt => 'Change extension';

  @override
  String get toolsExtHint => 'e.g. jpg (empty removes it)';

  @override
  String get toolsModeNumber => 'Number';

  @override
  String get toolsModeTemplate => 'Template';

  @override
  String get toolsBaseName => 'Base name';

  @override
  String get toolsFind => 'Find';

  @override
  String get toolsReplaceWith => 'Replace with';

  @override
  String toolsFixNames(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Fix $countString names',
      one: 'Fix $countString name',
      zero: 'Fix $countString names',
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
      other: 'Rename $countString items',
      one: 'Rename $countString item',
      zero: 'Rename $countString items',
    );
    return '$_temp0';
  }

  @override
  String get toolsUrlInvalid => 'Enter an http:// or https:// link';

  @override
  String get toolsSaveDownloadsTo => 'Save downloads to';

  @override
  String get toolsUrlHint => 'https://example.com/file.zip';

  @override
  String get toolsFileNameHint => 'File name (optional, otherwise taken from the link)';

  @override
  String get toolsDestination => 'Destination';

  @override
  String get toolsChange => 'Change';

  @override
  String toolsDownloadTo(String folder) {
    return 'Download to $folder';
  }

  @override
  String get toolsNoDownloads => 'No downloads yet';

  @override
  String get toolsLinkCopied => 'Link copied';

  @override
  String toolsDownloadProgress(String received, String total) {
    return '$received of $total';
  }

  @override
  String toolsDownloadDone(String size) {
    return 'Done · $size';
  }

  @override
  String toolsDownloadFailed(String error) {
    return 'Failed: $error';
  }

  @override
  String get toolsDownloadCanceled => 'Canceled';

  @override
  String get toolsDownloadOptions => 'Download options';

  @override
  String get toolsDownloadAgain => 'Download again';

  @override
  String get toolsCopyLink => 'Copy link';

  @override
  String toolsPdfFailed(String error) {
    return 'Couldn’t finish: $error';
  }

  @override
  String toolsPdfSavedTo(String path) {
    return 'PDF saved to $path';
  }

  @override
  String toolsMergePdfsTitle(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Merge $countString PDFs',
      one: 'Merge $countString PDF',
      zero: 'Merge $countString PDFs',
    );
    return '$_temp0';
  }

  @override
  String get toolsMergedPdfName => 'Merged PDFs.pdf';

  @override
  String get toolsMerge => 'Merge';

  @override
  String get toolsMergingPdfs => 'Merging PDFs…';

  @override
  String toolsCreatePdfTitle(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Create PDF from $countString images',
      one: 'Create PDF from $countString image',
      zero: 'Create PDF from $countString images',
    );
    return '$_temp0';
  }

  @override
  String get toolsNewPdfName => 'Document.pdf';

  @override
  String get toolsCreate => 'Create';

  @override
  String get toolsPreparingImages => 'Preparing images…';

  @override
  String get toolsCreatingPdf => 'Creating PDF…';

  @override
  String toolsExtractTitle(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Extract pages ($countString total)';
  }

  @override
  String get toolsPagesLabel => 'Pages, e.g. 1-3, 5, 8-';

  @override
  String get toolsExtract => 'Extract';

  @override
  String toolsPagesFileName(String name) {
    return '$name (pages).pdf';
  }

  @override
  String get toolsExtractingPages => 'Extracting pages…';

  @override
  String get toolsVideoReadFailed => 'Couldn’t read the video';

  @override
  String get toolsCreatingGif => 'Creating the GIF…';

  @override
  String toolsGifSaved(String name) {
    return 'GIF saved: $name';
  }

  @override
  String toolsGifFailed(String error) {
    return 'Couldn’t create the GIF: $error';
  }

  @override
  String get toolsGifTitle => 'Video to GIF';

  @override
  String toolsGifStart(String time) {
    return 'Start: $time';
  }

  @override
  String toolsGifDuration(int seconds) {
    final intl.NumberFormat secondsNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return 'Duration: $secondsString s';
  }

  @override
  String get toolsGifSmoothness => 'Smoothness';

  @override
  String toolsGifFps(int fps) {
    final intl.NumberFormat fpsNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String fpsString = fpsNumberFormat.format(fps);

    return '$fpsString fps';
  }

  @override
  String get toolsGifWidth => 'Width';

  @override
  String get toolsGifCreate => 'Create GIF';

  @override
  String editorEditedFileName(String name) {
    return '$name (edited)';
  }

  @override
  String editorEditedImageName(String name) {
    return '$name (edited)';
  }

  @override
  String get settingsSectionAppearance => 'Appearance';

  @override
  String get settingsSectionDisplay => 'Display';

  @override
  String get settingsSectionFolders => 'Folders';

  @override
  String get settingsSectionVideoPlayer => 'Video player';

  @override
  String get settingsSectionArchives => 'Compression';

  @override
  String get settingsSectionTextEditor => 'Text editor';

  @override
  String get settingsSectionNetwork => 'Network';

  @override
  String get settingsSectionApps => 'Apps';

  @override
  String get settingsSectionSecurity => 'Security';

  @override
  String get settingsSectionCleanup => 'Cleanup';

  @override
  String get settingsSectionBackup => 'Settings backup';

  @override
  String get settingsSectionAbout => 'About';

  @override
  String get settingsUseTrash => 'Use the trash';

  @override
  String get settingsUseTrashHint => 'Deleting moves items to the Nexa Files Trash, where you can restore them';

  @override
  String get settingsAppLock => 'Lock the app';

  @override
  String get settingsAppLockHint => 'Asks for the device fingerprint, face or PIN when opening Nexa Files';

  @override
  String get settingsAppLockConfirmReason => 'Confirm Nexa Files lock';

  @override
  String get settingsAppLockNoCredential => 'Set up a fingerprint or PIN on the device first.';

  @override
  String get settingsLockServers => 'Require unlock to open servers';

  @override
  String get settingsLockServersHint => 'Fingerprint, face or PIN before connecting to a saved server';

  @override
  String get settingsExportSettings => 'Save settings';

  @override
  String get settingsExportSettingsHint => 'Favorites, servers and preferences (passwords are not included)';

  @override
  String get settingsImportSettings => 'Restore settings';

  @override
  String get settingsRestoreDefaults => 'Restore default settings';

  @override
  String get settingsRestoreDefaultsHint => 'Keeps favorites, servers, passwords and the app lock';

  @override
  String settingsAboutVersion(String version) {
    return 'Nexa Files $version';
  }

  @override
  String get settingsAboutLegal =>
      '© 2026 Salientekill. No ads or tracking; commercial use prohibited. Nothing leaves the device unless you ask.';

  @override
  String get settingsCheckUpdates => 'Check for updates on launch';

  @override
  String get settingsCheckUpdatesHint => 'Checks Nexa’s GitHub at most every 12 hours';

  @override
  String get settingsCheckUpdatesNow => 'Check for updates now';

  @override
  String get settingsExportDiagnostics => 'Export diagnostics';

  @override
  String get settingsExportDiagnosticsHint => 'Slowdown and crash logs to Download (no file contents)';

  @override
  String get settingsDevMode => 'Developer mode';

  @override
  String get settingsDevModeHint =>
      'Keeps a detailed log (errors, video player and system logs) that goes with the diagnostics. It may include file names. Leave it off for normal use';

  @override
  String get galleryNoDate => 'No date';

  @override
  String settingsDiagnosticsSaved(String path) {
    return 'Diagnostics saved to $path';
  }

  @override
  String settingsDiagnosticsFailed(String error) {
    return 'Couldn’t export diagnostics: $error';
  }

  @override
  String settingsAutoCleanScheduleFailed(String error) {
    return 'Couldn’t schedule: $error';
  }

  @override
  String settingsAutoCleanHint(int days) {
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String daysString = daysNumberFormat.format(days);

    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other:
          'Automatically deletes cached thumbnails, temporary files and anything in the trash for more than $daysString days.',
      one:
          'Automatically deletes cached thumbnails, temporary files and anything in the trash for more than $daysString day.',
      zero:
          'Automatically deletes cached thumbnails, temporary files and anything in the trash for more than $daysString days.',
    );
    return '$_temp0';
  }

  @override
  String get settingsAutoCleanOff => 'Off';

  @override
  String get settingsAutoCleanDaily => 'Daily';

  @override
  String get settingsAutoCleanWeekly => 'Weekly';

  @override
  String get settingsAutoCleanMonthly => 'Monthly';

  @override
  String settingsAutoCleanLast(String date, String freed, String items) {
    return 'Last: $date · $freed freed ($items)';
  }

  @override
  String get settingsAutoCleanWindowsNote => 'On Windows, it runs when the app opens.';

  @override
  String settingsSavedTo(String path) {
    return 'Saved to $path';
  }

  @override
  String settingsSaveFailed(String error) {
    return 'Couldn’t save: $error';
  }

  @override
  String get settingsPickBackup => 'Choose the backup (.json)';

  @override
  String get settingsRestored => 'Settings restored';

  @override
  String get settingsInvalidFile => 'Invalid file';

  @override
  String get settingsDynamicColor => 'Wallpaper colors';

  @override
  String get settingsShowHidden => 'Show hidden files';

  @override
  String get settingsShowHiddenHint => 'Items that start with \".\"';

  @override
  String get settingsHiddenItems => 'Hidden items';

  @override
  String get settingsHiddenItemsEmpty => 'Hidden with \"Hide from list\"';

  @override
  String settingsHiddenItemsCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items hidden from the browser',
      one: '$countString item hidden from the browser',
      zero: '$countString items hidden from the browser',
    );
    return '$_temp0';
  }

  @override
  String get settingsHiddenItemsAuthReason => 'Open hidden items';

  @override
  String get settingsThumbnails => 'Photo, video and APK thumbnails';

  @override
  String get settingsThumbnailsHint => 'Shows a preview instead of the icon';

  @override
  String get settingsFolderAppIcons => 'App icon on folders';

  @override
  String get settingsFolderAppIconsHint => 'WhatsApp, Telegram and other folders created by apps';

  @override
  String get settingsFolderCounts => 'Item count on folders';

  @override
  String get settingsFolderCountsHint => 'Shows \"12 items\" below the name';

  @override
  String get settingsVolumeAlerts => 'Alert when a USB drive or card is connected';

  @override
  String get settingsVolumeAlertsHint => 'With a shortcut to open it';

  @override
  String get settingsRespectNomedia => 'Respect .nomedia';

  @override
  String get settingsRespectNomediaHint => 'Images, Videos and Audio skip marked folders, like gallery apps do';

  @override
  String get settingsHomeDir => 'Start folder';

  @override
  String get settingsDownloadDir => 'Downloads folder';

  @override
  String get settingsReceiveDir => 'Folder for received files';

  @override
  String settingsFolderDefault(String path) {
    return '$path (default)';
  }

  @override
  String get settingsResetToDefault => 'Reset to default';

  @override
  String get settingsUseThisFolder => 'Use this folder';

  @override
  String get settingsResumePlayback => 'Resume where you left off';

  @override
  String get settingsResumePlaybackHint => 'Reopens videos and long audio (10+ min) where you stopped';

  @override
  String get settingsHwDecoder => 'Hardware decoding';

  @override
  String get settingsHwDecoderHint => 'Easier on the battery; turn off if the video stutters';

  @override
  String get settingsPlayInBackground => 'Play in background';

  @override
  String get settingsPlayInBackgroundHint => 'Audio keeps playing when you leave the app';

  @override
  String get settingsSubtitles => 'Subtitles';

  @override
  String settingsSubtitlesSummary(int percent) {
    final intl.NumberFormat percentNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return 'Size $percentString%';
  }

  @override
  String settingsSubtitlesSummaryBox(int percent) {
    final intl.NumberFormat percentNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return 'Size $percentString%, with dark background';
  }

  @override
  String get settingsDefaultSpeed => 'Default speed';

  @override
  String get settingsDefaultSpeedHint => 'In the player, the speed menu only changes the open video';

  @override
  String get settingsDoubleTapSeek => 'Double-tap seek';

  @override
  String get settingsDoubleTapSeekHint => 'Double-tap the sides of the video';

  @override
  String get settingsVideoEnd => 'When the video ends';

  @override
  String get settingsPlayerGestures => 'Brightness and volume gestures';

  @override
  String get settingsPlayerGesturesHint => 'Swipe vertically: left for brightness, right for volume';

  @override
  String get settingsOpenLandscape => 'Open in landscape';

  @override
  String get settingsOpenLandscapeHint => 'Rotates the screen to match the video; when off, opens in portrait';

  @override
  String get settingsPauseOnNoisy => 'Pause when headphones disconnect';

  @override
  String get settingsPauseOnNoisyHint => 'Works for wired and Bluetooth headphones';

  @override
  String get settingsDefaultPackFormat => 'Default compression format';

  @override
  String get settingsDefaultZipLevel => 'Default ZIP compression';

  @override
  String get settingsBackupBeforeUninstall => 'Copy the APK before uninstalling';

  @override
  String get settingsBackupBeforeUninstallHint => 'Lets you reinstall later, even without the store';

  @override
  String get settingsAppBackupDir => 'App backup folder';

  @override
  String get settingsOfferCleanAppFolders => 'Offer to clean the app’s folders when uninstalling';

  @override
  String get settingsOfferCleanAppFoldersHint => 'Android/data, media and obb the app left behind';

  @override
  String get settingsEditorFontSize => 'Editor font size';

  @override
  String get settingsEditorWrap => 'Wrap lines';

  @override
  String get settingsEditorWrapHint => 'Long lines continue below, no sideways scrolling';

  @override
  String get settingsEditorLineNumbers => 'Line numbers';

  @override
  String get settingsEditorAutoSave => 'Save automatically';

  @override
  String get settingsEditorAutoSaveHint => 'Saves the file a few seconds after each change';

  @override
  String get settingsFtpPort => 'FTP server port';

  @override
  String get settingsFtpPortLabel => 'Port (empty = automatic)';

  @override
  String get settingsFtpPortInvalid => 'Use a number from 1025 to 65534';

  @override
  String get settingsFtpPortAuto => 'Automatic (2121 or another free one)';

  @override
  String get settingsFtpPortReset => 'Back to automatic';

  @override
  String get settingsSyncEdited => 'Upload edited files back';

  @override
  String get settingsSyncEditedHint =>
      'When you return from another app, offers to upload the changed remote file to the server';

  @override
  String get settingsFtpPasswordRandom => 'Random password on every start';

  @override
  String get settingsFtpPasswordSaved => 'Fixed password saved';

  @override
  String settingsFtpPasswordSaveFailed(String error) {
    return 'Couldn’t save the password: $error';
  }

  @override
  String get settingsFtpPassword => 'Fixed FTP password';

  @override
  String get settingsFtpPasswordLabel => 'Password (empty = random)';

  @override
  String get settingsFtpPasswordTooShort => 'Use at least 4 characters';

  @override
  String get settingsFtpPasswordSet => 'Set (the user is still \"nexa\")';

  @override
  String get settingsFtpPasswordNone => 'None: changes on every start';

  @override
  String get settingsFtpPasswordReset => 'Back to random password';

  @override
  String get settingsCleaning => 'Cleaning…';

  @override
  String settingsFreed(String size) {
    return '$size freed';
  }

  @override
  String settingsCleanFailed(String error) {
    return 'Couldn’t clean: $error';
  }

  @override
  String settingsRescheduleFailed(String error) {
    return 'Couldn’t reschedule: $error';
  }

  @override
  String get settingsClearCache => 'Clear cache now';

  @override
  String get settingsClearCacheHint => 'Thumbnails and temporary files';

  @override
  String get settingsTrashDays => 'Days in trash';

  @override
  String get settingsTrashDaysHint => 'After that, automatic cleanup deletes them for good';

  @override
  String get settingsClearHistory => 'Clear playback history';

  @override
  String get settingsClearHistoryHint => 'Forgets where you stopped in each video';

  @override
  String get settingsHistoryAlreadyEmpty => 'The history was already empty';

  @override
  String settingsHistoryCleared(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'History cleared: $countString videos',
      one: 'History cleared: $countString video',
      zero: 'History cleared: $countString videos',
    );
    return '$_temp0';
  }

  @override
  String get settingsRestoreDefaultsTitle => 'Restore default settings?';

  @override
  String get settingsRestoreDefaultsBody =>
      'Theme, display, player and cleanup go back to the original. Favorites, servers, passwords and the app lock stay as they are.';

  @override
  String get settingsRestore => 'Restore';

  @override
  String settingsUnscheduleFailed(String error) {
    return 'Couldn’t unschedule the cleanup: $error';
  }

  @override
  String get settingsRestoredDefaults => 'Settings restored to default';

  @override
  String get commonConfirm => 'Confirm';

  @override
  String commonChecksumReadFailed(String error) {
    return 'Couldn’t read the file: $error';
  }

  @override
  String get commonChecksumCompareTitle => 'Compare with hash';

  @override
  String get commonChecksumCompareLabel => 'MD5, SHA-1 or SHA-256';

  @override
  String commonChecksumMatch(String algorithm) {
    return '✓ Matches ($algorithm): file is intact';
  }

  @override
  String get commonChecksumMismatch => '✗ Doesn’t match: file is different or corrupted';

  @override
  String get commonChecksumVerify => 'Verify integrity (MD5/SHA)';

  @override
  String get commonChecksumComputing => 'Computing hashes…';

  @override
  String commonChecksumCopied(String algorithm) {
    return '$algorithm copied';
  }

  @override
  String get commonChecksumCompareButton => 'Compare with a hash';

  @override
  String commonPickKind(String kind) {
    return 'Choose $kind';
  }

  @override
  String get commonFilterByName => 'Filter by name';

  @override
  String commonUseCount(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Use $countString';
  }

  @override
  String get commonNothingFound => 'Nothing found';

  @override
  String get commonChoose => 'Choose';

  @override
  String get commonUse => 'Use';

  @override
  String commonLabelWithCount(int count, String label) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$label $countString';
  }

  @override
  String get commonNoFolderPermission => 'No permission to open this folder.';

  @override
  String get commonNewFolder => 'New folder';

  @override
  String get commonCreate => 'Create';

  @override
  String get commonEmptyFolder => 'Empty folder';

  @override
  String get commonNoSubfolders => 'No subfolders';

  @override
  String get commonThemeLight => 'Light';

  @override
  String get commonThemeDark => 'Dark';

  @override
  String get commonThemeOled => 'OLED black';

  @override
  String get commonTheme => 'Theme';

  @override
  String get commonThemeOledHint => 'On OLED/AMOLED screens, black pixels stay off and use less battery.';

  @override
  String get commonThemeSystemHintOled => 'Follows the device; in dark mode it uses OLED black.';

  @override
  String get commonThemeSystemHintGray => 'Follows the device; in dark mode it uses dark gray.';

  @override
  String get commonAppColor => 'App color';

  @override
  String commonAppColorSemantics(String name) {
    return '$name color';
  }

  @override
  String get commonSeedTeal => 'Teal';

  @override
  String get commonSeedGreen => 'Green';

  @override
  String get commonSeedAmber => 'Amber';

  @override
  String get commonSeedOrange => 'Orange';

  @override
  String get commonSeedPink => 'Pink';

  @override
  String get commonSeedPurple => 'Purple';

  @override
  String get settingsNoDownloadFolder => 'Download folder not found';

  @override
  String get uiUnlockReason => 'Unlock Nexa Files';

  @override
  String get uiLocked => 'Nexa Files is locked';

  @override
  String get uiUnlock => 'Unlock';

  @override
  String get uiHiddenNotice => 'Only hidden from Nexa’s list. This isn’t protection: use the Vault for that.';

  @override
  String get uiHiddenEmpty => 'No hidden items';

  @override
  String get uiHiddenEmptyHint => 'Use \"Hide from list\" in a file or folder’s menu.';

  @override
  String get uiOptions => 'Options';

  @override
  String get uiShowAgain => 'Show again';

  @override
  String get uiOpenLocation => 'Open location';

  @override
  String uiUnhidden(String name) {
    return '\"$name\" is back in the list';
  }

  @override
  String get uiUnnamedFile => 'file';

  @override
  String uiReceiving(String what) {
    return 'Receiving $what…';
  }

  @override
  String uiReceivingSize(String size, String what) {
    return 'Receiving $what ($size)…';
  }

  @override
  String uiReadFailed(String error) {
    return 'Couldn’t read: $error';
  }

  @override
  String get uiSaveIn => 'Save to';

  @override
  String get uiSaveHere => 'Save here';

  @override
  String uiSavingTo(String path) {
    return 'Saving to $path';
  }

  @override
  String get uiNothingShared => 'Nothing that can be saved was shared';

  @override
  String get uiReceivedText => 'Received text';

  @override
  String uiReceivedFiles(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString files received',
      one: '$countString file received',
      zero: '$countString files received',
    );
    return '$_temp0';
  }

  @override
  String uiAndMore(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'and $countString more…';
  }

  @override
  String get uiSaveToNexa => 'Save to Nexa';

  @override
  String uiLastFolder(String path) {
    return 'Last folder: $path';
  }

  @override
  String get uiSendToDevice => 'Send to device';

  @override
  String get uiSaveAsText => 'Save as text (.txt)';

  @override
  String get uiDownloadWithDownloader => 'Download with the Downloader';

  @override
  String get uiPickFiles => 'Choose files';

  @override
  String get uiPickFile => 'Choose file';

  @override
  String get uiWelcome => 'Welcome to Nexa Files';

  @override
  String get uiPermissionBody =>
      'To browse, copy, analyze and clean up your files, Nexa Files needs storage access. Nothing leaves your device unless you ask.';

  @override
  String get uiAllowAccess => 'Allow access';

  @override
  String get uiTabHome => 'Home';

  @override
  String get uiTabFiles => 'Files';

  @override
  String get uiTabAnalysis => 'Analysis';

  @override
  String get uiTabNetwork => 'Network';

  @override
  String get uiTaskPreparing => 'Preparing…';

  @override
  String get uiTaskMoved => 'Moved';

  @override
  String get uiTaskQueued => 'Queued';

  @override
  String get uiTaskPaused => 'Paused';

  @override
  String get uiTaskPausing => 'Pausing…';

  @override
  String get uiTaskPause => 'Pause';

  @override
  String get uiTaskResume => 'Resume';

  @override
  String get uiTaskStartNow => 'Start now';

  @override
  String uiTaskQueueTo(String what, String folder) {
    return '$what to $folder';
  }

  @override
  String uiTaskQueueMore(int count) {
    return '$count more in the queue';
  }

  @override
  String get uiTaskUndone => 'Undone';

  @override
  String get coreUndoing => 'Undoing';

  @override
  String get uiTaskCopied => 'Copied';

  @override
  String get uiTaskFailed => 'Failed';

  @override
  String get uiTaskCancelled => 'Canceled';

  @override
  String uiProgress(String done, String total) {
    return '$done of $total';
  }

  @override
  String uiErrorWith(String error) {
    return 'Error: $error';
  }

  @override
  String get uiTrashEmptyTitle => 'Empty the trash?';

  @override
  String uiTrashEmptyBody(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items will be permanently deleted.',
      one: '$countString item will be permanently deleted.',
      zero: '$countString items will be permanently deleted.',
    );
    return '$_temp0';
  }

  @override
  String get uiTrashEmptyAction => 'Empty';

  @override
  String get uiTrashEmptied => 'Trash emptied';

  @override
  String get uiTrash => 'Trash';

  @override
  String get uiTrashIsEmpty => 'Trash is empty';

  @override
  String get uiTrashIsEmptyHint => 'Deleted items stay here until you restore them or empty the trash.';

  @override
  String uiTrashDeletedAt(String date, String size) {
    return '$size · deleted $date';
  }

  @override
  String get uiTrashRestored => 'Restored';

  @override
  String get uiTrashDeleteForever => 'Delete permanently';

  @override
  String get uiTrashDeleteForeverTitle => 'Delete permanently?';

  @override
  String get uiTrashDeleteAction => 'Delete';

  @override
  String get uiTrashDeleted => 'Deleted';

  @override
  String uiUpdateCheckFailed(String error) {
    return 'Couldn’t check for updates: $error';
  }

  @override
  String get uiUpdateNone => 'You’re already on the latest version.';

  @override
  String uiUpdateAvailable(String version) {
    return 'Nexa Files $version available';
  }

  @override
  String get uiUpdateNoNotes => 'There’s a new version on GitHub.';

  @override
  String get uiUpdateSkip => 'Skip this version';

  @override
  String get uiUpdateLater => 'Not now';

  @override
  String get uiUpdateNow => 'Update';

  @override
  String uiUpdateDownloading(String version) {
    return 'Downloading $version';
  }

  @override
  String uiUpdateInstallerFailed(String error) {
    return 'Couldn’t open the installer: $error';
  }

  @override
  String uiUpdateDownloadFailed(String error) {
    return 'Couldn’t download the update: $error';
  }

  @override
  String uiVolumeConnected(String name) {
    return '$name connected';
  }

  @override
  String get coreViewList => 'List';

  @override
  String get coreViewCompact => 'Compact list';

  @override
  String get coreViewGrid => 'Grid';

  @override
  String get coreViewGallery => 'Large grid';

  @override
  String get coreVideoEndNext => 'Next in folder';

  @override
  String get coreVideoEndStop => 'Stop';

  @override
  String get coreVideoEndClose => 'Close player';

  @override
  String get coreVideoEndRepeat => 'Repeat';

  @override
  String get coreNotSettingsBackup => 'Not a Nexa Files settings backup';

  @override
  String get coreKeepOldest => 'Oldest';

  @override
  String get coreKeepNewest => 'Newest';

  @override
  String get coreKeepShortestPath => 'Shortest path';

  @override
  String get coreKeepInFolder => 'In a folder…';

  @override
  String get coreJunkLeftoversTitle => 'Leftovers from uninstalled apps';

  @override
  String get coreJunkLeftoversDesc =>
      'Folders left by apps that were removed. Review before selecting; they go to the trash.';

  @override
  String get coreJunkThumbsTitle => 'Cached thumbnails';

  @override
  String get coreJunkThumbsDesc => 'Previews generated by the gallery; they’re recreated when needed.';

  @override
  String get coreJunkCacheTitle => 'Temporary cache';

  @override
  String get coreJunkCacheDesc => 'Temporary folders of the system and this app, unused for over a day.';

  @override
  String get coreJunkLooseTitle => 'Stray logs and temp files';

  @override
  String get coreJunkLooseDesc => '.tmp and .log files outside app folders. Review before selecting.';

  @override
  String get coreJunkApksTitle => 'APK installers';

  @override
  String get coreJunkApksDesc => 'Downloaded APKs. Once the app is installed, the file is no longer needed.';

  @override
  String get coreArchiveTooManyItems => 'The archive has too many items';

  @override
  String get coreArchiveNoSpace => 'The contents don’t fit in the free space';

  @override
  String get corePackLevelFast => 'Fast';

  @override
  String get corePackLevelNormal => 'Normal';

  @override
  String get corePackLevelMax => 'Maximum';

  @override
  String get coreZipNoEntries => 'No ZIP entries found';

  @override
  String get coreEqNormal => 'Normal';

  @override
  String get coreEqBass => 'Bass';

  @override
  String get coreEqVocal => 'Vocal';

  @override
  String get coreEqTreble => 'Treble';

  @override
  String get coreEqRock => 'Rock';

  @override
  String get coreEqPop => 'Pop';

  @override
  String get coreEqClassical => 'Classical';

  @override
  String get coreEqNight => 'Night (less bass)';

  @override
  String get coreCaseKeep => 'Keep';

  @override
  String get coreCaseLower => 'lowercase';

  @override
  String get coreCaseUpper => 'UPPERCASE';

  @override
  String get coreCaseTitle => 'Title Case';

  @override
  String get coreRenameDuplicate => 'Duplicate name';

  @override
  String coreRenameExists(String name) {
    return '\"$name\" already exists in the folder';
  }

  @override
  String get coreDocxTooLarge => 'Document too large to open';

  @override
  String get coreDocxNotWord => 'Not a Word document (.docx)';

  @override
  String get coreDocxNoBody => 'Document has no body';

  @override
  String coreServerResponded(String code) {
    return 'Server responded $code';
  }

  @override
  String get coreKindImages => 'Images';

  @override
  String get coreKindVideos => 'Videos';

  @override
  String get coreKindAudio => 'Audio';

  @override
  String get coreKindDocuments => 'Documents';

  @override
  String get coreKindArchives => 'Archives';

  @override
  String get coreKindApps => 'APKs and programs';

  @override
  String get coreKindCode => 'Code and data';

  @override
  String get coreKindOther => 'Other';

  @override
  String get coreNameEmpty => 'Enter a name';

  @override
  String get coreNameInvalid => 'Invalid name';

  @override
  String get coreNameTrailing => 'The name can’t end with a period or space';

  @override
  String get coreNameReserved => 'Name reserved by the system';

  @override
  String get coreNameTooLong => 'Name too long';

  @override
  String get coreNameExists => 'An item with this name already exists';

  @override
  String get coreGifNoFrames => 'No valid frames for the GIF';

  @override
  String get coreImageUnreadable => 'Unreadable image';

  @override
  String get corePagesEmpty => 'Enter the pages, e.g. 1-3, 5';

  @override
  String corePageNotNumber(String text) {
    return '\"$text\" is not a page number';
  }

  @override
  String corePageMissing(String page, String total) {
    return 'Page $page doesn’t exist (the PDF has $total)';
  }

  @override
  String corePageRangeReversed(String range) {
    return 'Reversed range: $range';
  }

  @override
  String corePdfImageUnsupported(String name) {
    return 'Unsupported image: $name';
  }

  @override
  String get coreVolumeSystem => 'System';

  @override
  String get coreVolumeInternal => 'Internal storage';

  @override
  String get coreVolumeSdCard => 'SD card';

  @override
  String coreVolumeDisk(String root) {
    return 'Drive $root';
  }

  @override
  String coreSharedTextName(String date) {
    return 'Text $date';
  }

  @override
  String coreEncodingNoChar(String char, String encoding) {
    return '\"$char\" doesn’t exist in $encoding';
  }

  @override
  String get coreMoving => 'Moving';

  @override
  String get coreCopying => 'Copying';

  @override
  String get coreCopyIntoItself => 'Can’t copy a folder into itself';

  @override
  String get coreAlreadyInTrash => 'The item is already in the trash';

  @override
  String coreGithubResponded(String code) {
    return 'GitHub responded $code';
  }

  @override
  String get coreUpdateNoSums => 'The release has no SHA-256 checksums';

  @override
  String coreUpdateNoSumFor(String name) {
    return 'No SHA-256 checksum for $name';
  }

  @override
  String get coreDownloadCancelled => 'Download canceled';

  @override
  String get coreUpdateSumMismatch => 'The downloaded file doesn’t match the release’s SHA-256 checksum';

  @override
  String get coreVaultCorrupt => 'Vault file corrupted or tampered with';

  @override
  String get coreVaultExists => 'The vault already exists';

  @override
  String get coreVaultKeyDamaged => 'Vault key file is damaged';

  @override
  String get coreVaultWrongPassword => 'Wrong password';

  @override
  String get coreVaultNotVaultFile => 'Not a vault file';

  @override
  String get coreVaultIncomplete => 'Vault file is incomplete';

  @override
  String get coreVaultOwnItems => 'Items already in the vault can’t be added to it';

  @override
  String coreVaultVerifyFailed(String name) {
    return 'Failed to verify \"$name\"';
  }

  @override
  String coreTaskDone(String title) {
    return '$title: done';
  }

  @override
  String coreTaskFailed(String title) {
    return '$title: failed';
  }

  @override
  String coreBytesOf(String done, String total) {
    return '$done of $total';
  }

  @override
  String coreDownloadingName(String name) {
    return 'Downloading $name';
  }

  @override
  String get coreNameBadChars => 'Don’t use < > : \" / \\ | ? *';

  @override
  String get coreIndexStopped => 'The storage index process stopped';

  @override
  String get coreIndexClosed => 'Closed';

  @override
  String get coreCancelled => 'Canceled';

  @override
  String get networkBackupNothingNew => 'Nothing new to upload';

  @override
  String networkBackupSent(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString files uploaded',
      one: '$countString file uploaded',
      zero: '$countString files uploaded',
    );
    return '$_temp0';
  }

  @override
  String networkBackupWithFailures(String sent, int failed) {
    final intl.NumberFormat failedNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String failedString = failedNumberFormat.format(failed);

    return '$sent, $failedString failed';
  }

  @override
  String get networkBackupFailedNoPassword => 'Failed: open the server once in the app to save the password';

  @override
  String networkBackupFailed(String error) {
    return 'Failed: $error';
  }

  @override
  String get networkSyncUpload => 'Upload to server';

  @override
  String get networkSyncDownload => 'Download from server';

  @override
  String get networkSyncBoth => 'Both ways';

  @override
  String get networkResponseTooLarge => 'Response too large';

  @override
  String get networkDriveNotFound => 'Not found in Drive';

  @override
  String get networkDriveCannotDownload => 'This type of Google item can’t be downloaded';

  @override
  String get networkDriveUploadNotStarted => 'Google Drive didn’t start the upload';

  @override
  String get networkGoogleNoKey => 'This build lacks the Google Drive key';

  @override
  String get networkGoogleLoginIncomplete => 'Google sign-in wasn’t completed';

  @override
  String get networkGoogleNoAuthorization => 'Google didn’t return the authorization';

  @override
  String get networkGoogleLoginDonePage => 'Done! You can close this window and return to Nexa Files.';

  @override
  String get networkGoogleLoginCanceledPage => 'Sign-in canceled.';

  @override
  String networkGoogleLoginCanceled(String error) {
    return 'Sign-in canceled ($error)';
  }

  @override
  String get networkGoogleNoCode => 'no code';

  @override
  String get networkGoogleSignInAgain => 'Sign in to your Google account again';

  @override
  String get networkNearbyDefaultSender => 'Device';

  @override
  String get networkNearbyNothingToSend => 'Nothing to send';

  @override
  String get networkNearbyDeclined => 'The other device declined';

  @override
  String get networkNearbyBusy => 'The other device is busy';

  @override
  String get networkNearbyOutdated => 'The other device has an old Nexa version: update both to send encrypted';

  @override
  String networkNearbyFailedCode(String code) {
    return 'Failed ($code)';
  }

  @override
  String networkNearbySendFailed(String name) {
    return 'Failed to send $name';
  }

  @override
  String get networkPrivateKeyNotFound => 'Private key not found. Edit the server and choose the key.';

  @override
  String get networkFtpLoginFailed => 'Couldn’t sign in to the FTP server';

  @override
  String get networkFolderInaccessible => 'Folder not accessible';

  @override
  String get networkDownloadFailed => 'Download failed';

  @override
  String get networkUploadFailed => 'Upload failed';

  @override
  String get networkMkdirFailed => 'Couldn’t create folder';

  @override
  String get networkDeleteFailed => 'Delete failed';

  @override
  String get networkRenameFailed => 'Rename failed';

  @override
  String get networkS3OpenBucket => 'Open a bucket to upload files';

  @override
  String get networkS3RenameFilesOnly => 'On S3, only files can be renamed';

  @override
  String get networkS3CopyFailed => 'S3: copy failed';

  @override
  String get networkWrongCredentials => 'Incorrect username or password';

  @override
  String networkServerResponded(String code) {
    return 'Server responded $code';
  }

  @override
  String get networkWebFolder => 'Folder';

  @override
  String get networkWebUpload => 'Upload to this folder';

  @override
  String get networkWebError => 'Could not process the request.';

  @override
  String networkBackupDifferent(int count) {
    return '$count different on the server, kept';
  }

  @override
  String get networkFolderSameName => 'A folder with this name already exists on the server';

  @override
  String get uiTaskUploaded => 'Uploaded';

  @override
  String get uiTaskDownloaded => 'Downloaded';

  @override
  String coreLinkNotCopied(String path) {
    return 'Link not copied: $path';
  }

  @override
  String get networkUploading => 'Uploading';

  @override
  String get networkDownloading => 'Downloading';

  @override
  String networkConnectionLost(String cause) {
    return 'Connection lost: $cause';
  }

  @override
  String networkNameUnsupported(String name) {
    return 'Unsupported name: $name';
  }

  @override
  String get netDownloadTo => 'Download to';

  @override
  String get netDownloadHere => 'Download here';

  @override
  String get netUploadFiles => 'Upload files';

  @override
  String get netUploadFolder => 'Upload a folder';

  @override
  String get netUploadThis => 'Upload this one';

  @override
  String get netUploadCopiedItems => 'Upload copied items';

  @override
  String get coreJobKilled => 'The task was stopped by the system';

  @override
  String get coreVolumeHome => 'Home folder';

  @override
  String get networkDownloadIncomplete => 'The download ended incomplete';

  @override
  String get timelineAdd => 'Add';

  @override
  String get timelineAddVideos => 'Videos';

  @override
  String get timelineAddPhotos => 'Photos';

  @override
  String get timelineUndo => 'Undo';

  @override
  String get timelineRedo => 'Redo';

  @override
  String get timelinePlay => 'Play';

  @override
  String get timelinePause => 'Pause';

  @override
  String get timelineZoomIn => 'Zoom in';

  @override
  String get timelineZoomOut => 'Zoom out';

  @override
  String get timelineSplit => 'Split';

  @override
  String get timelineSplitHint => 'Place the line in the middle of a clip to split it';

  @override
  String get timelineVolume => 'Volume';

  @override
  String get timelineDuplicate => 'Duplicate';

  @override
  String get timelineText => 'Text';

  @override
  String get timelineMusic => 'Music';

  @override
  String get timelineFormat => 'Format';

  @override
  String get timelineFormatOriginal => 'Original';

  @override
  String get timelineDuck => 'Lower during video sound';

  @override
  String get timelineDuckHint => 'The music dips when someone talks and comes back after. Only in the exported video.';

  @override
  String get timelineTransition => 'Transition';

  @override
  String get timelineTransitionNone => 'None';

  @override
  String get timelineTransitionDissolve => 'Dissolve';

  @override
  String get timelineTransitionBlack => 'Fade to black';

  @override
  String get timelineTransitionWhite => 'Fade to white';

  @override
  String get timelineTransitionSlide => 'Slide';

  @override
  String get timelineTransitionPush => 'Push';

  @override
  String get timelineTransitionWipe => 'Wipe';

  @override
  String get timelineTransitionZoomIn => 'Zoom in';

  @override
  String get timelineTransitionZoomOut => 'Zoom out';

  @override
  String get timelineTransitionSpin => 'Spin';

  @override
  String get timelineTransitionBlur => 'Blur';

  @override
  String get timelineTransitionCircle => 'Circle';

  @override
  String get timelineTransitionLength => 'Duration';

  @override
  String get timelineTransitionHint => 'The transition appears in the exported video; the preview shows a plain cut.';

  @override
  String get timelineTool => 'Make video';

  @override
  String get timelineToolHint => 'Cuts, transitions, text and music';

  @override
  String timelineOpenFailed(String name) {
    return 'Couldn\'t open: $name';
  }

  @override
  String get linkTitle => 'Connect to a device';

  @override
  String get linkSubtitle => 'Open files on your PC or another phone running Nexa.';

  @override
  String get linkDevices => 'Devices with Nexa';

  @override
  String get linkOtherServers => 'Other servers on the network';

  @override
  String get linkTapToConnect => 'Tap to connect';

  @override
  String get linkNone => 'No devices with Nexa nearby';

  @override
  String get linkNoneHint => 'Open Nexa on the other device, on the same Wi-Fi network, and search again.';

  @override
  String get linkSearchAgain => 'Search again';

  @override
  String linkWaiting(String name) {
    return 'Now tap Allow on $name';
  }

  @override
  String linkDenied(String name) {
    return '$name did not allow access';
  }

  @override
  String linkBusy(String name) {
    return '$name is already answering another request';
  }

  @override
  String get linkAskTitle => 'Allow access?';

  @override
  String linkAskBody(String name, String host) {
    return '$name ($host) wants to open the files on this device.';
  }

  @override
  String get linkCanWrite => 'Can change and delete';

  @override
  String get linkCanWriteHint => 'When off, can only view and copy.';

  @override
  String get linkFolder => 'Shared folder';

  @override
  String get linkAllow => 'Allow';

  @override
  String get linkDeny => 'Deny';

  @override
  String linkSharingWith(String name) {
    return '$name has access to your files';
  }

  @override
  String get linkVisible => 'Visible to other devices';

  @override
  String get linkVisibleHint => 'While Nexa is open. Nobody opens anything without your permission.';

  @override
  String get linkFirewall => 'Phone can\'t find this PC?';

  @override
  String get linkFirewallHint => 'Allows Nexa through Windows Firewall on private networks.';

  @override
  String get linkFirewallDone => 'Nexa allowed through the firewall';

  @override
  String get linkFirewallFailed => 'The firewall was not changed';

  @override
  String get networkNotSftp => 'The server did not answer as SFTP. Check the type (FTP or SFTP) and the port';

  @override
  String linkAskBack(String name) {
    return 'Also see the files on $name';
  }

  @override
  String get linkAskBackHint => 'The other device will be asked for permission.';

  @override
  String get linkSeeTheirs => 'See their files too';

  @override
  String get linkRadarTap => 'Tap to open files';

  @override
  String get linkRadarNone => 'No devices nearby';

  @override
  String get linkRadarHint => 'Open Nexa on your PC or another phone on the same Wi-Fi. It will show up here.';

  @override
  String linkVisibleAs(String name) {
    return 'Visible as $name';
  }

  @override
  String get linkHidden => 'Hidden from other devices';

  @override
  String get netAddShort => 'Add';

  @override
  String get netInBrowser => 'In browser';

  @override
  String get netBackupShort => 'Backup';

  @override
  String get docCannotOpen => 'This file can’t be shown here';

  @override
  String get docCannotOpenHint => 'It may be damaged, password-protected, or in an older format.';

  @override
  String get docEmpty => 'Nothing to show';

  @override
  String get docSmaller => 'Smaller text';

  @override
  String get docLarger => 'Larger text';

  @override
  String get docPrevious => 'Previous';

  @override
  String get docNext => 'Next';

  @override
  String get docSlidesHint => 'Preview with text and pictures, without colors, charts or animations.';

  @override
  String docPart(int number) {
    return 'Part $number';
  }

  @override
  String docSheetCut(int rows) {
    final intl.NumberFormat rowsNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String rowsString = rowsNumberFormat.format(rows);

    return 'Large sheet: only the first $rowsString rows and 200 columns are shown.';
  }

  @override
  String get vaultPasswordWeak => 'Easy to guess. Use a phrase or mix words and numbers';

  @override
  String get vaultCurrentPassword => 'Current password';

  @override
  String get vaultChangePassword => 'Change password';

  @override
  String get vaultPasswordChanged => 'Password changed';

  @override
  String get vaultPasswordChangedFingerprint => 'Password changed. Turn the fingerprint on again to use it.';

  @override
  String homeFree(String size) {
    return '$size free';
  }

  @override
  String homeCanFree(String size) {
    return 'free up $size';
  }

  @override
  String get vaultDeleteFromList => 'To delete it from the vault, go back and use the file’s ⋮ menu';

  @override
  String get vaultFolderDeleteTitle => 'This deletes files from your vault';

  @override
  String get vaultFolderDeleteMessage =>
      'The selection includes the vault folder or files inside it. Without it, not even the password can recover what is stored.';

  @override
  String get vaultFolderDeleteAction => 'Delete anyway';

  @override
  String vaultEditNotSaved(String error) {
    return 'The edit was not saved to the vault: $error';
  }

  @override
  String networkTvRefused(String detail) {
    return 'The TV refused ($detail)';
  }

  @override
  String get settingsLicenses => 'Third-party licenses';

  @override
  String get browserTabInternal => 'Internal';

  @override
  String get linkRename => 'Name of this device';

  @override
  String get linkRenameHint => 'Empty = system name';

  @override
  String get netStreamImageError => 'This image can\'t be opened from here. Use Download in its menu.';

  @override
  String get netStreamMeteredTitle => 'You\'re on mobile data';

  @override
  String netStreamMeteredBody(String size) {
    return 'Opening without downloading uses your data plan, up to $size for this file. Continue?';
  }

  @override
  String get netStreamNoSeek => 'This server can\'t open files without downloading.';

  @override
  String get networkFtpCertUntrusted => 'The server\'s identity was not confirmed. The password was not sent.';

  @override
  String get wormSendTitle => 'Send with a code';

  @override
  String get wormReceiveTitle => 'Receive with a code';

  @override
  String get wormSendHint => 'For someone on another network or far away';

  @override
  String get wormReceiveHint => 'From someone on another network or far away';

  @override
  String get wormByCode => 'By code';

  @override
  String get wormGettingCode => 'Getting a code…';

  @override
  String get wormWaiting => 'Waiting for the other person to type the code. Keep the app open.';

  @override
  String get wormConnected => 'Connecting the two devices…';

  @override
  String get wormTellCode => 'On the other device, open Receive > Receive with a code and type:';

  @override
  String get wormCodeLabel => 'Code';

  @override
  String get wormNewCode => 'Get another code';

  @override
  String get wormSent => 'Sent. The other person has everything.';

  @override
  String get wormReceiveAsk => 'Receive this file?';

  @override
  String get wormWrongCode => 'The code doesn\'t match. For safety it was cancelled: ask for a new one.';

  @override
  String get wormNotFound => 'Nobody is sending with that code. Check it and try again.';

  @override
  String get wormDeclined => 'The transfer was declined.';

  @override
  String get wormUnreachable => 'The two devices couldn\'t connect. Try again on another network.';

  @override
  String get wormService => 'The code service didn\'t respond. Check your internet and try later.';

  @override
  String get wormInterrupted => 'The connection dropped. Get a new code and try again.';

  @override
  String get wormLeaveTitle => 'Cancel the transfer?';

  @override
  String get wormLeaveBody => 'Leaving this screen stops the transfer.';

  @override
  String get wormPrivacy =>
      'Files are end-to-end encrypted. The public servers of the Magic Wormhole project only connect the two devices and, when there is no direct path, relay the data without being able to read it. Also works with other Magic Wormhole apps.';

  @override
  String wormMetered(String size) {
    return 'Sending with a code uses your data plan: $size. Continue?';
  }

  @override
  String wormReceived(String name) {
    return 'Received: $name';
  }

  @override
  String wormShareText(String code) {
    return 'Open Nexa Files, tap Receive > Receive with a code and type: $code';
  }

  @override
  String get greenTitle => 'Green screen';

  @override
  String get greenNotFound =>
      'Couldn\'t find a plain color at the edges of the video. Choose the background color below.';

  @override
  String get greenColor => 'Color to remove';

  @override
  String get greenDetected => 'Detected';

  @override
  String get greenGreen => 'Green';

  @override
  String get greenBlue => 'Blue';

  @override
  String get greenStrength => 'Strength';

  @override
  String get greenStrengthHint => 'Raise it if some background remains; lower it if the person starts to disappear.';

  @override
  String get greenBackdrop => 'New background';

  @override
  String get greenBlack => 'Black';

  @override
  String get greenWhite => 'White';

  @override
  String get greenGray => 'Gray';

  @override
  String get greenPhoto => 'Photo';

  @override
  String get greenVideo => 'Video';

  @override
  String get greenVideoHint =>
      'The background video stays still in the preview. In the exported file it moves, muted, and restarts if it is short.';

  @override
  String get greenRemove => 'Remove';

  @override
  String get photoAiTitle => 'AI photo';

  @override
  String get photoAiErase => 'Erase object';

  @override
  String get photoAiBack => 'Remove background';

  @override
  String get photoAiEraseHint =>
      'Paint over what you want to erase, slightly past its edge. Works best on small objects. Use two fingers to zoom.';

  @override
  String get photoAiEraseRun => 'Erase';

  @override
  String get photoAiBackRun => 'Remove the background';

  @override
  String get photoAiBackNone => 'Transparent';

  @override
  String get photoAiBackBlur => 'Blurred';

  @override
  String get photoAiModelTitle => 'Download this feature?';

  @override
  String get photoAiModelGet => 'Download';

  @override
  String get photoAiDownloading => 'Downloading…';

  @override
  String get photoAiWorking => 'Processing…';

  @override
  String get photoAiFailed => 'That didn\'t work. Try again.';

  @override
  String get photoAiLeaveTitle => 'Leave without saving?';

  @override
  String get photoAiLeaveBody => 'Your changes to this photo will be lost.';

  @override
  String photoAiModelBody(String size) {
    return 'It is $size, only the first time. After that it works offline, and your photos never leave the device.';
  }

  @override
  String photoAiBrush(int percent) {
    return 'Brush $percent%';
  }

  @override
  String get photoAiRemoveTitle => 'Remove the downloaded feature';

  @override
  String get photoAiNothingDownloaded => 'Nothing has been downloaded yet.';

  @override
  String photoAiRemoveBody(String size) {
    return 'Frees $size. Your photos stay as they are, and you can download it again anytime.';
  }

  @override
  String get coreKeepLargest => 'The largest';

  @override
  String get coreKeepSmallest => 'The smallest';

  @override
  String get analysisSelectExcept => 'In each group, select all except:';

  @override
  String get analysisStageEdges => 'Looking for similar files';

  @override
  String get analysisStageContent => 'Comparing the full content';

  @override
  String get analysisStagePhotos => 'Comparing photos';

  @override
  String analysisStageOf(int stage, int stages) {
    return 'Step $stage of $stages';
  }

  @override
  String analysisDoneOf(String done, String total) {
    return '$done of $total';
  }

  @override
  String analysisTimeLeftSeconds(int count) {
    return 'about $count s left';
  }

  @override
  String analysisTimeLeftMinutes(int count) {
    return 'about $count min left';
  }

  @override
  String get analysisLeaveHint => 'If you leave this screen the search stops, but what was already read is kept.';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get vaultForgetWarning => 'If you forget the password, the files can’t be recovered.';

  @override
  String get netFtpPlainWarning => 'Password and files travel unencrypted.';

  @override
  String get sortLargest => 'Largest first';

  @override
  String get sortSmallest => 'Smallest first';

  @override
  String get sortOldest => 'Oldest first';

  @override
  String get deleteRunning => 'Deleting…';

  @override
  String progressOf(String done, String total) {
    return '$done of $total';
  }

  @override
  String analysisCleanTrashNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items go to the trash and can be restored.',
      one: '$count item goes to the trash and can be restored.',
      zero: '$count items go to the trash and can be restored.',
    );
    return '$_temp0';
  }

  @override
  String analysisCleanTrashed(String size) {
    return '$size in the trash';
  }

  @override
  String get analysisLeftoversWarning =>
      'They may hold chats, photos and backups that exist only here, such as WhatsApp ones.';

  @override
  String get analysisAllCopiesTitle => 'Delete every copy?';

  @override
  String analysisAllCopiesMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In $count groups you selected every copy: none will be left.',
      one: 'In $count group you selected every copy: none will be left.',
      zero: 'In $count groups you selected every copy: none will be left.',
    );
    return '$_temp0';
  }

  @override
  String get analysisAllCopiesAction => 'Delete all';

  @override
  String analysisChangedSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items changed since the analysis and were kept',
      one: '$count item changed since the analysis and was kept',
      zero: '$count items changed since the analysis and were kept',
    );
    return '$_temp0';
  }

  @override
  String analysisSelectedFirst(String shown, String total) {
    return 'Selected the first $shown of $total. After deleting, select again.';
  }

  @override
  String compareUnreadable(String path) {
    return 'Couldn\'t read $path. Was the card or USB drive removed?';
  }

  @override
  String compareCheckingContentCount(int done, int total) {
    return 'Checking content byte by byte: $done of $total';
  }

  @override
  String get compareIsFolder => 'folder';

  @override
  String get netCheckCodeTitle => 'Check the code';

  @override
  String netCheckCodeBody(String peer, String host, String code) {
    return 'Check that the other device ($peer, $host) shows this code:\n\n$code\n\nIf it differs, cancel: another device may be pretending to be it.';
  }

  @override
  String get settingsQuick => 'Quick settings';

  @override
  String get settingsAllTopics => 'All settings';

  @override
  String get settingsTopicAppearanceHint => 'Theme, color, icons, folders and bar';

  @override
  String get settingsTopicDisplayHint => 'Hidden files, thumbnails and folder counts';

  @override
  String get settingsTopicFoldersHint => 'Start, download and received folders';

  @override
  String get settingsTopicPlayerHint => 'Resume, subtitles, speed and gestures';

  @override
  String get settingsTopicArchivesHint => 'Default archive format and level';

  @override
  String get settingsTopicEditorHint => 'Font size, line wrap and saving';

  @override
  String get settingsTopicNetworkHint => 'FTP server and uploading edited files';

  @override
  String get settingsTopicAppsHint => 'Backup before uninstalling and app leftovers';

  @override
  String get settingsTopicSecurityHint => 'Trash, app lock and server lock';

  @override
  String get settingsTopicCleanupHint => 'Auto clean, cache, trash and history';

  @override
  String get settingsTopicBackupHint => 'Export, import or restore settings';

  @override
  String get settingsTopicAboutHint => 'Version, updates, licenses and diagnostics';

  @override
  String get settingsHideStickers => 'Hide stickers';

  @override
  String get settingsHideStickersHint => 'Images skips sticker folders from WhatsApp, Telegram and others';

  @override
  String get analysisShowStickers => 'Show stickers';

  @override
  String get analysisHideStickers => 'Hide stickers';

  @override
  String get analysisStickersShown => 'Stickers now shown in Images';

  @override
  String get analysisStickersHidden => 'Stickers hidden from Images';

  @override
  String get errorNoSpace => 'Not enough free storage space';

  @override
  String get errorNoPermission => 'No permission to access this location';

  @override
  String get errorNotFound => 'The file or folder no longer exists';

  @override
  String get errorAlreadyExists => 'An item with that name already exists';

  @override
  String get errorReadOnly => 'The storage is write-protected';

  @override
  String get errorInUse => 'The file is in use by another program';

  @override
  String get errorNameTooLong => 'Name or path is too long';

  @override
  String get errorNetwork => 'Couldn’t reach the other device or server';

  @override
  String get errorTimeout => 'Took too long to respond';

  @override
  String browserUndoRenamed(int count) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items were restored under another name',
      one: '$countString item was restored under another name',
    );
    return '$_temp0';
  }

  @override
  String get browserUpFolder => 'Parent folder';

  @override
  String get browserCloseSearch => 'Close search';

  @override
  String get browserClearSelection => 'Clear selection';

  @override
  String get browserSelectHint => 'select';

  @override
  String browserFailedWithReason(int count, String reason) {
    final intl.NumberFormat countNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items failed: $reason',
      one: '$countString item failed: $reason',
    );
    return '$_temp0';
  }

  @override
  String get viewerSleepEndOfTrack => 'At the end of this song';

  @override
  String get viewerStopMusic => 'Stop music';

  @override
  String get viewerLyrics => 'Lyrics';

  @override
  String get viewerMediaInfo => 'File information';

  @override
  String get viewerInfoFile => 'File';

  @override
  String get viewerInfoFormat => 'Format';

  @override
  String get viewerInfoVideo => 'Video';

  @override
  String get viewerInfoAudio => 'Audio';

  @override
  String get viewerInfoSubtitle => 'Subtitle';

  @override
  String get editorProblems => 'Problems';

  @override
  String get editorNoProblems => 'No problems found';

  @override
  String editorUnclosed(String bracket) {
    return '“$bracket” opened and never closed';
  }

  @override
  String editorUnexpected(String bracket) {
    return '“$bracket” closes something that was never opened';
  }

  @override
  String get editorProblemsHint =>
      'Checks brackets, parentheses and braces; for JSON, XML and YAML, the full syntax; for JavaScript and TypeScript (Android), the errors and suggestions of the TypeScript compiler.';

  @override
  String get editorProject => 'Project folder';

  @override
  String get editorParentFolder => 'Use the parent folder';

  @override
  String get editorSearchInFiles => 'Search in all files';

  @override
  String get editorQuickOpen => 'Open project file';

  @override
  String get editorNoMatches => 'Nothing found';

  @override
  String get editorCloseTab => 'Close tab';

  @override
  String get editorShortcuts => 'Shortcuts';

  @override
  String get editorToggleComment => 'Comment/uncomment lines';

  @override
  String get editorDeleteLine => 'Delete line';

  @override
  String get editorDuplicateLine => 'Copy line down';

  @override
  String get editorSelectLine => 'Select line';

  @override
  String get editorShortcutsHint =>
      'On the phone: tap CTRL on the bar above the keyboard, then the letter. Swipe the bar for symbols.';

  @override
  String get settingsShareLogs => 'Share logs';

  @override
  String get settingsShareLogsHint =>
      'Sends the diagnostics with the developer mode log via WhatsApp, email… It may contain folder and file names, but not their contents.';

  @override
  String get settingsShareLogsHintOff =>
      'Sends the diagnostics via WhatsApp, email… Turn on developer mode, repeat the problem and share again for a complete log.';

  @override
  String get editorAnalyzing => 'analyzing…';

  @override
  String get safTitle => 'Folder protected by Android';

  @override
  String get safBodyRoot =>
      'Android only shows what\'s here with your permission. Tap Allow access, then \"Use this folder\". If the system won\'t allow it, open an app\'s folder below and allow just that one.';

  @override
  String get safBody => 'To see and change this folder, tap Allow access, then \"Use this folder\".';

  @override
  String get safAllow => 'Allow access';

  @override
  String get safDeniedRoot => 'Access wasn\'t granted. Open an app\'s folder here and allow just that one.';

  @override
  String get safDenied => 'Access wasn\'t granted. This device may not allow access to this folder.';

  @override
  String homeVersion(String v) {
    return 'version $v';
  }

  @override
  String get browserSlowFolder => 'Opening a large folder…';

  @override
  String get appearanceThemeAuto => 'Automatic';

  @override
  String get appearanceNexaBlue => 'Nexa blue';

  @override
  String get appearanceIcons => 'Icon style';

  @override
  String get appearanceIconsSquare => 'Square';

  @override
  String get appearanceIconsCircle => 'Circle';

  @override
  String get appearanceIconsOutline => 'Outline';

  @override
  String get appearanceFolders => 'Folder color';

  @override
  String get appearanceFoldersBlue => 'Blue';

  @override
  String get appearanceFoldersYellow => 'Yellow';

  @override
  String get appearanceBar => 'Bottom bar';

  @override
  String get appearanceBarFloating => 'Floating';

  @override
  String get appearanceBarFixed => 'Fixed';

  @override
  String get appearanceDensity => 'File list';

  @override
  String get appearanceDensityNormal => 'Normal';

  @override
  String get appearanceDensityCompact => 'Compact';

  @override
  String get appearanceWidget => 'Phone home screen';

  @override
  String get appearanceWidgetAdd => 'Add the widget';

  @override
  String get appearanceWidgetHint => 'Free space and Nexa shortcuts';

  @override
  String get appearanceReset => 'Back to the Nexa look';

  @override
  String browserRenamedTo(String name) {
    return 'Renamed to $name';
  }

  @override
  String get scanTool => 'Scan';

  @override
  String get scanDocument => 'Scan document';

  @override
  String get scanDocumentHint => 'Take a photo and save as PDF';

  @override
  String get scanPickPhotos => 'Choose photos';

  @override
  String scanPhotoFailed(String error) {
    return 'Couldn’t use the photo: $error';
  }

  @override
  String scanFileName(String date) {
    return 'Document $date';
  }

  @override
  String get scanDiscardTitle => 'Discard the pages?';

  @override
  String get scanDiscard => 'Discard';

  @override
  String scanDiscardMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages haven’t been saved yet.',
      one: '$count page hasn’t been saved yet.',
    );
    return '$_temp0';
  }

  @override
  String get scanTorch => 'Flashlight';

  @override
  String get scanAuto => 'Auto';

  @override
  String get scanManual => 'Manual';

  @override
  String get scanTake => 'Take photo';

  @override
  String get scanLooking => 'Point at the page';

  @override
  String get scanHold => 'Hold steady…';

  @override
  String get scanPermissionTitle => 'The scanner needs the camera';

  @override
  String get scanPermissionMessage => 'Photos stay on your device only.';

  @override
  String get scanPermissionAllow => 'Allow camera';

  @override
  String get scanNoCamera => 'Couldn’t open the camera';

  @override
  String get scanNoCameraHint => 'Close other apps using the camera, or use existing photos.';

  @override
  String get scanAdjust => 'Adjust';

  @override
  String get scanRotate => 'Rotate';

  @override
  String get scanWhole => 'Whole photo';

  @override
  String get scanDetected => 'Detected page';

  @override
  String get scanDone => 'Done';

  @override
  String get scanCorners => 'Corners';

  @override
  String get scanRetake => 'Retake';

  @override
  String scanPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '$count page',
      zero: 'No pages',
    );
    return '$_temp0';
  }

  @override
  String scanPageOf(int page, int total) {
    return 'Page $page of $total';
  }

  @override
  String scanPageRemoved(int page) {
    return 'Page $page deleted';
  }

  @override
  String get scanMoveBack => 'Move earlier';

  @override
  String get scanMoveNext => 'Move later';

  @override
  String get scanAddPage => 'Add page';

  @override
  String get scanFilterAll => 'Filter for all pages';

  @override
  String get scanFilterDocument => 'Document';

  @override
  String get scanFilterOriginal => 'Original';

  @override
  String get scanFilterGray => 'Gray';

  @override
  String get scanFilterBw => 'B&W';

  @override
  String get scanSaveTitle => 'Save document';

  @override
  String get scanSaveWhere => 'Save to…';

  @override
  String get scanFormatJpg => 'JPG images';

  @override
  String scanSaveFailed(String error) {
    return 'Couldn’t save: $error';
  }

  @override
  String scanSavedTo(String path) {
    return 'Saved to $path';
  }

  @override
  String browserCreateIn(String folder) {
    return 'Create in $folder';
  }

  @override
  String get scanQuality => 'Quality';

  @override
  String get scanQualityHigh => 'High';

  @override
  String get scanQualityMedium => 'Medium';

  @override
  String get scanQualitySmall => 'Small file';

  @override
  String scanSize(String quality, String size) {
    return '$quality · about $size';
  }

  @override
  String scanSizeWorking(String quality) {
    return '$quality · working out the size…';
  }

  @override
  String get signTool => 'Sign PDF';

  @override
  String get signTitle => 'Sign';

  @override
  String get signNew => 'New signature';

  @override
  String get signHere => 'Sign above the line';

  @override
  String get signInkColor => 'Ink color';

  @override
  String get signBlack => 'Black';

  @override
  String get signBlue => 'Blue';

  @override
  String get signKeep => 'Keep to use again';

  @override
  String get signKeepHint => 'Protected, on this device only';

  @override
  String signKeepFailed(String error) {
    return 'Signature used, but it wasn’t kept: $error';
  }

  @override
  String get signClear => 'Clear';

  @override
  String get signUse => 'Use';

  @override
  String get signSignature => 'Signature';

  @override
  String get signInitials => 'Initials';

  @override
  String get signDate => 'Date';

  @override
  String get signText => 'Text';

  @override
  String get signTextHint => 'Name, ID, city…';

  @override
  String get signTextEmpty => 'Type the text';

  @override
  String get signPut => 'Place';

  @override
  String get signPutTitle => 'Add to the PDF';

  @override
  String get signNewEither => 'New signature or initials';

  @override
  String get signToday => 'Today’s date';

  @override
  String get signForgetTitle => 'Delete the saved signature?';

  @override
  String get signForgetMessage => 'PDFs already signed don’t change.';

  @override
  String get signRepeat => 'Repeat';

  @override
  String get signSelectFirst => 'Tap the signature you want to repeat';

  @override
  String get signRepeatTitle => 'Repeat on pages';

  @override
  String get signRepeatHint => 'In the same place, on:';

  @override
  String get signOnlyThis => 'This one';

  @override
  String get signAllPages => 'All';

  @override
  String get signPickPages => 'Choose';

  @override
  String signApply(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Apply to $count pages',
      one: 'Apply to $count page',
    );
    return '$_temp0';
  }

  @override
  String get signFinish => 'Finish';

  @override
  String get signResize => 'Resize';

  @override
  String get signDiscardTitle => 'Leave without saving?';

  @override
  String get signDiscardMessage => 'What you added to the PDF will be lost.';

  @override
  String get signSaveTitle => 'Save signed PDF';

  @override
  String signFileName(String name) {
    return '$name - signed';
  }

  @override
  String get signCopy => 'Save a copy';

  @override
  String get signReplace => 'Replace original';

  @override
  String get signReplaced => 'Original replaced with the signed one';

  @override
  String get signNotCertificate => 'It’s a picture of your signature, like on paper. It isn’t a digital certificate.';

  @override
  String get signWrongPassword => 'The PDF password doesn’t match.';

  @override
  String get signCannot => 'This PDF can’t be changed. The original wasn’t touched.';

  @override
  String get tag => 'Tag';

  @override
  String get tags => 'Tags';

  @override
  String get tagsEdit => 'Edit';

  @override
  String get tagsDone => 'Done';

  @override
  String tagsNames(String names) {
    return 'Tags: $names';
  }

  @override
  String tagsOfItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tags for $count items',
      one: 'Tags for $count item',
    );
    return '$_temp0';
  }

  @override
  String get tagNew => 'New tag';

  @override
  String get tagEdit => 'Edit tag';

  @override
  String get tagDelete => 'Delete tag';

  @override
  String get tagName => 'Name';

  @override
  String get tagColor => 'Color';

  @override
  String get tagAny => 'Any tag';

  @override
  String get tagImportant => 'Important';

  @override
  String get tagWork => 'Work';

  @override
  String get tagPersonal => 'Personal';

  @override
  String get tagNameEmpty => 'Give the tag a name';

  @override
  String get tagNameTaken => 'There is already a tag with that name';

  @override
  String tagDeleteTitle(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String tagDeleteMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items lose this tag. The files are not deleted.',
      one: '$count item loses this tag. The file is not deleted.',
    );
    return '$_temp0';
  }

  @override
  String tagDeleted(String name) {
    return 'Tag \"$name\" deleted';
  }

  @override
  String get tagUndo => 'Undo';

  @override
  String get tagTakeOff => 'Remove from this tag';

  @override
  String tagRemovedFrom(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tag removed from $count items',
      one: 'Tag removed from $count item',
    );
    return '$_temp0';
  }

  @override
  String get tagCopyAll => 'Copy all';

  @override
  String tagCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items copied. Open the destination folder and tap Paste.',
      one: '$count item copied. Open the destination folder and tap Paste.',
    );
    return '$_temp0';
  }

  @override
  String get tagEmpty => 'Nothing with this tag';

  @override
  String get tagEmptyHint => 'Select files or folders, open More and tap Tags.';

  @override
  String get tagsNone => 'No tags';

  @override
  String get tagsNoneHint => 'Create one to group files from different folders.';

  @override
  String get tagColorRed => 'Red';

  @override
  String get tagColorOrange => 'Orange';

  @override
  String get tagColorYellow => 'Yellow';

  @override
  String get tagColorGreen => 'Green';

  @override
  String get tagColorTeal => 'Teal';

  @override
  String get tagColorBlue => 'Blue';

  @override
  String get tagColorPurple => 'Purple';

  @override
  String get tagColorGray => 'Gray';

  @override
  String get readerCopyText => 'Copy text';

  @override
  String readerCopyPages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Copy text from the pages',
      one: 'Copy text from the page',
    );
    return '$_temp0';
  }

  @override
  String get readerGetTitle => 'Download the text reader?';

  @override
  String get readerNotNow => 'Not now';

  @override
  String get readerReading => 'Reading the text…';

  @override
  String readerLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count lines', one: '$count line');
    return '$_temp0';
  }

  @override
  String get readerSeeText => 'View as text';

  @override
  String get readerTextTitle => 'Photo text';

  @override
  String get readerPagesTitle => 'Text from the pages';

  @override
  String get readerCopyAll => 'Copy all';

  @override
  String get readerSaveTxt => 'Save .txt';

  @override
  String get readerCopied => 'Text copied';

  @override
  String get readerCopyBoleto => 'Copy payment slip code';

  @override
  String get readerBoletoCopied => 'Payment slip code copied';

  @override
  String readerSaved(String name) {
    return 'Saved: $name';
  }

  @override
  String get readerNothing => 'No text found';

  @override
  String get readerNothingHint => 'Try a closer photo, well lit and steady. Handwriting may not be read.';

  @override
  String get readerLeave => 'Leave';

  @override
  String get readerLeaveBody => 'Your changes to the text will be lost.';

  @override
  String get tilesTitle => 'Quick Settings';

  @override
  String get tilesRow => 'Quick Settings tiles';

  @override
  String get tilesRowHint => 'Scan, View on PC, Clean and Send';

  @override
  String get tilesIntro =>
      'Nexa buttons next to Wi-Fi and the flashlight, in the panel you pull down from the top of the screen.';

  @override
  String get tilesClean => 'Clean';

  @override
  String get tilesScanHint => 'Opens the scanner camera';

  @override
  String get tilesPcHint => 'Opens already on, showing the address';

  @override
  String get tilesCleanHint => 'Opens the cleaner';

  @override
  String get tilesSendHint => 'Opens sending to another device';

  @override
  String get tilesAdd => 'Add';

  @override
  String get tilesAdded => 'Added';

  @override
  String get tilesNotAdded => 'The button was not added. You can also drag it in while editing Quick Settings.';

  @override
  String get tilesRemoveHow =>
      'Android adds the button at the end of the panel. To move it to the front or remove it, pull the panel down twice and tap edit (pencil).';

  @override
  String get tilesByHand =>
      'On this Android version you add the buttons yourself: pull the panel down twice, tap edit (pencil) and drag the Nexa buttons up.';

  @override
  String get splitOpen => 'Two panes';

  @override
  String get splitClose => 'Single pane';

  @override
  String get splitSwap => 'Swap sides';

  @override
  String get splitCopy => 'Copy to the other side';

  @override
  String get splitMove => 'Move to the other side';

  @override
  String splitDropMove(String name) {
    return 'Drop to move to $name';
  }

  @override
  String splitDropCopy(String name) {
    return 'Drop to copy to $name';
  }

  @override
  String get splitKeyOther => 'Go to the other pane';

  @override
  String get photoIndexTitle => 'Search text in photos';

  @override
  String get photoIndexRowHint => 'Find a photo by what is written in it';

  @override
  String get photoIndexOn => 'Read text in photos';

  @override
  String get photoIndexOnHint => 'To find a photo by what is written in it. Everything stays on the device.';

  @override
  String get photoIndexFolders => 'Folders';

  @override
  String get photoIndexAddFolder => 'Choose another folder';

  @override
  String get photoIndexPick => 'Read photos from which folder?';

  @override
  String photoIndexProgress(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat = intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$doneString of $totalString photos read';
  }

  @override
  String get photoIndexNoPhotos => 'No photos in these folders';

  @override
  String get photoIndexAllRead => 'All read. New photos are read while the phone is charging and idle.';

  @override
  String get photoIndexReading => 'Reading now. You can leave the app: it keeps reading for a few minutes.';

  @override
  String get photoIndexWhen => 'Continues when the phone is charging and idle.';

  @override
  String get photoIndexReadNow => 'Read now';

  @override
  String get photoIndexStop => 'Stop';

  @override
  String get photoIndexForget => 'Delete what was read';

  @override
  String photoIndexForgetHint(String size) {
    return 'Frees $size. Your photos stay.';
  }

  @override
  String get photoIndexForgetBody =>
      'Search in photo text is turned off and the text that was read is deleted. Your photos do not change.';

  @override
  String get photoIndexInNames => 'In names';

  @override
  String get photoIndexInPhotos => 'In photo text';

  @override
  String get photoIndexTip => 'You can also search what is written in your photos. Turn it on in Settings.';

  @override
  String get pdfPagesTool => 'Organize pages';

  @override
  String get pdfPagesHint => 'Hold a page and drag it to change the order.';

  @override
  String pdfSelected(int n) {
    return '$n selected';
  }

  @override
  String get pdfSelectAll => 'All';

  @override
  String get pdfRotate => 'Rotate';

  @override
  String get pdfExtract => 'Extract';

  @override
  String get pdfDuplicate => 'Duplicate';

  @override
  String get pdfRemove => 'Delete';

  @override
  String get pdfKeepOne => 'The PDF needs at least one page.';

  @override
  String get pdfInsert => 'Insert pages';

  @override
  String get pdfFromPdf => 'From another PDF';

  @override
  String get pdfFromPdfHint => 'Choose all or just some';

  @override
  String get pdfFromPhotos => 'Photos';

  @override
  String get pdfFromPhotosHint => 'Each photo becomes a page';

  @override
  String get pdfFromScan => 'Scan now';

  @override
  String get pdfFromScanHint => 'With the camera';

  @override
  String get pdfBlank => 'Blank page';

  @override
  String get pdfPickPages => 'Which pages?';

  @override
  String pdfInsertCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: 'Insert $n pages', one: 'Insert 1 page');
    return '$_temp0';
  }

  @override
  String pdfOrganizedName(String name) {
    return '$name (organized)';
  }

  @override
  String get pdfSaveNew => 'As a new PDF';

  @override
  String get pdfSaveNewHint => 'The original doesn\'t change';

  @override
  String get pdfSaveReplace => 'Replace the original';

  @override
  String get pdfSaveReplaceHint => 'The old one goes to the trash';

  @override
  String get pdfReplaced => 'PDF replaced. The old one is in the trash.';

  @override
  String get pdfDiscardTitle => 'Leave without saving?';

  @override
  String get pdfDiscardMessage => 'Your page changes will be lost.';

  @override
  String get pdfDiscard => 'Leave without saving';

  @override
  String get pdfSignedTitle => 'Digitally signed PDF';

  @override
  String get pdfSignedMessage =>
      'Changing the pages invalidates the certificate signature. The original only changes if you choose to replace it when saving.';

  @override
  String get pdfSignedGo => 'Continue';

  @override
  String get shrinkTool => 'Reduce size';

  @override
  String get shrinkPdfTool => 'Reduce PDF';

  @override
  String get shrinkPhotosTool => 'Reduce photos';

  @override
  String get shrinkLight => 'Light';

  @override
  String get shrinkMedium => 'Medium';

  @override
  String get shrinkStrong => 'Strong';

  @override
  String get shrinkLightHint => 'You can barely notice the difference.';

  @override
  String get shrinkMediumHint => 'Good for reading on screen and printing.';

  @override
  String get shrinkStrongHint => 'For quick sending; loses detail when zoomed in.';

  @override
  String get shrinkCompare => 'Compare before and after';

  @override
  String get shrinkBefore => 'Before';

  @override
  String get shrinkAfter => 'After';

  @override
  String get shrinkAmount => 'Reduction';

  @override
  String get shrinkFit => 'Or fit in';

  @override
  String get shrinkFitLabel => 'Size in MB';

  @override
  String get shrinkFitInvalid => 'Enter a size in MB, such as 3 or 1.5.';

  @override
  String get shrinkFitOther => 'Another size';

  @override
  String shrinkFits(String size) {
    return 'Fits in $size';
  }

  @override
  String shrinkSmallest(String size) {
    return 'Can\'t get down to $size. This is the smallest possible.';
  }

  @override
  String shrinkPercent(int n) {
    return '$n% smaller';
  }

  @override
  String get shrinkSmall => 'This PDF is already small. It\'s not worth reducing.';

  @override
  String get shrinkSmallPhotos => 'They\'re already small. It\'s not worth reducing.';

  @override
  String get shrinkLocked => 'Password-protected PDF';

  @override
  String get shrinkLockedHint => 'Reducing would remove the file\'s password, so Nexa doesn\'t reduce protected PDFs.';

  @override
  String shrinkFileName(String name) {
    return '$name (reduced)';
  }

  @override
  String shrinkPhotoCount(int n) {
    return '$n photos';
  }

  @override
  String get shrinkAsIs => 'Already small';

  @override
  String shrinkSaved(int n, String place) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n photos saved to $place',
      one: '1 photo saved to $place',
    );
    return '$_temp0';
  }

  @override
  String shrinkFailed(String error) {
    return 'Couldn\'t reduce: $error';
  }

  @override
  String get shrinkFitHint => 'The best quality that fits the limit.';

  @override
  String shrinkPhotoName(String name) {
    return '$name (reduced)';
  }

  @override
  String get locationTitle => 'Location in photos';

  @override
  String get locationRowHint => 'Remove where a photo was taken when sending it';

  @override
  String locationAskTitle(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n photos show where they were taken',
      one: 'This photo shows where it was taken',
    );
    return '$_temp0';
  }

  @override
  String get locationAskBody => 'Whoever gets the file can see the exact place on a map.';

  @override
  String get locationSendWithout => 'Send without location';

  @override
  String get locationSendAsIs => 'Send as is';

  @override
  String get locationRemember => 'Don\'t ask again';

  @override
  String locationFailed(String error) {
    return 'Couldn\'t remove the location. Nothing was sent. $error';
  }

  @override
  String get locationIntro => 'When sending a photo that shows where it was taken:';

  @override
  String get locationAsk => 'Ask';

  @override
  String get locationAskHint => 'You decide each time';

  @override
  String get locationRemove => 'Always remove the location';

  @override
  String get locationRemoveHint => 'Sends a copy without the place, without asking';

  @override
  String get locationKeep => 'Send as is';

  @override
  String get locationKeepHint => 'Doesn\'t warn or change anything';

  @override
  String get locationBackupNote =>
      'Applies to photos you pick one by one when sharing, sending by code or to another device. Folders, videos, backup and sync are sent complete.';

  @override
  String get locationClean => 'Remove location';

  @override
  String get locationCleanAll => 'Remove all data';

  @override
  String get locationCleanTitle => 'Remove this photo\'s location?';

  @override
  String get locationCleanBody => 'The image doesn\'t change. The place can\'t be recovered.';

  @override
  String get locationCleanAllTitle => 'Remove all data from this photo?';

  @override
  String get locationCleanAllBody =>
      'This removes the place, the date it was taken, the camera and the motion photo\'s video. HDR photos become regular ones. This can\'t be undone.';

  @override
  String get locationCleanOk => 'Remove';

  @override
  String get locationCleaned => 'Data removed.';

  @override
  String get statusTitle => 'Status';

  @override
  String get statusTool => 'Status';

  @override
  String get statusFolderName => 'WhatsApp Status';

  @override
  String get statusAll => 'All';

  @override
  String get statusPhotos => 'Photos';

  @override
  String get statusVideos => 'Videos';

  @override
  String get statusPhoto => 'Photo';

  @override
  String get statusVideo => 'Video';

  @override
  String get statusPlay => 'Play';

  @override
  String get statusSavedTag => 'Saved';

  @override
  String statusHint(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n statuses', one: '1 status');
    return '$_temp0. To see more, open them in WhatsApp first.';
  }

  @override
  String statusPicked(int n) {
    return '$n selected';
  }

  @override
  String get statusPickAll => 'Select all';

  @override
  String statusSaveN(int n) {
    return 'Save $n';
  }

  @override
  String statusSaved(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n statuses saved to the gallery.',
      one: 'Status saved to the gallery.',
    );
    return '$_temp0';
  }

  @override
  String get statusAlreadySaved => 'Already saved.';

  @override
  String get statusOpenFolder => 'View';

  @override
  String get statusSavedFolder => 'View saved';

  @override
  String statusSaveFailed(String error) {
    return 'Couldn\'t save. $error';
  }

  @override
  String get statusOpenWhatsApp => 'Open WhatsApp';

  @override
  String get statusNoWhatsApp => 'WhatsApp isn\'t installed.';

  @override
  String get statusEmptyTitle => 'No statuses here';

  @override
  String get statusEmptyBody =>
      'View statuses in WhatsApp and come back: they show up here, ready to keep. They disappear in about 24 hours; what you save stays.';

  @override
  String get statusRetry => 'Look again';

  @override
  String get statusGone => 'This status is no longer on the device.';

  @override
  String get waCleanTitle => 'WhatsApp cleanup';

  @override
  String get waReading => 'Adding up the files…';

  @override
  String get waNothing => 'WhatsApp hasn\'t stored any files on this device yet.';

  @override
  String waOfStorage(String total) {
    return 'of $total on the phone';
  }

  @override
  String get waVideos => 'Videos';

  @override
  String get waPhotos => 'Photos';

  @override
  String get waAudios => 'Audio';

  @override
  String get waStickers => 'Stickers and GIFs';

  @override
  String get waDocuments => 'Documents';

  @override
  String get waOthers => 'Other';

  @override
  String waVoice(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n audio files', one: '1 audio file');
    return '$_temp0';
  }

  @override
  String waSent(int n) {
    return '$n sent by you';
  }

  @override
  String get waStart => 'A good start';

  @override
  String get waCopies => 'Duplicates';

  @override
  String get waCopiesHint => 'The same file received more than once';

  @override
  String get waOld => 'Over 1 year old';

  @override
  String get waOldHint => 'You review before deleting';

  @override
  String get stickerTitle => 'New sticker';

  @override
  String get stickerTool => 'Create sticker';

  @override
  String get stickerPick => 'Choose the photo for the sticker';

  @override
  String get stickerCut => 'Cutout';

  @override
  String get stickerText => 'Text';

  @override
  String get stickerDraw => 'Draw';

  @override
  String get stickerOutline => 'No background, with outline';

  @override
  String get stickerOutlineHint => 'The white border stands out in any chat';

  @override
  String get stickerPlain => 'No background';

  @override
  String get stickerPlainHint => 'Just the cutout';

  @override
  String get stickerWhole => 'Whole photo';

  @override
  String get stickerWholeHint => 'With the background and rounded corners';

  @override
  String get stickerCutNote => 'Changing the cutout starts the sticker over. You can undo it.';

  @override
  String get stickerPackName => 'My pack';

  @override
  String stickerPackNameN(int n) {
    return 'My pack $n';
  }

  @override
  String stickerCount(int n, int total) {
    return '$n of $total';
  }

  @override
  String get stickerNew => 'New sticker';

  @override
  String get stickerSaving => 'Saving…';

  @override
  String stickerMissing(int n) {
    return 'Added to the pack. WhatsApp needs 3: $n to go.';
  }

  @override
  String get stickerAdded => 'Pack added to WhatsApp.';

  @override
  String stickerFailed(String error) {
    return 'That didn\'t work. $error';
  }

  @override
  String get stickerRemoveTitle => 'Remove from the pack?';

  @override
  String get stickerRemoveBody => 'The sticker is deleted from here. Those you already sent stay in the chats.';

  @override
  String get stickerLeaveTitle => 'Leave without saving?';

  @override
  String get stickerLeaveBody => 'Your changes to this sticker will be lost.';

  @override
  String get speechTitle => 'Audio to text';

  @override
  String get speechAction => 'Turn into text';

  @override
  String get speechPick => 'Choose the audio';

  @override
  String get speechPreparing => 'Opening the audio…';

  @override
  String get speechReading => 'Writing…';

  @override
  String get speechStop => 'Stop';

  @override
  String get speechStart => 'Turn into text';

  @override
  String get speechStopped => 'This audio\'s text shows up here.';

  @override
  String get speechNothing => 'No speech found in this audio.';

  @override
  String speechFailed(String error) {
    return 'Couldn\'t read this audio. $error';
  }

  @override
  String get speechRetry => 'Try again';

  @override
  String get speechAgain => 'Read again';

  @override
  String get speechNote => 'May contain mistakes. Tap a sentence to hear it. Nothing leaves the device.';

  @override
  String get speechCopy => 'Copy text';

  @override
  String get speechCopied => 'Text copied.';

  @override
  String get speechPause => 'Pause';

  @override
  String get speechBadFile => 'The file may be damaged or have no sound.';

  @override
  String get mediaNoSound => 'This file has no sound.';

  @override
  String get mediaBadFile => 'The file may be damaged or in a format this device can\'t open.';

  @override
  String get mediaBadVideo => 'Couldn\'t open this video.';

  @override
  String mediaFailed(String text) {
    return 'That didn\'t work. $text';
  }

  @override
  String get mediaStopTitle => 'Stop now?';

  @override
  String get mediaStopBody => 'What was done so far is lost. The original stays as it is.';

  @override
  String get mediaStop => 'Stop';

  @override
  String get mediaKeep => 'Continue';

  @override
  String get videoShrinkTool => 'Shrink video';

  @override
  String get videoShrinkAction => 'Shrink';

  @override
  String get videoShrinking => 'Shrinking…';

  @override
  String get videoQuality => 'Quality';

  @override
  String get videoHigh => 'High';

  @override
  String get videoMedium => 'Medium';

  @override
  String get videoLow => 'Low';

  @override
  String get videoHighHint => 'Good for TV too.';

  @override
  String get videoMediumHint => 'Good for watching on the phone.';

  @override
  String get videoLowHint => 'For quick sending; loses detail.';

  @override
  String get videoSmall => 'This video is already small. Not worth shrinking like this.';

  @override
  String get splitTool => 'Split video';

  @override
  String get splitAction => 'Split into parts';

  @override
  String get splitEach => 'Each part with';

  @override
  String get splitSeconds => 'Seconds';

  @override
  String get splitOther => 'Other length';

  @override
  String splitInvalid(int n) {
    return 'Enter 3 to $n seconds.';
  }

  @override
  String get splitReading => 'Working out the parts…';

  @override
  String splitParts(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n parts', one: '1 part');
    return '$_temp0';
  }

  @override
  String splitShortEnd(int n) {
    return 'The last part is only $n s long.';
  }

  @override
  String get splitJoin => 'Join with the previous one';

  @override
  String get splitUnjoin => 'Separate the last one again';

  @override
  String splitPlayPart(int n) {
    return 'Play part $n';
  }

  @override
  String get splitting => 'Splitting…';

  @override
  String get splitSave => 'Save parts';

  @override
  String splitName(String text, int n) {
    return '$text - part $n';
  }

  @override
  String splitSaved(int n, String text) {
    return '$n parts saved to $text';
  }

  @override
  String get splitShort => 'This video is too short to split.';

  @override
  String get turnTool => 'Rotate video';

  @override
  String get turnLeft => 'Left';

  @override
  String get turnRight => 'Right';

  @override
  String get turning => 'Rotating…';

  @override
  String turnName(String text) {
    return '$text (rotated)';
  }

  @override
  String get soundTool => 'Extract audio';

  @override
  String get soundPart => 'Section';

  @override
  String soundWhole(String text) {
    return 'Whole audio · $text';
  }

  @override
  String soundLength(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n seconds', one: '1 second');
    return '$_temp0';
  }

  @override
  String get soundStartAt => 'Starts at';

  @override
  String get soundEndAt => 'Ends at';

  @override
  String get soundRingtone => 'Use as ringtone';

  @override
  String get soundSave => 'Save audio';

  @override
  String get soundSaving => 'Saving the audio…';

  @override
  String get ringtoneTool => 'Cut for ringtone';

  @override
  String get ringtoneListen => 'Listen';

  @override
  String get ringtoneSet => 'Set';

  @override
  String get ringtoneFadeIn => 'Fade in';

  @override
  String get ringtoneFadeOut => 'Fade out';

  @override
  String get ringtoneUse => 'Use for';

  @override
  String get ringtoneCall => 'Calls';

  @override
  String get ringtoneAlarm => 'Alarm';

  @override
  String get ringtoneNotice => 'Notifications';

  @override
  String get ringtoneMaking => 'Cutting…';

  @override
  String get songTool => 'Edit song';

  @override
  String get songArtist => 'Artist';

  @override
  String get songAlbum => 'Album';

  @override
  String get songTrack => 'Track';

  @override
  String get songChangeCover => 'Change cover';

  @override
  String get songPickCover => 'Choose the cover';

  @override
  String get songBadCover => 'Couldn\'t open this photo.';

  @override
  String songAll(int n) {
    return 'Apply artist, album and cover to the $n songs in this folder';
  }

  @override
  String songAllTitle(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Change $n more songs?',
      one: 'Change 1 more song?',
    );
    return '$_temp0';
  }

  @override
  String get songAllBody => 'Their artist, album and cover are replaced with this song\'s. This can\'t be undone.';

  @override
  String get songAllOk => 'Change';

  @override
  String get songSaving => 'Saving…';

  @override
  String songSaved(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n songs updated.', one: 'Song updated.');
    return '$_temp0';
  }

  @override
  String songSavedSome(int n, int m) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n songs updated', one: '1 song updated');
    return '$_temp0; $m couldn\'t be changed.';
  }

  @override
  String get songUnsupported => 'This file\'s details can\'t be edited.';

  @override
  String get homeCategoryDocs => 'Documents';

  @override
  String get videoSoundLost => 'This device can\'t read this video\'s sound. The copy would have no sound.';

  @override
  String photoFailed(String text) {
    return 'That did not work with this photo. $text';
  }

  @override
  String photoSavedTo(String text) {
    return 'Photo saved to $text';
  }

  @override
  String get photoSee => 'View';

  @override
  String nPhotos(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n photos', one: '1 photo');
    return '$_temp0';
  }

  @override
  String get print => 'Print';

  @override
  String get connect => 'Connect';

  @override
  String get colorCream => 'Cream';

  @override
  String get colorBlue => 'Blue';

  @override
  String get colorPink => 'Pink';

  @override
  String get colorIce => 'Ice';

  @override
  String get colorGrey => 'Grey';

  @override
  String get collageTitle => 'Collage';

  @override
  String get collageTool => 'Photo collage';

  @override
  String get collagePick => 'Choose 2 to 9 photos';

  @override
  String get collageTooFew => 'Choose at least 2 photos.';

  @override
  String collageTooMany(int n) {
    return 'A collage takes up to $n photos.';
  }

  @override
  String get collageReset => 'Start over';

  @override
  String get collageHint => 'Drag a photo to swap places. Tap it to adjust.';

  @override
  String get collageAdjustHint => 'Drag to move and pinch to zoom.';

  @override
  String get collageAdd => 'Add';

  @override
  String get collageChange => 'Change photo';

  @override
  String collagePhotoOf(int a, int n) {
    return 'Photo $a of $n';
  }

  @override
  String get collageModel => 'Layout';

  @override
  String collageModelN(int n) {
    return 'Layout $n';
  }

  @override
  String get collageFormat => 'Shape';

  @override
  String get collageSquare => 'Square';

  @override
  String get collageStatus => 'Status';

  @override
  String get collageFree => 'Free';

  @override
  String get collageProportion => 'Ratio';

  @override
  String get collageBorders => 'Borders';

  @override
  String get collageGap => 'Width';

  @override
  String get collageRound => 'Corners';

  @override
  String collageName(String text) {
    return 'Collage $text';
  }

  @override
  String get heicTool => 'HEIC to JPG';

  @override
  String get heicTitle => 'Convert to JPG';

  @override
  String heicCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n HEIC photos selected',
      one: '1 HEIC photo selected',
    );
    return '$_temp0';
  }

  @override
  String get heicBest => 'Best';

  @override
  String get heicSmall => 'Smaller file';

  @override
  String get heicTrash => 'Move the HEIC files to the trash afterwards';

  @override
  String get heicWorking => 'Converting…';

  @override
  String heicConvert(int n) {
    return 'Convert $n';
  }

  @override
  String heicDone(int n, String text) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n photos saved to $text.',
      one: '1 photo saved to $text.',
    );
    return '$_temp0';
  }

  @override
  String heicTrashed(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n HEIC files in the trash.',
      one: '1 HEIC in the trash.',
    );
    return '$_temp0';
  }

  @override
  String heicFailed(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n could not be opened.',
      one: '1 could not be opened.',
    );
    return '$_temp0';
  }

  @override
  String get idTitle => 'ID photo';

  @override
  String get idBack => 'Background';

  @override
  String get idBackOriginal => 'Original';

  @override
  String get idSize => 'Size';

  @override
  String get idInches => '2×2 in';

  @override
  String idSheet(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '10×15 cm sheet with $n photos',
      one: '10×15 cm sheet with 1 photo',
    );
    return '$_temp0';
  }

  @override
  String get idSaveSheet => 'Save sheet';

  @override
  String get idSaveOne => 'Save just the photo';

  @override
  String get idHint => 'Drag to frame and pinch to zoom.';

  @override
  String get idNoFace => 'No face found. Frame it by hand: head inside the line.';

  @override
  String get idFrame => 'Photo framing';

  @override
  String idSheetName(String text, String b) {
    return '$text ($b sheet)';
  }

  @override
  String idPhotoName(String text, String b) {
    return '$text ($b)';
  }

  @override
  String get facesTitle => 'Hide faces';

  @override
  String get facesLooking => 'Looking for faces…';

  @override
  String facesFound(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n faces found', one: '1 face found');
    return '$_temp0';
  }

  @override
  String facesHidden(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n hidden', zero: 'none hidden');
    return '$_temp0';
  }

  @override
  String get facesNone => 'No faces found. Cover what you want to hide with your finger.';

  @override
  String get facesSquares => 'Pixels';

  @override
  String get facesBlur => 'Blur';

  @override
  String get facesEmoji => 'Emoji';

  @override
  String get facesMark => 'Cover another part with your finger';

  @override
  String get facesMarkDone => 'Done';

  @override
  String get facesMarkHint => 'Drag over what you want to cover.';

  @override
  String get facesCheck => 'Check before sending: a face may be missed.';

  @override
  String facesFace(int n) {
    return 'Face $n';
  }

  @override
  String get facesArea => 'Covered part';

  @override
  String facesName(String text) {
    return '$text (faces hidden)';
  }

  @override
  String get qrTool => 'Read QR code in photo';

  @override
  String get qrMenu => 'Read QR code';

  @override
  String get qrLooking => 'Looking for the code…';

  @override
  String get qrNone =>
      'No QR code found in this photo. If it is small or tilted, crop the photo around it and try again.';

  @override
  String get qrCannotOpen => 'This photo could not be opened.';

  @override
  String qrMany(int n) {
    return '$n codes in this photo. Tap another one to see it.';
  }

  @override
  String get qrCopied => 'Copied';

  @override
  String get qrCopyAll => 'Copy the code text';

  @override
  String get qrText => 'Text';

  @override
  String get qrOpen => 'Open';

  @override
  String get qrWifi => 'Wi-Fi network';

  @override
  String get qrWifiOpen => 'no password';

  @override
  String get qrWifiSecret => 'hidden password';

  @override
  String get qrCopyName => 'Copy name';

  @override
  String get qrCopyPassword => 'Copy password';

  @override
  String get qrPasswordCopied => 'Password copied';

  @override
  String get qrWifiPaste => 'Pick the network in the list and paste the password, already copied.';

  @override
  String qrPix(String text) {
    return 'Pix to $text';
  }

  @override
  String get qrPixAnyAmount => 'amount up to you';

  @override
  String get qrPixCopy => 'Copy Pix code';

  @override
  String get qrPixCopied => 'Code copied. Paste it in your bank app.';

  @override
  String get qrPixNote => 'Check the name and amount in your bank app before paying.';

  @override
  String get qrPixBad => 'This code looks altered or incomplete. Ask the sender for another one.';

  @override
  String get qrContact => 'Contact';

  @override
  String get qrCopyPhone => 'Copy number';

  @override
  String get qrSaveContact => 'Save contact';

  @override
  String get qrLinkWarning =>
      'Check the address before opening: it is not a secure connection or has look-alike letters.';

  @override
  String get memoryTitle => 'On this day';

  @override
  String memoryYearsAgo(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n years ago', one: '1 year ago');
    return '$_temp0';
  }

  @override
  String get memoryShare => 'Share memory';

  @override
  String get memoryAsCollage => 'Make a collage';

  @override
  String memoryCollageSome(int n) {
    return 'With $n of the photos';
  }

  @override
  String memoryAsPhotos(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: 'Send the $n photos', one: 'Send the photo');
    return '$_temp0';
  }

  @override
  String get memoryNone => 'No photos from this day';

  @override
  String get memoryNoneHint => 'When there are photos from this date in other years, they show up here.';

  @override
  String get memoryNotice => 'Notify in the morning';

  @override
  String get memoryNoticeOn => 'You get a notice around 9 am on days with memories.';

  @override
  String get memoryNoticeOff => 'Notice off';

  @override
  String get memoryNeedsNotice => 'Allow Nexa notifications in Android settings.';

  @override
  String get memoryWidget => 'Add to home screen';

  @override
  String get photoWidgetAdd => 'Photo widget';

  @override
  String get photoWidgetHint => 'On this day, favorites or an album, changing by itself';

  @override
  String get mapTitle => 'Photo map';

  @override
  String get mapAskTitle => 'Use the internet map?';

  @override
  String get mapAskBody =>
      'The map comes from OpenStreetMap. It receives your internet address and the area you are looking at. Your photos are not sent.';

  @override
  String get mapAskOk => 'Open map';

  @override
  String get mapReading => 'Reading where the photos were taken…';

  @override
  String get mapNone => 'No photos with a place';

  @override
  String get mapNoneHint => 'The camera only saves the place when its location option is on.';

  @override
  String get mapNoName => 'Unnamed place';

  @override
  String get mapSeeAll => 'See all';

  @override
  String get mapCredit => '© OpenStreetMap · GeoNames';

  @override
  String get mapOffline => 'No internet: the map may be incomplete';

  @override
  String get badTitle => 'Bad photos';

  @override
  String get badTool => 'Blurry photos';

  @override
  String get badLooking => 'Looking for blurry and dark photos…';

  @override
  String badProgress(String a, String b) {
    return '$a of $b';
  }

  @override
  String get badNone => 'No bad photos';

  @override
  String get badNoneHint => 'Your camera photos look fine.';

  @override
  String get badShaky => 'Blurry';

  @override
  String get badDark => 'Dark';

  @override
  String get badFinger => 'Finger on lens';

  @override
  String get badHint => 'Tap to mark. What you delete goes to the trash.';

  @override
  String badDelete(int n, String text) {
    return 'Delete $n · $text';
  }

  @override
  String get uiOpenRefused => 'The other app did not let Nexa read this file. Download it and open it from here.';

  @override
  String get subFont => 'Font';

  @override
  String get subFontApp => 'Default';

  @override
  String get subFontSerif => 'Serif';

  @override
  String get subFontMono => 'Typewriter';

  @override
  String get subFontNarrow => 'Narrow';

  @override
  String get subFontHand => 'Handwritten';

  @override
  String get subBold => 'Bold';

  @override
  String get subColor => 'Color';

  @override
  String get subEdge => 'Outline';

  @override
  String get subEdgeNone => 'None';

  @override
  String get subEdgeShadow => 'Shadow';

  @override
  String get subEdgeThin => 'Thin';

  @override
  String get subEdgeMedium => 'Medium';

  @override
  String get subEdgeThick => 'Thick';

  @override
  String get subEdgeColor => 'Outline color';

  @override
  String get subBack => 'Background';

  @override
  String get subBackNone => 'None';

  @override
  String get subBackLight => 'Light';

  @override
  String get subBackDark => 'Dark';

  @override
  String get subBackFull => 'Black';

  @override
  String get subHeight => 'Height on screen';

  @override
  String netCastWithSubtitle(String name) {
    return 'With subtitle $name';
  }

  @override
  String get netCastSubtitleHint =>
      'If the TV does not show it, turn subtitles on with its remote. Some models do not accept subtitles sent by the phone.';

  @override
  String netCastNotice(String name) {
    return 'Casting to $name';
  }

  @override
  String get netCastSilent => 'The TV is not responding. Trying again…';

  @override
  String get netCastTimeout => 'The TV took too long to respond. Check that it is on and on the same Wi-Fi network.';

  @override
  String get netCastReconnecting => 'Connection to the TV dropped. Reconnecting…';

  @override
  String get netCastReconnectFailed =>
      'Could not reconnect to the TV. Check that it is still on and on the same network.';

  @override
  String get orgTitle => 'Organize Downloads';

  @override
  String get orgDocuments => 'Documents';

  @override
  String get orgImages => 'Images';

  @override
  String get orgInstallers => 'Installers';

  @override
  String get orgVideos => 'Videos';

  @override
  String get orgMusic => 'Music';

  @override
  String get orgArchives => 'Archives';

  @override
  String get orgOthers => 'Others';

  @override
  String orgLoose(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n loose files', one: '1 loose file');
    return '$_temp0';
  }

  @override
  String get orgByType => 'By type';

  @override
  String get orgByMonth => 'By month';

  @override
  String get orgByBoth => 'Both';

  @override
  String orgStay(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n stay where they are',
      one: '1 stays where it is',
    );
    return '$_temp0';
  }

  @override
  String get orgHint => 'Each group goes to a folder inside Downloads.';

  @override
  String get orgHintBoth => 'Each group goes to a folder inside Downloads, split by month.';

  @override
  String get orgTapHint => 'Tap a group to see its files.';

  @override
  String get orgPick => 'Choose what to organize';

  @override
  String orgRun(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: 'Organize $n files', one: 'Organize 1 file');
    return '$_temp0';
  }

  @override
  String orgDone(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n files organized.',
      one: '1 file organized.',
    );
    return '$_temp0';
  }

  @override
  String orgFailed(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n could not be moved.',
      one: '1 could not be moved.',
    );
    return '$_temp0';
  }

  @override
  String orgUndone(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n files are back in place.',
      one: '1 file is back in place.',
    );
    return '$_temp0';
  }

  @override
  String orgGone(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n were no longer there.',
      one: '1 was no longer there.',
    );
    return '$_temp0';
  }

  @override
  String get orgUndoLast => 'Undo the last organization';

  @override
  String get orgNothing => 'Nothing to organize';

  @override
  String get orgNothingHint => 'There are no loose files in the downloads folder.';

  @override
  String get orgCannotRead => 'Could not read the downloads folder';

  @override
  String get printsTitle => 'Old screenshots';

  @override
  String get prints30 => 'Over 30 days';

  @override
  String get prints6m => '6 months';

  @override
  String get prints1y => '1 year';

  @override
  String printsCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n screenshots', one: '1 screenshot');
    return '$_temp0';
  }

  @override
  String get printsNone => 'No old screenshots';

  @override
  String get printsNoneHint => 'Screenshots marked as favorite or tagged are not shown here.';

  @override
  String get appsAll => 'All';

  @override
  String get appsUnused => 'Unused';

  @override
  String get appsLargest => 'Largest';

  @override
  String appsUnusedCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n apps unused for over 3 months',
      one: '1 app unused for over 3 months',
    );
    return '$_temp0';
  }

  @override
  String get appsUnusedNone => 'No forgotten apps';

  @override
  String get appsUnusedNoneHint => 'You opened all your apps in the last 3 months.';

  @override
  String appsOpenedMonths(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Opened $n months ago',
      one: 'Opened 1 month ago',
    );
    return '$_temp0';
  }

  @override
  String get appsOpenedYear => 'Opened over a year ago';

  @override
  String get appsNeverOpened => 'Never opened';

  @override
  String get appsNoRecord => 'No usage record';

  @override
  String get appsUsageTitle => 'Allow access to app usage';

  @override
  String get appsUsageBody =>
      'To know which apps you have not opened for months, Android asks for the \"Usage access\" permission. Nexa only looks at when each app was last opened, and nothing leaves the device.';

  @override
  String get appsUsageGrant => 'Open permission';

  @override
  String get appsSaveApk => 'Save APK';

  @override
  String appsUninstallN(int n) {
    return 'Uninstall $n';
  }

  @override
  String get spaceNotice => 'Notify when space runs out';

  @override
  String get spaceNoticeHint => 'A notification at 90%, at most once a week';

  @override
  String vaultTries(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n attempts with the wrong password',
      one: '1 attempt with the wrong password',
    );
    return '$_temp0';
  }

  @override
  String vaultTriesAt(String day, String time) {
    return '$day, at $time.';
  }

  @override
  String vaultTriesBetween(String day, String from, String to) {
    return '$day, between $from and $to.';
  }

  @override
  String vaultTriesDays(String from, String to) {
    return 'From $from to $to.';
  }

  @override
  String get vaultTriesAll => 'See all';

  @override
  String get vaultTriesOk => 'Got it';

  @override
  String get vaultTriesTitle => 'Wrong vault password';

  @override
  String get vaultTriesNote => 'Nexa knows when it happened, but not who it was.';

  @override
  String get dayToday => 'Today';

  @override
  String get dayYesterday => 'Yesterday';

  @override
  String get appsUnusedTool => 'Unused apps';

  @override
  String get whenTitle => 'When';

  @override
  String get whenWeek => 'This week';

  @override
  String get whenLastMonth => 'Last month';

  @override
  String get whenPick => 'Pick a day on the calendar';

  @override
  String whenRange(String from, String to) {
    return '$from – $to';
  }

  @override
  String whenSearchRange(String from, String to) {
    return 'Search from $from to $to';
  }

  @override
  String whenSearchDay(String day) {
    return 'Search on $day';
  }

  @override
  String get printTitle => 'Print';

  @override
  String get printTool => 'Print photos';

  @override
  String get printPick => 'Choose the photos';

  @override
  String printTooMany(int n) {
    return 'Only the first $n photos were opened.';
  }

  @override
  String get printPerSheet => 'Photos per sheet';

  @override
  String get printPaper => 'Paper';

  @override
  String get printLetter => 'Letter';

  @override
  String get printFill => 'Fill the space';

  @override
  String get printFillHint => 'Crops the edges of the photo a little';

  @override
  String printCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n photos', one: '1 photo');
    return '$_temp0';
  }

  @override
  String printSheets(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: 'on $n sheets.', one: 'on 1 sheet.');
    return '$_temp0';
  }

  @override
  String get printNext => 'You choose the printer on the next screen, from Android.';

  @override
  String printSheetOf(int n, int total) {
    return 'Sheet $n of $total';
  }

  @override
  String get printGo => 'Continue';

  @override
  String get printPreparing => 'Preparing to print…';

  @override
  String get printJob => 'Photos';

  @override
  String get printCannotOpen => 'Could not open the photos';

  @override
  String get printTextTooBig => 'This text is too large to print.';

  @override
  String get printEmpty => 'There is nothing to print.';

  @override
  String get printLocked => 'This PDF has a password and cannot be printed from here.';

  @override
  String printFailed(String reason) {
    return 'Could not print. $reason';
  }

  @override
  String get simpleTitle => 'Simple mode';

  @override
  String get simpleHint => 'Large text and buttons, only the essentials';

  @override
  String get simpleLeave => 'Back to normal mode';

  @override
  String get simpleLeaveHint => 'With all the tools';

  @override
  String get simpleWhatsApp => 'Photos and videos received';

  @override
  String get simpleClean => 'Clean up';

  @override
  String get simpleCleanHint => 'See what takes up space';

  @override
  String simpleCanFree(String size) {
    return 'Free up $size';
  }

  @override
  String simplePhotos(int n, String text) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$text photos', one: '$text photo');
    return '$_temp0';
  }

  @override
  String simpleVideos(int n, String text) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$text videos', one: '$text video');
    return '$_temp0';
  }

  @override
  String simpleFiles(int n, String text) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$text files', one: '$text file');
    return '$_temp0';
  }

  @override
  String get introSkip => 'Skip';

  @override
  String get introNext => 'Continue';

  @override
  String get introStart => 'Get started';

  @override
  String get introFilesTitle => 'All your files in one place';

  @override
  String get introFilesText =>
      'Photos, videos, documents and music sorted by type. Search finds any of them by name, type or date.';

  @override
  String get introStatusTitle => 'Save statuses before they disappear';

  @override
  String get introStatusText =>
      'Watch the status on WhatsApp and come back here: it will be on the screen, ready to keep.';

  @override
  String get introSendTitle => 'Send files to your phone';

  @override
  String get introSendText => 'With both on the same network, no cable and no internet needed.';

  @override
  String get introCleanTitle => 'Free up space without worry';

  @override
  String get introCleanText => 'See what takes up the most space. Nothing is deleted without your review.';

  @override
  String get tipsTitle => 'Tips';

  @override
  String get tipsHint => 'A short tip now and then, right where it helps';

  @override
  String get tipNoMore => 'Don\'t show tips';

  @override
  String get tipTools => 'Tap \"All\" to see the other tools and choose which ones stay here.';

  @override
  String get tipSelect => 'Hold a file and slide your finger to select several at once.';

  @override
  String get tipPhotos => 'Pinch with two fingers to change the size of the photos.';

  @override
  String get tipDates => 'Only remember when it was? Tap \"When\" and choose the days, no typing needed.';

  @override
  String get recTitle => 'Recorder';

  @override
  String get recTool => 'Voice recorder';

  @override
  String get recName => 'Recording';

  @override
  String get recReady => 'Tap the microphone to record';

  @override
  String get recOn => 'Recording';

  @override
  String get recPaused => 'Paused';

  @override
  String get recSaving => 'Saving…';

  @override
  String get recSaved => 'Recording saved.';

  @override
  String get recStart => 'Record';

  @override
  String get recStop => 'Stop and save';

  @override
  String get recPause => 'Pause';

  @override
  String get recResume => 'Resume recording';

  @override
  String get recListen => 'Play';

  @override
  String get recMarkNow => 'Mark this moment';

  @override
  String recMark(int n) {
    return 'Mark $n';
  }

  @override
  String get recMarkName => 'Mark name';

  @override
  String recMarks(int n) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n marks', one: '1 mark');
    return '$_temp0';
  }

  @override
  String get recList => 'Recordings';

  @override
  String get recNone => 'No recordings yet';

  @override
  String recNoneHint(String path) {
    return 'What you record is kept in $path.';
  }

  @override
  String get recCannotList => 'Could not open the recordings';

  @override
  String get recToText => 'Turn into text';

  @override
  String get recNeedMic => 'To record, allow microphone use.';

  @override
  String get recFailed => 'Could not record. Another app may be using the microphone.';

  @override
  String recRecovered(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n interrupted recordings were recovered.',
      one: 'An interrupted recording was recovered.',
    );
    return '$_temp0';
  }

  @override
  String netCloudHint(String name) {
    return 'Saving opens the sign-in page for your $name account in the browser.';
  }

  @override
  String netCloudLoginFailed(String name, String error) {
    return 'Couldn’t sign in to $name: $error';
  }

  @override
  String netCloudFailed(String name, String error) {
    return 'Couldn’t access $name: $error';
  }

  @override
  String networkCloudNoKey(String name) {
    return 'This version of Nexa doesn’t have the $name key';
  }

  @override
  String networkCloudPortBusy(String name) {
    return 'Another app is using the address the $name sign-in needs. Close it and try again';
  }

  @override
  String networkCloudLoginIncomplete(String name) {
    return 'The $name sign-in wasn’t completed';
  }

  @override
  String networkCloudNoAuthorization(String name) {
    return '$name didn’t return the authorization';
  }

  @override
  String networkCloudLoginCanceled(String name) {
    return 'The $name sign-in was canceled';
  }

  @override
  String networkCloudSignInAgain(String name) {
    return 'Sign in to your $name account again';
  }

  @override
  String networkCloudSigningIn(String name) {
    return 'Signing in to $name';
  }

  @override
  String get networkCloudUseBrowser => 'Finish in the browser and come back to Nexa';

  @override
  String get trashMoving => 'Moving to trash…';

  @override
  String get trashRestoring => 'Restoring…';

  @override
  String get trashEmptying => 'Emptying the trash…';

  @override
  String get cleanRunning => 'Cleaning up…';

  @override
  String trashItemsBack(int n, String text) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$text items back', one: '$text item back');
    return '$_temp0';
  }

  @override
  String get trashMerged => 'Restored. The contents went back into the existing folder, replacing nothing.';

  @override
  String trashPartly(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items couldn’t be restored and are still in the Trash',
      one: '1 item couldn’t be restored and is still in the Trash',
    );
    return '$_temp0';
  }

  @override
  String browserUndoFailedWhy(int n, String reason) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items weren’t restored: $reason',
      one: '1 item wasn’t restored: $reason',
    );
    return '$_temp0';
  }

  @override
  String get trashRestoreStopped => 'Restore stopped. What is left is still in the Trash.';

  @override
  String get trashEmptyStopped => 'Stopped. What is left is still in the Trash.';

  @override
  String get trashFreeing => 'Freeing up space';

  @override
  String get trashFreeingHint => 'Deleting what left the trash';

  @override
  String get trashMeasuring => 'calculating';

  @override
  String get workStopping => 'Stopping…';

  @override
  String get workShrink => 'Shrink';

  @override
  String get workShow => 'Show progress';

  @override
  String get deleteAlready => 'Already being deleted.';

  @override
  String deleteItemsGone(int n, String text) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$text files deleted',
      one: '$text file deleted',
    );
    return '$_temp0';
  }

  @override
  String apkInstalledTitle(String app) {
    return '$app was installed';
  }

  @override
  String apkInstalledBody(String size) {
    return 'The APK is still on your device and takes up $size. Delete it?';
  }

  @override
  String get apkToTrash => 'Move to trash';

  @override
  String get apkDelete => 'Delete';

  @override
  String get apkKeep => 'Keep';
}
