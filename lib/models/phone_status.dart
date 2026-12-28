/// How well the phone itself is protected.
class PhoneStatus {
  const PhoneStatus({
    required this.hasScreenLock,
    required this.usbDebugging,
    required this.developerOptions,
    required this.isRooted,
    required this.android,
    this.patch,
  });

  final bool hasScreenLock;
  final bool usbDebugging;
  final bool developerOptions;
  final bool isRooted;
  final String android;

  /// The date of the last security update, or null if the phone doesn't say.
  final DateTime? patch;

  factory PhoneStatus.fromMap(Map<dynamic, dynamic> map) => PhoneStatus(
    hasScreenLock: map['screenLock'] as bool? ?? true,
    usbDebugging: map['usbDebugging'] as bool? ?? false,
    developerOptions: map['developerOptions'] as bool? ?? false,
    isRooted: map['rooted'] as bool? ?? false,
    android: '${map['android'] ?? ''}',
    patch: DateTime.tryParse('${map['patch']}'),
  );
}

/// One line of the phone checkup.
class PhoneCheck {
  const PhoneCheck({
    required this.isFine,
    required this.title,
    required this.detail,
    this.setting,
  });

  final bool isFine;
  final String title;
  final String detail;

  /// The settings screen that fixes it, if there is one.
  final String? setting;
}

/// Turns the phone's settings into things to fix and things that are fine.
List<PhoneCheck> checkPhone(PhoneStatus phone, {DateTime? now}) {
  final patch = phone.patch;
  final age = patch == null
      ? null
      : (now ?? DateTime.now()).difference(patch).inDays ~/ 30;
  return [
    phone.hasScreenLock
        ? const PhoneCheck(
            isFine: true,
            title: 'Screen lock is on',
            detail: 'Your data is encrypted with it.',
          )
        : const PhoneCheck(
            isFine: false,
            title: 'No screen lock',
            detail: 'Anyone who picks up the phone can open everything on it.',
            setting: 'lock',
          ),
    if (age != null)
      age < 6
          ? PhoneCheck(
              isFine: true,
              title: 'Security updates are recent',
              detail: age < 1 ? 'Less than a month old.' : '$age months old.',
            )
          : PhoneCheck(
              isFine: false,
              title: 'Security updates are $age months old',
              detail: 'Known holes stay open until you install an update.',
              setting: 'update',
            ),
    phone.usbDebugging
        ? const PhoneCheck(
            isFine: false,
            title: 'USB debugging is on',
            detail:
                'A computer you plug into can install apps and read data. Turn '
                'it off when you are not developing.',
            setting: 'developer',
          )
        : const PhoneCheck(
            isFine: true,
            title: 'USB debugging is off',
            detail: "A computer can't take control over the cable.",
          ),
    phone.isRooted
        ? const PhoneCheck(
            isFine: false,
            title: 'This phone is rooted',
            detail:
                "Android's walls between apps no longer hold. Avoid banking "
                'apps on it.',
          )
        : const PhoneCheck(
            isFine: true,
            title: 'No sign of root access',
            detail: 'Apps stay in their own space.',
          ),
  ]..sort((a, b) => (a.isFine ? 1 : 0).compareTo(b.isFine ? 1 : 0));
}
