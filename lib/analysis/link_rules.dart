import '../models/finding.dart';
import 'shaparak_guard.dart';

/// Looks for addresses inside the package that only make sense in malware.
class LinkRules {
  const LinkRules._();

  /// Namespaces and documentation links that nearly every app contains.
  static const _noise = [
    'schemas.android.com',
    'schemas.microsoft.com',
    'schemas.xmlsoap.org',
    'www.w3.org',
    'ns.adobe.com',
    'xmlpull.org',
    'xml.org',
    'apache.org',
    'example.com',
    'localhost',
  ];

  /// Free tunnels and dynamic DNS, common for throwaway command servers.
  static const temporaryHosts = [
    'ngrok.io',
    'ngrok.app',
    'ngrok-free.app',
    'ngrok-free.dev',
    'trycloudflare.com',
    'serveo.net',
    'loca.lt',
    'duckdns.org',
    'ddns.net',
    'no-ip.org',
    'hopto.org',
    'zapto.org',
  ];

  /// True when the app can post to a Telegram bot or a Discord webhook.
  static bool reportsToChat(List<String> links) => links
      .map(Uri.tryParse)
      .nonNulls
      .any((uri) => _isBot(uri) || _isWebhook(uri));

  static bool _isBot(Uri uri) =>
      uri.host == 'api.telegram.org' && uri.path.startsWith('/bot');

  static bool _isWebhook(Uri uri) =>
      isWithin(uri.host, const ['discord.com', 'discordapp.com']) &&
      uri.path.startsWith('/api/webhooks');

  static List<Finding> check(Iterable<String> links) {
    final uris = <Uri>{for (final link in links) ?_parse(link)};
    final fakes = <String>{};
    final bots = <String>{};
    final webhooks = <String>{};
    final tunnels = <String>{};
    final addresses = <String>{};
    final lookAlikes = <String>{};
    final plain = <String>{};
    var usesShaparak = false;

    for (final uri in uris) {
      final host = uri.host;
      switch (ShaparakGuard.check(host)) {
        case ShaparakStatus.fake:
          fakes.add(host);
          continue;
        case ShaparakStatus.official:
          usesShaparak = true;
        case ShaparakStatus.unrelated:
      }
      if (_isBot(uri)) {
        bots.add('$host/bot…');
      } else if (_isWebhook(uri)) {
        webhooks.add('$host/api/webhooks');
      } else if (isWithin(host, temporaryHosts)) {
        tunnels.add(host);
      } else if (isPublicAddress(host)) {
        addresses.add(uri.hasPort ? '$host:${uri.port}' : host);
      } else if (host.split('.').any((label) => label.startsWith('xn--'))) {
        lookAlikes.add(host);
      }
      if (uri.scheme == 'http') plain.add(host);
    }

    final findings = [
      if (fakes.isNotEmpty)
        Finding(
          group: FindingGroup.links,
          severity: Severity.critical,
          title: 'Fake Shaparak payment page',
          detail:
              'It imitates the Shaparak gateway to collect card numbers and '
              'PINs. Never enter card details in this app.',
          evidence: _some(fakes),
          points: 60,
          floor: 75,
        ),
      if (bots.isNotEmpty)
        Finding(
          group: FindingGroup.links,
          severity: Severity.high,
          title: 'Sends data to a Telegram bot',
          detail:
              'SMS stealers use a bot like this to forward your bank codes.',
          evidence: _some(bots),
          points: 22,
        ),
      if (webhooks.isNotEmpty)
        Finding(
          group: FindingGroup.links,
          severity: Severity.high,
          title: 'Sends data to a Discord webhook',
          detail: 'A common way to collect stolen data for free.',
          evidence: _some(webhooks),
          points: 18,
        ),
      if (tunnels.isNotEmpty)
        Finding(
          group: FindingGroup.links,
          severity: Severity.medium,
          title: 'Talks to a temporary server',
          detail:
              'A free tunnel or dynamic address, which can vanish within hours.',
          evidence: _some(tunnels),
          points: 14,
        ),
      if (addresses.isNotEmpty)
        Finding(
          group: FindingGroup.links,
          severity: Severity.medium,
          title: 'Connects to raw IP addresses',
          detail: 'There is no domain name that says who runs the server.',
          evidence: _some(addresses),
          points: addresses.length > 1 ? 12 : 8,
        ),
      if (lookAlikes.isNotEmpty)
        Finding(
          group: FindingGroup.links,
          severity: Severity.low,
          title: 'Domains with special characters',
          detail: 'They may be written to look like another site.',
          evidence: _some(lookAlikes),
          points: 5,
        ),
    ];

    return [
      ...findings,
      if (findings.isEmpty)
        Finding(
          group: FindingGroup.links,
          severity: Severity.good,
          title: 'No suspicious links',
          detail: uris.isEmpty
              ? 'The package contains no web links.'
              : '${uris.length} ${uris.length == 1 ? 'link' : 'links'} checked.',
        ),
      if (usesShaparak && fakes.isEmpty)
        const Finding(
          group: FindingGroup.links,
          severity: Severity.good,
          title: 'Uses the real Shaparak gateway',
          detail: 'Payment links point to shaparak.ir.',
        ),
      if (plain.isNotEmpty)
        Finding(
          group: FindingGroup.links,
          severity: Severity.info,
          title: 'Some links are not encrypted',
          detail: 'Others on the same network can read what goes over them.',
          evidence: _some(plain),
        ),
    ];
  }

  /// The hosts worth showing to a person or an assistant, without the noise.
  static List<String> hosts(Iterable<String> links) =>
      {for (final link in links) ?_parse(link)?.host}.toList()..sort();

  static Uri? _parse(String link) {
    final uri = Uri.tryParse(link);
    if (uri == null) return null;
    final host = uri.host;
    final isRealHost = RegExp(r'^[a-z0-9.\-_]+\.[a-z0-9\-]+$').hasMatch(host);
    return isRealHost && !isWithin(host, _noise) ? uri : null;
  }

  static bool isWithin(String host, List<String> domains) =>
      domains.any((domain) => host == domain || host.endsWith('.$domain'));

  static bool isPublicAddress(String host) {
    final parts = host.split('.').map(int.tryParse).toList();
    if (parts.length != 4 || parts.any((p) => p == null || p > 255)) {
      return false;
    }
    final [a!, b!, _, _] = parts;
    final isLocal =
        a == 0 ||
        a == 10 ||
        a == 127 ||
        a >= 224 ||
        (a == 169 && b == 254) ||
        (a == 172 && b >= 16 && b <= 31) ||
        (a == 192 && b == 168);
    return !isLocal;
  }

  static List<String> _some(Set<String> items) => [
    ...items.take(3),
    if (items.length > 3) 'and ${items.length - 3} more',
  ];
}
