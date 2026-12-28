import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../app/format.dart';
import '../app/navigation.dart';
import '../app/palette.dart';
import '../app/services.dart';
import '../app/theme.dart';
import '../controllers/device_scan_controller.dart';
import '../models/scan_report.dart';
import '../widgets/controller_scope.dart';
import '../widgets/controls.dart';
import '../widgets/dot_grid.dart';
import '../widgets/eagle.dart';
import '../widgets/radar_panel.dart';
import '../widgets/report_tile.dart';

/// Checks every installed app and lists the ones that need attention as they turn up.
class DeviceScanPage extends StatelessWidget {
  const DeviceScanPage({super.key, this.only});

  /// Checks just these packages. Null means the whole phone.
  final Set<String>? only;

  @override
  Widget build(BuildContext context) => ControllerScope(
    create: () => DeviceScanController(engine: deviceEngine(), only: only),
    builder: (context, controller) => Scaffold(
      body: Obx(() {
        final flagged = controller.flagged.toList();
        final isFinished = controller.isFinished.value;
        return Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(child: _Header(controller)),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                    sliver: SliverList.separated(
                      itemCount: flagged.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, index) => ReportTile(
                        key: ValueKey(flagged[index].subject),
                        report: flagged[index],
                        onTap: () => openReport(flagged[index]),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: isFinished
                    ? PillButton(label: 'Done', onPressed: Get.back<void>)
                    : PillButton(label: 'Stop', onPressed: Get.back<void>),
              ),
            ),
          ],
        );
      }),
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header(this.controller);

  final DeviceScanController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _content(context));

  Widget _content(BuildContext context) {
    final palette = Palette.of(context);
    final text = Theme.of(context).textTheme;
    final risky = controller.count(Verdict.danger);
    final unclear = controller.count(Verdict.caution);
    final isFinished = controller.isFinished.value;
    final done = controller.done.value;
    final total = controller.total.value;
    final unreadable = controller.unreadable.value;

    final tone = risky > 0
        ? palette.rose
        : unclear > 0
        ? palette.butter
        : isFinished
        ? palette.mint
        : palette.sky;
    final headline = !isFinished
        ? total == 0
              ? 'Listing your apps'
              : 'Checking your apps'
        : risky > 0
        ? '${countOf(risky, 'risky app')} found'
        : unclear > 0
        ? '${countOf(unclear, 'app')} to look at'
        : 'No risky apps found';
    final detail = isFinished
        ? [
            '${countOf(done - unreadable, 'app')} checked on this phone.',
            'Pick a single app to ask VirusTotal too.',
            if (unreadable > 0) "$unreadable couldn't be read.",
          ].join(' ')
        : controller.current.value?.name ?? 'One moment';

    const eagle = Eagle(width: 176, facesLeft: true);
    const inset = Offset(18, 170);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle(
        Brightness.light,
        navigation: Theme.of(context).brightness,
      ),
      child: RadarPanel(
        tone: tone,
        focus: inset + eagle.scopeFromCorner,
        isActive: !isFinished,
        child: Stack(
          children: [
            Positioned(right: inset.dx, bottom: inset.dy, child: eagle),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 84, 24, 26),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      label: '$done of $total apps checked',
                      excludeSemantics: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$done',
                            textScaler: TextScaler.noScaling,
                            style: text.displayLarge!.copyWith(color: tone.ink),
                          ),
                          Text(
                            total == 0 ? 'apps' : 'of $total apps',
                            style: text.titleMedium!.copyWith(color: tone.ink),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      headline,
                      style: text.headlineMedium!.copyWith(color: tone.ink),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: MediaQuery.textScalerOf(context).scale(46),
                      child: Text(
                        detail,
                        style: text.bodyMedium!.copyWith(color: tone.ink),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(height: 12),
                    // The dots fill up in the order the apps are checked.
                    DotGrid(
                      semanticLabel: 'One dot for each app',
                      maxRows: 3,
                      dots: [
                        for (final verdict in controller.verdicts)
                          (_dot(palette, tone, verdict), 1),
                        (tone.ink.withValues(alpha: .14), total - done),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Rose on rose would vanish, so a problem is a dark dot and a good app a light one.
  static Color _dot(Palette palette, Tone tone, Verdict? verdict) =>
      switch (verdict) {
        Verdict.danger => tone.ink,
        Verdict.caution => tone.ink.withValues(alpha: .55),
        Verdict.safe => Colors.white.withValues(alpha: .8),
        null => tone.ink.withValues(alpha: .3),
      };
}
