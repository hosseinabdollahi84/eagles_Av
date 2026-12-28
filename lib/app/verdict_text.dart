import 'package:flutter/material.dart';

import '../models/finding.dart';
import '../models/scan_report.dart';

extension VerdictText on Verdict {
  String get label => switch (this) {
    Verdict.safe => 'Looks OK',
    Verdict.caution => 'To review',
    Verdict.danger => 'Risky',
  };
}

extension SeverityText on Severity {
  String get label => switch (this) {
    Severity.critical => 'Critical',
    Severity.high => 'Serious',
    Severity.medium => 'Worth a look',
    Severity.low || Severity.info => 'Good to know',
    Severity.good => 'Fine',
  };
}

extension ReportText on ScanReport {
  /// Never says "safe" for more than was actually checked.
  String get headline => switch (verdict) {
    Verdict.safe when passed(Check.virusTotal) => 'This app looks safe',
    Verdict.safe => 'No red flags found',
    Verdict.caution => 'Worth a closer look',
    Verdict.danger => 'This app is risky',
  };

  /// Findings that lowered the score noticeably, the worst first.
  List<Finding> get problems => [
    for (final finding in findings)
      if (finding.severity.index >= Severity.medium.index) finding,
  ];

  /// The one reason to name when there is room for only one.
  Finding? get mainProblem =>
      verdict == Verdict.safe ? null : problems.firstOrNull;

  String get advice => switch (verdict) {
    Verdict.safe when passed(Check.virusTotal) =>
      'Neither this phone nor VirusTotal found a problem.',
    Verdict.safe =>
      'The checks on this phone found nothing. VirusTotal was not asked.',
    Verdict.caution =>
      'It can do things that could hurt you. Keep it only if you trust who '
          'made it.',
    Verdict.danger when isInstalledApp =>
      'Uninstall it, then change any password or card PIN you used in it.',
    Verdict.danger => "Don't install this file. Delete it.",
  };

  /// Plain text for sharing.
  String get asText => [
    '$appName $version'.trim(),
    '$headline. Safety score $safety of 100.',
    '',
    for (final finding in findings)
      if (finding.severity.index > Severity.info.index)
        '- ${finding.title}: ${finding.detail}',
    if (assistant != null) ...['', assistant!.summary],
    '',
    'Package: $packageName',
    'SHA-256: $sha256',
    if (passed(Check.virusTotal)) 'https://www.virustotal.com/gui/file/$sha256',
    'Checked with Eagles AV',
  ].join('\n');
}

extension GroupText on FindingGroup {
  String get label => switch (this) {
    FindingGroup.permissions => 'Permissions',
    FindingGroup.links => 'Links and payments',
    FindingGroup.code => 'Code',
    FindingGroup.origin => 'Source and signature',
    FindingGroup.cloud => 'VirusTotal',
  };

  IconData get icon => switch (this) {
    FindingGroup.permissions => Icons.key_rounded,
    FindingGroup.links => Icons.link_rounded,
    FindingGroup.code => Icons.data_object_rounded,
    FindingGroup.origin => Icons.local_shipping_rounded,
    FindingGroup.cloud => Icons.travel_explore_rounded,
  };
}
