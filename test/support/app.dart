import 'package:eagles/main.dart';
import 'package:eagles/models/scan_report.dart';
import 'package:eagles/services/apk_inspector.dart';
import 'package:eagles/services/app_catalog.dart';
import 'package:eagles/services/history_service.dart';
import 'package:eagles/services/message_guard.dart';
import 'package:eagles/services/phone_guard.dart';
import 'package:eagles/services/settings_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// Starts the whole app on fake services. Returns the history it writes to.
Future<HistoryService> startApp(
  WidgetTester tester, {
  FakeInspector? inspector,
  FakeCatalog? catalog,
  FakePhoneGuard? phone,
  FakeMessageGuard? messages,
  List<ScanReport> reports = const [],
  Size size = const Size(412, 892),
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  SharedPreferences.setMockInitialValues({});
  FlutterSecureStorage.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  Get.reset();
  Get.put<ApkInspector>(inspector ?? FakeInspector());
  Get.put<AppCatalog>(catalog ?? FakeCatalog());
  Get.put<PhoneGuard>(phone ?? FakePhoneGuard());
  Get.put<MessageGuard>(messages ?? FakeMessageGuard());
  final history = Get.put(HistoryService(prefs))..reports.assignAll(reports);
  await Get.put(SettingsService(prefs)).load();

  await tester.pumpWidget(const EaglesApp());
  await settle(tester);
  return history;
}

/// The radar rings never stop during a scan, so `pumpAndSettle` would wait forever.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}
