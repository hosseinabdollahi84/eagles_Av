import 'package:dio/dio.dart';

import '../analysis/combined_rules.dart';
import '../analysis/link_rules.dart';
import '../analysis/package_rules.dart';
import '../analysis/permission_rules.dart';
import '../analysis/risk_engine.dart';
import '../models/apk_details.dart';
import '../models/finding.dart';
import '../models/scan_report.dart';
import 'apk_inspector.dart';
import 'gemini_client.dart';
import 'online_exception.dart';
import 'virus_total_client.dart';

enum ScanStep {
  package('Read the package'),
  permissions('Check permissions'),
  links('Look for dangerous links'),
  code('Look for hidden code'),
  virusTotal('Ask VirusTotal'),
  assistant('Ask Gemini');

  const ScanStep(this.label);

  final String label;
}

enum StepStatus { waiting, running, done, skipped, failed }

class StepUpdate {
  const StepUpdate(
    this.step,
    this.status, {
    this.note = '',
    this.severity = Severity.good,
    this.progress = 0,
  });

  final ScanStep step;
  final StepStatus status;
  final String note;

  /// The worst thing this step found.
  final Severity severity;

  /// How far a running step is, from 0 to 1.
  final double progress;
}

typedef OnStep = void Function(StepUpdate update);

/// Runs every check on one app. The on-device checks always run. The online ones run
/// when a key is set, and their failure never costs the report.
class ScanEngine {
  const ScanEngine({
    required this.inspector,
    this.virusTotal,
    this.gemini,
    this.allowUploads = false,
  });

  final ApkInspector inspector;
  final VirusTotalClient? virusTotal;
  final GeminiClient? gemini;
  final bool allowUploads;

  Future<ScanReport> run(
    ScanTarget target, {
    OnStep? onStep,
    void Function(ApkDetails details)? onDetails,
    CancelToken? cancel,
  }) async {
    void report(
      ScanStep step,
      StepStatus status, {
      String note = '',
      Severity severity = Severity.good,
      double progress = 0,
    }) {
      if (cancel?.isCancelled ?? false) throw cancel!.cancelError!;
      onStep?.call(
        StepUpdate(
          step,
          status,
          note: note,
          severity: severity,
          progress: progress,
        ),
      );
    }

    void reportFindings(ScanStep step, List<Finding> findings) {
      final worst = findings.reduce(
        (a, b) => b.severity.index > a.severity.index ? b : a,
      );
      report(
        step,
        StepStatus.done,
        note: worst.title,
        severity: worst.severity,
      );
    }

    // The package.
    report(ScanStep.package, StepStatus.running);
    final paths = target.isInstalled
        ? await inspector.locate(target.packageName!)
        : [target.path!];
    final details = await inspector.details(
      paths.first,
      packageName: target.packageName,
    );
    onDetails?.call(details);
    final fingerprint = await inspector.fingerprint(paths.first);
    report(
      ScanStep.package,
      StepStatus.done,
      note: details.version.isEmpty
          ? details.packageName
          : 'Version ${details.version}',
    );

    // The manifest.
    report(ScanStep.permissions, StepStatus.running);
    final origin = PackageRules.originOf(
      details,
      isInstalled: target.isInstalled,
    );
    final permissions = PermissionRules.check(details);
    reportFindings(ScanStep.permissions, permissions);

    // The contents. A package Android can install but we can't unpack is suspicious.
    var links = const <String>[];
    report(ScanStep.links, StepStatus.running);
    var linkFindings = const <Finding>[];
    try {
      links = await inspector.links(paths);
      linkFindings = LinkRules.check(links);
      reportFindings(ScanStep.links, linkFindings);
    } on ApkException {
      report(ScanStep.links, StepStatus.failed, note: "Couldn't unpack it");
    }

    report(ScanStep.code, StepStatus.running);
    var code = const CodeDetails(dexCount: 0, dexEntropy: 0);
    List<Finding> codeFindings;
    try {
      code = await inspector.code(paths);
      codeFindings = PackageRules.checkCode(code);
    } on ApkException {
      codeFindings = const [
        Finding(
          group: FindingGroup.code,
          severity: Severity.medium,
          title: "The package can't be unpacked",
          detail: 'Some malware damages its own file to block scanners.',
          points: 16,
        ),
      ];
    }
    reportFindings(ScanStep.code, codeFindings);

    // The online checks.
    final (cloud, cloudCheck) = await _askVirusTotal(
      paths.first,
      fingerprint,
      report,
      cancel,
    );
    final findings = [
      ...CombinedRules.check(details, links, code),
      ...permissions,
      ...linkFindings,
      ...codeFindings,
      ...PackageRules.checkOrigin(details, origin),
      if (cloud != null) _cloudFinding(cloud),
    ];
    final (assistant, assistantCheck) = await _askGemini(
      details,
      origin,
      links,
      findings,
      cloud,
      report,
      cancel,
    );

    final threat = RiskEngine.score(
      findings: findings,
      origin: origin,
      cloud: cloud,
      assistant: assistant,
    );
    return ScanReport(
      appName: details.appName.isEmpty ? target.name : details.appName,
      packageName: details.packageName,
      version: details.version,
      sha256: fingerprint.sha256,
      size: fingerprint.size,
      scannedAt: DateTime.now(),
      origin: origin,
      threat: threat,
      verdict: RiskEngine.verdictFor(threat),
      findings: findings
        ..sort((a, b) => b.severity.index.compareTo(a.severity.index)),
      checks: {
        Check.device: const CheckResult(CheckStatus.done),
        Check.virusTotal: cloudCheck,
        Check.assistant: assistantCheck,
      },
      installer: details.installer,
      signer: details.signer,
      cloud: cloud,
      assistant: assistant,
    );
  }

  Future<(CloudResult?, CheckResult)> _askVirusTotal(
    String path,
    Fingerprint fingerprint,
    _Report report,
    CancelToken? cancel,
  ) async {
    const step = ScanStep.virusTotal;
    (CloudResult?, CheckResult) stop(StepStatus status, String note) {
      report(step, status, note: note, severity: Severity.info);
      return (
        null,
        CheckResult(
          status == StepStatus.failed
              ? CheckStatus.failed
              : CheckStatus.skipped,
          note,
        ),
      );
    }

    final client = virusTotal;
    if (client == null) return stop(StepStatus.skipped, 'No API key set');

    try {
      report(step, StepStatus.running, note: 'Looking up the file');
      var result = await client.lookup(fingerprint.sha256, cancel: cancel);
      if (result == null) {
        if (!allowUploads) {
          return stop(
            StepStatus.skipped,
            'Never seen this file. Uploads are off.',
          );
        }
        report(step, StepStatus.running, note: 'Uploading');
        result = await client.submit(
          path,
          sha256: fingerprint.sha256,
          size: fingerprint.size,
          cancel: cancel,
          onUpload: (progress) {
            if (cancel?.isCancelled ?? false) return;
            report(
              step,
              StepStatus.running,
              note: progress < 1
                  ? 'Uploading ${(progress * 100).floor()}%'
                  : 'Engines are scanning. This takes a few minutes.',
              progress: progress * 0.4,
            );
          },
        );
        if (result == null) {
          return stop(
            StepStatus.skipped,
            'Still scanning. Check this app again later.',
          );
        }
      }
      result = await client.addActivity(
        result,
        fingerprint.sha256,
        cancel: cancel,
      );
      final finding = _cloudFinding(result);
      report(
        step,
        StepStatus.done,
        note: finding.title,
        severity: finding.severity,
      );
      return (result, const CheckResult(CheckStatus.done));
    } on DioException {
      rethrow;
    } on OnlineException catch (e) {
      return stop(StepStatus.failed, e.message);
    } catch (_) {
      return stop(StepStatus.failed, 'VirusTotal gave no usable answer.');
    }
  }

  Future<(AssistantResult?, CheckResult)> _askGemini(
    ApkDetails details,
    Origin origin,
    List<String> links,
    List<Finding> findings,
    CloudResult? cloud,
    _Report report,
    CancelToken? cancel,
  ) async {
    const step = ScanStep.assistant;
    final client = gemini;
    if (client == null) {
      report(step, StepStatus.skipped, note: 'No API key set');
      return (null, const CheckResult(CheckStatus.skipped, 'No API key set'));
    }
    report(step, StepStatus.running, note: 'Reading the evidence');
    try {
      final result = await client.assess({
        'app': details.appName,
        'package': details.packageName,
        'installed_from':
            knownStores[details.installer] ?? details.installer ?? origin.name,
        'permissions': details.permissions.take(80).toList(),
        'service_permissions': details.bindings,
        'hosts_in_code': LinkRules.hosts(links).take(80).toList(),
        'local_findings': [
          for (final finding in findings)
            if (finding.severity.index > Severity.info.index)
              '${finding.severity.name}: ${finding.title}',
        ],
        if (cloud != null)
          'virustotal': {
            'engines_flagging': cloud.malicious,
            'engines_total': cloud.total,
            'threat_label': cloud.label,
            'hosts_contacted': cloud.hosts,
            'sandbox_behaviour': cloud.behaviours,
          },
      }, cancel: cancel);
      report(step, StepStatus.done, note: 'Summary ready');
      return (result, const CheckResult(CheckStatus.done));
    } on OnlineException catch (e) {
      report(step, StepStatus.failed, note: e.message, severity: Severity.info);
      return (null, CheckResult(CheckStatus.failed, e.message));
    }
  }

  static Finding _cloudFinding(CloudResult cloud) {
    final count = cloud.malicious;
    final label = cloud.label == null ? '' : ' Most call it ${cloud.label}.';
    return Finding(
      group: FindingGroup.cloud,
      severity: switch (count) {
        0 => Severity.good,
        1 || 2 => Severity.medium,
        _ => Severity.critical,
      },
      title: count == 0
          ? 'No engine flags this file'
          : '$count of ${cloud.total} engines flag it',
      detail: switch (count) {
        0 => '${cloud.total} antivirus engines checked it.',
        1 || 2 => 'So few can be a false alarm.$label',
        _ => 'That many engines rarely agree by mistake.$label',
      },
    );
  }
}

typedef _Report =
    void Function(
      ScanStep step,
      StepStatus status, {
      String note,
      Severity severity,
      double progress,
    });
