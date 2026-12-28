import 'dart:convert';

import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/scan_report.dart';

/// The latest report for every app or file, newest first.
class HistoryService extends GetxService {
  HistoryService(this._prefs);

  static const _key = 'reports';
  static const _limit = 250;

  final SharedPreferences _prefs;
  final reports = <ScanReport>[].obs;

  /// Apps that are on the phone right now. The phone's status only depends on these.
  Iterable<ScanReport> get installed =>
      reports.where((r) => r.isInstalledApp && !r.isRemoved);

  int count(Verdict verdict) =>
      installed.where((r) => r.verdict == verdict).length;

  /// The worst verdict among installed apps, or null before the first scan.
  Verdict? get status => installed.isEmpty
      ? null
      : installed
            .map((r) => r.verdict)
            .reduce((a, b) => a.index > b.index ? a : b);

  void load() {
    final loaded = <ScanReport>[];
    for (final entry in _prefs.getStringList(_key) ?? const <String>[]) {
      try {
        loaded.add(
          ScanReport.fromJson(jsonDecode(entry) as Map<String, dynamic>),
        );
      } catch (_) {
        // A report from another app version. Losing one is better than losing all.
      }
    }
    reports.assignAll(loaded);
  }

  ScanReport? find(String subject) =>
      reports.firstWhereOrNull((r) => r.subject == subject);

  Future<void> add(ScanReport report) {
    reports
      ..removeWhere((r) => r.subject == report.subject)
      ..insert(0, report);
    if (reports.length > _limit) reports.removeRange(_limit, reports.length);
    return _save();
  }

  /// Marks apps that are gone, so they stop counting against the phone.
  Future<void> syncInstalled(
    Future<bool> Function(String packageName) isInstalled,
  ) async {
    var changed = false;
    for (final report in reports.where((r) => r.isInstalledApp).toList()) {
      final isRemoved = !await isInstalled(report.packageName);
      final index = reports.indexOf(report);
      if (index < 0 || report.isRemoved == isRemoved) continue;
      reports[index] = report.copyWith(isRemoved: isRemoved);
      changed = true;
    }
    if (changed) await _save();
  }

  Future<void> clear() {
    reports.clear();
    return _save();
  }

  Future<void> _save() => _prefs.setStringList(_key, [
    for (final report in reports) jsonEncode(report.toJson()),
  ]);
}
