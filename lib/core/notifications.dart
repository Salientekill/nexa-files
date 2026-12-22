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
  static final Map<int, List<void Function()>> _actions = {};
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
        case 'action':
          final n = int.tryParse('${args['action']}');
          if (n != null) _actions[args['id']]?.elementAtOrNull(n)?.call();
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
  /// [action] vira um botão; tocar chama [onAction]. [extra] é outro, antes dele.
  /// [idle]: a tarefa está parada (pausada ou na fila) e não precisa do processador acordado.
  static Future<void> show(
    int id, {
    required String title,
    String text = '',
    double? progress,
    bool ongoing = false,
    bool server = false,
    bool idle = false,
    String? action,
    void Function()? onAction,
    (String, void Function())? extra,
  }) async {
    if (!supported) return;
    _wire();
    final buttons = [?extra, if (action != null && onAction != null) (action, onAction)];
    buttons.isEmpty ? _actions.remove(id) : _actions[id] = [for (final b in buttons) b.$2];
    await _invoke('show', {
      'id': id,
      'title': title,
      'text': text,
      'progress': progress,
      'ongoing': ongoing,
      'server': server,
      'idle': idle,
      'actions': [for (final b in buttons) b.$1],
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
  /// [now]: mostra já (mudou de fase, e não só o número).
  void progress(
    String text, {
    double? fraction,
    bool idle = false,
    bool now = false,
    (String, void Function())? extra,
  }) {
    final time = DateTime.now();
    if (_closed || !now && time.difference(_last).inMilliseconds < 500) return;
    _last = time;
    Notifications.show(
      id,
      title: title,
      text: text,
      progress: idle ? fraction : fraction ?? -1,
      ongoing: true,
      idle: idle,
      extra: extra,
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
  (TransferState, bool)? shown;
  void tick() {
    if (!task.finished) {
      final l = currentL10n, queued = task.state == TransferState.queued;
      final phase = (task.state, task.paused);
      final changed = phase != shown;
      shown = phase;
      return notice.progress(
        queued
            ? l.uiTaskQueued
            : task.paused
            ? '${l.uiTaskPaused} · ${task.progressText}'
            : task.progressText,
        fraction: task.state == TransferState.running ? task.progress : null,
        idle: queued || task.paused,
        now: changed,
        extra: queued || !task.canPause
            ? null
            : task.paused
            ? (l.uiTaskResume, task.resume)
            : (l.uiTaskPause, task.pause),
      );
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
