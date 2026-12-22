import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import 'downloader.dart';
import 'format.dart';
import 'fs.dart';
import 'transfer.dart';
import '../l10n/l10n.dart';

const _channel = MethodChannel('nexa/notify');
const _mediaCommands = {'play', 'pause', 'next', 'previous', 'seek', 'stop'};

/// Notificações do Android (canal "nexa/notify"). No Windows tudo vira no-op.
abstract final class Notifications {
  static final Map<int, void Function()> _actions = {};
  static void Function(String cmd, int? positionMs)? _media;
  static int _nextId = 100;
  static bool _wired = false;
  static bool _asked = false;

  static bool get supported => Platform.isAndroid;

  static int newId() => _nextId++;

  static void _wire() {
    if (_wired) return;
    _wired = true;
    _channel.setMethodCallHandler((call) async {
      final args = (call.arguments as Map?) ?? const {};
      switch (call.method) {
        // Só aceita botões de notificações mostradas agora e comandos conhecidos.
        case 'action' when args['action'] == 'action':
          _actions[args['id']]?.call();
        case 'media' when _mediaCommands.contains(args['cmd']):
          _media?.call(args['cmd'] as String, (args['position'] as num?)?.toInt());
      }
    });
  }

  /// Android 13+: pede POST_NOTIFICATIONS uma única vez (na primeira tarefa longa), nunca de novo.
  static Future<void> askOnce() async {
    if (!supported || _asked) return;
    _asked = true;
    try {
      final marker = File(joinPath((await getApplicationSupportDirectory()).path, 'notify_asked'));
      if (await marker.exists()) return;
      await marker.create(recursive: true);
      if (await Permission.notification.isDenied) await Permission.notification.request();
    } on Object {
      // Sem permissão a tarefa roda igual, só sem notificação.
    }
  }

  /// [progress]: null sem barra, negativo indeterminada, 0..1 determinada.
  /// [action] vira um botão; tocar chama [onAction].
  static Future<void> show(
    int id, {
    required String title,
    String text = '',
    double? progress,
    bool ongoing = false,
    bool server = false,
    String? action,
    void Function()? onAction,
  }) async {
    if (!supported) return;
    _wire();
    if (onAction != null) {
      _actions[id] = onAction;
    } else {
      _actions.remove(id);
    }
    await _invoke('show', {
      'id': id,
      'title': title,
      'text': text,
      'progress': progress,
      'ongoing': ongoing,
      'server': server,
      'action': action,
    });
  }

  static Future<void> cancel(int id) async {
    _actions.remove(id);
    if (supported) await _invoke('cancel', {'id': id});
  }

  // ---- Mídia ----

  /// Quem toca agora recebe os comandos da tela de bloqueio, da notificação e do fone.
  static void setMediaHandler(void Function(String cmd, int? positionMs)? handler) {
    _wire();
    _media = handler;
  }

  static Future<void> media({
    required String title,
    String artist = '',
    required bool playing,
    required Duration duration,
    required Duration position,
    double speed = 1,
    Uint8List? art,
  }) async {
    if (!supported) return;
    _wire();
    await _invoke('media', {
      'speed': speed,
      'art': ?art,
      'title': title,
      'artist': artist,
      'playing': playing,
      'duration': duration.inMilliseconds,
      'position': position.inMilliseconds,
    });
  }

  static Future<void> mediaStop() async {
    if (supported) await _invoke('mediaStop', null);
  }

  // ---- Toque ----

  static Future<bool> canWriteSettings() async =>
      !supported || (await _channel.invokeMethod<bool>('canWriteSettings') ?? false);

  static Future<void> openWriteSettings() => _channel.invokeMethod('openWriteSettings');

  /// [type]: ringtone, notification ou alarm. Retorna "ok" ou "permission"; lança em erro.
  static Future<String> setRingtone(String path, String type) async =>
      await _channel.invokeMethod<String>('setRingtone', {'path': path, 'type': type}) ?? 'ok';

  static Future<void> _invoke(String method, Object? args) async {
    try {
      await _channel.invokeMethod(method, args);
    } on PlatformException {
      // Notificação é acessória: nunca interrompe a tarefa.
    } on MissingPluginException {
      // Testes e plataformas sem o canal.
    }
  }
}

/// Notificação de uma tarefa longa: progresso, Cancelar e o resultado "concluído/falhou".
class TaskNotice {
  TaskNotice(this.title, {this.onCancel}) {
    Notifications.askOnce();
  }

  final String title;
  final void Function()? onCancel;
  final int id = Notifications.newId();
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  bool _closed = false;

  /// Limita a ~2 atualizações por segundo (o Android descarta excesso e gasta bateria).
  void progress(String text, {double? fraction}) {
    final now = DateTime.now();
    if (_closed || now.difference(_last).inMilliseconds < 500) return;
    _last = now;
    Notifications.show(
      id,
      title: title,
      text: text,
      progress: fraction ?? -1,
      ongoing: true,
      action: onCancel == null ? null : currentL10n.cancel,
      onAction: onCancel,
    );
  }

  /// [ok] null = cancelada (some a notificação).
  void finish({required bool? ok, String text = ''}) {
    if (_closed) return;
    _closed = true;
    if (ok == null) {
      Notifications.cancel(id);
      return;
    }
    Notifications.show(id, title: ok ? currentL10n.coreTaskDone(title) : currentL10n.coreTaskFailed(title), text: text);
  }
}

/// Espelha uma cópia/movimentação do TasksPanel na barra de notificações.
void notifyTransfer(TransferTask task) {
  final notice = TaskNotice(task.title, onCancel: task.cancel);
  void tick() {
    if (!task.finished) {
      return notice.progress(task.progressText, fraction: task.state == TransferState.measuring ? null : task.progress);
    }
    task.removeListener(tick);
    final ok = task.state == TransferState.cancelled ? null : task.state == TransferState.done && task.errors.isEmpty;
    notice.finish(ok: ok, text: task.errors.isNotEmpty ? task.errors.first : formatBytes(task.doneBytes));
  }

  // Já agora: o Android só deixa proteger a tarefa (TaskService) enquanto o app está na tela.
  tick();
  task.addListener(tick);
}

/// Espelha um download do Downloader na barra de notificações (com Cancelar).
void notifyDownload(DownloadTask task) {
  final notice = TaskNotice(
    currentL10n.coreDownloadingName(task.fileName ?? DownloadTask.nameFrom(task.url, null)),
    onCancel: task.cancel,
  );
  void tick() {
    if (task.state == DownloadState.running) {
      final total = task.total;
      return notice.progress(
        total == null
            ? formatBytes(task.received)
            : currentL10n.coreBytesOf(formatBytes(task.received), formatBytes(total)),
        fraction: task.progress,
      );
    }
    task.removeListener(tick);
    notice.finish(
      ok: task.state == DownloadState.cancelled ? null : task.state == DownloadState.done,
      text: task.state == DownloadState.done ? task.name : task.error ?? '',
    );
  }

  task.addListener(tick);
}
