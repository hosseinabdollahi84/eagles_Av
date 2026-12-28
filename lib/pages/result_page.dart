import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../analysis/permission_rules.dart';
import '../app/format.dart';
import '../app/navigation.dart';
import '../app/palette.dart';
import '../app/theme.dart';
import '../app/verdict_text.dart';
import '../models/apk_details.dart';
import '../models/finding.dart';
import '../models/scan_report.dart';
import '../services/app_catalog.dart';
import '../services/phone_guard.dart';
import '../widgets/app_avatar.dart';
import '../widgets/controls.dart';
import '../widgets/dot_grid.dart';
import '../widgets/finding_card.dart';
import '../widgets/radar_panel.dart';
import '../widgets/score_scale.dart';

/// Everything one scan found, worst news first.
class ResultPage extends StatelessWidget {
  const ResultPage({super.key, required this.report});

  final ScanReport report;

  bool get _isOnPhone => report.isInstalledApp && !report.isRemoved;

  @override
  Widget build(BuildContext context) {
    final problems = report.problems;
    final fine = [
      for (final finding in report.findings)
        if (finding.severity == Severity.good) finding,
    ];
    final notes = [
      for (final finding in report.findings)
        if (finding.severity == Severity.low ||
            finding.severity == Severity.info)
          finding,
    ];

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _Header(report)),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              28 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverList.list(
              children: [
                if (_isOnPhone) _Actions(report),
                if (report.assistant != null) ...[
                  const SizedBox(height: 10),
                  _Summary(report.assistant!),
                ],
                if (problems.isNotEmpty) ...[
                  SectionTitle(countOf(problems.length, 'problem')),
                  for (final finding in problems)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ProblemCard(finding),
                    ),
                ] else
                  const SizedBox(height: 10),
                if (notes.isNotEmpty) ...[
                  QuietFindings(
                    title: 'Good to know (${notes.length})',
                    findings: notes,
                    startsOpen: problems.isEmpty,
                  ),
                  const SizedBox(height: 10),
                ],
                if (fine.isNotEmpty) ...[
                  QuietFindings(
                    title: 'Checked and fine (${fine.length})',
                    findings: fine,
                    startsOpen: problems.isEmpty,
                  ),
                  const SizedBox(height: 10),
                ],
                if (report.cloud != null) ...[
                  _Engines(report.cloud!),
                  const SizedBox(height: 10),
                ],
                _Sources(report),
                const SizedBox(height: 10),
                _Facts(report),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.report);

  final ScanReport report;

  static const _avatarSize = 88.0;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tone = Palette.of(context).forVerdict(report.verdict);
    final onTone = text.bodyMedium!.copyWith(color: tone.ink);
    final isOnPhone = report.isInstalledApp && !report.isRemoved;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle(
        Brightness.light,
        navigation: Theme.of(context).brightness,
      ),
      child: RadarPanel(
        tone: tone,
        // The middle of the app icon.
        focus: Offset(
          24 + _avatarSize / 2,
          MediaQuery.paddingOf(context).top + 72 + _avatarSize / 2,
        ),
        fromTop: true,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    BlockIconButton(
                      tooltip: 'Back',
                      icon: Icons.arrow_back_rounded,
                      tone: tone,
                      onPressed: Get.back<void>,
                    ),
                    const Spacer(),
                    BlockIconButton(
                      tooltip: 'Copy the report',
                      icon: Icons.copy_rounded,
                      tone: tone,
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: report.asText),
                        );
                        if (context.mounted) showNote(context, 'Report copied');
                      },
                    ),
                    BlockIconButton(
                      tooltip: 'Share the report',
                      icon: Icons.share_rounded,
                      tone: tone,
                      onPressed: () =>
                          Get.find<PhoneGuard>().share(report.asText),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            report.appName,
                            style: text.headlineMedium!.copyWith(
                              color: tone.ink,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            report.isRemoved
                                ? 'Uninstalled'
                                : 'Checked '
                                      '${timeAgo(report.scannedAt).toLowerCase()}',
                            style: onTone,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    AppAvatar(
                      name: report.appName,
                      packageName: isOnPhone ? report.packageName : null,
                      size: _avatarSize,
                    ),
                  ],
                ),
                Semantics(
                  label: 'Safety score ${report.safety} of 100',
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // A score of 100 is wide for a small screen.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${report.safety}',
                              textScaler: TextScaler.noScaling,
                              style: text.displayLarge!.copyWith(
                                color: tone.ink,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 0, 0, 14),
                              child: Text(
                                'of 100\nsafety',
                                textScaler: TextScaler.noScaling,
                                style: text.titleMedium!.copyWith(
                                  color: tone.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      ScoreScale(safety: report.safety, tone: tone),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  report.headline,
                  style: text.headlineMedium!.copyWith(color: tone.ink),
                ),
                const SizedBox(height: 5),
                Text(report.advice, style: onTone),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions(this.report);

  final ScanReport report;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final catalog = Get.find<AppCatalog>();
    final isSafe = report.verdict == Verdict.safe;
    return Pair(
      first: isSafe || report.origin == Origin.preinstalled
          ? PillButton(
              label: 'App info',
              icon: Icons.info_outline_rounded,
              tone: palette.aqua,
              onPressed: () => catalog.openSettings(report.packageName),
            )
          : PillButton(
              label: 'Uninstall',
              icon: Icons.delete_outline_rounded,
              tone: palette.rose,
              onPressed: () => catalog.uninstall(report.packageName),
            ),
      second: PillButton(
        label: 'Check again',
        icon: Icons.refresh_rounded,
        tone: palette.sky,
        onPressed: () => openScan(
          ScanTarget.installed(
            packageName: report.packageName,
            name: report.appName,
          ),
          replace: true,
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary(this.assistant);

  final AssistantResult assistant;

  @override
  Widget build(BuildContext context) {
    final tone = Palette.of(context).lilac;
    final text = Theme.of(context).textTheme;
    return Panel(
      color: tone.fill,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'In plain words',
            style: text.titleLarge!.copyWith(color: tone.ink),
          ),
          const SizedBox(height: 6),
          Text(
            assistant.summary,
            style: text.bodyLarge!.copyWith(color: tone.ink),
          ),
          const SizedBox(height: 10),
          Text(
            'Written by Gemini. It can be wrong.',
            style: text.bodySmall!.copyWith(color: tone.ink),
          ),
        ],
      ),
    );
  }
}

/// How the antivirus engines voted, one dot each.
class _Engines extends StatelessWidget {
  const _Engines(this.cloud);

  final CloudResult cloud;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final text = Theme.of(context).textTheme;
    final engines = cloud.engines.entries.take(6).toList();
    final more = cloud.engines.length - engines.length;
    return Panel(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${cloud.malicious} of ${cloud.total} engines say malware',
            style: text.titleLarge,
          ),
          const SizedBox(height: 16),
          DotGrid(
            semanticLabel: 'One dot for each antivirus engine',
            maxSize: 15,
            dots: [
              (palette.rose.mid, cloud.malicious),
              (
                cloud.malicious == 0 ? palette.mint.mid : palette.raised,
                cloud.total - cloud.malicious,
              ),
            ],
          ),
          if (engines.isNotEmpty) const SizedBox(height: 16),
          for (final MapEntry(key: engine, value: name) in engines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text.rich(
                TextSpan(
                  text: engine,
                  style: text.labelMedium,
                  children: [TextSpan(text: '   $name', style: text.bodySmall)],
                ),
              ),
            ),
          if (more > 0) Text('and $more more', style: text.bodySmall),
          if (cloud.hosts.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Contacted in a sandbox', style: text.labelMedium),
            Text(
              [
                cloud.hosts.take(4).join(', '),
                if (cloud.hosts.length > 4)
                  'and ${cloud.hosts.length - 4} more',
              ].join(' '),
              style: text.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

/// Which checks took part, so nobody mistakes a partial scan for a full one.
class _Sources extends StatelessWidget {
  const _Sources(this.report);

  final ScanReport report;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final text = Theme.of(context).textTheme;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Who checked it', style: text.titleLarge),
          for (final MapEntry(key: check, value: result)
              in report.checks.entries)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    switch (result.status) {
                      CheckStatus.done => Icons.check_circle_rounded,
                      CheckStatus.skipped => Icons.remove_circle_rounded,
                      CheckStatus.failed => Icons.cloud_off_rounded,
                    },
                    size: 20,
                    color: switch (result.status) {
                      CheckStatus.done => palette.mint.text,
                      CheckStatus.skipped => palette.inkSoft,
                      CheckStatus.failed => palette.butter.text,
                    },
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: switch (check) {
                          Check.device => 'This phone',
                          Check.virusTotal => 'VirusTotal',
                          Check.assistant => 'Gemini',
                        },
                        style: TextStyle(
                          color: palette.ink,
                          fontWeight: FontWeight.w600,
                        ),
                        children: [
                          if (result.note.isNotEmpty)
                            TextSpan(
                              text: '  ${result.note}',
                              style: text.bodySmall,
                            ),
                        ],
                      ),
                      style: text.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Facts extends StatelessWidget {
  const _Facts(this.report);

  final ScanReport report;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = Palette.of(context);
    final installer = report.installer;
    final facts = {
      'Package': report.packageName,
      if (report.version.isNotEmpty) 'Version': report.version,
      'Size': fileSize(report.size),
      if (installer != null)
        'Installed by': knownStores[installer] ?? installer,
      if (report.signer != null) 'Signed by': report.signer!,
      'SHA-256': report.sha256,
    };
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('About this file', style: text.titleLarge),
          for (final MapEntry(key: name, value: value) in facts.entries)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: text.bodySmall),
                  SelectableText(
                    value,
                    style: text.bodyMedium!.copyWith(
                      color: palette.ink,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
