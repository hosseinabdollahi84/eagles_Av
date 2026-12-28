import 'package:eagles/analysis/url_check.dart';
import 'package:eagles/models/finding.dart';
import 'package:eagles/models/scan_report.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  UrlReport check(String text, {String sender = ''}) =>
      UrlCheck.checkMessage(text, sender: sender).first;
  List<String> titles(String text, {String sender = ''}) => [
    for (final finding in check(text, sender: sender).findings) finding.title,
  ];

  group('finds links', () {
    List<String> hosts(String text) => [
      for (final uri in UrlCheck.extract(text)) uri.host,
    ];

    test('with and without a scheme, inside Persian text', () {
      expect(hosts('سلام https://a.example.org/x، بعد b.example.net/y.'), [
        'a.example.org',
        'b.example.net',
      ]);
      expect(hosts('لینک:shop.example.ir/pay'), ['shop.example.ir']);
      expect(hosts('(see www.example.org)'), ['www.example.org']);
    });

    test('but not in mail addresses, numbers or plain sentences', () {
      expect(hosts('mail me@example.org, 12.500 toman, v2.1'), isEmpty);
      expect(hosts('سلام خوبی؟ فردا ساعت 10.30 میام'), isEmpty);
    });
  });

  test('knows which part of an address counts', () {
    expect(UrlCheck.siteOf('sep.shaparak.ir'), 'shaparak.ir');
    expect(UrlCheck.siteOf('a.b.name.co.uk'), 'name.co.uk');
    expect(UrlCheck.siteOf('x.dept.gov.ir'), 'dept.gov.ir');
    expect(UrlCheck.siteOf('bank.ir.pay-now.top'), 'pay-now.top');
  });

  group('payment links', () {
    test('the real gateway is fine', () {
      final report = check(
        'https://sep.shaparak.ir/OnlinePG/SendToken?token=1',
      );
      expect(report.verdict, Verdict.safe);
      expect(report.findings.single.title, 'The real Shaparak gateway');
    });

    test('an imitation is dangerous', () {
      for (final link in [
        'https://shaparak.pay-sample.com/bill',
        'https://sep.shaparak.ir.sample-pay.xyz',
        'https://shaparaak.ir/pay',
        'https://shaparak-ir.com',
      ]) {
        expect(check(link).verdict, Verdict.danger, reason: link);
      }
    });

    test('a borrowed payment name needs a look', () {
      expect(check('https://www.zarinpal.com/pg/1').verdict, Verdict.safe);
      expect(
        check('https://zarinpal-pay.example.net').verdict,
        isNot(Verdict.safe),
      );
      expect(
        check('https://zarinpaal.example.net/pg').verdict,
        isNot(Verdict.safe),
      );
    });
  });

  group('messages', () {
    test('a fake court notice is dangerous', () {
      const text =
          'ابلاغیه: شکواییه‌ای علیه شما ثبت شد. مشاهده: '
          'http://sana-eblagh.sample.xyz/app.apk';
      final report = check(text, sender: '+989120000000');
      expect(report.verdict, Verdict.danger);
      expect(
        [for (final f in report.findings) f.title],
        containsAll([
          'Downloads an app directly',
          'Poses as an official service',
          'The message sets a bait',
          'Came from a private number',
        ]),
      );
    });

    test('the sender alone proves nothing', () {
      expect(
        check(
          'عکس‌ها: https://photos.example.org/a',
          sender: '09120000000',
        ).verdict,
        Verdict.safe,
      );
    });

    test('an ordinary shop or parcel message is fine', () {
      for (final text in [
        'سفارش شما ارسال شد. پیگیری: https://www.example.com/track/123',
        'Your code is 12345. https://example.org',
        'قبض موبایل: https://example.ir/bill?id=9',
        'https://sanandaj-news.com/a https://www.androidpayments.org',
        'سامانه ثنا: ابلاغیه جدید دارید. https://sana.adliran.ir',
        'قبض شما صادر شد: https://my.irancell.ir/bill',
        'رمز پویا 123456 خرید sep.shaparak.ir',
        'موقعیت من https://maps.app.goo.gl/abc',
      ]) {
        expect(check(text, sender: '100001').verdict, Verdict.safe);
      }
    });

    test('the worst link comes first', () {
      final reports = UrlCheck.checkMessage(
        'https://example.org https://shaparak.sample.com',
      );
      expect(reports.first.uri.host, 'shaparak.sample.com');
      expect(reports, hasLength(2));
    });
  });

  test('sees through address tricks', () {
    expect(
      titles('https://bank.ir@sample.net/login'),
      contains('Hides the real address'),
    );
    expect(
      titles('https://bank.ir.sample.net/login'),
      contains('Starts with the name of another site'),
    );
    expect(
      titles('http://203.0.113.9/x'),
      contains('Has no name, only numbers'),
    );
    expect(
      titles('https://xn--pple-43d.com'),
      contains('Uses look-alike letters'),
    );
    expect(titles('https://bit.ly/abc'), contains('Hides where it goes'));
    expect(
      titles('https://a1b2.ngrok-free.app'),
      contains('Runs on a temporary server'),
    );
  });

  test('broken or disguised addresses are still judged', () {
    for (final link in [
      'https://shaparak.sample.top/%D8',
      'https://shaparak.sample%FF.top/x',
      'https://a:p%FFw@shaparak.sample.top',
    ]) {
      expect(check(link).verdict, Verdict.danger, reason: link);
    }
    expect(UrlCheck.readable('/%D8%A7%D8%A8/%D8'), '/اب/%D8');
    // A slash or a direction mark must not rewrite what the user sees.
    expect(UrlCheck.readable('a.com%2F@b.com'), 'a.com%2F@b.com');
    expect(UrlCheck.readable('/%E2%80%AEx'), '/%E2%80%AEx');
  });

  test('VirusTotal can only make a link look worse', () {
    final fake = check('https://shaparak.sample.com');
    const clean = CloudResult(malicious: 0, total: 90);
    expect(fake.withCloud(clean).verdict, Verdict.danger);
    final fine = check('https://example.org');
    expect(
      fine.withCloud(const CloudResult(malicious: 5, total: 90)).verdict,
      Verdict.danger,
    );
    expect(
      fine.withCloud(clean).findings.map((f) => f.severity),
      everyElement(Severity.good),
    );
  });
}
