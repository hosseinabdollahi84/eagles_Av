import 'package:dio/dio.dart';

/// A failed online check, with a message that says what to do about it.
class OnlineException implements Exception {
  const OnlineException(this.message);

  final String message;

  factory OnlineException.from(DioException error, String service) {
    final message = switch (error.response?.statusCode) {
      400 || 401 || 403 => '$service rejected the API key.',
      413 => 'The file is too large for $service.',
      429 => '$service quota is used up. Try again later.',
      final int code when code >= 500 => '$service is having problems.',
      final int code => '$service answered with error $code.',
      null => "Couldn't reach $service. Check your connection.",
    };
    return OnlineException(message);
  }

  @override
  String toString() => message;
}
