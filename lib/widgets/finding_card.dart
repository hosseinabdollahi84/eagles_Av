import 'package:flutter/material.dart';

import '../app/palette.dart';
import '../app/verdict_text.dart';
import '../models/finding.dart';
import 'controls.dart';

/// One problem. The worst ones are solid rose, so they can't be scrolled past.
class ProblemCard extends StatelessWidget {
  const ProblemCard(this.finding, {super.key});

  final Finding finding;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final text = Theme.of(context).textTheme;
    final tone = palette.forSeverity(finding.severity);
    final isCritical = finding.severity == Severity.critical;
    final ink = isCritical ? tone.ink : palette.ink;
    final quiet = isCritical ? tone.ink : palette.inkSoft;

    return Panel(
      color: isCritical ? tone.fill : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isCritical)
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: tone.ink,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(finding.group.icon, size: 23, color: tone.fill),
            )
          else
            SoftIcon(finding.group.icon, tone: tone),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  finding.severity.label,
                  style: text.labelMedium!.copyWith(
                    color: isCritical ? tone.ink : tone.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  finding.title,
                  style: text.titleLarge!.copyWith(color: ink),
                ),
                const SizedBox(height: 5),
                Text(
                  finding.detail,
                  style: text.bodyMedium!.copyWith(color: quiet),
                ),
                if (finding.evidence.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _Evidence(
                    finding.evidence,
                    color: isCritical ? tone.mid : palette.raised,
                    ink: ink,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Evidence extends StatelessWidget {
  const _Evidence(this.lines, {required this.color, required this.ink});

  final List<String> lines;
  final Color color;
  final Color ink;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(16),
    ),
    child: SelectableText(
      lines.join('\n'),
      style: Theme.of(
        context,
      ).textTheme.labelMedium!.copyWith(color: ink, height: 1.5),
    ),
  );
}

/// Findings that need no action, folded away until someone is curious.
class QuietFindings extends StatefulWidget {
  const QuietFindings({
    super.key,
    required this.title,
    required this.findings,
    this.startsOpen = false,
  });

  final String title;
  final List<Finding> findings;
  final bool startsOpen;

  @override
  State<QuietFindings> createState() => _QuietFindingsState();
}

class _QuietFindingsState extends State<QuietFindings> {
  late bool _isOpen = widget.startsOpen;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final text = Theme.of(context).textTheme;
    final still = MediaQuery.disableAnimationsOf(context);
    final duration = still ? Duration.zero : const Duration(milliseconds: 220);
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _isOpen,
            child: InkWell(
              onTap: () => setState(() => _isOpen = !_isOpen),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 14, 18),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(widget.title, style: text.titleMedium),
                    ),
                    AnimatedRotation(
                      turns: _isOpen ? .5 : 0,
                      duration: duration,
                      child: Icon(
                        Icons.expand_more_rounded,
                        color: palette.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: duration,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _isOpen
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 14,
                      children: [
                        for (final finding in widget.findings)
                          _QuietRow(finding),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _QuietRow extends StatelessWidget {
  const _QuietRow(this.finding);

  final Finding finding;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final text = Theme.of(context).textTheme;
    final tone = palette.forSeverity(finding.severity);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          finding.severity == Severity.good
              ? Icons.check_circle_rounded
              : Icons.info_rounded,
          size: 22,
          color: tone.text,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                finding.title,
                style: text.bodyLarge!.copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
              Text(finding.detail, style: text.bodySmall),
              if (finding.evidence.isNotEmpty)
                Text(
                  finding.evidence.join(', '),
                  style: text.bodySmall!.copyWith(color: palette.ink),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
