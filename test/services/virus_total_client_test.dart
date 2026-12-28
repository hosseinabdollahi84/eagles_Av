import 'dart:io';

import 'package:dio/dio.dart';
import 'package:eagles/models/scan_report.dart';
import 'package:eagles/services/online_exception.dart';
import 'package:eagles/services/virus_total_client.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

void main() {
  VirusTotalClient client(FakeServer server) => VirusTotalClient(
    server.dio,
    apiKey: 'key',
    pollEvery: const Duration(milliseconds: 5),
    giveUpAfter: const Duration(milliseconds: 200),
  );

  Map<String, Object> file({int malicious = 0, int undetected = 60}) => {
    'data': {
      'attributes': {
        'last_analysis_stats': {
          'malicious': malicious,
          'suspicious': 0,
          'undetected': undetected,
          'harmless': 0,
          'timeout': 3,
          'type-unsupported': 9,
        },
        'last_analysis_results': {
          'EngineA': {'category': 'malicious', 'result': 'Trojan.SmsSpy'},
          'EngineB': {'category': 'undetected', 'result': null},
        },
        'popular_threat_classification': {
          'suggested_threat_label': 'trojan.smsspy',
        },
      },
    },
  };

  Future<String> messageOf(Future<Object?> Function() call) async {
    try {
      await call();
    } on OnlineException catch (e) {
      return e.message;
    }
    fail('Expected an OnlineException');
  }

  test('reads the engine votes', () async {
    final server = FakeServer((_) => (200, file(malicious: 12)));
    final result = await client(server).lookup('abc');

    expect(result!.malicious, 12);
    expect(result.total, 72);
    expect(result.label, 'trojan.smsspy');
    expect(result.engines, {'EngineA': 'Trojan.SmsSpy'});
    expect(server.requests.single.headers['x-apikey'], 'key');
  });

  test('asks about a link by its encoded form', () async {
    final server = FakeServer((_) => (200, file(malicious: 3)));
    final result = await client(
      server,
    ).lookupUrl(Uri.parse('https://a.sample.test/?q=1'));
    expect(result!.malicious, 3);
    expect(
      server.requests.single.uri.path,
      '/api/v3/urls/aHR0cHM6Ly9hLnNhbXBsZS50ZXN0Lz9xPTE',
    );
  });

  test('an unknown file is not an error', () async {
    final server = FakeServer((_) => (404, {'error': {}}));
    expect(await client(server).lookup('abc'), isNull);
  });

  test('a file that is still queued counts as unknown', () async {
    final server = FakeServer((_) => (200, file(undetected: 0)));
    expect(await client(server).lookup('abc'), isNull);
  });

  test('explains a wrong key and a used-up quota', () async {
    expect(
      await messageOf(() => client(FakeServer((_) => (401, {}))).lookup('abc')),
      'VirusTotal rejected the API key.',
    );
    expect(
      await messageOf(() => client(FakeServer((_) => (429, {}))).lookup('abc')),
      contains('quota is used up'),
    );
  });

  group('upload', () {
    late File apk;

    setUp(() async {
      final folder = await Directory.systemTemp.createTemp('eagles');
      apk = await File('${folder.path}/a.apk').writeAsBytes([1, 2, 3]);
      addTearDown(() => folder.delete(recursive: true));
    });

    test('waits for the engines, then reads the result', () async {
      var polls = 0;
      final server = FakeServer((request) {
        if (request.method == 'POST') {
          return (
            200,
            {
              'data': {'id': 'job'},
            },
          );
        }
        if (request.path.endsWith('/analyses/job')) {
          polls++;
          return (
            200,
            {
              'data': {
                'attributes': {'status': polls < 3 ? 'queued' : 'completed'},
              },
            },
          );
        }
        return (200, file(malicious: 2));
      });
      final result = await client(
        server,
      ).submit(apk.path, sha256: 'abc', size: 3);
      expect(polls, 3);
      expect(result!.malicious, 2);
    });

    test('gives up instead of waiting forever', () async {
      final server = FakeServer(
        (request) => request.method == 'POST'
            ? (
                200,
                {
                  'data': {'id': 'job'},
                },
              )
            : (
                200,
                {
                  'data': {
                    'attributes': {'status': 'queued'},
                  },
                },
              ),
      );
      expect(
        await client(server).submit(apk.path, sha256: 'abc', size: 3),
        isNull,
      );
    });

    test('asks for a special address for large files', () async {
      final server = FakeServer((request) {
        if (request.path.endsWith('/files/upload_url')) {
          return (200, {'data': 'https://upload.test/big'});
        }
        if (request.method == 'POST') {
          return (
            200,
            {
              'data': {'id': 'job'},
            },
          );
        }
        return (
          200,
          {
            'data': {
              'attributes': {
                'status': 'completed',
                'last_analysis_stats': {'undetected': 50},
              },
            },
          },
        );
      });
      await client(
        server,
      ).submit(apk.path, sha256: 'abc', size: 40 * 1024 * 1024);
      expect(
        server.requests.map((r) => r.path),
        contains('https://upload.test/big'),
      );
    });

    test('stops waiting when the scan is cancelled', () async {
      final cancel = CancelToken();
      final server = FakeServer((request) {
        if (request.method == 'POST') {
          Future<void>.delayed(const Duration(milliseconds: 10), cancel.cancel);
          return (
            200,
            {
              'data': {'id': 'job'},
            },
          );
        }
        return (
          200,
          {
            'data': {
              'attributes': {'status': 'queued'},
            },
          },
        );
      });
      await expectLater(
        client(server).submit(apk.path, sha256: 'abc', size: 3, cancel: cancel),
        throwsA(
          isA<DioException>().having(
            CancelToken.isCancel,
            'is a cancellation',
            isTrue,
          ),
        ),
      );
    });
  });

  test('adds sandbox activity, and copes when there is none', () async {
    const base = CloudResult(malicious: 0, total: 60);
    final server = FakeServer(
      (_) => (
        200,
        {
          'data': {
            'dns_lookups': [
              {'hostname': 'c2.sample.net'},
            ],
            'ip_traffic': [
              {'destination_ip': '45.1.2.3', 'destination_port': 443},
            ],
            'http_conversations': [
              {'url': 'https://api.sample.net/x'},
            ],
            'signature_matches': [
              {'name': 'sms', 'description': 'Reads the SMS inbox'},
            ],
          },
        },
      ),
    );
    final result = await client(server).addActivity(base, 'abc');
    expect(result.hosts, ['c2.sample.net', 'api.sample.net', '45.1.2.3']);
    expect(result.behaviours, ['Reads the SMS inbox']);

    final empty = FakeServer((_) => (404, {}));
    expect((await client(empty).addActivity(base, 'abc')).hosts, isEmpty);
  });
}
