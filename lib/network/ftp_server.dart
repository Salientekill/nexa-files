import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../core/fs.dart';
import 'net_util.dart';

/// Servidor FTP na rede local (Windows Explorer, FileZilla, gerenciadores de arquivo de TV/PC).
/// Usuário fixo + senha aleatória a cada início (ou a senha fixa das Configurações); nunca sai de [root].
/// Só modo passivo.
/// FTP não é criptografado: a tela avisa para usar apenas em rede confiável.
class FtpServer {
  FtpServer(this.root, {String? password, this.readOnly = false, this.onlyFrom})
    : password = password == null || password.isEmpty ? randomToken(8, readable: true) : password;

  static const user = 'nexa';
  static const maxSessions = 8;
  final String root;
  final String password;
  final bool readOnly;
  final String? onlyFrom; // só este IP entra; null = qualquer um com a senha
  ServerSocket? _server;
  final _sessions = <_Session>{};
  final _failures = <String, (int, DateTime)>{}; // endereço -> senhas erradas e quando foi a última

  /// Muitas senhas erradas: o endereço espera, mesmo abrindo conexões novas.
  static const maxFailures = 10, lockout = Duration(minutes: 5);

  bool _locked(String ip) {
    final (count, last) = _failures[ip] ?? (0, DateTime(0));
    if (DateTime.now().difference(last) > lockout) _failures.remove(ip);
    return count >= maxFailures && _failures.containsKey(ip);
  }

  String? address;

  bool get running => _server != null;
  int? get port => _server?.port;
  String? get url => address == null || _server == null ? null : 'ftp://$address:${_server!.port}';

  /// [port] null = automática (2121 ou, se ocupada, qualquer livre). Uma porta fixa ocupada lança
  /// [SocketException]: quem escolheu a porta precisa saber que ela não foi usada.
  Future<void> start({int? port, String? host}) async {
    final bindTo = host ?? InternetAddress.anyIPv4;
    if (port != null) {
      _server = await ServerSocket.bind(bindTo, port);
    } else {
      try {
        _server = await ServerSocket.bind(bindTo, 2121);
      } on SocketException {
        _server = await ServerSocket.bind(bindTo, 0); // porta ocupada: escolhe outra
      }
    }
    address = host ?? await localIp();
    _server!.listen((s) {
      if (onlyFrom != null && s.remoteAddress.address != onlyFrom) return s.destroy();
      if (_sessions.length >= maxSessions) {
        s
          ..write('421 Muitas conexões\r\n')
          ..destroy();
        return;
      }
      final session = _Session(this, s);
      _sessions.add(session);
      session.run().whenComplete(() => _sessions.remove(session));
    }, onError: (_) {});
  }

  Future<void> stop() async {
    await _server?.close();
    _server = null;
    for (final s in [..._sessions]) {
      s.close();
    }
  }
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

class _Session {
  _Session(this.server, this.ctrl);

  final FtpServer server;
  final Socket ctrl;
  String cwd = '/'; // caminho virtual, sempre normalizado
  bool loggedIn = false;
  String? pendingUser;
  String? renameFrom;
  int restart = 0; // REST: de onde o próximo RETR começa
  int failures = 0;
  ServerSocket? pasv;
  Socket? _data; // transferência em andamento
  bool _closed = false;

  void reply(int code, String text) => ctrl.write('$code $text\r\n');

  /// Corta tudo na hora, inclusive a transferência em andamento.
  void close() {
    _closed = true;
    pasv?.close();
    _data?.destroy();
    ctrl.destroy();
  }

  Future<void> run() async {
    // Resposta para quem já desligou: o erro sai por aqui, fora do try, e ninguém mais o trataria.
    ctrl.done.ignore();
    reply(220, 'Nexa Files FTP');
    try {
      // Linha gigante sem quebra encheria a memória: corta a conexão acima de 4 KiB pendentes.
      var pending = 0;
      final guarded = ctrl.map((b) {
        final nl = b.lastIndexOf(10);
        pending = nl < 0 ? pending + b.length : b.length - nl - 1;
        if (pending > 4096) throw const FormatException('linha longa');
        return b;
      });
      final lines = const Utf8Decoder(allowMalformed: true)
          .bind(guarded)
          .transform(const LineSplitter())
          .timeout(const Duration(minutes: 5)); // sessão parada (pausa durante transferências)
      await for (final line in lines) {
        if (await _command(line)) continue;
        await ctrl.flush(); // a despedida (ou o aviso de bloqueio) sai antes de fechar
        break;
      }
    } on Object {
      // Cliente caiu: só encerra a sessão.
    } finally {
      close();
    }
  }

  /// Retorna false para encerrar a conexão.
  Future<bool> _command(String line) async {
    if (_closed) return false;
    final sp = line.indexOf(' ');
    final cmd = (sp < 0 ? line : line.substring(0, sp)).toUpperCase();
    final arg = sp < 0 ? '' : line.substring(sp + 1);
    switch (cmd) {
      case 'USER':
        pendingUser = arg;
        reply(331, 'Senha necessária');
        return true;
      case 'PASS':
        final ip = ctrl.remoteAddress.address;
        if (server._locked(ip)) {
          reply(421, 'Muitas tentativas, espere alguns minutos');
          return false;
        }
        if (pendingUser == FtpServer.user && arg == server.password) {
          loggedIn = true;
          server._failures.remove(ip);
          reply(230, 'Conectado');
          return true;
        }
        server._failures[ip] = ((server._failures[ip]?.$1 ?? 0) + 1, DateTime.now());
        await Future<void>.delayed(const Duration(seconds: 1)); // freia força bruta
        reply(530, 'Usuário ou senha incorretos');
        return ++failures < 3;
      case 'QUIT':
        reply(221, 'Até logo');
        return false;
      case 'SYST':
        reply(215, 'UNIX Type: L8');
        return true;
      case 'FEAT':
        ctrl.write('211-Recursos\r\n UTF8\r\n MLSD\r\n SIZE\r\n REST STREAM\r\n MDTM\r\n EPSV\r\n PASV\r\n211 Fim\r\n');
        return true;
      case 'OPTS':
      case 'NOOP':
      case 'TYPE':
      case 'MODE':
      case 'STRU':
        reply(200, 'OK');
        return true;
    }
    if (!loggedIn) {
      reply(530, 'Faça login primeiro');
      return true;
    }
    try {
      await _fileCommand(cmd, arg);
    } on Object {
      reply(550, 'Falha na operação'); // genérico: não expõe caminhos do aparelho
    }
    return true;
  }

  /// Junta [arg] ao diretório atual e normaliza ".." sem passar da raiz virtual.
  String _virtual(String arg) {
    final parts = <String>[];
    for (final p in (arg.startsWith('/') ? arg : '$cwd/$arg').split('/')) {
      if (p.isEmpty || p == '.') continue;
      if (p == '..') {
        if (parts.isNotEmpty) parts.removeLast();
      } else {
        parts.add(p);
      }
    }
    return '/${parts.join('/')}';
  }

  String? _real(String arg) => resolveInside(server.root, _virtual(arg));

  Future<void> _fileCommand(String cmd, String arg) async {
    final from = renameFrom; // RNFR só vale para o comando seguinte
    renameFrom = null;
    // A raiz compartilhada em si não é arquivo: não pode ser baixada, sobrescrita nem recriada.
    const writes = {'STOR', 'MKD', 'XMKD', 'RMD', 'XRMD', 'DELE', 'RNFR', 'RNTO'};
    if (server.readOnly && writes.contains(cmd)) return reply(550, 'Somente leitura');
    const onFile = {'RETR', 'STOR', 'SIZE', 'MDTM', 'MKD', 'XMKD', 'DELE', 'RNTO'};
    if (onFile.contains(cmd) && _virtual(arg) == '/') return reply(550, 'Não permitido');
    switch (cmd) {
      case 'PWD':
      case 'XPWD':
        reply(257, '"${cwd.replaceAll('"', '""')}"');
      case 'CWD':
      case 'CDUP':
        final target = cmd == 'CDUP' ? '..' : arg;
        final path = _real(target);
        if (path != null && ((await statEntry(path))?.isDir ?? false)) {
          cwd = _virtual(target);
          reply(250, 'OK');
        } else {
          reply(550, 'Pasta não encontrada');
        }
      case 'PASV':
      case 'EPSV':
        await pasv?.close();
        pasv = await ServerSocket.bind(ctrl.address, 0);
        final p = pasv!.port;
        if (cmd == 'EPSV') {
          reply(229, 'Modo passivo (|||$p|)');
        } else {
          final ip = ctrl.address.address.replaceAll('.', ',');
          reply(227, 'Modo passivo ($ip,${p >> 8},${p & 255})');
        }
      case 'LIST':
      case 'NLST':
      case 'MLSD':
        final dir = _real(arg.startsWith('-') ? '' : arg); // ignora "-la" de alguns clientes
        if (dir == null || !((await statEntry(dir))?.isDir ?? false)) return reply(550, 'Pasta não encontrada');
        // Cofre e lixeira ficam fora da listagem: o acesso já é negado em _real.
        final entries = (await listDirectory(dir, showHidden: true)).where((e) => !isNetworkBlockedName(e.name));
        final text = entries.map(
          (e) => switch (cmd) {
            'NLST' => e.name,
            'MLSD' => _mlsd(e),
            _ => _listLine(e),
          },
        );
        await _transfer((s) async => s.add(utf8.encode(text.map((l) => '$l\r\n').join())));
      case 'RETR':
        final path = _real(arg);
        if (path == null || await statFile(path) == null) return reply(550, 'Arquivo não encontrado');
        final start = restart;
        restart = 0;
        await _transfer((s) => openFile(path, start).then(s.addStream));
      case 'REST':
        final at = int.tryParse(arg);
        if (at == null || at < 0) return reply(501, 'Posição inválida');
        restart = at;
        reply(350, 'Começa em $at');
      case 'STOR':
        // Continuar um envio do meio não existe aqui: aceitar gravaria o pedaço por cima do começo.
        if (restart > 0) {
          restart = 0;
          return reply(551, 'Envio do meio não suportado');
        }
        final path = _real(arg);
        if (path == null || validateName(baseName(path)) != null) return reply(553, 'Nome inválido');
        if (await FileSystemEntity.isDirectory(path)) return reply(553, 'Já existe uma pasta com esse nome');
        await _store(path);
      case 'SIZE':
        final path = _real(arg);
        final file = path == null ? null : await statFile(path);
        if (file == null) return reply(550, 'Arquivo não encontrado');
        reply(213, '${file.size}');
      case 'MDTM':
        final path = _real(arg);
        final file = path == null ? null : await statFile(path);
        if (file == null) return reply(550, 'Arquivo não encontrado');
        reply(213, _stamp(file.modified));
      case 'MKD':
      case 'XMKD':
        final path = _real(arg);
        if (path == null || validateName(baseName(path)) != null) return reply(550, 'Nome inválido');
        await Directory(path).create();
        reply(257, '"${_virtual(arg).replaceAll('"', '""')}" criada');
      case 'RMD':
      case 'XRMD':
        final path = _real(arg);
        if (path == null || _virtual(arg) == '/') return reply(550, 'Não permitido');
        await Directory(path).delete(); // só vazia: o cliente apaga o conteúdo antes
        reply(250, 'Removida');
      case 'DELE':
        final path = _real(arg);
        if (path == null || !await File(path).exists()) return reply(550, 'Arquivo não encontrado');
        await File(path).delete();
        reply(250, 'Apagado');
      case 'RNFR':
        final path = _real(arg);
        if (path == null ||
            _virtual(arg) == '/' ||
            await FileSystemEntity.type(path) == FileSystemEntityType.notFound) {
          return reply(550, 'Item não encontrado');
        }
        renameFrom = path;
        reply(350, 'Aguardando novo nome');
      case 'RNTO':
        final to = _real(arg);
        if (from == null || to == null || validateName(baseName(to)) != null) return reply(553, 'Nome inválido');
        if (await FileSystemEntity.type(to) != FileSystemEntityType.notFound) return reply(553, 'Já existe');
        await (await FileSystemEntity.isDirectory(from) ? Directory(from).rename(to) : File(from).rename(to));
        reply(250, 'Renomeado');
      default:
        reply(502, 'Comando não suportado');
    }
  }

  /// Aceita a conexão de dados do PASV/EPSV, executa [body] e fecha.
  Future<void> _transfer(Future<void> Function(Socket data) body) async {
    final listener = pasv; // fica em [pasv] até o fim, para o [close] alcançar
    if (listener == null) return reply(425, 'Use PASV antes');
    Socket? data;
    try {
      // Só aceita dados vindos do mesmo IP do login (evita outro aparelho "roubar" a porta passiva).
      data = await listener
          .firstWhere((s) {
            if (s.remoteAddress.address == ctrl.remoteAddress.address) return true;
            s.destroy();
            return false;
          })
          .timeout(const Duration(seconds: 20));
      if (_closed) throw const SocketException.closed();
      _data = data;
      data.done.ignore(); // idem, na conexão dos dados
      reply(150, 'Abrindo conexão de dados');
      await body(data);
      await data.flush();
      await data.close();
      reply(226, 'Concluído');
    } on Object {
      data?.destroy();
      reply(426, 'Transferência interrompida');
    } finally {
      _data = null;
      pasv = null;
      await listener.close();
    }
  }

  /// Recebe em arquivo temporário e só troca no fim: envio cortado não estraga o original.
  /// A troca acontece antes do 226, então o cliente só ouve "Concluído" se o arquivo ficou no lugar.
  Future<void> _store(String path) async {
    final tmp = joinPath(parentOf(path), '.${baseName(path)}.nexa-tmp');
    await _transfer((data) async {
      final out = File(tmp).openWrite();
      try {
        await out.addStream(data);
      } finally {
        await out.close().catchError((_) {});
      }
      if (_closed) throw const SocketException.closed(); // acesso encerrado: o que chegou está pela metade
      await File(tmp).rename(path); // falha, p.ex., se o destino é uma pasta
    });
    final left = File(tmp);
    if (await left.exists()) await left.delete().catchError((_) => left); // nunca deixa o temporário para trás
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  static String _stamp(DateTime d) {
    final u = d.toUtc();
    return '${u.year}${_two(u.month)}${_two(u.day)}${_two(u.hour)}${_two(u.minute)}${_two(u.second)}';
  }

  static String _mlsd(FsEntry e) =>
      'type=${e.isDir ? 'dir' : 'file'};size=${e.size};modify=${_stamp(e.modified)}; ${e.name}';

  static String _listLine(FsEntry e) {
    final m = e.modified;
    final recent = DateTime.now().difference(m).inDays < 180;
    final when =
        '${_months[m.month - 1]} ${m.day.toString().padLeft(2)} '
        '${recent ? '${_two(m.hour)}:${_two(m.minute)}' : ' ${m.year}'}';
    final perms = e.isDir ? 'drwxr-xr-x' : '-rw-r--r--';
    return '$perms 1 nexa nexa ${e.size.toString().padLeft(12)} $when ${e.name}';
  }
}
