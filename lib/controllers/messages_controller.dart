import 'package:get/get.dart';

import '../analysis/url_check.dart';
import '../models/scan_report.dart';
import '../models/text_message.dart';
import '../services/message_guard.dart';
import '../services/settings_service.dart';

/// A message with the reports for its links, the worst one first.
class CheckedMessage {
  const CheckedMessage(this.message, this.reports);

  final TextMessage message;
  final List<UrlReport> reports;

  UrlReport get worst => reports.first;
}

/// Checks every message that has a link in it, once the user allows that.
class MessagesController extends GetxController {
  final _guard = Get.find<MessageGuard>();
  final _settings = Get.find<SettingsService>();

  final isAllowed = false.obs;
  final isBusy = true.obs;

  /// The user said no, or Android didn't even ask.
  final wasDenied = false.obs;
  final checked = <CheckedMessage>[].obs;

  int count(Verdict verdict) =>
      checked.where((c) => c.worst.verdict == verdict).length;

  @override
  void onInit() {
    super.onInit();
    _start();
  }

  Future<void> _start() async {
    isAllowed.value = await _guard.isAllowed();
    if (isAllowed.value) await load();
    isBusy.value = false;
  }

  /// Asks for the permission, then checks the inbox and keeps watching new messages.
  Future<void> allow() async {
    isAllowed.value = await _guard.allow();
    wasDenied.value = !isAllowed.value;
    if (!isAllowed.value) return;
    await _settings.setWatchesMessages(true);
    await load();
  }

  Future<void> load() async {
    isBusy.value = true;
    final messages = await _guard.recent();
    final found = <CheckedMessage>[];
    for (final (index, message) in messages.indexed) {
      final reports = UrlCheck.checkMessage(
        message.body,
        sender: message.sender,
      );
      if (reports.isNotEmpty) found.add(CheckedMessage(message, reports));
      // Lets the screen draw while a large inbox is checked.
      if (index % 40 == 39) await Future<void>.delayed(Duration.zero);
    }
    // Messages come newest first, and stay so within one verdict.
    checked.assignAll([
      for (final verdict in Verdict.values.reversed)
        ...found.where((c) => c.worst.verdict == verdict),
    ]);
    isBusy.value = false;
  }
}
