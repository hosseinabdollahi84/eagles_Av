import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/apk_inspector.dart';
import '../services/app_catalog.dart';
import '../services/gemini_client.dart';
import '../services/history_service.dart';
import '../services/link_resolver.dart';
import '../services/message_guard.dart';
import '../services/phone_guard.dart';
import '../services/scan_engine.dart';
import '../services/settings_service.dart';
import '../services/virus_total_client.dart';

/// Creates everything that lives as long as the app does.
Future<void> registerServices() async {
  final prefs = await SharedPreferences.getInstance();
  Get.put(ApkInspector());
  Get.put(AppCatalog());
  Get.put(PhoneGuard());
  Get.put(MessageGuard());
  Get.put(HistoryService(prefs)).load();
  await Get.put(SettingsService(prefs)).load();
}

Dio _dio() => Dio(
  BaseOptions(
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 90),
  ),
);

/// Null until the user adds a key.
VirusTotalClient? virusTotalClient() {
  final key = Get.find<SettingsService>().virusTotalKey.value;
  return key.isEmpty ? null : VirusTotalClient(_dio(), apiKey: key);
}

LinkResolver linkResolver() => LinkResolver(_dio());

/// Every check the user has set up.
ScanEngine fullEngine() {
  final settings = Get.find<SettingsService>();
  final geminiKey = settings.geminiKey.value;
  return ScanEngine(
    inspector: Get.find<ApkInspector>(),
    virusTotal: virusTotalClient(),
    gemini: geminiKey.isEmpty ? null : GeminiClient(_dio(), apiKey: geminiKey),
    allowUploads: settings.allowUploads.value,
  );
}

/// The on-device checks only. The free API tiers can't take a whole phone at once.
ScanEngine deviceEngine() => ScanEngine(inspector: Get.find<ApkInspector>());
