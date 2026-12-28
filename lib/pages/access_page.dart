import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../app/format.dart';
import '../app/palette.dart';
import '../models/app_access.dart';
import '../services/phone_guard.dart';
import '../widgets/app_avatar.dart';
import '../widgets/controls.dart';

/// Which apps may do sensitive things right now, sorted by how much harm they could do.
class AccessPage extends StatefulWidget {
  const AccessPage({super.key});

  @override
  State<AccessPage> createState() => _AccessPageState();
}

class _AccessPageState extends State<AccessPage> with WidgetsBindingObserver {
  final _guard = Get.find<PhoneGuard>();
  List<AppAccess>? _apps;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The user may come back from the settings, where something changed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final apps = await _guard.access();
    if (mounted) setState(() => _apps = apps);
  }

  @override
  Widget build(BuildContext context) {
    final apps = _apps;
    return Scaffold(
      appBar: AppBar(title: const Text('App access')),
      body: apps == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                0,
                20,
                28 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 18),
                  child: Text(
                    'What your apps are allowed to do right now, not just what '
                    'they ask for. Tap an app to take it away.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                for (final kind in AccessKind.values) ...[
                  _KindPanel(
                    kind,
                    [
                      for (final app in apps)
                        if (app.kinds.contains(kind)) app,
                    ],
                    onTap: (app) => _guard.openSettings(
                      kind.name,
                      packageName: app.packageName,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
    );
  }
}

class _KindPanel extends StatelessWidget {
  const _KindPanel(this.kind, this.apps, {required this.onTap});

  final AccessKind kind;
  final List<AppAccess> apps;
  final ValueChanged<AppAccess> onTap;

  static const _icons = {
    AccessKind.screen: Icons.touch_app_rounded,
    AccessKind.admin: Icons.admin_panel_settings_rounded,
    AccessKind.sms: Icons.sms_rounded,
    AccessKind.notifications: Icons.notifications_rounded,
    AccessKind.overlay: Icons.layers_rounded,
    AccessKind.calls: Icons.call_rounded,
    AccessKind.microphone: Icons.mic_rounded,
    AccessKind.camera: Icons.photo_camera_rounded,
    AccessKind.location: Icons.location_on_rounded,
    AccessKind.contacts: Icons.contacts_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final text = Theme.of(context).textTheme;
    final needsLook = apps.any((app) => app.needsLook(kind));
    final tone = apps.isEmpty
        ? palette.mint
        : needsLook
        ? palette.butter
        : palette.aqua;
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SoftIcon(_icons[kind]!, tone: tone),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(kind.label, style: text.titleMedium),
                    Text(kind.detail, style: text.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Semantics(
                label: countOf(apps.length, 'app'),
                excludeSemantics: true,
                child: Text(
                  '${apps.length}',
                  style: text.headlineMedium!.copyWith(color: tone.text),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final app in apps)
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => onTap(app),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    const SizedBox(width: 5),
                    AppAvatar(
                      name: app.name,
                      packageName: app.packageName,
                      size: 34,
                    ),
                    const SizedBox(width: 19),
                    Expanded(
                      child: Text(
                        app.isThisApp
                            ? '${app.name} (this app)'
                            : kind == AccessKind.sms && app.isSmsApp
                            ? '${app.name} (your SMS app)'
                            : app.name,
                        style: text.bodyLarge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: palette.inkSoft),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
