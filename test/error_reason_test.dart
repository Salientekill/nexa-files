import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexa_files/core/error_reason.dart';

FileSystemException fse(int code, {String msg = 'Cannot copy file', String os = 'boom'}) =>
    FileSystemException(msg, '/x/y', OSError(os, code));

void main() {
  test('errno do Linux/Android vira causa legível', () {
    expect(errorReasonOf(fse(28), windows: false), ErrorReason.noSpace);
    expect(errorReasonOf(fse(13), windows: false), ErrorReason.noPermission);
    expect(errorReasonOf(fse(2), windows: false), ErrorReason.notFound);
    expect(errorReasonOf(fse(30), windows: false), ErrorReason.readOnly);
    expect(errorReasonOf(fse(17), windows: false), ErrorReason.alreadyExists);
  });

  test('códigos do Windows não são lidos como errno', () {
    expect(errorReasonOf(fse(5), windows: true), ErrorReason.noPermission);
    expect(errorReasonOf(fse(5), windows: false), isNull); // EIO: causa desconhecida, sem chute
    expect(errorReasonOf(fse(32), windows: true), ErrorReason.inUse);
    expect(errorReasonOf(fse(32), windows: false), isNull); // EPIPE
    expect(errorReasonOf(fse(112), windows: true), ErrorReason.noSpace);
  });

  test('rede e tempo esgotado', () {
    expect(errorReasonOf(const SocketException('x')), ErrorReason.network);
    expect(errorReasonOf(TimeoutException('x')), ErrorReason.timeout);
    expect(errorReasonOf(const FileSystemException('FTP: 550 no')), isNull);
  });

  test('texto cru sem nome de classe', () {
    expect(plainErrorText(fse(5, os: 'Input/output error')), 'Cannot copy file (Input/output error)');
    expect(plainErrorText(const FileSystemException('FTP: 550 no')), 'FTP: 550 no');
    expect(plainErrorText(Exception('falhou')), 'falhou');
    expect(plainErrorText(const FormatException('zip ruim')), 'zip ruim');
    expect(plainErrorText(StateError('x')), 'x');
  });
}
