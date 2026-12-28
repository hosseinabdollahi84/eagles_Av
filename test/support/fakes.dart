import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:eagles/models/apk_details.dart';
import 'package:eagles/models/finding.dart';
import 'package:eagles/models/scan_report.dart';
import 'package:eagles/services/apk_inspector.dart';
import 'package:eagles/models/app_access.dart';
import 'package:eagles/models/phone_status.dart';
import 'package:eagles/models/text_message.dart';
import 'package:eagles/services/app_catalog.dart';
import 'package:eagles/services/message_guard.dart';
import 'package:eagles/services/phone_guard.dart';

/// An app with nothing special about it. Tests change what they need.
ApkDetails app({
  String name = 'Pocket Torch',
  String packageName = 'dev.sample.torch',
  List<String> permissions = const [],
  List<String> bindings = const [],
  String? installer,
  bool isSystem = false,
  bool? isLaunchable = true,
  bool isSmsApp = false,
  bool isDebuggable = false,
  int targetSdk = 34,
  String? signer = 'CN=Sample',
}) => ApkDetails(
  appName: name,
  packageName: packageName,
  version: '1.4.0',
  permissions: [for (final p in permissions) 'android.permission.$p'],
  bindings: [for (final b in bindings) 'android.permission.$b'],
  installer: installer,
  isSystem: isSystem,
  isLaunchable: isLaunchable,
  isSmsApp: isSmsApp,
  isDebuggable: isDebuggable,
  targetSdk: targetSdk,
  signer: signer,
);

ScanReport report({
  String name = 'Pocket Torch',
  String packageName = 'dev.sample.torch',
  String sha256 = 'aa11',
  Origin origin = Origin.store,
  Verdict verdict = Verdict.safe,
  int threat = 8,
  List<Finding> findings = const [],
  CloudResult? cloud,
  AssistantResult? assistant,
  DateTime? scannedAt,
}) => ScanReport(
  appName: name,
  packageName: packageName,
  version: '1.4.0',
  sha256: sha256,
  size: 4200000,
  scannedAt: scannedAt ?? DateTime(2026, 12, 1, 12),
  origin: origin,
  threat: threat,
  verdict: verdict,
  findings: findings,
  checks: {
    Check.device: const CheckResult(CheckStatus.done),
    Check.virusTotal: cloud == null
        ? const CheckResult(CheckStatus.skipped, 'No API key set')
        : const CheckResult(CheckStatus.done),
    Check.assistant: assistant == null
        ? const CheckResult(CheckStatus.skipped, 'No API key set')
        : const CheckResult(CheckStatus.done),
  },
  cloud: cloud,
  assistant: assistant,
);

class FakeInspector extends ApkInspector {
  FakeInspector({
    this.apps = const {},
    this.linksByPath = const {},
    this.codeDetails = const CodeDetails(dexCount: 1, dexEntropy: 6.1),
  });

  /// Package name or file path to its details.
  final Map<String, ApkDetails> apps;
  final Map<String, List<String>> linksByPath;
  final CodeDetails codeDetails;

  bool canUnpack = true;

  /// Holds every scan until it completes.
  Completer<void>? gate;
  Object? failure;
  ScanTarget? shared;
  String? sharedText;

  @override
  Future<List<String>> locate(String packageName) async => [packageName];

  @override
  Future<Fingerprint> fingerprint(String path) async =>
      Fingerprint(sha256: 'sha-$path', size: 1000);

  @override
  Future<ApkDetails> details(String path, {String? packageName}) async {
    await gate?.future;
    if (failure != null) throw failure!;
    return apps[path] ?? app(packageName: path);
  }

  @override
  Future<List<String>> links(List<String> paths) async {
    if (!canUnpack) throw const ApkException('zip error');
    return linksByPath[paths.first] ?? const [];
  }

  @override
  Future<CodeDetails> code(List<String> paths) async {
    if (!canUnpack) throw const ApkException('zip error');
    return codeDetails;
  }

  @override
  Future<ScanTarget?> takeSharedApk() async {
    final target = shared;
    shared = null;
    return target;
  }

  @override
  Future<String?> takeSharedText() async {
    final text = sharedText;
    sharedText = null;
    return text;
  }
}

class FakePhoneGuard extends PhoneGuard {
  FakePhoneGuard({
    this.phone,
    this.apps = const [],
    Map<String, DateTime> changed = const {},
  }) : changed = {...changed};

  PhoneStatus? phone;
  List<AppAccess> apps;
  final Map<String, DateTime> changed;
  final opened = <String>[];
  final shared = <String>[];

  @override
  Future<PhoneStatus?> status() async => phone;

  @override
  Future<List<AppAccess>> access() async => apps;

  @override
  Future<Map<String, DateTime>> changes() async => changed;

  @override
  Future<void> openSettings(String kind, {String? packageName}) async =>
      opened.add(packageName == null ? kind : '$kind $packageName');

  @override
  Future<void> share(String text) async => shared.add(text);
}

class FakeMessageGuard extends MessageGuard {
  FakeMessageGuard({this.messages = const [], this.answer = true});

  List<TextMessage> messages;

  /// What the user says to Android's question.
  bool answer;
  bool allowed = false;

  @override
  Future<bool> isAllowed() async => allowed;

  @override
  Future<bool> allow() async => allowed = answer;

  @override
  Future<List<TextMessage>> recent() async => messages;
}

class FakeCatalog extends AppCatalog {
  FakeCatalog([this.apps = const []]);

  List<InstalledApp> apps;
  final removed = <String>{};
  final uninstallRequests = <String>[];

  @override
  Future<List<InstalledApp>> load({bool includeSystem = false}) async => apps;

  @override
  Future<Uint8List?> icon(String packageName) async => null;

  @override
  Future<bool> isInstalled(String packageName) async =>
      !removed.contains(packageName);

  @override
  Future<void> uninstall(String packageName) async =>
      uninstallRequests.add(packageName);
}

/// Answers requests from a script instead of the network.
class FakeServer implements HttpClientAdapter {
  FakeServer(this.answer);

  /// Returns a status code and a JSON body.
  final (int, Object) Function(RequestOptions request) answer;
  final requests = <RequestOptions>[];

  Dio get dio => Dio()..httpClientAdapter = this;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await requestStream?.drain<void>();
    requests.add(options);
    final (status, body) = answer(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
