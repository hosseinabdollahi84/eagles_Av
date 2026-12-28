import 'dart:typed_data';

/// Where an app came from, which decides how far its permissions are trusted.
enum Origin { store, preinstalled, sideloaded, file }

class Fingerprint {
  const Fingerprint({required this.sha256, required this.size});

  final String sha256;
  final int size;
}

/// What the manifest and the package manager say about an app.
class ApkDetails {
  const ApkDetails({
    required this.appName,
    required this.packageName,
    this.version = '',
    this.permissions = const [],
    this.bindings = const [],
    this.targetSdk = 0,
    this.isDebuggable = false,
    this.isSystem = false,
    this.isLaunchable,
    this.isSmsApp = false,
    this.signer,
    this.installer,
    this.icon,
  });

  final String appName;
  final String packageName;
  final String version;
  final List<String> permissions;

  /// Permissions that guard the app's own services and receivers. Accessibility and
  /// device admin access only show up here, never in [permissions].
  final List<String> bindings;
  final int targetSdk;
  final bool isDebuggable;
  final bool isSystem;

  /// Null for an APK file, because Android only knows this for installed apps.
  final bool? isLaunchable;

  /// The app the user picked for messages.
  final bool isSmsApp;
  final String? signer;
  final String? installer;
  final Uint8List? icon;

  bool get hasDebugCertificate => signer?.contains('CN=Android Debug') ?? false;

  factory ApkDetails.fromMap(Map<dynamic, dynamic> map) => ApkDetails(
    appName: map['appName'] as String? ?? '',
    packageName: map['packageName'] as String? ?? '',
    version: map['version'] as String? ?? '',
    permissions: _strings(map['permissions']),
    bindings: _strings(map['bindings']),
    targetSdk: map['targetSdk'] as int? ?? 0,
    isDebuggable: map['debuggable'] as bool? ?? false,
    isSystem: map['system'] as bool? ?? false,
    isLaunchable: map['launchable'] as bool?,
    isSmsApp: map['smsApp'] as bool? ?? false,
    signer: map['signer'] as String?,
    installer: map['installer'] as String?,
    icon: map['icon'] as Uint8List?,
  );
}

/// What the executable parts of the package look like.
class CodeDetails {
  const CodeDetails({
    required this.dexCount,
    required this.dexEntropy,
    this.packers = const [],
    this.embedded = const [],
  });

  final int dexCount;
  final double dexEntropy;
  final List<String> packers;
  final List<String> embedded;

  factory CodeDetails.fromMap(Map<dynamic, dynamic> map) => CodeDetails(
    dexCount: map['dexCount'] as int? ?? 0,
    dexEntropy: (map['dexEntropy'] as num? ?? 0).toDouble(),
    packers: _strings(map['packers']),
    embedded: _strings(map['embedded']),
  );
}

/// The app or file a scan is about.
class ScanTarget {
  const ScanTarget.installed({
    required String this.packageName,
    required this.name,
  }) : path = null;

  const ScanTarget.file({required String this.path, required this.name})
    : packageName = null;

  final String? packageName;
  final String? path;
  final String name;

  bool get isInstalled => packageName != null;
}

List<String> _strings(Object? value) =>
    value is List ? [for (final item in value) '$item'] : const [];
