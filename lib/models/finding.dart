/// How much a finding matters, from reassuring to alarming.
enum Severity { good, info, low, medium, high, critical }

enum FindingGroup { permissions, links, code, origin, cloud }

/// One thing the scan noticed, in words a phone owner can act on.
class Finding {
  const Finding({
    required this.group,
    required this.severity,
    required this.title,
    required this.detail,
    this.evidence = const [],
    this.points = 0,
    this.isPattern = false,
    this.floor = 0,
  });

  final FindingGroup group;
  final Severity severity;
  final String title;
  final String detail;

  /// The exact addresses or files behind this, for people who want to verify it.
  final List<String> evidence;

  /// Threat points this adds to the score.
  final int points;

  /// A combination of signals, which weighs more than its parts.
  final bool isPattern;

  /// The threat score can't drop below this, whatever other checks say.
  final int floor;

  Map<String, dynamic> toJson() => {
    'group': group.name,
    'severity': severity.name,
    'title': title,
    'detail': detail,
    if (evidence.isNotEmpty) 'evidence': evidence,
    if (points != 0) 'points': points,
    if (isPattern) 'pattern': true,
    if (floor != 0) 'floor': floor,
  };

  factory Finding.fromJson(Map<String, dynamic> json) => Finding(
    group: FindingGroup.values.byName(json['group'] as String),
    severity: Severity.values.byName(json['severity'] as String),
    title: json['title'] as String,
    detail: json['detail'] as String,
    evidence: List<String>.from(json['evidence'] as List? ?? const []),
    points: json['points'] as int? ?? 0,
    isPattern: json['pattern'] as bool? ?? false,
    floor: json['floor'] as int? ?? 0,
  );
}
