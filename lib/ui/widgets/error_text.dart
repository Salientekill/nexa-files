import '../../core/error_reason.dart';
import '../../l10n/l10n.dart';

/// Texto de erro para mostrar ao usuário: a causa em uma frase quando dá para reconhecer (sem espaço, sem
/// permissão, em uso…), senão a mensagem original sem o nome da classe de exceção.
String describeError(Object e, [AppLocalizations? l]) {
  l ??= currentL10n;
  return switch (errorReasonOf(e)) {
    ErrorReason.noSpace => l.errorNoSpace,
    ErrorReason.noPermission => l.errorNoPermission,
    ErrorReason.notFound => l.errorNotFound,
    ErrorReason.alreadyExists => l.errorAlreadyExists,
    ErrorReason.readOnly => l.errorReadOnly,
    ErrorReason.inUse => l.errorInUse,
    ErrorReason.nameTooLong => l.errorNameTooLong,
    ErrorReason.network => l.errorNetwork,
    ErrorReason.timeout => l.errorTimeout,
    null => plainErrorText(e),
  };
}
