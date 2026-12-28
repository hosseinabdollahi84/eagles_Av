/// "Just now", "16 min ago", "3 days ago", then a date.
String timeAgo(DateTime time, {DateTime? now}) {
  final passed = (now ?? DateTime.now()).difference(time);
  String ago(int count, String unit) =>
      '$count $unit${count == 1 ? '' : 's'} ago';

  if (passed.inMinutes < 1) return 'Just now';
  if (passed.inHours < 1) return '${passed.inMinutes} min ago';
  if (passed.inDays < 1) return ago(passed.inHours, 'hour');
  if (passed.inDays < 7) return ago(passed.inDays, 'day');
  String two(int value) => '$value'.padLeft(2, '0');
  return '${time.year}-${two(time.month)}-${two(time.day)}';
}

String fileSize(int bytes) {
  if (bytes < 1024 * 1024) return '${(bytes / 1024).ceil()} KB';
  final megabytes = bytes / (1024 * 1024);
  return '${megabytes.toStringAsFixed(megabytes < 10 ? 1 : 0)} MB';
}

String countOf(int count, String unit) =>
    '$count $unit${count == 1 ? '' : 's'}';
