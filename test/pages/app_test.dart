import 'dart:async';

import 'package:eagles/models/apk_details.dart';
import 'package:eagles/models/app_access.dart';
import 'package:eagles/models/finding.dart';
import 'package:eagles/models/phone_status.dart';
import 'package:eagles/models/scan_report.dart';
import 'package:eagles/models/text_message.dart';
import 'package:eagles/pages/result_page.dart';
import 'package:eagles/services/apk_inspector.dart';
import 'package:eagles/services/app_catalog.dart';
import 'package:eagles/services/message_guard.dart';
import 'package:eagles/services/settings_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../support/app.dart';
import '../support/fakes.dart';

/// Scrolls to a widget with this text, then taps it.
Future<void> reach(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.scrollUntilVisible(
    target,
    120,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(target);
  await settle(tester);
  await tester.tap(target);
  await settle(tester);
}

void main() {
  const torch = InstalledApp(
    name: 'Pocket Torch',
    packageName: 'dev.sample.torch',
    version: '1.4.0',
  );
  const spy = InstalledApp(
    name: 'Gift Card',
    packageName: 'dev.sample.gift',
    version: '1.0',
  );
  final spyDetails = app(
    name: 'Gift Card',
    packageName: 'dev.sample.gift',
    permissions: ['READ_SMS', 'RECEIVE_SMS'],
    isLaunchable: false,
  );

  testWidgets('makes no claim before the first scan', (tester) async {
    await startApp(tester);
    expect(find.text('Is your phone clean?'), findsOneWidget);
    expect(find.text('Looks OK'), findsNothing);
  });

  testWidgets('scans one app and counts it once', (tester) async {
    final history = await startApp(tester, catalog: FakeCatalog([torch]));
    await tester.tap(find.text('One app'));
    await settle(tester);
    await tester.tap(find.text('Pocket Torch'));
    await settle(tester);
    expect(find.text('Ask VirusTotal'), findsOneWidget);
    expect(find.text('No API key set'), findsNWidgets(2));

    await tester.tap(find.text('See the report'));
    await settle(tester);
    expect(find.text('No red flags found'), findsOneWidget);
    expect(
      find.text('This app looks safe'),
      findsNothing,
      reason: 'VirusTotal was not asked',
    );
    expect(history.reports, hasLength(1));

    await tester.tap(find.byTooltip('Back').last);
    await settle(tester);
    expect(find.text('Check one app'), findsOneWidget);
    expect(history.reports, hasLength(1));
  });

  testWidgets('scans the phone and points at the risky app', (tester) async {
    final history = await startApp(
      tester,
      catalog: FakeCatalog([spy, torch]),
      inspector: FakeInspector(apps: {'dev.sample.gift': spyDetails}),
    );
    await tester.tap(find.text('Scan this phone'));
    await settle(tester);
    expect(find.text('1 risky app found'), findsOneWidget);
    expect(find.text('Gift Card'), findsOneWidget);
    expect(find.text('Pocket Torch'), findsNothing);

    await tester.tap(find.text('Done'));
    await settle(tester);
    expect(find.text('1 risky app on this phone'), findsOneWidget);
    expect(history.reports, hasLength(2));
  });

  testWidgets('counts along while it scans', (tester) async {
    final inspector = FakeInspector()..gate = Completer<void>();
    await startApp(
      tester,
      catalog: FakeCatalog([torch, spy]),
      inspector: inspector,
    );
    await tester.tap(find.text('Scan this phone'));
    await settle(tester);
    expect(find.text('of 2 apps'), findsOneWidget);
    expect(find.text('Pocket Torch'), findsOneWidget);

    inspector.gate!.complete();
    inspector.gate = null;
    await settle(tester);
    expect(find.text('No risky apps found'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('a phone scan keeps a fuller report of the same file', (
    tester,
  ) async {
    final known = report(
      sha256: 'sha-dev.sample.torch',
      verdict: Verdict.danger,
      threat: 90,
      cloud: const CloudResult(malicious: 12, total: 70),
    );
    final history = await startApp(
      tester,
      catalog: FakeCatalog([torch]),
      reports: [known],
    );
    await tester.tap(find.text('Scan this phone'));
    await settle(tester);
    expect(history.reports.single.cloud?.malicious, 12);
    expect(find.text('1 risky app found'), findsOneWidget);
  });

  testWidgets('opens an APK another app shared', (tester) async {
    final history = await startApp(
      tester,
      inspector: FakeInspector()
        ..shared = const ScanTarget.file(path: '/tmp/x.apk', name: 'x.apk'),
    );
    await settle(tester);
    expect(find.text('See the report'), findsOneWidget);
    expect(history.reports.single.origin, Origin.file);
    expect(history.status, isNull);
  });

  testWidgets('says what is wrong with a broken file and can retry', (
    tester,
  ) async {
    final inspector = FakeInspector()
      ..failure = const ApkException('This is not a valid APK file.')
      ..shared = const ScanTarget.file(path: '/tmp/x.apk', name: 'x.apk');
    await startApp(tester, inspector: inspector);
    await settle(tester);
    expect(find.text('This is not a valid APK file.'), findsOneWidget);

    inspector.failure = null;
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.text('See the report'), findsOneWidget);
  });

  testWidgets('offers to uninstall a risky app, then forgets it', (
    tester,
  ) async {
    final catalog = FakeCatalog([torch]);
    final risky = report(verdict: Verdict.danger, threat: 90);
    final history = await startApp(tester, catalog: catalog, reports: [risky]);
    await reach(tester, 'Pocket Torch');
    await reach(tester, 'Uninstall');
    expect(catalog.uninstallRequests, ['dev.sample.torch']);

    catalog.removed.add('dev.sample.torch');
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(history.reports.single.isRemoved, isTrue);
    Get.back<void>();
    await settle(tester);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await settle(tester);
    expect(find.text('Is your phone clean?'), findsOneWidget);
  });

  testWidgets('keeps warnings and good news apart', (tester) async {
    await startApp(tester);
    Get.to<void>(
      () => ResultPage(
        report: report(
          verdict: Verdict.danger,
          threat: 80,
          findings: const [
            Finding(
              group: FindingGroup.links,
              severity: Severity.critical,
              title: 'Fake Shaparak payment page',
              detail: 'Never enter card details.',
            ),
            Finding(
              group: FindingGroup.code,
              severity: Severity.good,
              title: 'Code is not hidden',
              detail: 'Entropy is fine.',
            ),
          ],
        ),
      ),
    );
    await settle(tester);
    expect(find.text('Fake Shaparak payment page'), findsOneWidget);
    expect(find.text('1 problem'), findsOneWidget);
    expect(find.text('Code is not hidden'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Checked and fine (1)'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Checked and fine (1)'));
    await settle(tester);
    expect(find.text('Code is not hidden'), findsOneWidget);
  });

  testWidgets('copies the report as text', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await startApp(tester, reports: [report()]);
    await reach(tester, 'Pocket Torch');
    await tester.tap(find.byTooltip('Copy the report'));
    await settle(tester);
    expect(copied, contains('dev.sample.torch'));
    expect(find.text('Report copied'), findsOneWidget);
  });

  testWidgets('stores keys and switches to light mode', (tester) async {
    await startApp(tester);
    await tester.tap(find.byTooltip('Settings'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, '  my-key ');
    await tester.tap(find.text('Save keys'));
    await settle(tester);
    final settings = Get.find<SettingsService>();
    expect(settings.virusTotalKey.value, 'my-key');
    expect(settings.allowUploads.value, isFalse);

    Brightness brightness() =>
        Theme.of(tester.element(find.text('Save keys'))).brightness;
    expect(brightness(), Brightness.dark);
    await reach(tester, 'Dark mode');
    expect(brightness(), Brightness.light);
    expect(find.text('Save keys'), findsOneWidget, reason: 'stays on the page');
  });

  testWidgets('searches and groups apps in any alphabet', (tester) async {
    await startApp(
      tester,
      catalog: FakeCatalog([
        torch,
        const InstalledApp(name: 'بازار', packageName: 'ir.a', version: '1'),
        const InstalledApp(name: '2048', packageName: 'ir.b', version: '1'),
      ]),
    );
    await tester.tap(find.text('One app'));
    await settle(tester);
    expect(find.text('ب'), findsWidgets);
    expect(find.text('#'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'torch');
    await settle(tester);
    expect(find.text('Pocket Torch'), findsOneWidget);
    expect(find.text('2048'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await settle(tester);
    expect(find.text('No app matches'), findsOneWidget);
  });

  testWidgets('offers to check only apps that are new', (tester) async {
    final phone = FakePhoneGuard(
      changed: {
        'dev.sample.torch': DateTime(2026, 11),
        'dev.sample.gift': DateTime(2026, 12, 5),
      },
    );
    final history = await startApp(
      tester,
      phone: phone,
      catalog: FakeCatalog([spy, torch]),
      reports: [report(sha256: 'before')],
    );
    await tester.tap(find.text('1 new app since the last scan'));
    await settle(tester);
    expect(history.find('dev.sample.torch')!.sha256, 'before');
    expect(history.find('dev.sample.gift'), isNotNull);

    await tester.tap(find.text('Done'));
    await settle(tester);
    expect(find.text('1 new app since the last scan'), findsNothing);
  });

  group('links and messages', () {
    const fake = TextMessage(
      sender: '+989120000000',
      body: 'یارانه شما: https://shaparak.sample.top/v',
    );
    const fine = TextMessage(sender: 'Shop', body: 'https://example.org/1');

    Future<void> openLinks(WidgetTester tester) async {
      await tester.tap(find.text('Links and messages'));
      await settle(tester);
    }

    testWidgets('judges a pasted payment link', (tester) async {
      await startApp(tester);
      await openLinks(tester);
      await tester.enterText(find.byType(TextField), 'no link here');
      await tester.tap(find.text('Check it'));
      await settle(tester);
      expect(find.text('There is no link in this text.'), findsOneWidget);

      await tester.enterText(find.byType(TextField), fake.body);
      await tester.tap(find.text('Check it'));
      await settle(tester);
      expect(find.text("Don't open this link"), findsOneWidget);
      expect(find.text('sample.top'), findsOneWidget);
    });

    testWidgets('reads messages only after a yes', (tester) async {
      final guard = FakeMessageGuard(messages: [fine, fake], answer: false);
      await startApp(tester, messages: guard);
      await openLinks(tester);
      expect(find.text('Shop'), findsNothing);
      await reach(tester, 'Check my messages');
      expect(find.text('App info', skipOffstage: false), findsOneWidget);
      expect(
        Get.find<SettingsService>().watchesMessages.value,
        isFalse,
        reason: 'nothing to watch without the permission',
      );

      guard.answer = true;
      await reach(tester, 'Check my messages');
      expect(find.text('1 dangerous message found'), findsOneWidget);
      expect(Get.find<SettingsService>().watchesMessages.value, isTrue);
    });

    testWidgets('shows a broken link without failing', (tester) async {
      await startApp(
        tester,
        inspector: FakeInspector()
          ..sharedText = 'https://sample.top@shaparak.sample.top/%D8%A7/%D8',
      );
      await settle(tester);
      expect(find.text("Don't open this link"), findsOneWidget);
      expect(find.textContaining('/ا/%D8', findRichText: true), findsOneWidget);
    });

    testWidgets('opens a message another app shared', (tester) async {
      await startApp(
        tester,
        inspector: FakeInspector()..sharedText = fake.body,
      );
      await settle(tester);
      expect(find.text("Don't open this link"), findsOneWidget);
    });

    test('warns about new messages with a bad link, and only those', () {
      final warning = warningFor(fake)!;
      expect(warning.title, "Don't open the link from +989120000000");
      expect(
        warning.text,
        startsWith('Fake Shaparak payment page: sample.top'),
      );
      expect(warningFor(fine), isNull);
      expect(warningFor(const TextMessage(sender: 'A', body: 'Hello')), isNull);
    });
  });

  testWidgets('shows who has access and where to take it away', (tester) async {
    final phone = FakePhoneGuard(
      apps: const [
        AppAccess(
          name: 'Gift Card',
          packageName: 'dev.sample.gift',
          kinds: {AccessKind.sms},
        ),
        AppAccess(
          name: 'Messages',
          packageName: 'dev.sample.sms',
          kinds: {AccessKind.sms},
          isSmsApp: true,
        ),
        AppAccess(
          name: 'Eagles AV',
          packageName: 'com.example.eagles',
          kinds: {AccessKind.sms},
          isThisApp: true,
        ),
      ],
    );
    await startApp(tester, phone: phone);
    // The app picked for messages is no surprise, and neither is this one.
    expect(find.text('1 app with strong access'), findsOneWidget);
    await reach(tester, 'App access');
    expect(find.text('Messages (your SMS app)'), findsOneWidget);
    expect(find.text('Eagles AV (this app)'), findsOneWidget);
    await tester.tap(find.text('Gift Card'));
    expect(phone.opened, ['sms dev.sample.gift']);
  });

  testWidgets('the checkup names what to fix', (tester) async {
    final phone = FakePhoneGuard(
      phone: PhoneStatus(
        hasScreenLock: false,
        usbDebugging: true,
        developerOptions: true,
        isRooted: false,
        android: '14',
        patch: DateTime.now().subtract(const Duration(days: 20)),
      ),
    );
    await startApp(tester, phone: phone);
    expect(find.text('2 things to fix'), findsOneWidget);
    await reach(tester, 'Phone checkup');
    expect(find.text('No screen lock'), findsOneWidget);
    expect(find.text('Security updates are recent'), findsOneWidget);
    await tester.tap(find.text('Open settings').first);
    expect(phone.opened, ['lock']);
  });

  testWidgets('fits a small screen with large text', (tester) async {
    await startApp(
      tester,
      size: const Size(320, 568),
      textScale: 1.6,
      catalog: FakeCatalog([spy]),
      inspector: FakeInspector(apps: {'dev.sample.gift': spyDetails}),
      reports: [report(verdict: Verdict.danger, threat: 90)],
    );
    // An overflow fails the test by itself.
    for (final label in [
      'Settings',
      'One app',
      'Links and messages',
      'App access',
      'Phone checkup',
      'Scan this phone',
    ]) {
      final target = label == 'Settings'
          ? find.byTooltip(label)
          : find.text(label);
      await tester.scrollUntilVisible(
        target,
        60,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(target);
      await settle(tester);
      await tester.tap(target);
      await settle(tester);
      Get.back<void>();
      await settle(tester);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await settle(tester);
    }
    Get.to<void>(() => ResultPage(report: report(verdict: Verdict.danger)));
    await settle(tester);
    expect(find.text('This app is risky'), findsOneWidget);
  });
}
