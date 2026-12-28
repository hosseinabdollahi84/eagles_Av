import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:eagles/models/apk_details.dart';
import 'package:eagles/models/finding.dart';
import 'package:eagles/models/scan_report.dart';
import 'package:eagles/services/apk_inspector.dart';
import 'package:eagles/services/gemini_client.dart';
import 'package:eagles/services/scan_engine.dart';
import 'package:eagles/services/virus_total_client.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

const _target = ScanTarget.installed(
  packageName: 'dev.sample.torch',
  name: 'Pocket Torch',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, Object> votes(int malicious) => {
    'data': {
      'attributes': {
        'last_analysis_stats': {'malicious': malicious, 'undetected': 60},
      },
    },
  };

  test('works without any key and says what was skipped', () async {
    final report = await ScanEngine(inspector: FakeInspector()).run(_target);
    expect(report.verdict, Verdict.safe);
    expect(report.passed(Check.device), isTrue);
    expect(report.checks[Check.virusTotal]!.status, CheckStatus.skipped);
    expect(report.checks[Check.assistant]!.status, CheckStatus.skipped);
  });

  test('keeps a fake payment page in the report', () async {
    final report = await ScanEngine(
      inspector: FakeInspector(
        linksByPath: {
          'dev.sample.torch': ['https://shaparak.pay-ir.com/card'],
        },
      ),
    ).run(_target);
    expect(report.verdict, Verdict.danger);
    expect(report.findings.first.title, 'Fake Shaparak payment page');
  });

  test('an online failure keeps the local result and is reported', () async {
    final server = FakeServer((_) => (429, {}));
    final report = await ScanEngine(
      inspector: FakeInspector(),
      virusTotal: VirusTotalClient(server.dio, apiKey: 'k'),
      gemini: GeminiClient(server.dio, apiKey: 'k'),
    ).run(_target);
    expect(report.checks[Check.virusTotal]!.status, CheckStatus.failed);
    expect(report.checks[Check.virusTotal]!.note, contains('quota'));
    expect(report.checks[Check.assistant]!.status, CheckStatus.failed);
    expect(report.findings, isNotEmpty);
  });

  test('never uploads a file unless the user allowed it', () async {
    final server = FakeServer((_) => (404, {}));
    final report = await ScanEngine(
      inspector: FakeInspector(),
      virusTotal: VirusTotalClient(server.dio, apiKey: 'k'),
    ).run(_target);
    expect(server.requests.where((r) => r.method == 'POST'), isEmpty);
    expect(report.checks[Check.virusTotal]!.note, contains('Uploads are off'));
  });

  test('sends sandbox behaviour and local findings to Gemini', () async {
    late Map<String, dynamic> evidence;
    final server = FakeServer((request) {
      if (request.path.contains('generativelanguage')) {
        final contents = (request.data as Map)['contents'] as List;
        final text = ((contents.first as Map)['parts'] as List).first as Map;
        evidence = jsonDecode(text['text'] as String) as Map<String, dynamic>;
        return (
          200,
          {
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': '{"summary": "Reads SMS.", "threat": 70}'},
                  ],
                },
              },
            ],
          },
        );
      }
      if (request.path.endsWith('behaviour_summary')) {
        return (
          200,
          {
            'data': {
              'signature_matches': [
                {'description': 'Reads the SMS inbox'},
              ],
            },
          },
        );
      }
      return (200, votes(5));
    });
    final report = await ScanEngine(
      inspector: FakeInspector(
        apps: {
          'dev.sample.torch': app(permissions: ['READ_SMS']),
        },
      ),
      virusTotal: VirusTotalClient(server.dio, apiKey: 'k'),
      gemini: GeminiClient(server.dio, apiKey: 'k'),
    ).run(_target);

    final cloud = evidence['virustotal'] as Map;
    expect(cloud['sandbox_behaviour'], ['Reads the SMS inbox']);
    expect(cloud['engines_flagging'], 5);
    expect(
      evidence['local_findings'],
      contains('high: Can read your messages'),
    );
    expect(report.assistant!.summary, 'Reads SMS.');
    expect(report.verdict, Verdict.danger);
  });

  test('a package that will not unpack is suspicious, not a crash', () async {
    final inspector = FakeInspector()..canUnpack = false;
    final report = await ScanEngine(inspector: inspector).run(_target);
    expect(
      report.findings.map((f) => f.title),
      contains("The package can't be unpacked"),
    );
  });

  test('a file that is no APK stops the scan', () async {
    final inspector = FakeInspector()
      ..failure = const ApkException('This is not a valid APK file.');
    await expectLater(
      ScanEngine(inspector: inspector).run(_target),
      throwsA(isA<ApkException>()),
    );
  });

  test('stops at the next step after a cancel', () async {
    final cancel = CancelToken();
    final seen = <ScanStep>{};
    await expectLater(
      ScanEngine(inspector: FakeInspector()).run(
        _target,
        cancel: cancel,
        onStep: (update) {
          seen.add(update.step);
          if (update.step == ScanStep.permissions) cancel.cancel();
        },
      ),
      throwsA(isA<DioException>()),
    );
    expect(seen, {ScanStep.package, ScanStep.permissions});
  });

  test('lists the worst finding first', () async {
    final report = await ScanEngine(
      inspector: FakeInspector(
        apps: {
          'dev.sample.torch': app(permissions: ['CAMERA', 'READ_SMS']),
        },
      ),
    ).run(_target);
    final order = report.findings.map((f) => f.severity.index).toList();
    expect(order, [...order]..sort((a, b) => b.compareTo(a)));
    expect(
      report.findings.first.severity.index,
      greaterThan(Severity.low.index),
    );
  });
}
