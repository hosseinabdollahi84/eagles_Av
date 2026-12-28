import 'apk_details.dart';
import 'finding.dart';

enum Verdict { safe, caution, danger }

/// The three sources a report can draw on.
enum Check { device, virusTotal, assistant }

enum CheckStatus { done, skipped, failed }

class CheckResult {
  const CheckResult(this.status, [this.note = '']);

  final CheckStatus status;
  final String note;

  Map<String, dynamic> toJson() => {'status': status.name, 'note': note};

  factory CheckResult.fromJson(Map<String, dynamic> json) => CheckResult(
    CheckStatus.values.byName(json['status'] as String),
    json['note'] as String? ?? '',
  );
}

/// What VirusTotal's antivirus engines and sandboxes said.
class CloudResult {
  const CloudResult({
    required this.malicious,
    required this.total,
    this.suspicious = 0,
    this.label,
    this.engines = const {},
    this.hosts = const [],
    this.behaviours = const [],
  });

  final int malicious;
  final int suspicious;

  /// Engines that gave an answer. Timeouts and unsupported files don't count.
  final int total;

  /// The family name most engines agree on, such as "trojan.smsspy".
  final String? label;

  /// Engine name to the threat name it reported.
  final Map<String, String> engines;

  /// Hosts the app contacted in a sandbox.
  final List<String> hosts;

  /// Notable things the app did in a sandbox.
  final List<String> behaviours;

  CloudResult withActivity({
    required List<String> hosts,
    required List<String> behaviours,
  }) => CloudResult(
    malicious: malicious,
    suspicious: suspicious,
    total: total,
    label: label,
    engines: engines,
    hosts: hosts,
    behaviours: behaviours,
  );

  Map<String, dynamic> toJson() => {
    'malicious': malicious,
    'suspicious': suspicious,
    'total': total,
    'label': label,
    'engines': engines,
    'hosts': hosts,
    'behaviours': behaviours,
  };

  factory CloudResult.fromJson(Map<String, dynamic> json) => CloudResult(
    malicious: json['malicious'] as int,
    suspicious: json['suspicious'] as int? ?? 0,
    total: json['total'] as int,
    label: json['label'] as String?,
    engines: Map<String, String>.from(json['engines'] as Map? ?? {}),
    hosts: List<String>.from(json['hosts'] as List? ?? []),
    behaviours: List<String>.from(json['behaviours'] as List? ?? []),
  );
}

/// Gemini's reading of the evidence.
class AssistantResult {
  const AssistantResult({required this.summary, required this.threat});

  final String summary;

  /// From 0 (harmless) to 100 (malware).
  final int threat;

  Map<String, dynamic> toJson() => {'summary': summary, 'threat': threat};

  factory AssistantResult.fromJson(Map<String, dynamic> json) =>
      AssistantResult(
        summary: json['summary'] as String,
        threat: json['threat'] as int,
      );
}

class ScanReport {
  const ScanReport({
    required this.appName,
    required this.packageName,
    required this.version,
    required this.sha256,
    required this.size,
    required this.scannedAt,
    required this.origin,
    required this.threat,
    required this.verdict,
    required this.findings,
    required this.checks,
    this.installer,
    this.signer,
    this.cloud,
    this.assistant,
    this.isRemoved = false,
  });

  final String appName;
  final String packageName;
  final String version;
  final String sha256;
  final int size;
  final DateTime scannedAt;
  final Origin origin;

  /// From 0 (nothing found) to 100 (certain malware).
  final int threat;
  final Verdict verdict;
  final List<Finding> findings;
  final Map<Check, CheckResult> checks;
  final String? installer;
  final String? signer;
  final CloudResult? cloud;
  final AssistantResult? assistant;

  /// The app has been uninstalled since this scan.
  final bool isRemoved;

  int get safety => 100 - threat;
  bool get isInstalledApp => origin != Origin.file;

  /// Two scans with the same subject are about the same app or file.
  String get subject => isInstalledApp ? packageName : sha256;

  bool passed(Check check) => checks[check]?.status == CheckStatus.done;

  ScanReport copyWith({bool? isRemoved}) => ScanReport(
    appName: appName,
    packageName: packageName,
    version: version,
    sha256: sha256,
    size: size,
    scannedAt: scannedAt,
    origin: origin,
    threat: threat,
    verdict: verdict,
    findings: findings,
    checks: checks,
    installer: installer,
    signer: signer,
    cloud: cloud,
    assistant: assistant,
    isRemoved: isRemoved ?? this.isRemoved,
  );

  Map<String, dynamic> toJson() => {
    'appName': appName,
    'packageName': packageName,
    'version': version,
    'sha256': sha256,
    'size': size,
    'scannedAt': scannedAt.millisecondsSinceEpoch,
    'origin': origin.name,
    'threat': threat,
    'verdict': verdict.name,
    'findings': [for (final finding in findings) finding.toJson()],
    'checks': {
      for (final entry in checks.entries) entry.key.name: entry.value.toJson(),
    },
    'installer': installer,
    'signer': signer,
    'cloud': cloud?.toJson(),
    'assistant': assistant?.toJson(),
    'removed': isRemoved,
  };

  factory ScanReport.fromJson(Map<String, dynamic> json) => ScanReport(
    appName: json['appName'] as String,
    packageName: json['packageName'] as String,
    version: json['version'] as String,
    sha256: json['sha256'] as String,
    size: json['size'] as int,
    scannedAt: DateTime.fromMillisecondsSinceEpoch(json['scannedAt'] as int),
    origin: Origin.values.byName(json['origin'] as String),
    threat: json['threat'] as int,
    verdict: Verdict.values.byName(json['verdict'] as String),
    findings: [
      for (final item in json['findings'] as List)
        Finding.fromJson(item as Map<String, dynamic>),
    ],
    checks: {
      for (final entry in (json['checks'] as Map<String, dynamic>).entries)
        Check.values.byName(entry.key): CheckResult.fromJson(
          entry.value as Map<String, dynamic>,
        ),
    },
    installer: json['installer'] as String?,
    signer: json['signer'] as String?,
    cloud: json['cloud'] == null
        ? null
        : CloudResult.fromJson(json['cloud'] as Map<String, dynamic>),
    assistant: json['assistant'] == null
        ? null
        : AssistantResult.fromJson(json['assistant'] as Map<String, dynamic>),
    isRemoved: json['removed'] as bool? ?? false,
  );
}
