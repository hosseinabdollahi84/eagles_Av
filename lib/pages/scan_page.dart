import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../app/navigation.dart';
import '../app/palette.dart';
import '../app/services.dart';
import '../app/theme.dart';
import '../app/verdict_text.dart';
import '../controllers/scan_controller.dart';
import '../models/apk_details.dart';
import '../services/scan_engine.dart';
import '../widgets/app_avatar.dart';
import '../widgets/controller_scope.dart';
import '../widgets/controls.dart';
import '../widgets/radar_panel.dart';

/// Shows one scan as it runs, step by step.
class ScanPage extends StatelessWidget {
  const ScanPage({super.key, required this.target});

  final ScanTarget target;

  @override
  Widget build(BuildContext context) => ControllerScope(
    create: () => ScanController(target, engine: fullEngine()),
    builder: (context, controller) => Scaffold(
      body: Obx(() {
        final error = controller.error.value;
        final report = controller.report.value;
        return Column(
          children: [
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(child: _Header(controller)),
                  if (error != null)
                    SliverToBoxAdapter(
                      child: _Problem(message: error, retry: controller.retry),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
                      sliver: SliverList.list(
                        children: [
                          for (final step in ScanStep.values)
                            _StepRow(controller.steps[step]!),
                        ],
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
                child: report != null
                    ? PillButton(
                        label: 'See the report',
                        tone: Palette.of(context).forVerdict(report.verdict),
                        icon: Icons.arrow_forward_rounded,
                        onPressed: () => openReport(report, replace: true),
                      )
                    : PillButton(
                        label: error == null ? 'Cancel' : 'Go back',
                        onPressed: Get.back<void>,
                      ),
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

  final ScanController controller;

  /// The report puts the icon in the same place.
  static const _avatarSize = 88.0;

  @override
  Widget build(BuildContext context) => Obx(() => _content(context));

  Widget _content(BuildContext context) {
    final palette = Palette.of(context);
    final text = Theme.of(context).textTheme;
    final report = controller.report.value;
    final failed = controller.error.value != null;
    final tone = report != null
        ? palette.forVerdict(report.verdict)
        : failed
        ? palette.orchid
        : palette.sky;
    final details = controller.details.value;
    final name = details == null || details.appName.isEmpty
        ? controller.target.name
        : details.appName;
    final percent = (controller.progress * 100).round();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle(
        Brightness.light,
        navigation: Theme.of(context).brightness,
      ),
      child: RadarPanel(
        tone: tone,
        focus: Offset(
          24 + _avatarSize / 2,
          MediaQuery.paddingOf(context).top + 72 + _avatarSize / 2,
        ),
        fromTop: true,
        isActive: report == null && !failed,
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            width: double.infinity,
            child: Stack(
              children: [
                Positioned(
                  right: 24,
                  top: 72,
                  child: AppAvatar(
                    name: name,
                    packageName: controller.target.packageName,
                    bytes: details?.icon,
                    size: _avatarSize,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 72, 24, 26),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        label: '$percent percent done',
                        excludeSemantics: true,
                        child: Text(
                          '${report?.safety ?? percent}',
                          textScaler: TextScaler.noScaling,
                          style: text.displayLarge!.copyWith(color: tone.ink),
                        ),
                      ),
                      Text(
                        report != null ? 'safety of 100' : 'percent done',
                        style: text.titleMedium!.copyWith(color: tone.ink),
                      ),
                      const SizedBox(height: 26),
                      Text(
                        report?.headline ??
                            (failed ? "Couldn't check it" : 'Checking $name'),
                        style: text.headlineMedium!.copyWith(color: tone.ink),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        report != null || failed
                            ? name
                            : 'Nothing in the app is started.',
                        style: text.bodyMedium!.copyWith(color: tone.ink),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow(this.update);

  final StepUpdate update;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final text = Theme.of(context).textTheme;
    final isWaiting = update.status == StepStatus.waiting;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _badge(palette),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    update.step.label,
                    style: text.titleMedium!.copyWith(
                      color: isWaiting ? palette.inkSoft : palette.ink,
                    ),
                  ),
                  if (update.note.isNotEmpty)
                    Text(update.note, style: text.bodySmall),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge(Palette palette) {
    final tone = switch (update.status) {
      StepStatus.done => palette.forSeverity(update.severity),
      StepStatus.failed => palette.butter,
      StepStatus.running => palette.sky,
      StepStatus.waiting || StepStatus.skipped => palette.lilac,
    };
    final icon = switch (update.status) {
      StepStatus.done when update.severity.index > 1 =>
        Icons.priority_high_rounded,
      StepStatus.done => Icons.check_rounded,
      StepStatus.failed => Icons.cloud_off_rounded,
      StepStatus.skipped => Icons.remove_rounded,
      _ => null,
    };
    final isWaiting = update.status == StepStatus.waiting;
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: switch (update.status) {
          StepStatus.done || StepStatus.failed => tone.fill,
          _ => isWaiting ? palette.surface : palette.raised,
        },
        shape: BoxShape.circle,
      ),
      child: update.status == StepStatus.running
          ? SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: tone.text,
              ),
            )
          : icon == null
          ? null
          : Icon(
              icon,
              size: 19,
              color: update.status == StepStatus.skipped
                  ? palette.inkSoft
                  : tone.ink,
            ),
    );
  }
}

class _Problem extends StatelessWidget {
  const _Problem({required this.message, required this.retry});

  final String message;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(message, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 18),
        PillButton(
          label: 'Try again',
          icon: Icons.refresh_rounded,
          onPressed: retry,
        ),
      ],
    ),
  );
}
