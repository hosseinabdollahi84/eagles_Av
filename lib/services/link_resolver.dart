import 'package:dio/dio.dart';

import '../analysis/url_check.dart';
import 'online_exception.dart';

/// Finds out where a short link leads without going there. It only asks the shortening
/// service, which answers with the address, and never contacts the site behind it.
class LinkResolver {
  const LinkResolver(this._dio);

  /// Some links hide behind two services. More than that is a game.
  static const _maxHops = 4;

  final Dio _dio;

  Future<Uri> resolve(Uri link) async {
    var current = link;
    for (var hop = 0; hop < _maxHops && UrlCheck.isShort(current); hop++) {
      final next = await _ask(current);
      if (next == null) break;
      current = next;
    }
    if (current == link) {
      throw const OnlineException("The short link didn't say where it goes.");
    }
    return current;
  }

  Future<Uri?> _ask(Uri link) async {
    try {
      final response = await _dio.getUri<String>(
        link.replace(scheme: 'https'),
        options: Options(
          followRedirects: false,
          responseType: ResponseType.plain,
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      final location = response.headers.value('location');
      return location == null ? null : link.resolve(location);
    } on DioException catch (e) {
      throw OnlineException.from(e, link.host);
    }
  }
}
