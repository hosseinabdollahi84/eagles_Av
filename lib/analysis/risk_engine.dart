import 'dart:math';

import '../models/apk_details.dart';
import '../models/finding.dart';
import '../models/scan_report.dart';

/// Combines every check into one threat score from 0 to 100.
class RiskEngine {
  const RiskEngine._();

  static const cautionFrom = 30;
  static const dangerFrom = 60;

  /// Popular chat apps ask for a lot. Permissions alone never prove malware.
  static const _permissionCap = 45;

  /// The assistant can be wrong or be misled by text inside the app.
  static const _assistantReach = 12;

  static int score({
    required List<Finding> findings,
    required Origin origin,
    CloudResult? cloud,
    AssistantResult? assistant,
  }) {
    final local = _localScore(findings, origin);
    var floor = findings.fold(0, (value, f) => max(value, f.floor));
    var threat = local;

    if (cloud != null) {
      final engines = cloud.malicious;
      if (engines == 0) {
        if (cloud.total >= 30) threat = local * 0.45;
      } else {
        floor = max(floor, switch (engines) {
          1 || 2 => cautionFrom,
          3 || 4 || 5 => dangerFrom,
          _ => min(100, 78 + engines),
        });
      }
    }

    if (assistant != null) {
      final pull = (assistant.threat - threat) * 0.35;
      threat += pull.clamp(-_assistantReach, _assistantReach);
    }

    return max(threat.round(), floor).clamp(0, 100);
  }

  static Verdict verdictFor(int threat) => switch (threat) {
    >= dangerFrom => Verdict.danger,
    >= cautionFrom => Verdict.caution,
    _ => Verdict.safe,
  };

  static double _localScore(List<Finding> findings, Origin origin) {
    var permissions = 0;
    var patterns = 0;
    var rest = 0;
    for (final finding in findings) {
      if (finding.isPattern) {
        patterns += finding.points;
      } else if (finding.group == FindingGroup.permissions) {
        permissions += finding.points;
      } else {
        rest += finding.points;
      }
    }

    final (permissionWeight, patternWeight) = switch (origin) {
      Origin.store => (0.5, 0.6),
      Origin.preinstalled => (0.2, 0.3),
      Origin.sideloaded || Origin.file => (1.0, 1.0),
    };
    return min(permissions, _permissionCap) * permissionWeight +
        patterns * patternWeight +
        rest;
  }
}
