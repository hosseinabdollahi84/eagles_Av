/// A text message from the inbox.
class TextMessage {
  const TextMessage({required this.sender, required this.body, this.date});

  final String sender;
  final String body;
  final DateTime? date;

  factory TextMessage.fromMap(Map<dynamic, dynamic> map) {
    final date = map['date'] as int?;
    return TextMessage(
      sender: '${map['sender'] ?? ''}',
      body: '${map['body'] ?? ''}',
      date: date == null ? null : DateTime.fromMillisecondsSinceEpoch(date),
    );
  }
}
