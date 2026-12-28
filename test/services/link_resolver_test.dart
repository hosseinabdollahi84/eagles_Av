import 'package:dio/dio.dart';
import 'package:eagles/services/link_resolver.dart';
import 'package:eagles/services/online_exception.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers each host with a redirect, and remembers which hosts were asked.
class _Redirects extends Interceptor {
  _Redirects(this.targets);

  final Map<String, String> targets;
  final asked = <String>[];

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    asked.add(options.uri.host);
    final target = targets[options.uri.host];
    handler.resolve(
      Response<String>(
        requestOptions: options,
        statusCode: target == null ? 200 : 301,
        headers: Headers.fromMap({
          if (target != null) 'location': [target],
        }),
      ),
    );
  }
}

void main() {
  Future<(Uri, List<String>)> resolve(
    String link,
    Map<String, String> targets,
  ) async {
    final redirects = _Redirects(targets);
    final dio = Dio()..interceptors.add(redirects);
    final target = await LinkResolver(dio).resolve(Uri.parse(link));
    return (target, redirects.asked);
  }

  test('never contacts the site behind a short link', () async {
    final (target, asked) = await resolve('https://bit.ly/a', {
      'bit.ly': 'https://is.gd/b',
      'is.gd': 'https://shaparak.sample.top/pay',
      'shaparak.sample.top': 'https://worse.sample.net',
    });
    expect('$target', 'https://shaparak.sample.top/pay');
    expect(asked, ['bit.ly', 'is.gd']);
  });

  test('says so when the service gives no address', () {
    expect(
      () => resolve('https://bit.ly/a', {}),
      throwsA(isA<OnlineException>()),
    );
  });
}
