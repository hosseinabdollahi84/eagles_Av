import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../app/navigation.dart';
import '../models/apk_details.dart';
import '../models/phone_status.dart';
import '../services/apk_inspector.dart';
import '../services/app_catalog.dart';
import '../services/history_service.dart';
import '../services/phone_guard.dart';

/// Keeps the home screen true to the phone, and takes in what other apps share.
class HomeController extends GetxController with WidgetsBindingObserver {
  final history = Get.find<HistoryService>();
  final _inspector = Get.find<ApkInspector>();
  final _guard = Get.find<PhoneGuard>();

  /// Changes when the app comes back, so "5 min ago" stays right.
  final refreshes = 0.obs;

  /// Apps that were installed or updated since they were last checked.
  final fresh = <String>[].obs;

  /// What the phone checkup found, or null while Android hasn't answered.
  final checkup = Rxn<List<PhoneCheck>>();

  /// Apps that hold a kind of access few honest apps need.
  final powerful = RxnInt();

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _inspector.onShared = _openShared;
  }

  @override
  void onReady() {
    super.onReady();
    refreshPhone();
    _openShared();
  }

  @override
  void onClose() {
    _inspector.onShared = null;
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refreshPhone();
  }

  /// Lets the user pick an APK file. Returns a message when that fails.
  Future<String?> pickApk() async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['apk'],
      );
      final file = picked?.files.single;
      if (file == null) return null;
      final path = file.path;
      if (path == null) return "This file can't be opened.";
      openScan(ScanTarget.file(path: path, name: file.name));
      return null;
    } catch (_) {
      return "The file picker didn't open. Try again.";
    }
  }

  Future<void> refreshPhone() async {
    await history.syncInstalled(Get.find<AppCatalog>().isInstalled);
    await refreshFresh();

    final status = await _guard.status();
    checkup.value = status == null ? null : checkPhone(status);
    final access = await _guard.access();
    powerful.value = access.where((a) => a.kinds.any(a.needsLook)).length;
    refreshes.value++;
  }

  Future<void> refreshFresh() async {
    // Before the first scan every app is new, which is no news.
    if (history.status == null) return fresh.clear();
    final changes = await _guard.changes();
    fresh.assignAll([
      for (final MapEntry(key: packageName, value: changed) in changes.entries)
        if (history.find(packageName)?.scannedAt.isBefore(changed) ?? true)
          packageName,
    ]);
  }

  Future<void> _openShared() async {
    try {
      final target = await _inspector.takeSharedApk();
      if (target != null) return openScan(target);
      final text = await _inspector.takeSharedText();
      if (text != null) openLinkReport(text);
    } on ApkException {
      // The other app withdrew the file. There is nothing to open.
    }
  }
}
