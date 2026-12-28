/// Sensitive things an app can be allowed to do, the riskiest first.
enum AccessKind {
  screen('Control the screen', 'Reads what you type and can tap for you.'),
  admin('Manage the phone', 'Can lock it and is hard to uninstall.'),
  sms('Read messages', 'Sees bank codes as they arrive.'),
  notifications('Read notifications', 'Sees chats and one-time codes.'),
  overlay('Draw over other apps', 'Can cover a real login with a fake one.'),
  calls('Read the call history', 'Sees who you talk to.'),
  microphone('Use the microphone', 'Can hear what is said around you.'),
  camera('Use the camera', 'Can take photos and videos.'),
  location('See your location', 'Some apps ask only while you use them.'),
  contacts('Read your contacts', 'Sees names and phone numbers.');

  const AccessKind(this.label, this.detail);

  final String label;
  final String detail;

  /// Few honest apps need these, so each one deserves a look.
  bool get isPowerful => index <= notifications.index;
}

/// An app with everything it is allowed to do right now.
class AppAccess {
  const AppAccess({
    required this.name,
    required this.packageName,
    required this.kinds,
    this.isSmsApp = false,
    this.isThisApp = false,
  });

  final String name;
  final String packageName;
  final Set<AccessKind> kinds;

  /// The app the user picked for messages. It has to read them.
  final bool isSmsApp;

  /// Eagles AV itself. It shows up like any other app.
  final bool isThisApp;

  bool needsLook(AccessKind kind) =>
      kind.isPowerful && !isThisApp && !(kind == AccessKind.sms && isSmsApp);

  factory AppAccess.fromMap(Map<dynamic, dynamic> map) => AppAccess(
    name: '${map['name']}',
    packageName: '${map['packageName']}',
    isSmsApp: map['isSmsApp'] as bool? ?? false,
    isThisApp: map['isThisApp'] as bool? ?? false,
    kinds: {
      for (final kind in map['kinds'] as List)
        ?AccessKind.values.asNameMap()['$kind'],
    },
  );
}
