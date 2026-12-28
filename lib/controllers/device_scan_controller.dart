import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../models/apk_details.dart';
import '../models/scan_report.dart';
import '../services/app_catalog.dart';
import '../services/history_service.dart';
import '../services/scan_engine.dart';

/// Checks every installed app, one after the other, without going online.
class DeviceScanController extends GetxController {
  DeviceScanController({required this.engine, this.only});

  final ScanEngine engine;

  /// Checks just these packages. Null means the whole phone.
  final Set<String>? only;

  final total = 0.obs;
  final done = 0.obs;
  final unreadable = 0.obs;
  final current = Rxn<InstalledApp>();
  final flagged = <ScanReport>[].obs;

  /// The result of every app so far, in order. Null stands for one that failed.
  final verdicts = <Verdict?>[].obs;
  final isFinished = false.obs;

  final _cancel = CancelToken();

  int count(Verdict verdict) =>
      flagged.where((r) => r.verdict == verdict).length;

  @override
  void onInit() {
    super.onInit();
    _run();
  }

  @override
  void onClose() {
    _cancel.cancel();
    super.onClose();
  }

  Future<void> _run() async {
    final history = Get.find<HistoryService>();
    final wanted = only;
    final apps = [
      for (final app in await Get.find<AppCatalog>().load())
        if (wanted == null || wanted.contains(app.packageName)) app,
    ];
    if (_cancel.isCancelled) return;
    total.value = apps.length;

    for (final app in apps) {
      current.value = app;
      try {
        final fresh = await engine.run(
          ScanTarget.installed(packageName: app.packageName, name: app.name),
          cancel: _cancel,
        );
        final known = history.find(fresh.subject);
        // An online check of this exact file knows more than this quick one.
        final keepsKnown =
            known != null &&
            known.sha256 == fresh.sha256 &&
            known.passed(Check.virusTotal);
        if (!keepsKnown) await history.add(fresh);
        final report = keepsKnown ? known : fresh;
        if (report.verdict != Verdict.safe) _flag(report);
        verdicts.add(report.verdict);
      } catch (_) {
        if (_cancel.isCancelled) return;
        unreadable.value++;
        verdicts.add(null);
      }
      done.value++;
    }
    current.value = null;
    isFinished.value = true;
  }

  void _flag(ScanReport report) {
    flagged
      ..add(report)
      ..sort((a, b) => b.threat.compareTo(a.threat));
  }
}
