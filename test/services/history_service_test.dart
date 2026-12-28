import 'package:eagles/models/apk_details.dart';
import 'package:eagles/models/finding.dart';
import 'package:eagles/models/scan_report.dart';
import 'package:eagles/services/history_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fakes.dart';

void main() {
  late SharedPreferences prefs;
  late HistoryService history;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    history = HistoryService(prefs)..load();
  });

  test('has no status before the first scan', () {
    expect(history.status, isNull);
  });

  test('a clean scan does not hide another risky app', () async {
    await history.add(report(packageName: 'a', verdict: Verdict.danger));
    await history.add(report(packageName: 'b'));
    expect(history.status, Verdict.danger);
    expect(history.count(Verdict.danger), 1);
    expect(history.count(Verdict.safe), 1);
  });

  test('scanning an app again replaces its report', () async {
    await history.add(report(packageName: 'a', verdict: Verdict.danger));
    await history.add(report(packageName: 'a'));
    expect(history.reports, hasLength(1));
    expect(history.status, Verdict.safe);
  });

  test('an APK file never counts against the phone', () async {
    await history.add(
      report(origin: Origin.file, verdict: Verdict.danger, sha256: 'x'),
    );
    expect(history.reports, hasLength(1));
    expect(history.status, isNull);
  });

  test(
    'an uninstalled app stops counting, a reinstalled one is back',
    () async {
      await history.add(report(packageName: 'a', verdict: Verdict.danger));
      await history.syncInstalled((_) async => false);
      expect(history.status, isNull);
      expect(history.reports.single.isRemoved, isTrue);
      await history.syncInstalled((_) async => true);
      expect(history.status, Verdict.danger);
    },
  );

  test('survives a restart, with every detail', () async {
    final original = report(
      findings: const [
        Finding(
          group: FindingGroup.links,
          severity: Severity.critical,
          title: 'Fake',
          detail: 'Detail',
          points: 60,
          floor: 75,
          isPattern: true,
        ),
      ],
      cloud: const CloudResult(
        malicious: 3,
        total: 70,
        label: 'trojan',
        engines: {'A': 'B'},
        hosts: ['h'],
        behaviours: ['b'],
      ),
      assistant: const AssistantResult(summary: 's', threat: 40),
    );
    await history.add(original);
    final restored = HistoryService(prefs)..load();
    expect(restored.reports.single.toJson(), original.toJson());
  });

  test('skips entries it cannot read', () async {
    await history.add(report());
    await prefs.setStringList('reports', [
      'not json',
      '{"appName": 1}',
      ...prefs.getStringList('reports')!,
    ]);
    expect((HistoryService(prefs)..load()).reports, hasLength(1));
  });
}
