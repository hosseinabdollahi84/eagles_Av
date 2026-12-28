import '../models/apk_details.dart';
import '../models/finding.dart';
import 'permission_rules.dart';

/// Checks how the app is built, signed and delivered.
class PackageRules {
  const PackageRules._();

  /// Normal compiled code stays near 6. Encrypted code approaches 8.
  static const _packedEntropy = 7.2;

  /// Advertising SDKs that ship an extra code file in the open.
  static const _harmlessPayloads = ['audience_network.dex'];

  /// Names that apps posing as Iranian courts, benefits and banks go by.
  static final _officialName = RegExp(
    r'(?<!\p{L})ثنا(?!\p{L})|ابلاغ|عدالت|قضایی|یارانه|دولت همراه|شاپرک|همراه ?بانک|'
    r'adliran|eblagh|yaraneh|shaparak|hamrah ?bank',
    caseSensitive: false,
    unicode: true,
  );

  static Origin originOf(ApkDetails app, {required bool isInstalled}) {
    if (!isInstalled) return Origin.file;
    if (app.isSystem) return Origin.preinstalled;
    return knownStores.containsKey(app.installer)
        ? Origin.store
        : Origin.sideloaded;
  }

  static List<Finding> checkOrigin(ApkDetails app, Origin origin) => [
    switch (origin) {
      Origin.store => Finding(
        group: FindingGroup.origin,
        severity: Severity.good,
        title: 'Installed from ${knownStores[app.installer]}',
        detail: 'The store reviews what it publishes.',
      ),
      Origin.preinstalled => const Finding(
        group: FindingGroup.origin,
        severity: Severity.good,
        title: 'Came with the phone',
        detail: 'Part of the system image.',
      ),
      Origin.sideloaded => const Finding(
        group: FindingGroup.origin,
        severity: Severity.low,
        title: 'Installed from outside a known store',
        detail: 'Nobody reviewed this app before it reached you.',
        points: 4,
      ),
      Origin.file => const Finding(
        group: FindingGroup.origin,
        severity: Severity.info,
        title: 'Not installed yet',
        detail: 'You are checking an APK file.',
        points: 4,
      ),
    },
    if ((origin == Origin.sideloaded || origin == Origin.file) &&
        _officialName.hasMatch(app.appName))
      const Finding(
        group: FindingGroup.origin,
        severity: Severity.medium,
        title: 'Uses an official name',
        detail:
            'Fake court, benefit and bank apps steal bank codes. Get this one '
            'only from a store or from the official .ir site.',
        points: 12,
      ),
    if (app.isLaunchable == false && !app.isSystem)
      const Finding(
        group: FindingGroup.origin,
        severity: Severity.medium,
        title: 'Has no app icon',
        detail: 'Keyboards and plugins do this too, but so does spyware.',
        points: 8,
      ),
    if (app.hasDebugCertificate)
      const Finding(
        group: FindingGroup.origin,
        severity: Severity.medium,
        title: 'Signed with a test key',
        detail: 'Anyone can make this signature, so it proves nothing.',
        points: 8,
      ),
    if (app.isDebuggable)
      const Finding(
        group: FindingGroup.origin,
        severity: Severity.low,
        title: 'Built for debugging',
        detail: 'A finished app should not be.',
        points: 6,
      ),
    if (app.targetSdk > 0 && app.targetSdk < 23 && !app.isSystem)
      const Finding(
        group: FindingGroup.origin,
        severity: Severity.medium,
        title: 'Skips permission prompts',
        detail:
            'It targets Android 5 or older, which grants every permission at '
            'install.',
        points: 12,
      ),
  ];

  static List<Finding> checkCode(CodeDetails code) {
    final embedded = [
      for (final path in code.embedded)
        if (!_harmlessPayloads.contains(path.split('/').last)) path,
    ];
    bool ends(String path, List<String> endings) =>
        endings.any(path.toLowerCase().endsWith);
    final apps = embedded.where((p) => ends(p, ['.apk']));
    final extra = embedded.where((p) => ends(p, ['.dex', '.jar']));
    final disguised = embedded.where((p) => !ends(p, ['.apk', '.dex', '.jar']));
    final isPacked =
        code.packers.isNotEmpty || code.dexEntropy > _packedEntropy;

    return [
      if (code.packers.isNotEmpty)
        Finding(
          group: FindingGroup.code,
          severity: Severity.medium,
          title: 'Code is packed',
          detail: '${code.packers.join(', ')} hides what the app really does.',
          points: 14,
        )
      else if (isPacked)
        Finding(
          group: FindingGroup.code,
          severity: Severity.medium,
          title: 'Code looks encrypted',
          detail:
              'Entropy is ${code.dexEntropy.toStringAsFixed(1)} of 8. Normal '
              'code stays near 6.',
          points: 14,
        ),
      if (apps.isNotEmpty)
        Finding(
          group: FindingGroup.code,
          severity: Severity.medium,
          title: 'Carries another app inside',
          detail: 'It can bring in hidden code after you install it.',
          evidence: apps.take(3).toList(),
          points: 12,
        ),
      if (disguised.isNotEmpty)
        Finding(
          group: FindingGroup.code,
          severity: Severity.high,
          title: 'Disguises code as another file',
          detail: 'The name says one thing, the content is app code.',
          evidence: disguised.take(3).toList(),
          points: 16,
        ),
      if (extra.isNotEmpty)
        Finding(
          group: FindingGroup.code,
          severity: Severity.low,
          title: 'Keeps some code in a separate file',
          detail: 'Plugins and root tools do this, and so do droppers.',
          evidence: extra.take(3).toList(),
          points: 6,
        ),
      if (!isPacked && embedded.isEmpty)
        Finding(
          group: FindingGroup.code,
          severity: Severity.good,
          title: 'Code is not hidden',
          detail: code.dexCount == 0
              ? 'The package has no app code of its own.'
              : 'Entropy is ${code.dexEntropy.toStringAsFixed(1)} of 8 across '
                    '${code.dexCount} code '
                    '${code.dexCount == 1 ? 'file' : 'files'}.',
        ),
    ];
  }
}
