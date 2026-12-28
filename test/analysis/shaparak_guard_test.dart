import 'package:eagles/analysis/shaparak_guard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void expectStatus(ShaparakStatus status, List<String> hosts) {
    for (final host in hosts) {
      expect(ShaparakGuard.check(host), status, reason: host);
    }
  }

  test('accepts the real gateway and its subdomains', () {
    expectStatus(ShaparakStatus.official, [
      'shaparak.ir',
      'sep.shaparak.ir',
      'bpm.shaparak.ir',
      'SEP.SHAPARAK.IR',
    ]);
  });

  test('catches domains that only contain the name', () {
    expectStatus(ShaparakStatus.fake, [
      'shaparak.ir.pay-secure.com',
      'shaparak.com',
      'myshaparak.ir',
      'sep-shaparak.ir',
    ]);
  });

  test('catches typos and look-alike characters', () {
    expectStatus(ShaparakStatus.fake, [
      'shaprak.ir',
      'shaaparak.ir',
      'shapaark.ir',
      'shapark.ir',
      'sh4parak.ir',
      '5haparak.ir',
      'shaparak1.ir',
      'shprk.ir',
    ]);
  });

  test('leaves ordinary sites alone', () {
    expectStatus(ShaparakStatus.unrelated, [
      'google.com',
      'api.telegram.org',
      'sharak.ir',
      'digikala.com',
      'shapes.dev',
      '',
    ]);
  });
}
