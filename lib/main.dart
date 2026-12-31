import 'dart:async';
import 'dart:io';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/flutter_quill.dart' show FlutterQuillLocalizations;
import 'package:fvp/fvp.dart' as fvp;
import 'package:path_provider/path_provider.dart';

import 'core/app_state.dart';
import 'core/home_widget.dart';
import 'core/photo_android.dart';
import 'core/launch_args.dart';
import 'core/perf_log.dart';
import 'core/auto_clean_scheduler.dart';
import 'core/resume_store.dart';
import 'core/space_notice.dart';
import 'core/storage_history.dart';
import 'core/storage_index_service.dart';
import 'core/trash.dart';
import 'l10n/l10n.dart';
import 'network/server_passwords.dart';
import 'ui/viewers/mini_player.dart';
import 'ui/viewers/now_playing.dart';
import 'ui/app_lock.dart';
import 'ui/incoming_handler.dart';
import 'ui/network/device_link_gate.dart';
import 'ui/permission_gate.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';
import 'ui/tips.dart';
import 'ui/trash_actions.dart';
import 'ui/widgets/work_cards.dart';
import 'ui/update_prompt.dart';
import 'ui/vault/vault_open.dart';
import 'ui/widgets/system_bar_inset.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  // Aviso de licença do TypeScript embutido (assets/ts), na tela de licenças.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['TypeScript'], await rootBundle.loadString('assets/ts/LICENSE.txt'));
  });
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Inter'], await rootBundle.loadString('assets/fonts/Inter-OFL.txt'));
  });
  // fvp (libmdk + FFmpeg) no lugar do player padrão: MKV/AVI, áudio AC3/DTS, faixas de áudio/legenda
  // e vídeo também no Windows.
  fvp.registerWith();
  // PDFium (pdfrx) não é iniciado aqui: sobe um isolate e carrega a biblioteca, e só o leitor e as
  // ferramentas de PDF precisam dele (os dois chamam pdfrxFlutterInitialize na hora).
  final support = (await getApplicationSupportDirectory()).path;
  PerfLog.instance.start(support); // quadros lentos e travamentos em diag/ (Configurações > Sobre exporta)
  await AppState.instance.load();
  void syncDev() => PerfLog.instance.setDev(AppState.instance.settings.devMode);
  syncDev();
  AppState.instance.addListener(syncDev);
  // Sobrou cópia aberta do cofre (o sistema encerrou o app)? Some já ao abrir.
  VaultOpen.finish().ignore();
  // Fora do caminho da abertura: quem lê ou grava uma senha espera a migração terminar.
  ServerPasswords.migrate(AppState.instance.servers).ignore();
  // Índice de armazenamento: salvo no diretório do app; pastas dentro de um volume usam o do volume.
  StorageIndexService.instance
    ..storeDir = support
    ..volumeRoots = (() => [for (final v in AppState.instance.volumes) v.path])
    ..onIndexed = (idx) => unawaited(
      StorageHistory.instance
          .record(idx, AppState.instance.volumes)
          .catchError((Object e) => debugPrint('Falha ao gravar o histórico: $e')),
    );
  StorageHistory.instance.dir = support;
  unawaited(ResumeStore.preload()); // barra de "já assistido" nas miniaturas
  unawaited(VideoSeen.preload()); // marca "NOVO" nos vídeos
  Trash.onPurge = showPurge;
  // WorkManager e agendamentos fora do caminho da abertura: nada disso aparece na tela inicial.
  unawaited(_scheduleAutoClean());
  unawaited(runOverdueBackups()); // só faz algo no Windows (no Android é o WorkManager)
  runApp(const NexaApp());
  // Windows/Linux: o caminho passado na linha de comando abre direto em Arquivos.
  if (!Platform.isAndroid) {
    if (folderFromArgs(args) case final dir?) Nav.instance.openFolder(dir);
  }
}

Future<void> _scheduleAutoClean() async {
  try {
    await initAutoClean();
    final days = AppState.instance.settings.autoCleanDays;
    // Reagenda com os volumes atuais (cartão SD pode ter mudado); no Windows, roda se estiver atrasada.
    if (days > 0) await applyAutoClean(days);
  } on Object catch (e) {
    debugPrint('Falha ao agendar a limpeza automática: $e');
  }
}

class NexaApp extends StatefulWidget {
  const NexaApp({super.key});

  @override
  State<NexaApp> createState() => _NexaAppState();
}

class _NexaAppState extends State<NexaApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Saiu do app: o widget da tela inicial mostra o espaço de agora.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) HomeWidget.refresh();
  }

  // Idioma "Automático": acompanha a troca de idioma do sistema com o app aberto.
  @override
  void didChangeLocales(List<Locale>? locales) {
    setState(() => appLocale = resolveAppLocale(AppState.instance.settings.language));
    unawaited(AppState.instance.refreshVolumes()); // os nomes dos volumes são montados no idioma atual
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;
    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) => ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final s = state.settings;
          // Papel de parede só no Android (a chave só existe lá); no Windows vale a "Cor do app".
          final useDynamic = Platform.isAndroid && s.dynamicColor && lightDynamic != null && darkDynamic != null;
          final seed = Color(s.seedColor);
          final light = useDynamic ? lightDynamic.harmonized() : appScheme(seed, Brightness.light);
          final dark = useDynamic ? darkDynamic.harmonized() : appScheme(seed, Brightness.dark);
          appLocale = resolveAppLocale(s.language);
          PhotoWidget.dayNotice(on: s.memoryNotice);
          SpaceNotice.sync(on: s.spaceNotice);
          PhotoWidget.update(AppState.instance.favoritePhotos, AppState.instance.hiddenPaths);
          HomeWidget.style(s.themeMode.name, light: light.primary.toARGB32(), dark: dark.primary.toARGB32());
          return MaterialApp(
            locale: appLocale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              ...AppLocalizations.localizationsDelegates,
              FlutterQuillLocalizations.delegate,
            ],
            onGenerateTitle: (context) => context.l10n.appTitle,
            navigatorKey: appNavigator,
            navigatorObservers: [PerfLog.instance.observer],
            debugShowCheckedModeBanner: false,
            themeMode: s.themeMode,
            theme: buildTheme(light, style: NexaStyle.of(s)),
            darkTheme: buildTheme(darkSurfaces(dark, oled: s.oled), style: NexaStyle.of(s)),
            // builder: o bloqueio cobre também diálogos e telas abertas por cima do início.
            builder: (context, child) => _BiggerText(
              on: s.simple,
              child: SystemBarInset(
                child: AppLock(
                  child: MiniPlayerHost(child: WorkCards(child: child ?? const SizedBox.shrink())),
                ),
              ),
            ),
            home: const IntroGate(
              child: PermissionGate(
                child: IncomingHandler(
                  child: DeviceLinkGate(child: UpdateOnStart(child: Shell())),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// No modo simples a letra cresce no app todo, por cima do tamanho escolhido no sistema.
class _BiggerText extends StatelessWidget {
  const _BiggerText({required this.on, required this.child});
  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // Quem já usa a letra bem grande no sistema não precisa de mais.
    final now = media.textScaler.scale(14) / 14, to = on && now < 1.5 ? now * 1.15 : now;
    return MediaQuery(
      data: to == now ? media : media.copyWith(textScaler: TextScaler.linear(to)),
      child: child,
    );
  }
}
