import 'dart:typed_data';

import 'package:installed_apps/installed_apps.dart';

class InstalledApp {
  const InstalledApp({
    required this.name,
    required this.packageName,
    required this.version,
  });

  final String name;
  final String packageName;
  final String version;
}

/// The apps on this phone.
class AppCatalog {
  static const _self = 'com.example.eagles';

  final _icons = <String, Future<Uint8List?>>{};

  Future<List<InstalledApp>> load({bool includeSystem = false}) async {
    final apps = await InstalledApps.getInstalledApps(
      excludeSystemApps: !includeSystem,
      // Spyware hides its icon, so apps without one matter most.
      excludeNonLaunchableApps: false,
    );
    return [
      for (final app in apps)
        if (app.packageName != _self)
          InstalledApp(
            name: app.name.trim().isEmpty ? app.packageName : app.name.trim(),
            packageName: app.packageName,
            version: app.versionName,
          ),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// Icons load one by one as rows appear, then stay in memory.
  Future<Uint8List?> icon(String packageName) => _icons.putIfAbsent(
    packageName,
    () async => (await InstalledApps.getAppInfo(packageName))?.icon,
  );

  Future<bool> isInstalled(String packageName) async =>
      await InstalledApps.isAppInstalled(packageName) ?? true;

  Future<void> uninstall(String packageName) =>
      InstalledApps.uninstallApp(packageName);

  void openSettings(String packageName) =>
      InstalledApps.openSettings(packageName);
}
