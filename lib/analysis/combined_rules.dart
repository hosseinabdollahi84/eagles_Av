import '../models/apk_details.dart';
import '../models/finding.dart';
import 'link_rules.dart';
import 'permission_rules.dart';

/// Things that can be honest alone and rarely are together.
class CombinedRules {
  const CombinedRules._();

  static List<Finding> check(
    ApkDetails app,
    List<String> links,
    CodeDetails code,
  ) => [
    if (PermissionRules.readsMessages(app) && LinkRules.reportsToChat(links))
      Finding(
        group: FindingGroup.permissions,
        severity: Severity.critical,
        title: 'Can forward your messages',
        detail:
            'It reads your SMS and has a chat bot to send them to. That is how '
            'bank codes get stolen.',
        points: 20,
        isPattern: true,
        floor: knownStores.containsKey(app.installer) ? 0 : 70,
      ),
    if (PermissionRules.installsApps(app) &&
        code.embedded.any((path) => path.toLowerCase().endsWith('.apk')))
      const Finding(
        group: FindingGroup.code,
        severity: Severity.high,
        title: 'Can install the app it carries',
        detail: 'Malware arrives this way: a harmless shell brings the rest.',
        points: 20,
        isPattern: true,
      ),
  ];
}
