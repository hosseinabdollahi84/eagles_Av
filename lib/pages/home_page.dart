import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../app/format.dart';
import '../app/navigation.dart';
import '../app/palette.dart';
import '../app/theme.dart';
import '../app/verdict_text.dart';
import '../controllers/home_controller.dart';
import '../models/scan_report.dart';
import '../services/settings_service.dart';
import '../widgets/controller_scope.dart';
import '../widgets/controls.dart';
import '../widgets/dot_grid.dart';
import '../widgets/eagle.dart';
import '../widgets/radar_panel.dart';
import '../widgets/report_tile.dart';
import 'access_page.dart';
import 'app_list_page.dart';
import 'checkup_page.dart';
import 'device_scan_page.dart';
import 'history_page.dart';
import 'links_page.dart';
import 'settings_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) => ControllerScope(
    create: HomeController.new,
    builder: (context, controller) => Scaffold(
      body: Obx(() {
        controller.refreshes.value;
        final reports = controller.history.reports.toList();
        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _Hero(controller)),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              sliver: SliverList.list(
                children: [
                  if (controller.fresh.isNotEmpty) ...[
                    _FreshApps(controller),
                    const SizedBox(height: 10),
                  ],
                  if (controller.history.status != null) ...[
                    _AppDots(controller),
                    const SizedBox(height: 10),
                  ],
                  _Tools(controller),
                  if (reports.isNotEmpty) _RecentTitle(reports.length),
                ],
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                20,
                0,
                20,
                28 + MediaQuery.paddingOf(context).bottom,
              ),
              sliver: SliverList.separated(
                itemCount: reports.length.clamp(0, 5),
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, index) => ReportTile(
                  report: reports[index],
                  onTap: () => openReport(reports[index]),
                ),
              ),
            ),
          ],
        );
      }),
    ),
  );
}

class _Hero extends StatelessWidget {
  const _Hero(this.controller);

  final HomeController controller;

  static const _eagleWidth = 238.0;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final history = controller.history;
    final status = history.status;
    final tone = Palette.of(context).forVerdict(status);
    final checked = history.installed.length;

    final headline = switch (status) {
      null => 'Is your phone clean?',
      Verdict.safe => 'No risky apps found',
      Verdict.caution =>
        '${countOf(history.count(Verdict.caution), 'app')} to look at',
      Verdict.danger =>
        '${countOf(history.count(Verdict.danger), 'risky app')} on this phone',
    };
    final detail = checked == 0
        ? 'Nothing checked yet. The first scan works offline.'
        : '${countOf(checked, 'app')} checked, '
              '${timeAgo(history.installed.first.scannedAt).toLowerCase()}';

    const eagle = Eagle(width: _eagleWidth, facesLeft: true);
    const inset = Offset(24, 40);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // The block is light in both themes, so its status bar icons are dark.
      value: overlayStyle(
        Brightness.light,
        navigation: Theme.of(context).brightness,
      ),
      child: RadarPanel(
        tone: tone,
        focus: inset + eagle.scopeFromCorner,
        child: Stack(
          children: [
            Positioned(right: inset.dx, bottom: inset.dy, child: eagle),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Eagles AV',
                            style: text.titleLarge!.copyWith(color: tone.ink),
                          ),
                        ),
                        BlockIconButton(
                          tooltip: 'Settings',
                          icon: Icons.tune_rounded,
                          tone: tone,
                          onPressed: () => Get.to<void>(SettingsPage.new),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 270),
                      child: Text(
                        headline,
                        style: text.displaySmall!.copyWith(color: tone.ink),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      detail,
                      style: text.bodyMedium!.copyWith(color: tone.ink),
                    ),
                    const SizedBox(height: 146),
                    SizedBox(
                      width: double.infinity,
                      child: PillButton.onTone(
                        label: 'Scan this phone',
                        icon: Icons.radar_rounded,
                        tone: tone,
                        onPressed: () => _scan(null),
                      ),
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

  Future<void> _scan(Set<String>? only) async {
    await Get.to<void>(() => DeviceScanPage(only: only));
    await controller.refreshFresh();
  }
}

/// Apps that came or changed after the last scan.
class _FreshApps extends StatelessWidget {
  const _FreshApps(this.controller);

  final HomeController controller;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final text = Theme.of(context).textTheme;
    final fresh = controller.fresh.toSet();
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      onTap: () async {
        await Get.to<void>(() => DeviceScanPage(only: fresh));
        await controller.refreshFresh();
      },
      child: Row(
        children: [
          SoftIcon(Icons.fiber_new_rounded, tone: palette.lilac),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${countOf(fresh.length, 'new app')} since the last scan',
                  style: text.titleMedium,
                ),
                Text('Tap to check only those', style: text.bodySmall),
              ],
            ),
          ),
          Icon(Icons.arrow_forward_rounded, color: palette.inkSoft),
        ],
      ),
    );
  }
}

/// Every checked app as one dot, with the count per verdict below.
class _AppDots extends StatelessWidget {
  const _AppDots(this.controller);

  final HomeController controller;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final history = controller.history;
    return Panel(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DotGrid(
            semanticLabel: 'One dot for each checked app',
            dots: [
              for (final verdict in Verdict.values.reversed)
                (palette.forVerdict(verdict).mid, history.count(verdict)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final verdict in Verdict.values.reversed)
                Expanded(child: _count(context, verdict)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _count(BuildContext context, Verdict verdict) {
    final text = Theme.of(context).textTheme;
    final tone = Palette.of(context).forVerdict(verdict);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Get.to<void>(() => HistoryPage(filter: verdict)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${controller.history.count(verdict)}',
              style: text.headlineMedium!.copyWith(color: tone.text),
            ),
            Text(verdict.label, style: text.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _Tools extends StatelessWidget {
  const _Tools(this.controller);

  final HomeController controller;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final issues = controller.checkup.value?.where((c) => !c.isFine).length;
    final powerful = controller.powerful.value ?? 0;
    return Column(
      spacing: 10,
      children: [
        Obx(
          () => ToolTile(
            title: 'Links and messages',
            isWide: true,
            detail: Get.find<SettingsService>().watchesMessages.value
                ? 'Each new message is checked'
                : 'Checks payment links and every SMS without opening them',
            icon: Icons.mark_chat_unread_rounded,
            tone: palette.lilac,
            onTap: () => Get.to<void>(LinksPage.new),
          ),
        ),
        Pair(
          first: ToolTile(
            title: 'One app',
            detail: 'See what it can do',
            icon: Icons.search_rounded,
            tone: palette.sky,
            onTap: () => Get.to<void>(AppListPage.new),
          ),
          second: ToolTile(
            title: 'APK file',
            detail: 'Check it before you install',
            icon: Icons.inventory_2_rounded,
            tone: palette.orchid,
            onTap: () async {
              final problem = await controller.pickApk();
              if (problem != null && context.mounted) {
                showNote(context, problem);
              }
            },
          ),
        ),
        Pair(
          first: ToolTile(
            title: 'App access',
            detail: powerful == 0
                ? 'Who can use SMS, camera and more'
                : '${countOf(powerful, 'app')} with strong access',
            icon: Icons.key_rounded,
            tone: palette.aqua,
            onTap: () => Get.to<void>(AccessPage.new),
          ),
          second: ToolTile(
            title: 'Phone checkup',
            detail: switch (issues) {
              null => 'Lock, updates and debugging',
              0 => 'All settings look good',
              _ => '${countOf(issues, 'thing')} to fix',
            },
            icon: Icons.phonelink_lock_rounded,
            tone: palette.sky,
            onTap: () async {
              await Get.to<void>(CheckupPage.new);
              await controller.refreshPhone();
            },
          ),
        ),
      ],
    );
  }
}

class _RecentTitle extends StatelessWidget {
  const _RecentTitle(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => SectionTitle(
    'Recent checks',
    action: count > 5
        ? TextButton(
            onPressed: () => Get.to<void>(HistoryPage.new),
            style: TextButton.styleFrom(
              foregroundColor: Palette.of(context).lilac.text,
              textStyle: Theme.of(context).textTheme.titleMedium,
            ),
            child: Text('All $count'),
          )
        : null,
  );
}
