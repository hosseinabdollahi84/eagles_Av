import 'dart:math';

import '../models/finding.dart';
import '../models/scan_report.dart';
import 'link_rules.dart';
import 'risk_engine.dart';
import 'shaparak_guard.dart';

/// What one link gives away before anyone opens it.
class UrlReport {
  const UrlReport({
    required this.uri,
    required this.site,
    required this.threat,
    required this.findings,
  });

  final Uri uri;

  /// The part of the address its owner had to register. The rest can say anything.
  final String site;
  final int threat;
  final List<Finding> findings;

  Verdict get verdict => RiskEngine.verdictFor(threat);

  UrlReport withCloud(CloudResult cloud) {
    final count = cloud.malicious;
    final finding = Finding(
      group: FindingGroup.cloud,
      severity: switch (count) {
        0 => Severity.good,
        1 => Severity.medium,
        _ => Severity.critical,
      },
      title: count == 0
          ? 'No engine flags this link'
          : '$count of ${cloud.total} engines flag it',
      detail: count == 0
          ? 'New phishing pages are often missing here for the first hours.'
          : 'VirusTotal knows this link.',
      floor: switch (count) {
        0 => 0,
        1 => RiskEngine.cautionFrom,
        _ => min(100, 75 + count),
      },
    );
    return UrlReport(
      uri: uri,
      site: site,
      threat: max(threat, finding.floor),
      findings: [...findings, finding]..sort(_worstFirst),
    );
  }
}

int _worstFirst(Finding a, Finding b) =>
    b.severity.index.compareTo(a.severity.index);

/// Judges links from messages. Works offline, from the address alone.
class UrlCheck {
  const UrlCheck._();

  static final _link = RegExp(
    r'''(?:https?://|www\.)[^\s<>"'«»]+|(?<![\w@.\-])(?:[a-z0-9\-]+\.)+[a-z]{2,18}(?::\d+)?(?:/[^\s<>"'«»]*)?(?![\w@])''',
    caseSensitive: false,
    unicode: true,
  );

  static const _shorteners = [
    'bit.ly',
    'tinyurl.com',
    't.co',
    'goo.gl',
    'is.gd',
    'cutt.ly',
    'rb.gy',
    'shorturl.at',
    'ow.ly',
    'yun.ir',
    'b2n.ir',
    'zaya.io',
  ];

  /// Google Maps shares places under this name, and nothing else goes there.
  static const _mapsHost = 'maps.app.goo.gl';

  /// Endings that cost next to nothing, so throwaway sites pile up there.
  static const _cheapEndings = [
    'xyz',
    'top',
    'click',
    'icu',
    'buzz',
    'cfd',
    'sbs',
    'cyou',
    'rest',
    'monster',
    'tk',
    'ml',
    'ga',
    'cf',
    'gq',
  ];

  /// Anyone can publish here in a minute, under a name of their choice.
  static const _freeHosts = [
    'web.app',
    'firebaseapp.com',
    'netlify.app',
    'vercel.app',
    'pages.dev',
    'workers.dev',
    'github.io',
    'blogspot.com',
    'weebly.com',
    'wixsite.com',
    '000webhostapp.com',
    'glitch.me',
    'repl.co',
    'onrender.com',
  ];

  /// Payment services with the address each one really uses.
  static const _payments = {
    'zarinpal': ['zarinpal.com'],
    'idpay': ['idpay.ir'],
    'zibal': ['zibal.ir'],
    'payping': ['payping.ir'],
    'paypal': ['paypal.com', 'paypal.me', 'paypalobjects.com'],
  };

  /// Names that fake court, benefit and bank pages put in their address.
  static const _baitNames = [
    'adliran',
    'eblagh',
    'edalat',
    'yaraneh',
    'hamrahbank',
    'bankmelli',
    'postiran',
  ];

  /// Short names, which also occur inside harmless words.
  static const _wholeBaitNames = ['sana', 'adl', 'yarane', 'mellat', 'saderat'];

  static const _baitWords = {
    'ابلاغیه': 'a court notice',
    'شکایت': 'a complaint against you',
    'شکواییه': 'a complaint against you',
    'پرونده': 'a legal case',
    'قضایی': 'a legal case',
    'یارانه': 'a benefit payment',
    'سهام عدالت': 'a benefit payment',
    'سوخت': 'a fuel quota',
    'برنده': 'a prize',
    'جایزه': 'a prize',
    'قرعه': 'a prize',
    'مسدود': 'a blocked account',
    'you have won': 'a prize',
    'prize': 'a prize',
    'suspended': 'a blocked account',
    'verify your': 'a blocked account',
    'unpaid': 'an unpaid bill',
    'lawsuit': 'a complaint against you',
  };

  /// Second-level endings under which people register names, such as "co.ir".
  static const _registries = {
    'co',
    'com',
    'net',
    'org',
    'gov',
    'ac',
    'sch',
    'id',
    'edu',
  };

  /// All links in a message, in order, each once.
  static List<Uri> extract(String text) {
    final found = <Uri>{};
    for (final match in _link.allMatches(text)) {
      final raw = match[0]!.replaceFirst(RegExp(r'[.,;:!?)\]}،؛؟]+$'), '');
      final uri = Uri.tryParse(
        raw.toLowerCase().startsWith('http') ? raw : 'http://$raw',
      );
      if (uri != null && uri.host.contains('.')) found.add(uri);
    }
    return found.toList();
  }

  static final _encodedLetters = RegExp(
    r'(?:%[89A-F][0-9A-F])+',
    caseSensitive: false,
  );
  static final _invisible = RegExp(r'[\p{C}\p{Z}]', unicode: true);

  /// Shows Persian and other letters, which arrive percent-encoded from [Uri]. Broken text and
  /// invisible characters stay encoded, so an address can neither break nor disguise itself.
  static String readable(String text) =>
      text.replaceAllMapped(_encodedLetters, (match) {
        try {
          final letters = Uri.decodeComponent(match[0]!);
          return _invisible.hasMatch(letters) ? match[0]! : letters;
        } on FormatException {
          return match[0]!;
        }
      });

  static bool isShort(Uri uri) =>
      LinkRules.isWithin(uri.host, _shorteners) && uri.host != _mapsHost;

  /// The worst report for the links in one message comes first.
  static List<UrlReport> checkMessage(String text, {String sender = ''}) => [
    for (final uri in extract(text)) check(uri, message: text, sender: sender),
  ]..sort((a, b) => b.threat.compareTo(a.threat));

  /// Judges [uri]. The [message] around it and its [sender] can add to the suspicion.
  static UrlReport check(Uri uri, {String message = '', String sender = ''}) {
    final host = readable(uri.host).toLowerCase();
    final isAddress = LinkRules.isPublicAddress(host);
    final site = isAddress ? host : siteOf(host);
    final labels = host.split('.');
    final ending = labels.last;
    final shaparak = ShaparakGuard.check(host);
    final isOfficial = shaparak == ShaparakStatus.official;
    final words = host.split(RegExp(r'[.\-_]'));
    final bait = [
      ..._baitNames.where(host.contains),
      ..._wholeBaitNames.where(words.contains),
    ].firstOrNull;
    final isCheap = _cheapEndings.contains(ending);
    final isFree = LinkRules.isWithin(host, _freeHosts);
    final hidesTarget = isShort(uri);
    final payment = _payments.entries
        .where((e) => words.any((word) => _isNamed(word, e.key)))
        .firstOrNull;
    final poses = payment != null && !LinkRules.isWithin(host, payment.value);
    final lure = isOfficial ? null : _lureIn(message, uri);

    final findings = [
      if (shaparak == ShaparakStatus.fake)
        const Finding(
          group: FindingGroup.links,
          severity: Severity.critical,
          title: 'Fake Shaparak payment page',
          detail:
              'The real gateway always ends in shaparak.ir. This one only looks '
              'like it. Never enter card details there.',
          points: 60,
          floor: 90,
        ),
      if (poses)
        Finding(
          group: FindingGroup.links,
          severity: Severity.high,
          title: 'Uses the name of a payment service',
          detail: 'The address we know for it is ${payment.value.first}.',
          points: 45,
        ),
      if (uri.path.toLowerCase().endsWith('.apk'))
        const Finding(
          group: FindingGroup.links,
          severity: Severity.high,
          title: 'Downloads an app directly',
          detail:
              'Fake court and benefit messages spread SMS stealers this way. '
              'Banks and offices never send an app by message.',
          points: 45,
        ),
      if (uri.userInfo.isNotEmpty)
        Finding(
          group: FindingGroup.links,
          severity: Severity.high,
          title: 'Hides the real address',
          detail:
              'Everything before the @ is decoration. The link really opens '
              '$site.',
          points: 45,
        ),
      if (isAddress)
        const Finding(
          group: FindingGroup.links,
          severity: Severity.high,
          title: 'Has no name, only numbers',
          detail: 'Honest sites use a domain name that says who they are.',
          points: 35,
        ),
      if (_looksForeign(host))
        const Finding(
          group: FindingGroup.links,
          severity: Severity.high,
          title: 'Uses look-alike letters',
          detail:
              'Some letters come from another alphabet, to pass for a site you '
              'know.',
          points: 35,
        ),
      if (_carriesOtherDomain(host, site))
        Finding(
          group: FindingGroup.links,
          severity: Severity.high,
          title: 'Starts with the name of another site',
          detail: 'Only the end counts, and that is $site.',
          points: 40,
        ),
      if (bait != null && !isOfficial && ending != 'ir')
        Finding(
          group: FindingGroup.links,
          severity: Severity.high,
          title: 'Poses as an official service',
          detail:
              'It has "$bait" in its name but is not an Iranian .ir address.',
          points: 40,
        ),
      if (LinkRules.isWithin(host, LinkRules.temporaryHosts))
        const Finding(
          group: FindingGroup.links,
          severity: Severity.high,
          title: 'Runs on a temporary server',
          detail: 'A free tunnel or dynamic address, gone within hours.',
          points: 35,
        ),
      if (hidesTarget)
        const Finding(
          group: FindingGroup.links,
          severity: Severity.medium,
          title: 'Hides where it goes',
          detail:
              'A short link can lead anywhere. Ask the sender for the full '
              'address.',
          points: 30,
        ),
      if (lure != null)
        Finding(
          group: FindingGroup.links,
          severity: Severity.medium,
          title: 'The message sets a bait',
          detail:
              'It talks about $lure. Open the real site yourself instead of '
              'tapping the link.',
          points: 25,
        ),
      if (lure != null && _isPrivateNumber(sender))
        const Finding(
          group: FindingGroup.links,
          severity: Severity.high,
          title: 'Came from a private number',
          detail: "Courts, banks and offices don't write from a mobile number.",
          points: 25,
        ),
      if (isFree)
        const Finding(
          group: FindingGroup.links,
          severity: Severity.medium,
          title: 'Made with a free site builder',
          detail: 'Anyone can put a page there under any name.',
          points: 18,
        ),
      if (isCheap)
        Finding(
          group: FindingGroup.links,
          severity: Severity.medium,
          title: 'Uses a throwaway ending',
          detail:
              'Addresses in .$ending cost almost nothing and are often '
              'abused.',
          points: 18,
        ),
      if (uri.scheme == 'http' && !isAddress)
        const Finding(
          group: FindingGroup.links,
          severity: Severity.low,
          title: 'Not encrypted',
          detail: 'Never type a password or card number on this page.',
          points: 8,
        ),
    ];
    if (findings.every((f) => f.severity.index <= Severity.low.index)) {
      findings.insert(
        0,
        isOfficial
            ? const Finding(
                group: FindingGroup.links,
                severity: Severity.good,
                title: 'The real Shaparak gateway',
                detail: 'The address ends in shaparak.ir.',
              )
            : const Finding(
                group: FindingGroup.links,
                severity: Severity.good,
                title: 'The address shows no tricks',
                detail:
                    'That says nothing about the page itself, so stay careful '
                    'with passwords.',
              ),
      );
    }

    final points = findings.fold(0, (sum, f) => sum + f.points);
    final floor = findings.fold(0, (value, f) => max(value, f.floor));
    return UrlReport(
      uri: uri,
      site: site,
      threat: max(points, floor).clamp(0, 100),
      findings: findings..sort(_worstFirst),
    );
  }

  /// "sep.shaparak.ir" belongs to "shaparak.ir", "shop.name.co.uk" to "name.co.uk".
  static String siteOf(String host) {
    final labels = host.split('.');
    if (labels.length <= 2) return host;
    final hasRegistry =
        labels.last.length == 2 &&
        _registries.contains(labels[labels.length - 2]);
    return labels.sublist(labels.length - (hasRegistry ? 3 : 2)).join('.');
  }

  /// "bank.ir.pay-now.top" carries "bank.ir" in front of the site it belongs to.
  static bool _carriesOtherDomain(String host, String site) {
    if (host == site) return false;
    final front = host.substring(0, host.length - site.length - 1).split('.');
    return front.length > 1 &&
        const {'com', 'ir', 'org', 'net', 'gov'}.contains(front.last);
  }

  /// "zarinpal-shop" uses the name, and "zarinpaal" hopes nobody notices. Short names are
  /// too close to other honest ones to look for typos.
  static bool _isNamed(String word, String service) =>
      word.startsWith(service) ||
      service.length > 6 && ShaparakGuard.isOneTypoAway(word, service);

  /// Iranian mobile numbers, with or without the country code.
  static bool _isPrivateNumber(String sender) => RegExp(
    r'^(?:\+98|0098|0)?9\d{9}$',
  ).hasMatch(sender.replaceAll(RegExp(r'[\s\-]'), ''));

  static bool _looksForeign(String host) =>
      host.split('.').any((label) => label.startsWith('xn--')) ||
      RegExp(r'[^\x00-\x7F]|%').hasMatch(host);

  static String? _lureIn(String message, Uri uri) {
    final words = message.toLowerCase().replaceAll('$uri'.toLowerCase(), '');
    for (final MapEntry(:key, :value) in _baitWords.entries) {
      if (words.contains(key)) return value;
    }
    return null;
  }
}
