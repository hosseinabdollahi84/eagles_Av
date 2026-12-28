import 'package:get/get.dart';

import '../analysis/url_check.dart';
import '../models/apk_details.dart';
import '../models/scan_report.dart';
import '../pages/link_report_page.dart';
import '../pages/result_page.dart';
import '../pages/scan_page.dart';
import '../services/history_service.dart';

/// Opens a scan. With [replace] it takes the place of the current page.
void openScan(ScanTarget target, {bool replace = false}) {
  ScanPage page() => ScanPage(target: target);
  replace
      ? Get.off<void>(page, preventDuplicates: false)
      : Get.to<void>(page, preventDuplicates: false);
}

/// Opens a report. With [replace] it takes the place of the current page.
void openReport(ScanReport report, {bool replace = false}) {
  // The list may hold a newer state of the same report.
  final latest = Get.find<HistoryService>().find(report.subject) ?? report;
  ResultPage page() => ResultPage(report: latest);
  replace
      ? Get.off<void>(page, preventDuplicates: false)
      : Get.to<void>(page, preventDuplicates: false);
}

/// Checks the links in a message. Without a link there is nothing to report.
bool openLinkReport(String text, {String sender = ''}) {
  final reports = UrlCheck.checkMessage(text, sender: sender);
  if (reports.isEmpty) return false;
  Get.to<void>(
    () => LinkReportPage(reports: reports),
    preventDuplicates: false,
  );
  return true;
}
