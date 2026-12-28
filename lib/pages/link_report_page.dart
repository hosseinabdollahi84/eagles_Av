import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../analysis/url_check.dart';
import '../app/format.dart';
import '../app/palette.dart';
import '../app/services.dart';
import '../app/theme.dart';
import '../controllers/link_controller.dart';
import '../models/finding.dart';
import '../models/scan_report.dart';
import '../widgets/controller_scope.dart';
import '../widgets/controls.dart';
import '../widgets/finding_card.dart';
import '../widgets/radar_panel.dart';
import '../widgets/score_scale.dart';

/// What the links in one message give away, the worst link first.
class LinkReportPage extends StatelessWidget {
  const LinkReportPage({super.key, required this.reports});

  final List<UrlReport> reports;

  @override
  Widget build(BuildContext context) => ControllerScope(
    create: () => LinkController(
      reports,
      resolver: linkResolver(),
      virusTotal: virusTotalClient(),
    ),
    builder: (context, controller) => Scaffold(
      body: Obx(() {
        final report = controller.report;
        final problems = [
          for (final finding in report.findings)
            if (finding.severity.index >= Severity.medium.index) finding,
        ];
        final rest = [
          for (final finding in report.findings)
            if (finding.severity.index < Severity.medium.index) finding,
        ];
        return ListView(
          padding: EdgeInsets.only(
            bottom: 28 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            _Header(report),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Online(controller),
                  if (problems.isNotEmpty)
                    SectionTitle(countOf(problems.length, 'problem')),
                  for (final finding in problems)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ProblemCard(finding),
                    ),
                  if (rest.isNotEmpty)
                    QuietFindings(
                      title: problems.isEmpty ? 'What was checked' : 'Also',
                      findings: rest,
                      startsOpen: true,
                    ),
                  if (controller.reports.length > 1) ...[
                    const SectionTitle('Links in this message'),
                    for (final (index, other) in controller.reports.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _LinkRow(
                          other,
                          isSelected: index == controller.selected.value,
                          onTap: () => controller.select(index),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        );
      }),
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header(this.report);

  final UrlReport report;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tone = Palette.of(context).forVerdict(report.verdict);
    final onTone = text.bodyMedium!.copyWith(color: tone.ink);
    final (headline, advice) = switch (report.verdict) {
      Verdict.danger => (
        "Don't open this link",
        'Delete the message. If you already entered card details, call your '
            'bank and block the card.',
      ),
      Verdict.caution => (
        'Be careful with this link',
        'Open the site yourself from your browser instead of tapping it.',
      ),
      Verdict.safe => (
        'No tricks in this link',
        'The address looks honest. The page behind it was not opened.',
      ),
    };

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle(
        Brightness.light,
        navigation: Theme.of(context).brightness,
      ),
      child: RadarPanel(
        tone: tone,
        focus: const Offset(70, 210),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BlockIconButton(
                  tooltip: 'Back',
                  icon: Icons.arrow_back_rounded,
                  tone: tone,
                  onPressed: Get.back<void>,
                ),
                const SizedBox(height: 22),
                Text('This link belongs to', style: onTone),
                const SizedBox(height: 2),
                Text(
                  report.site,
                  style: text.displaySmall!.copyWith(color: tone.ink),
                ),
                const SizedBox(height: 14),
                _Address(report, tone: tone),
                const SizedBox(height: 18),
                ScoreScale(safety: 100 - report.threat, tone: tone),
                const SizedBox(height: 18),
                Text(
                  headline,
                  style: text.headlineMedium!.copyWith(color: tone.ink),
                ),
                const SizedBox(height: 5),
                Text(advice, style: onTone),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The whole address, with the part that counts set in bold.
class _Address extends StatelessWidget {
  const _Address(this.report, {required this.tone});

  final UrlReport report;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final address = UrlCheck.readable('${report.uri}');
    final host = UrlCheck.readable(report.uri.host);
    final prefix = '${report.uri.scheme}://${report.uri.userInfo}';
    final end =
        address.indexOf(host, UrlCheck.readable(prefix).length) + host.length;
    final start = end - report.site.length;
    final style = Theme.of(
      context,
    ).textTheme.bodyMedium!.copyWith(color: tone.ink);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: tone.mid,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text.rich(
        TextSpan(
          children: start < 0 || end > address.length
              ? [TextSpan(text: address)]
              : [
                  TextSpan(text: address.substring(0, start)),
                  TextSpan(
                    text: address.substring(start, end),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                      decorationColor: tone.ink,
                    ),
                  ),
                  TextSpan(text: address.substring(end)),
                ],
        ),
        textDirection: TextDirection.ltr,
        maxLines: 4,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }
}

/// The checks that need the internet. None of them contacts the site itself.
class _Online extends StatelessWidget {
  const _Online(this.controller);

  final LinkController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _content(context));

  Widget _content(BuildContext context) {
    final report = controller.report;
    final isShort = UrlCheck.isShort(report.uri);
    final canAsk =
        controller.virusTotal != null &&
        report.findings.every((f) => f.group != FindingGroup.cloud);
    if (!isShort && !canAsk) return const SizedBox.shrink();
    final isBusy = controller.isBusy.value;
    final note = controller.note.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (isShort)
          PillButton(
            label: isBusy ? 'One moment' : 'Show where it goes',
            icon: Icons.alt_route_rounded,
            onPressed: isBusy ? null : controller.reveal,
          ),
        if (canAsk)
          PillButton(
            label: isBusy ? 'One moment' : 'Ask VirusTotal',
            icon: Icons.travel_explore_rounded,
            tone: Palette.of(context).sky,
            onPressed: isBusy ? null : controller.askVirusTotal,
          ),
        if (note != null)
          Text(
            note,
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
      ],
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow(this.report, {required this.isSelected, required this.onTap});

  final UrlReport report;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: onTap,
    color: isSelected ? Palette.of(context).raised : null,
    child: Row(
      children: [
        Expanded(
          child: Text(
            report.uri.host,
            style: Theme.of(context).textTheme.titleMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 12),
        VerdictPill(report.verdict),
      ],
    ),
  );
}
