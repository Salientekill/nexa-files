import 'dart:async';
import 'dart:io';

/// Causa de uma falha que dá para explicar ao usuário em uma frase, sem a mensagem crua do sistema.
enum ErrorReason { noSpace, noPermission, notFound, alreadyExists, readOnly, inUse, nameTooLong, network, timeout }

/// Classifica [e] pela causa. null: causa desconhecida (a UI mostra a mensagem original, limpa).
/// [windows]: os códigos de erro do Windows não são os do POSIX (5 é "acesso negado" lá e "erro de E/S" aqui).
ErrorReason? errorReasonOf(Object e, {bool? windows}) {
  if (e is TimeoutException) return ErrorReason.timeout;
  if (e is SocketException) return ErrorReason.network;
  final code = switch (e) {
    FileSystemException(:final osError?) => osError.errorCode,
    OSError(:final errorCode) => errorCode,
    _ => null,
  };
  if (code == null) return null;
  return (windows ?? Platform.isWindows) ? _windows[code] : _posix[code];
}

// Linux e Android (errno).
const _posix = {
  1: ErrorReason.noPermission, // EPERM
  2: ErrorReason.notFound, // ENOENT
  13: ErrorReason.noPermission, // EACCES
  16: ErrorReason.inUse, // EBUSY
  17: ErrorReason.alreadyExists, // EEXIST
  26: ErrorReason.inUse, // ETXTBSY
  28: ErrorReason.noSpace, // ENOSPC
  30: ErrorReason.readOnly, // EROFS
  36: ErrorReason.nameTooLong, // ENAMETOOLONG
  122: ErrorReason.noSpace, // EDQUOT
};

// Windows (GetLastError).
const _windows = {
  2: ErrorReason.notFound, // ERROR_FILE_NOT_FOUND
  3: ErrorReason.notFound, // ERROR_PATH_NOT_FOUND
  5: ErrorReason.noPermission, // ERROR_ACCESS_DENIED
  19: ErrorReason.readOnly, // ERROR_WRITE_PROTECT
  32: ErrorReason.inUse, // ERROR_SHARING_VIOLATION
  33: ErrorReason.inUse, // ERROR_LOCK_VIOLATION
  39: ErrorReason.noSpace, // ERROR_HANDLE_DISK_FULL
  80: ErrorReason.alreadyExists, // ERROR_FILE_EXISTS
  112: ErrorReason.noSpace, // ERROR_DISK_FULL
  183: ErrorReason.alreadyExists, // ERROR_ALREADY_EXISTS
  206: ErrorReason.nameTooLong, // ERROR_FILENAME_EXCED_RANGE
};

/// Mensagem original sem o prefixo de classe do Dart ("FileSystemException: ", "Exception: "…), que não diz nada
/// a quem usa o app. Para FileSystemException junta a mensagem e o motivo do sistema, sem o caminho inteiro.
String plainErrorText(Object e) {
  if (e is FileSystemException) {
    final os = e.osError?.message.trim() ?? '';
    final msg = e.message.trim();
    if (msg.isEmpty) return os.isEmpty ? '$e' : os;
    return os.isEmpty || msg.contains(os) ? msg : '$msg ($os)';
  }
  if (e is SocketException) return e.message;
  if (e is HttpException) return e.message;
  if (e is FormatException) return e.message;
  if (e is StateError) return e.message;
  if (e is ArgumentError) return '${e.message ?? e}';
  return '$e'.replaceFirst(RegExp(r'^[A-Za-z]*(Exception|Error): '), '');
}
