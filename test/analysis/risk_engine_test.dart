import 'package:eagles/analysis/combined_rules.dart';
import 'package:eagles/analysis/link_rules.dart';
import 'package:eagles/analysis/package_rules.dart';
import 'package:eagles/analysis/permission_rules.dart';
import 'package:eagles/analysis/risk_engine.dart';
import 'package:eagles/models/apk_details.dart';
import 'package:eagles/models/finding.dart';
import 'package:eagles/models/scan_report.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

void main() {
  int score(
    ApkDetails details, {
    bool isInstalled = true,
    List<String> links = const [],
    CodeDetails code = const CodeDetails(dexCount: 1, dexEntropy: 6),
    CloudResult? cloud,
    AssistantResult? assistant,
  }) {
    final origin = PackageRules.originOf(details, isInstalled: isInstalled);
    return RiskEngine.score(
      findings: [
        ...CombinedRules.check(details, links, code),
        ...PermissionRules.check(details),
        ...LinkRules.check(links),
        ...PackageRules.checkCode(code),
        ...PackageRules.checkOrigin(details, origin),
      ],
      origin: origin,
      cloud: cloud,
      assistant: assistant,
    );
  }

  Verdict verdict(int score) => RiskEngine.verdictFor(score);

  const chatPermissions = [
    'READ_CONTACTS',
    'RECORD_AUDIO',
    'CAMERA',
    'ACCESS_FINE_LOCATION',
    'RECEIVE_BOOT_COMPLETED',
    'SYSTEM_ALERT_WINDOW',
    'REQUEST_INSTALL_PACKAGES',
    'RECEIVE_SMS',
    'READ_CALL_LOG',
  ];

  test('a simple app is safe', () {
    expect(score(app(installer: 'com.android.vending')), 0);
  });

  test('a chat app from a store is safe, the same app sideloaded is not', () {
    final fromStore = app(
      permissions: chatPermissions,
      installer: 'com.farsitel.bazaar',
    );
    expect(verdict(score(fromStore)), Verdict.safe);
    expect(
      verdict(score(app(permissions: chatPermissions))),
      isNot(Verdict.safe),
    );
  });

  test('starting with the phone is not a danger on its own', () {
    final findings = PermissionRules.check(
      app(permissions: ['RECEIVE_BOOT_COMPLETED']),
    );
    expect(findings.first.severity, Severity.good);
  });

  test('the banking trojan pattern is dangerous', () {
    final trojan = app(
      permissions: ['SYSTEM_ALERT_WINDOW', 'RECEIVE_SMS', 'READ_SMS'],
      bindings: ['BIND_ACCESSIBILITY_SERVICE'],
    );
    expect(verdict(score(trojan)), Verdict.danger);
    expect(PermissionRules.check(trojan).first.severity, Severity.critical);
  });

  test('a hidden app that reads SMS is dangerous', () {
    final spy = app(
      permissions: ['RECEIVE_SMS', 'READ_SMS'],
      isLaunchable: false,
    );
    expect(verdict(score(spy)), Verdict.danger);
  });

  test('an SMS reader that reports to a Telegram bot is dangerous', () {
    final stealer = app(
      permissions: ['RECEIVE_SMS', 'READ_SMS'],
      isLaunchable: null,
    );
    expect(
      verdict(
        score(
          stealer,
          isInstalled: false,
          links: ['https://api.telegram.org/bot1:x/sendMessage'],
        ),
      ),
      Verdict.danger,
    );
  });

  group('SMS apps', () {
    ApkDetails messenger({bool isSmsApp = false}) => app(
      permissions: ['READ_SMS', 'RECEIVE_SMS', 'SEND_SMS', 'READ_CONTACTS'],
      bindings: ['BROADCAST_SMS', 'SEND_RESPOND_VIA_MESSAGE'],
      isSmsApp: isSmsApp,
    );

    test('are fine when picked, and need a look when not', () {
      expect(verdict(score(messenger(isSmsApp: true))), Verdict.safe);
      expect(verdict(score(messenger())), Verdict.caution);
    });

    test('are dangerous when they can forward messages', () {
      const bot = ['https://api.telegram.org/bot1:x/sendMessage'];
      for (final picked in [true, false]) {
        expect(
          verdict(score(messenger(isSmsApp: picked), links: bot)),
          Verdict.danger,
        );
      }
    });
  });

  test('an app that can install the app it carries deserves a look', () {
    const code = CodeDetails(
      dexCount: 1,
      dexEntropy: 6,
      embedded: ['assets/update.apk'],
    );
    expect(
      verdict(
        score(app(permissions: ['REQUEST_INSTALL_PACKAGES']), code: code),
      ),
      Verdict.caution,
    );
    expect(verdict(score(app(), code: code)), Verdict.safe);
  });

  test('an official name from outside a store deserves a look', () {
    List<String> titles(String name, {String? installer}) {
      final details = app(name: name, installer: installer);
      final origin = PackageRules.originOf(details, isInstalled: true);
      return [
        for (final finding in PackageRules.checkOrigin(details, origin))
          finding.title,
      ];
    }

    for (final name in ['سامانه ثنا', 'یارانه من', 'Hamrah Bank', 'Shaparak']) {
      expect(titles(name), contains('Uses an official name'), reason: name);
    }
    expect(
      titles('سامانه ثنا', installer: 'com.farsitel.bazaar'),
      isNot(contains('Uses an official name')),
    );
    expect(titles('ثناگو'), isNot(contains('Uses an official name')));
  });

  test('preinstalled apps are not flagged for system access', () {
    final system = app(
      permissions: [...chatPermissions, 'INSTALL_PACKAGES', 'READ_SMS'],
      bindings: ['BIND_ACCESSIBILITY_SERVICE', 'BIND_DEVICE_ADMIN'],
      isSystem: true,
      isLaunchable: false,
    );
    expect(verdict(score(system)), Verdict.safe);
  });

  group('VirusTotal', () {
    CloudResult cloud(int malicious) =>
        CloudResult(malicious: malicious, total: 70);

    test('a clean result calms local suspicion', () {
      final suspicious = app(permissions: chatPermissions);
      expect(score(suspicious, cloud: cloud(0)), lessThan(score(suspicious)));
    });

    test('a clean result can never clear a fake payment page', () {
      expect(
        verdict(
          score(app(), links: ['https://shaparak.pay-ir.com'], cloud: cloud(0)),
        ),
        Verdict.danger,
      );
    });

    test('more engines mean a worse verdict', () {
      final plain = app(installer: 'com.android.vending');
      expect(verdict(score(plain, cloud: cloud(1))), Verdict.caution);
      expect(verdict(score(plain, cloud: cloud(4))), Verdict.danger);
      expect(score(plain, cloud: cloud(40)), 100);
    });

    test('few answers prove nothing', () {
      final suspicious = app(permissions: chatPermissions);
      expect(
        score(suspicious, cloud: const CloudResult(malicious: 0, total: 3)),
        score(suspicious),
      );
    });
  });

  group('Gemini', () {
    AssistantResult says(int threat) =>
        AssistantResult(summary: '', threat: threat);

    test('moves the score a little, in both directions', () {
      final suspicious = app(permissions: chatPermissions);
      final base = score(suspicious);
      expect(
        score(suspicious, assistant: says(0)),
        inInclusiveRange(base - 12, base - 1),
      );
      expect(
        score(suspicious, assistant: says(100)),
        inInclusiveRange(base + 1, base + 12),
      );
    });

    test("can't make a clean app risky or known malware safe", () {
      final plain = app(installer: 'com.android.vending');
      expect(verdict(score(plain, assistant: says(100))), Verdict.safe);
      expect(
        verdict(
          score(
            plain,
            cloud: const CloudResult(malicious: 30, total: 70),
            assistant: says(0),
          ),
        ),
        Verdict.danger,
      );
    });
  });

  group('code and signature', () {
    List<String> titles(List<Finding> findings) => [
      for (final finding in findings) finding.title,
    ];

    test('names the packer', () {
      final findings = PackageRules.checkCode(
        const CodeDetails(dexCount: 1, dexEntropy: 5, packers: ['360 Jiagu']),
      );
      expect(findings.first.detail, contains('360 Jiagu'));
    });

    test('notices encrypted code and embedded apps', () {
      expect(
        titles(
          PackageRules.checkCode(
            const CodeDetails(
              dexCount: 1,
              dexEntropy: 7.8,
              embedded: ['assets/update.apk'],
            ),
          ),
        ),
        ['Code looks encrypted', 'Carries another app inside'],
      );
      expect(
        titles(
          PackageRules.checkCode(
            const CodeDetails(
              dexCount: 1,
              dexEntropy: 6,
              embedded: ['assets/main.jar', 'assets/font.bin'],
            ),
          ),
        ),
        [
          'Disguises code as another file',
          'Keeps some code in a separate file',
        ],
      );
    });

    test('ignores the code file of a known ad SDK', () {
      expect(
        titles(
          PackageRules.checkCode(
            const CodeDetails(
              dexCount: 2,
              dexEntropy: 6,
              embedded: ['assets/audience_network.dex'],
            ),
          ),
        ),
        ['Code is not hidden'],
      );
    });

    test('notices test keys and old permission rules', () {
      expect(
        titles(
          PackageRules.checkOrigin(
            app(
              signer: 'C=US,O=Android,CN=Android Debug',
              targetSdk: 22,
              isDebuggable: true,
            ),
            Origin.sideloaded,
          ),
        ),
        containsAll([
          'Signed with a test key',
          'Built for debugging',
          'Skips permission prompts',
        ]),
      );
    });
  });
}
