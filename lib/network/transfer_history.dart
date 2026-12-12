import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../core/fs.dart';

const _maxRecords = 200;

/// Um envio ou recebimento do Remetente. [folder]: onde estão os arquivos (para "Abrir a pasta").
class TransferRecord {
  const TransferRecord({
    required this.sent,
    required this.peer,
    required this.count,
    required this.bytes,
    required this.at,
    required this.folder,
  });

  final bool sent;
  final String peer;
  final int count, bytes;
  final DateTime at;
  final String folder;

  Map<String, Object> toJson() => {
    'sent': sent,
    'peer': peer,
    'count': count,
    'bytes': bytes,
    'at': at.millisecondsSinceEpoch,
    'folder': folder,
  };

  static TransferRecord fromJson(Map<String, dynamic> j) => TransferRecord(
    sent: j['sent'] as bool,
    peer: j['peer'] as String,
    count: (j['count'] as num).toInt(),
    bytes: (j['bytes'] as num).toInt(),
    at: DateTime.fromMillisecondsSinceEpoch((j['at'] as num).toInt()),
    folder: j['folder'] as String,
  );
}

/// Mais recente primeiro; registros ilegíveis são ignorados (arquivo danificado não derruba a tela).
List<TransferRecord> decodeHistory(String raw) {
  try {
    return [for (final j in jsonDecode(raw) as List) ?_tryParse(j)];
  } on Object {
    return const [];
  }
}

TransferRecord? _tryParse(Object? j) {
  try {
    return TransferRecord.fromJson(j as Map<String, dynamic>);
  } on Object {
    return null;
  }
}

String encodeHistory(List<TransferRecord> records) => jsonEncode([for (final r in records) r.toJson()]);

/// Novo registro no topo, limitado a [_maxRecords].
List<TransferRecord> addRecord(List<TransferRecord> list, TransferRecord r) => [r, ...list].take(_maxRecords).toList();

/// Histórico salvo em JSON no armazenamento do app.
class TransferHistory {
  static Future<File> _file() async =>
      File(joinPath((await getApplicationSupportDirectory()).path, 'transfer_history.json'));

  static Future<List<TransferRecord>> load() async {
    try {
      return decodeHistory(await (await _file()).readAsString());
    } on FileSystemException {
      return const []; // primeiro uso
    }
  }

  static Future<void> save(List<TransferRecord> records) async {
    try {
      await (await _file()).writeAsString(encodeHistory(records));
    } on FileSystemException {
      // Sem onde salvar: a transferência já terminou, só não entra no histórico.
    }
  }

  static Future<void> add(TransferRecord r) async => save(addRecord(await load(), r));
}
