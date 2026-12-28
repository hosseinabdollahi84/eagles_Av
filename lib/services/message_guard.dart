import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../analysis/url_check.dart';
import '../models/finding.dart';
import '../models/scan_report.dart';
import '../models/text_message.dart';

/// Reads text messages to find dangerous links. No link is ever opened and no message
/// leaves the phone.
class MessageGuard {
  static const _channel = MethodChannel('eagles/apk');

  /// Enough for years of links, and still quick.
  static const _limit = 1000;

  Future<bool> isAllowed() => _ask('messagesAllowed');

  /// Shows Android's permission question. False when the answer was no.
  Future<bool> allow() => _ask('allowMessages');

  /// The newest messages with a link in them.
  Future<List<TextMessage>> recent() async {
    final rows = await _channel.invokeListMethod<dynamic>('messages', {
      'limit': _limit,
    });
    return [
      for (final row in rows ?? const [])
        TextMessage.fromMap(row as Map<dynamic, dynamic>),
    ];
  }

  Future<bool> _ask(String method) async {
    try {
      return await _channel.invokeMethod<bool>(method) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

/// What a warning about [message] should say, or null when its links look fine.
({String title, String text})? warningFor(TextMessage message) {
  final worst = UrlCheck.checkMessage(
    message.body,
    sender: message.sender,
  ).firstOrNull;
  if (worst == null || worst.verdict == Verdict.safe) return null;
  final reason = worst.findings.firstWhere(
    (f) => f.severity.index >= Severity.medium.index,
  );
  final from = message.sender.isEmpty ? '' : ' from ${message.sender}';
  return (
    title: worst.verdict == Verdict.danger
        ? "Don't open the link$from"
        : 'Be careful with the link$from',
    text: '${reason.title}: ${worst.site}. ${reason.detail}',
  );
}

/// Android starts this without the app when a message with a link arrives.
@pragma('vm:entry-point')
Future<void> checkIncomingMessage() async {
  WidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('eagles/incoming');
  final map = await channel.invokeMapMethod<String, dynamic>('message');
  final warning = map == null ? null : warningFor(TextMessage.fromMap(map));
  await channel.invokeMethod<void>('done', {
    'title': warning?.title,
    'text': warning?.text,
  });
}
