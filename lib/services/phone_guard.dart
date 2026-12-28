import 'package:flutter/services.dart';

import '../models/app_access.dart';
import '../models/phone_status.dart';

/// Asks Android about the phone's settings and what its apps are allowed to do.
/// Everything here is null or empty where Android can't answer.
class PhoneGuard {
  static const _channel = MethodChannel('eagles/apk');

  Future<PhoneStatus?> status() async {
    final map = await _call<Map<dynamic, dynamic>>('phone');
    return map == null ? null : PhoneStatus.fromMap(map);
  }

  Future<List<AppAccess>> access() async => [
    for (final item in await _call<List<dynamic>>('access') ?? const [])
      AppAccess.fromMap(item as Map<dynamic, dynamic>),
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  /// Package names of installed apps with the time each one last changed.
  Future<Map<String, DateTime>> changes() async => {
    for (final MapEntry(:key, :value)
        in (await _call<Map<dynamic, dynamic>>('changes') ?? const {}).entries)
      '$key': DateTime.fromMillisecondsSinceEpoch(value as int),
  };

  Future<void> openSettings(String kind, {String? packageName}) =>
      _call<void>('openSettings', {'kind': kind, 'packageName': packageName});

  Future<void> share(String text) => _call<void>('share', {'text': text});

  Future<T?> _call<T>(String method, [Map<String, Object?>? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
