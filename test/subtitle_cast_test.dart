import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexa_files/core/app_state.dart';
import 'package:nexa_files/core/resume_store.dart';
import 'package:nexa_files/core/text_encoding.dart';
import 'package:nexa_files/l10n/l10n.dart';
import 'package:nexa_files/network/dlna.dart';
import 'package:nexa_files/network/media_server.dart';
import 'package:nexa_files/ui/viewers/subtitle_files.dart';
import 'package:nexa_files/ui/viewers/subtitle_style.dart';
import 'package:video_player/video_player.dart';

void main() {
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  late Directory dir;
  setUp(() {
    HttpOverrides.global = null;
    dir = Directory.systemTemp.createTempSync('nexa-legenda');
    messenger.setMockMethodCallHandler(paths, (_) async => dir.path);
    SubtitleStore.forgetCache();
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(paths, null);
    dir.deleteSync(recursive: true);
  });

  test('a legenda importada volta com o vídeo, mesmo se o arquivo dela for apagado', () async {
    final sub = File('${dir.path}/baixada.srt')..writeAsStringSync('1\n00:00:01,000 --> 00:00:02,000\noi\n');
    await SubtitleStore.save('/v/filme.mp4', sub.path);
    SubtitleStore.forgetCache(); // como se o app tivesse sido fechado
    expect((await SubtitleStore.get('/v/filme.mp4'))!.$1.path, sub.path);
    sub.deleteSync();
    final (file, name) = (await SubtitleStore.get('/v/filme.mp4'))!;
    expect(name, 'baixada.srt');
    expect(file.readAsStringSync(), contains('oi'));
    await SubtitleStore.moved({'/v/filme.mp4': '/w/outro.mp4'});
    expect(await SubtitleStore.get('/v/filme.mp4'), isNull);
    expect(await SubtitleStore.get('/w/outro.mp4'), isNotNull);
    final other = File('${dir.path}/b.vtt')..writeAsStringSync('WEBVTT');
    await SubtitleStore.save('/w/outro.mp4', other.path);
    expect(Directory('${dir.path}/legendas').listSync(), hasLength(2), reason: 'a cópia trocada sai: lista e b.vtt');
  });

  test('acha a legenda ao lado do vídeo, também em Latin-1, e a importada vale mais', () async {
    final video = '${dir.path}/filme.mp4';
    expect(await captionsFor(video), isNull);
    File('${dir.path}/filme.srt').writeAsBytesSync(latin1.encode('1\n00:00:01,000 --> 00:00:02,000\nnão\n'));
    final beside = (await captionsFor(video))!;
    expect((beside.name, beside.captions.captions.single.text), ('filme.srt', 'não'));
    final other = File('${dir.path}/outra.srt')..writeAsStringSync('1\n00:00:01,000 --> 00:00:02,000\noi\n');
    await SubtitleStore.save(video, other.path);
    expect((await captionsFor(video))!.name, 'outra.srt');
  });

  test('a legenda para a TV sai em .srt, com o atraso', () {
    final srt = toSrt(const [
      Caption(number: 1, start: Duration(seconds: 1), end: Duration(seconds: 3), text: 'Olá\n\nmundo'),
      Caption(number: 2, start: Duration(hours: 1, milliseconds: 5), end: Duration(hours: 1, seconds: 2), text: 'fim'),
    ], delay: const Duration(milliseconds: -1500));
    expect(
      srt,
      startsWith('1\r\n00:00:00,000 --> 00:00:01,500\r\nOlá\r\nmundo\r\n\r\n2\r\n00:59:58,505 --> 01:00:00,500'),
    );
    expect(SubRipCaptionFile(srt).captions, hasLength(2));
  });

  test('TV lenta e que derruba a conexão: insiste, manda a legenda e toca', () async {
    final video = File('${dir.path}/filme.mp4')..writeAsBytesSync(List.filled(100, 7));
    final media = MediaServer();
    addTearDown(media.close);
    final url = await media.publish(video.path, host: '127.0.0.1');
    final subUrl = await media.publishSubtitle('1\r\nolá', url);
    final client = HttpClient();
    addTearDown(client.close);
    final got = await (await client.getUrl(Uri.parse(subUrl))).close();
    expect(got.headers.contentType!.mimeType, 'text/srt');
    expect(await utf8.decoder.bind(got).join(), '1\r\nolá');
    final res = await (await client.getUrl(Uri.parse(url))).close();
    expect(res.headers.value('CaptionInfo.sec'), subUrl);
    await res.drain<void>();

    final seen = <String>[];
    var drops = 1, notReady = 2;
    String? metadata;
    final tv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => tv.close(force: true));
    tv.listen((r) async {
      final body = await utf8.decoder.bind(r).join();
      final action = r.headers.value('soapaction')!.split('#').last.replaceAll('"', '');
      seen.add(action);
      if (action == 'SetAVTransportURI') {
        metadata = body;
        if (drops-- > 0) return (await r.response.detachSocket(writeHeaders: false)).destroy();
      }
      if (action == 'Play' && notReady-- > 0) {
        r.response.statusCode = 500;
        r.response.write('<errorDescription>Transition not available</errorDescription>');
      }
      await r.response.close();
    });
    final ctl = DlnaControl(
      DlnaRenderer(name: 'TV', controlUrl: Uri.parse('http://127.0.0.1:${tv.port}/av'), host: '127.0.0.1'),
    );
    addTearDown(ctl.close);
    await ctl.load(url, 'filme', 'video/mp4', subtitle: subUrl);
    expect(seen, ['Stop', 'SetAVTransportURI', 'SetAVTransportURI', 'Play', 'Play', 'Play']);
    expect(metadata, contains('CaptionInfoEx'));
    expect(subUrl.allMatches(metadata!).length, 5);
    expect(subUrl, endsWith('/filme.srt'));
  });

  test('TV que recusa a legenda recebe o vídeo sem ela', () async {
    final tries = <bool>[];
    final tv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => tv.close(force: true));
    tv.listen((r) async {
      final body = await utf8.decoder.bind(r).join();
      if (body.contains('u:SetAVTransportURI')) {
        tries.add(body.contains('CaptionInfo'));
        if (tries.last) r.response.statusCode = 500;
      }
      await r.response.close();
    });
    final ctl = DlnaControl(
      DlnaRenderer(name: 'TV', controlUrl: Uri.parse('http://127.0.0.1:${tv.port}/av'), host: '127.0.0.1'),
    );
    addTearDown(ctl.close);
    await ctl.load('http://a/b', 'x', 'video/mp4', subtitle: 'http://a/c.srt');
    expect(tries, [true, false]);
  });

  test('reconhece texto com extensão desconhecida', () async {
    final f = File('${dir.path}/a.xyz')..writeAsStringSync('case 1: ação\n');
    expect(await looksLikeText(f.path), isTrue);
    f.writeAsBytesSync([80, 75, 3, 4, 0, 0, 8]);
    expect(await looksLikeText(f.path), isFalse);
  });

  test('quem usava o fundo escuro continua com ele', () {
    expect(Settings.fromJson(const {'subtitleBox': true}).subtitleBack, 55);
    expect(Settings.fromJson(const {}).subtitleBack, 0);
    final s = const Settings().copyWith(subtitleEdge: SubtitleEdge.thick, subtitleFont: 'serif', subtitleLift: .5);
    final back = Settings.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
    expect((back.subtitleEdge, back.subtitleFont, back.subtitleLift), (SubtitleEdge.thick, 'serif', .5));
  });

  testWidgets('celular deitado com a letra no máximo: dá para chegar a todas as opções', (t) async {
    t.view
      ..physicalSize = const Size(853, 393)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final app = AppState.instance;
    addTearDown(() => app.settings = const Settings());
    app.settings = const Settings(subtitleScale: 2.2, subtitleEdge: SubtitleEdge.thick, subtitleBack: 55);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(onPressed: () => showSubtitleStyleSheet(context), child: const Text('abrir')),
          ),
        ),
      ),
    );
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    for (final text in ['Cor', 'Letra', 'Com serifa', 'Média', 'Preto', 'Altura na tela']) {
      await t.ensureVisible(find.text(text));
      await t.pumpAndSettle();
      expect(find.text(text).hitTestable(), findsOneWidget, reason: text);
    }
    expect(find.byType(SubtitleText).hitTestable(), findsOneWidget, reason: 'o exemplo continua à vista');
  });
}
