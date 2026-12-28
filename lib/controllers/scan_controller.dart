import 'dart:io';

import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../models/apk_details.dart';
import '../models/scan_report.dart';
import '../services/apk_inspector.dart';
import '../services/history_service.dart';
import '../services/scan_engine.dart';

/// Runs one scan and keeps its progress. Leaving the page cancels it.
class ScanController extends GetxController {
  ScanController(this.target, {required this.engine});

  static const _weights = {
    ScanStep.package: .12,
    ScanStep.permissions: .06,
    ScanStep.links: .2,
    ScanStep.code: .14,
    ScanStep.virusTotal: .3,
    ScanStep.assistant: .18,
  };

  final ScanTarget target;
  final ScanEngine engine;

  final steps = <ScanStep, StepUpdate>{
    for (final step in ScanStep.values)
      step: StepUpdate(step, StepStatus.waiting),
  }.obs;
  final details = Rxn<ApkDetails>();
  final report = Rxn<ScanReport>();
  final error = RxnString();

  final _cancel = CancelToken();

  double get progress {
    var total = 0.0;
    for (final MapEntry(key: step, value: weight) in _weights.entries) {
      final update = steps[step]!;
      total += switch (update.status) {
        StepStatus.waiting => 0,
        StepStatus.running => weight * update.progress,
        _ => weight,
      };
    }
    return total;
  }

  @override
  void onInit() {
    super.onInit();
    _run();
  }

  @override
  void onClose() {
    _cancel.cancel();
    _deleteCopy();
    super.onClose();
  }

  Future<void> retry() {
    error.value = null;
    steps.updateAll((step, _) => StepUpdate(step, StepStatus.waiting));
    return _run();
  }

  Future<void> _run() async {
    try {
      final result = await engine.run(
        target,
        cancel: _cancel,
        onStep: (update) => steps[update.step] = update,
        onDetails: (value) => details.value = value,
      );
      if (_cancel.isCancelled) return;
      await Get.find<HistoryService>().add(result);
      report.value = result;
    } catch (e) {
      if (_cancel.isCancelled) return;
      error.value = e is ApkException
          ? e.message
          : 'Something went wrong while reading this app.';
    }
  }

  /// Picked and shared files are copies in the cache. They can be hundreds of megabytes.
  Future<void> _deleteCopy() async {
    final path = target.path;
    if (path == null || !Platform.isAndroid) return;
    try {
      await File(path).delete();
    } on FileSystemException {
      // Already gone.
    }
  }
}
