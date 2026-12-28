import 'package:flutter/material.dart';

import '../app/format.dart';
import '../app/verdict_text.dart';
import '../models/scan_report.dart';
import 'app_avatar.dart';
import 'controls.dart';

/// One past scan in a list, with the main reason for its verdict.
class ReportTile extends StatelessWidget {
  const ReportTile({super.key, required this.report, required this.onTap});

  final ScanReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final when = report.isRemoved
        ? 'Uninstalled'
        : report.isInstalledApp
        ? timeAgo(report.scannedAt)
        : 'APK file · ${timeAgo(report.scannedAt)}';
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
      child: Row(
        children: [
          AppAvatar(
            name: report.appName,
            packageName: report.isInstalledApp && !report.isRemoved
                ? report.packageName
                : null,
            size: 50,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  report.appName,
                  style: text.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  report.mainProblem?.title ?? when,
                  style: text.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          VerdictPill(report.verdict),
        ],
      ),
    );
  }
}
