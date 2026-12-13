import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/widgets.dart' show BuildContext;

import 'app_localizations.dart';

export 'app_localizations.dart';

/// Idiomas do app; o primeiro é o padrão quando o sistema não está em nenhum deles.
const appLanguages = ['pt', 'en'];

/// Idioma em uso. Atualizado pelo [AppState] ao carregar/mudar as configurações e quando o sistema troca de
/// idioma; textos montados fora de um BuildContext (notificações, tarefas em segundo plano) leem daqui.
Locale appLocale = const Locale('pt');

/// [setting]: '' = automático (primeiro idioma do sistema que o app tem), senão o código escolhido.
Locale resolveAppLocale(String setting, [List<Locale>? system]) {
  if (appLanguages.contains(setting)) return Locale(setting);
  for (final l in system ?? PlatformDispatcher.instance.locales) {
    if (appLanguages.contains(l.languageCode)) return Locale(l.languageCode);
  }
  return Locale(appLanguages.first);
}

/// Textos no idioma atual, para código sem BuildContext. Em widgets, prefira `context.l10n`.
AppLocalizations get currentL10n => lookupAppLocalizations(appLocale);

bool get isPortuguese => appLocale.languageCode == 'pt';

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
