import 'package:flutter/services.dart';

import '../models/apk_details.dart';

class ApkException implements Exception {
  const ApkException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Bridge to the native scanner. All heavy work runs off the UI thread there.
class ApkInspector {
  ApkInspector() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'shared') onShared?.call();
    });
  }

  static const _channel = MethodChannel('eagles/apk');

  /// Called when another app hands over an APK or a text while this one is open.
  VoidCallback? onShared;

  /// The base APK of an installed app, followed by its splits.
  Future<List<String>> locate(String packageName) async {
    final map = await _call<Map<dynamic, dynamic>>('locate', {
      'packageName': packageName,
    });
    return [
      '${map!['path']}',
      for (final split in map['splits'] as List) '$split',
    ];
  }

  Future<Fingerprint> fingerprint(String path) async {
    final map = await _call<Map<dynamic, dynamic>>('fingerprint', {
      'path': path,
    });
    return Fingerprint(sha256: '${map!['sha256']}', size: map['size'] as int);
  }

  Future<ApkDetails> details(String path, {String? packageName}) async {
    final map = await _call<Map<dynamic, dynamic>>('manifest', {
      'path': path,
      'packageName': packageName,
    });
    if (map == null) throw const ApkException('This is not a valid APK file.');
    return ApkDetails.fromMap(map);
  }

  Future<List<String>> links(List<String> paths) async {
    final list = await _call<List<dynamic>>('links', {'paths': paths});
    return [for (final link in list ?? const []) '$link'];
  }

  Future<CodeDetails> code(List<String> paths) async {
    final map = await _call<Map<dynamic, dynamic>>('code', {'paths': paths});
    return CodeDetails.fromMap(map!);
  }

  /// The APK another app shared with this one, if there is one waiting.
  Future<ScanTarget?> takeSharedApk() async {
    final map = await _call<Map<dynamic, dynamic>>('takeSharedApk');
    if (map == null) return null;
    return ScanTarget.file(path: '${map['path']}', name: '${map['name']}');
  }

  /// The message or link another app shared with this one, if there is one waiting.
  Future<String?> takeSharedText() => _call<String>('takeSharedText');

  Future<T?> _call<T>(String method, [Map<String, Object?>? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (e) {
      throw ApkException(e.message ?? 'The package could not be read.');
    } on MissingPluginException {
      throw const ApkException('Scanning works on Android only.');
    }
  }
}
