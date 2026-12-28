import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// API keys live in the Android keystore, switches in shared preferences.
class SettingsService extends GetxService {
  SettingsService(this._prefs, [this._secrets = const FlutterSecureStorage()]);

  static const _virusTotalKey = 'virus_total_key';
  static const _geminiKey = 'gemini_key';
  static const _uploads = 'allow_uploads';
  static const _dark = 'dark_mode';

  /// Also read by MessageReceiver.kt.
  static const _watch = 'watch_messages';

  final SharedPreferences _prefs;
  final FlutterSecureStorage _secrets;

  final virusTotalKey = ''.obs;
  final geminiKey = ''.obs;

  /// Off by default, because an uploaded file is shared with security companies.
  final allowUploads = false.obs;
  final isDark = true.obs;

  /// Checks every new message with a link as it arrives.
  final watchesMessages = false.obs;

  Future<void> load() async {
    allowUploads.value = _prefs.getBool(_uploads) ?? false;
    watchesMessages.value = _prefs.getBool(_watch) ?? false;
    isDark.value = _prefs.getBool(_dark) ?? true;
    try {
      virusTotalKey.value = await _secrets.read(key: _virusTotalKey) ?? '';
      geminiKey.value = await _secrets.read(key: _geminiKey) ?? '';
    } on PlatformException {
      // The keystore entry is lost after some restores. The keys can be entered again.
      await _secrets.deleteAll();
    }
  }

  Future<void> saveKeys({
    required String virusTotal,
    required String gemini,
  }) async {
    await _store(_virusTotalKey, virusTotalKey, virusTotal.trim());
    await _store(_geminiKey, geminiKey, gemini.trim());
  }

  Future<void> setAllowUploads(bool value) {
    allowUploads.value = value;
    return _prefs.setBool(_uploads, value);
  }

  Future<void> setDark(bool value) {
    isDark.value = value;
    return _prefs.setBool(_dark, value);
  }

  Future<void> setWatchesMessages(bool value) {
    watchesMessages.value = value;
    return _prefs.setBool(_watch, value);
  }

  Future<void> _store(String key, RxString field, String value) async {
    if (value.isEmpty) {
      await _secrets.delete(key: key);
    } else {
      await _secrets.write(key: key, value: value);
    }
    field.value = value;
  }
}
