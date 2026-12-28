import 'package:eagles/analysis/link_rules.dart';
import 'package:eagles/models/finding.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<String> titles(List<String> links) => [
    for (final finding in LinkRules.check(links)) finding.title,
  ];

  test('ordinary links are not threats', () {
    final findings = LinkRules.check([
      'https://firebase.googleapis.com/v1/projects',
      'https://www.instagram.com/',
      'https://example.org/privacy',
    ]);
    expect(findings, hasLength(1));
    expect(findings.single.severity, Severity.good);
    expect(findings.single.detail, '3 links checked.');
  });

  test('a fake Shaparak page is critical and sets a floor', () {
    final finding = LinkRules.check(['https://shaparak.pay-ir.com/pay']).first;
    expect(finding.severity, Severity.critical);
    expect(finding.floor, greaterThanOrEqualTo(60));
    expect(finding.evidence, ['shaparak.pay-ir.com']);
  });

  test('the real gateway is a good sign', () {
    expect(
      titles(['https://sep.shaparak.ir/payment']),
      contains('Uses the real Shaparak gateway'),
    );
  });

  test('finds Telegram bots but not ordinary Telegram links', () {
    expect(
      titles(['https://api.telegram.org/bot123:abc/sendMessage']),
      contains('Sends data to a Telegram bot'),
    );
    expect(titles(['https://t.me/channel']), ['No suspicious links']);
  });

  test('flags public IP addresses and ignores local ones', () {
    expect(
      titles(['https://45.13.2.9:8080/gate']),
      contains('Connects to raw IP addresses'),
    );
    expect(
      titles([
        'https://192.168.1.1/',
        'https://10.0.0.2/',
        'https://127.0.0.1:8080/',
        'https://172.20.1.1/',
      ]),
      isNot(contains('Connects to raw IP addresses')),
    );
  });

  test('skips namespaces, templates and broken links', () {
    final findings = LinkRules.check([
      'http://schemas.android.com/apk/res/android',
      'http://www.w3.org/2000/svg',
      'https://%s/api',
      'https://',
      'http://localhost:3000',
      'https://[broken',
    ]);
    expect(findings.single.detail, 'The package contains no web links.');
  });

  test('plain HTTP is information, not a warning', () {
    final finding = LinkRules.check(['http://news.site.ir/feed']).last;
    expect(finding.severity, Severity.info);
    expect(finding.points, 0);
  });

  test('lists hosts once, sorted', () {
    expect(
      LinkRules.hosts(['https://b.com/1', 'https://a.com', 'https://b.com/2']),
      ['a.com', 'b.com'],
    );
  });
}
