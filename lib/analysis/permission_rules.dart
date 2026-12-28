import '../models/apk_details.dart';
import '../models/finding.dart';

class _Rule {
  const _Rule(this.severity, this.points, this.title, this.detail);

  final Severity severity;
  final int points;
  final String title;
  final String detail;
}

/// Turns requested permissions into plain-language findings.
class PermissionRules {
  const PermissionRules._();

  static const _accessibility = 'BIND_ACCESSIBILITY_SERVICE';
  static const _deviceAdmin = 'BIND_DEVICE_ADMIN';
  static const _overlay = 'SYSTEM_ALERT_WINDOW';
  static const _readsSms = {'READ_SMS', 'RECEIVE_SMS'};
  static const _sms = {..._readsSms, 'SEND_SMS'};

  /// Guards a service that every app made for SMS must have.
  static const _smsAppService = 'SEND_RESPOND_VIA_MESSAGE';
  static const _installsApps = {'REQUEST_INSTALL_PACKAGES', 'INSTALL_PACKAGES'};

  static const _rules = {
    _accessibility: _Rule(
      Severity.high,
      22,
      'Can control the whole screen',
      'Accessibility access lets it read what you type and tap for you.',
    ),
    _deviceAdmin: _Rule(
      Severity.high,
      18,
      'Can become a device admin',
      'An admin app can lock the phone and is hard to uninstall.',
    ),
    'BIND_NOTIFICATION_LISTENER_SERVICE': _Rule(
      Severity.medium,
      12,
      'Can read your notifications',
      'This includes messages and one-time codes.',
    ),
    'READ_SMS': _Rule(
      Severity.high,
      12,
      'Can read your messages',
      'Bank codes arrive by SMS.',
    ),
    'RECEIVE_SMS': _Rule(
      Severity.high,
      12,
      'Sees new messages as they arrive',
      'It can catch a bank code before you do.',
    ),
    'SEND_SMS': _Rule(
      Severity.high,
      12,
      'Can send messages',
      'It can text paid numbers or spread itself to your contacts.',
    ),
    _overlay: _Rule(
      Severity.medium,
      10,
      'Can draw over other apps',
      'A fake login page can cover a real one.',
    ),
    'INSTALL_PACKAGES': _Rule(
      Severity.high,
      12,
      'Can install apps silently',
      'Only system apps normally hold this.',
    ),
    'REQUEST_INSTALL_PACKAGES': _Rule(
      Severity.medium,
      8,
      'Can ask to install other apps',
      'Fine for a store or browser, unusual elsewhere.',
    ),
    'READ_CALL_LOG': _Rule(
      Severity.medium,
      8,
      'Can read your call history',
      'It sees who you called and when.',
    ),
    'PROCESS_OUTGOING_CALLS': _Rule(
      Severity.medium,
      8,
      'Can redirect your calls',
      'It sees and can change the numbers you dial.',
    ),
    'MANAGE_EXTERNAL_STORAGE': _Rule(
      Severity.medium,
      6,
      'Can open all your files',
      'It reaches every photo and document on shared storage.',
    ),
    'ACCESS_BACKGROUND_LOCATION': _Rule(
      Severity.medium,
      6,
      'Tracks location in the background',
      'It knows where you are while it is closed.',
    ),
    'READ_CONTACTS': _Rule(
      Severity.low,
      4,
      'Can read your contacts',
      'It sees names and phone numbers.',
    ),
    'RECORD_AUDIO': _Rule(
      Severity.low,
      4,
      'Can use the microphone',
      'Android 12 and newer show a green dot while it listens.',
    ),
    'QUERY_ALL_PACKAGES': _Rule(
      Severity.low,
      3,
      'Can list your other apps',
      'It knows which banking apps you have.',
    ),
    'CAMERA': _Rule(
      Severity.low,
      3,
      'Can use the camera',
      'Android 12 and newer show a green dot while it records.',
    ),
    'ACCESS_FINE_LOCATION': _Rule(
      Severity.low,
      3,
      'Can see your exact location',
      'Only while the app is in use.',
    ),
    'RECEIVE_BOOT_COMPLETED': _Rule(
      Severity.info,
      2,
      'Starts with the phone',
      'Common in chat and alarm apps.',
    ),
  };

  static bool readsMessages(ApkDetails app) =>
      _heldBy(app).any(_readsSms.contains);

  static bool installsApps(ApkDetails app) =>
      _heldBy(app).any(_installsApps.contains);

  static Set<String> _heldBy(ApkDetails app) => {
    for (final name in [...app.permissions, ...app.bindings])
      if (name.startsWith('android.permission.')) name.split('.').last,
  };

  static List<Finding> check(ApkDetails app) {
    final held = _heldBy(app);
    final readsSms = held.any(_readsSms.contains);
    final installsApps = held.any(_installsApps.contains);
    final isMadeForSms =
        readsSms &&
        (app.isSmsApp ||
            app.bindings.contains('android.permission.$_smsAppService'));
    final isHidden = app.isLaunchable == false && !app.isSystem;
    final isUnvetted = !app.isSystem && !knownStores.containsKey(app.installer);

    final patterns = [
      if (held.contains(_accessibility) &&
          held.contains(_overlay) &&
          (readsSms || installsApps))
        const Finding(
          group: FindingGroup.permissions,
          severity: Severity.critical,
          title: 'Same access as a banking trojan',
          detail:
              'Screen control, overlays and messages together are enough to '
              'empty a bank account.',
          points: 35,
          isPattern: true,
        ),
      if (readsSms && isHidden)
        const Finding(
          group: FindingGroup.permissions,
          severity: Severity.critical,
          title: 'Reads messages and hides itself',
          detail: 'It has no icon in the launcher but can read your SMS.',
          points: 35,
          isPattern: true,
        )
      else if (readsSms && isUnvetted && !isMadeForSms)
        const Finding(
          group: FindingGroup.permissions,
          severity: Severity.high,
          title: 'Reads messages, came from outside a store',
          detail: 'Fake bank and government apps usually look like this.',
          points: 15,
          isPattern: true,
        ),
    ];

    final single = [
      if (app.isSmsApp)
        const Finding(
          group: FindingGroup.permissions,
          severity: Severity.low,
          title: 'It is your SMS app',
          detail:
              'So it has to read and send messages. Make sure you picked it '
              'yourself.',
          points: 12,
        )
      else if (isMadeForSms)
        const Finding(
          group: FindingGroup.permissions,
          severity: Severity.high,
          title: 'Works as an SMS app',
          detail:
              'It can read and send all your messages. Fine if you got it for '
              'that, alarming if not.',
          points: 32,
        ),
      for (final MapEntry(:key, value: rule) in _rules.entries)
        if (held.contains(key) && !(isMadeForSms && _sms.contains(key)))
          Finding(
            group: FindingGroup.permissions,
            severity: rule.severity,
            title: rule.title,
            detail: rule.detail,
            points: rule.points,
          ),
    ]..sort((a, b) => b.points.compareTo(a.points));

    final findings = [...patterns, ...single];
    if (findings.every((f) => f.severity.index <= Severity.info.index)) {
      findings.insert(
        0,
        const Finding(
          group: FindingGroup.permissions,
          severity: Severity.good,
          title: 'No sensitive permissions',
          detail: 'It asks for nothing that could hurt you.',
        ),
      );
    }
    return findings;
  }
}

/// Stores that review what they publish.
const knownStores = {
  'com.android.vending': 'Google Play',
  'com.farsitel.bazaar': 'Cafe Bazaar',
  'ir.mservices.market': 'Myket',
  'com.sec.android.app.samsungapps': 'Galaxy Store',
  'com.huawei.appmarket': 'AppGallery',
  'com.xiaomi.mipicks': 'GetApps',
  'com.amazon.venezia': 'Amazon Appstore',
  'org.fdroid.fdroid': 'F-Droid',
};
