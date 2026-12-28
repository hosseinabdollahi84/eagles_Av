import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../app/navigation.dart';
import '../app/palette.dart';
import '../controllers/app_list_controller.dart';
import '../models/apk_details.dart';
import '../services/app_catalog.dart';
import '../services/history_service.dart';
import '../widgets/app_avatar.dart';
import '../widgets/controller_scope.dart';
import '../widgets/controls.dart';

/// Lets the user pick one installed app to check.
class AppListPage extends StatelessWidget {
  const AppListPage({super.key});

  @override
  Widget build(BuildContext context) => ControllerScope(
    create: AppListController.new,
    builder: (context, controller) => Scaffold(
      appBar: AppBar(title: const Text('Check one app')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: TextField(
              onChanged: (value) => controller.query.value = value,
              textInputAction: TextInputAction.search,
              style: Theme.of(context).textTheme.bodyLarge,
              decoration: InputDecoration(
                hintText: 'Search by name or package',
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: Palette.of(context).inkSoft,
                ),
              ),
            ),
          ),
          Expanded(child: Obx(() => _list(context, controller))),
        ],
      ),
    ),
  );

  Widget _list(BuildContext context, AppListController controller) {
    if (controller.isLoading.value) {
      return const Center(child: CircularProgressIndicator());
    }
    final palette = Palette.of(context);
    final text = Theme.of(context).textTheme;
    final groups = controller.groups;
    return RefreshIndicator(
      onRefresh: controller.load,
      color: palette.lilac.ink,
      backgroundColor: palette.lilac.fill,
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Expanded(
                    child: Text('Include system apps', style: text.bodyMedium),
                  ),
                  Switch(
                    value: controller.includeSystem.value,
                    onChanged: (_) => controller.toggleSystem(),
                  ),
                ],
              ),
            ),
          ),
          if (groups.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              sliver: SliverToBoxAdapter(
                child: controller.query.value.trim().isEmpty
                    ? const EmptyNote(
                        title: 'No apps here',
                        detail: 'Apps you install will show up in this list.',
                      )
                    : const EmptyNote(
                        title: 'No app matches',
                        detail: 'Try a shorter name.',
                      ),
              ),
            ),
          for (final MapEntry(key: letter, value: apps) in groups.entries) ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 14, 20, 6),
              sliver: SliverToBoxAdapter(
                child: Text(
                  letter,
                  style: text.titleMedium!.copyWith(color: palette.lilac.text),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList.separated(
                itemCount: apps.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, index) => _AppTile(apps[index]),
              ),
            ),
          ],
          SliverToBoxAdapter(
            child: SizedBox(height: 24 + MediaQuery.paddingOf(context).bottom),
          ),
        ],
      ),
    );
  }
}

class _AppTile extends StatelessWidget {
  const _AppTile(this.app);

  final InstalledApp app;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Panel(
      padding: const EdgeInsets.fromLTRB(12, 11, 14, 11),
      onTap: () => openScan(
        ScanTarget.installed(packageName: app.packageName, name: app.name),
      ),
      child: Row(
        children: [
          AppAvatar(name: app.name, packageName: app.packageName),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  app.name,
                  style: text.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  app.packageName,
                  style: text.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Obx(() {
            final history = Get.find<HistoryService>();
            // Reading the length keeps this in step with new scans.
            history.reports.length;
            final report = history.find(app.packageName);
            return report == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: VerdictPill(report.verdict),
                  );
          }),
        ],
      ),
    );
  }
}
