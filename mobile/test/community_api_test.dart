import 'dart:io';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mission_reader/community_api.dart';

void main() {
  test(
      'Le studio et le serveur Python partagent versions, retours et publications',
      () async {
    final dir = await Directory.systemTemp.createTemp('mission-community');
    addTearDown(() => dir.delete(recursive: true));
    String key() =>
        List.generate(16, (_) => Random.secure().nextInt(256).toRadixString(16))
            .join();
    final author = key(), reviewer = key();
    final proc = await Process.start(
        'python3',
        [
          '-u',
          '-c',
          """
import server
http=server.ThreadingHTTPServer(('127.0.0.1',0),server.Handler)
print(http.server_port)
http.serve_forever()
"""
        ],
        workingDirectory: '..',
        environment: {
          'MISSION_AUTHOR': author,
          'MISSION_REVIEWER': reviewer,
          'MISSION_DB': '${dir.path}/db.sqlite',
        });
    addTearDown(() async {
      proc.kill();
      await proc.exitCode;
    });
    final port = await proc.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .first;
    final url = Uri.parse('http://127.0.0.1:$port/api/lessons');
    final api = LessonGateway(url);
    final c = HttpClient();
    addTearDown(() => c.close(force: true));
    Future<List> public() async {
      final resp = await (await c.getUrl(url)).close();
      return jsonDecode(await utf8.decoder.bind(resp).join())['lessons'];
    }

    final doc = jsonDecode(await File('../web/example.json').readAsString());
    final row = await api.change(author, 'save', {'content': doc});
    expect(row['state'], 'draft');
    final pending = await api.change(author, 'submit', row);
    expect(pending['state'], 'pending');
    expect((await api.request(reviewer))['role'], 'reviewer');
    await expectLater(api.change(author, 'publish', pending),
        throwsA(isA<LessonFailure>().having((e) => e.status, 'status', 403)));
    expect(await public(), isEmpty);
    final returned =
        await api.change(reviewer, 'return', pending, note: 'À corriger');
    expect(returned['note'], 'À corriger');
    await expectLater(api.change(author, 'save', row),
        throwsA(isA<LessonFailure>().having((e) => e.status, 'status', 409)));
    returned['content']['title'] = 'Cours de révision';
    final revised = await api.change(author, 'submit', returned);
    final published = await api.change(reviewer, 'publish', revised);
    expect((await public()).single['content']['title'], 'Cours de révision');
    expect((await api.change(author, 'save', published))['version'], 2);
    expect((await public()).single['version'], 1);
  });
}
