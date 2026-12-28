import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../app/format.dart';
import '../app/palette.dart';
import '../models/phone_status.dart';
import '../services/phone_guard.dart';
import '../widgets/controls.dart';

/// Settings of the phone itself that make it easier or harder to attack.
class CheckupPage extends StatefulWidget {
  const CheckupPage({super.key});

  @override
  State<CheckupPage> createState() => _CheckupPageState();
}

class _CheckupPageState extends State<CheckupPage> with WidgetsBindingObserver {
  final _guard = Get.find<PhoneGuard>();
  PhoneStatus? _status;
  var _isLoading = true;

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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final status = await _guard.status();
    if (!mounted) return;
    setState(() {
      _status = status;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    return Scaffold(
      appBar: AppBar(title: const Text('Phone checkup')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                6,
                20,
                28 + MediaQuery.paddingOf(context).bottom,
              ),
              children: status == null
                  ? const [
                      EmptyNote(
                        title: 'No answer from Android',
                        detail: 'This phone does not share its settings.',
                      ),
                    ]
                  : _content(context, status),
            ),
    );
  }

  List<Widget> _content(BuildContext context, PhoneStatus status) {
    final palette = Palette.of(context);
    final text = Theme.of(context).textTheme;
    final checks = checkPhone(status);
    final issues = checks.where((c) => !c.isFine).length;
    final tone = issues == 0 ? palette.mint : palette.butter;
    return [
      Panel(
        color: tone.fill,
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              issues == 0
                  ? 'Your phone is well set up'
                  : '${countOf(issues, 'thing')} to fix',
              style: text.displaySmall!.copyWith(color: tone.ink),
            ),
            if (status.android.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Android ${status.android}',
                style: text.bodyMedium!.copyWith(color: tone.ink),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 10),
      for (final check in checks) ...[
        _CheckPanel(check, onFix: _guard.openSettings),
        const SizedBox(height: 10),
      ],
    ];
  }
}

class _CheckPanel extends StatelessWidget {
  const _CheckPanel(this.check, {required this.onFix});

  final PhoneCheck check;
  final ValueChanged<String> onFix;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final text = Theme.of(context).textTheme;
    final setting = check.setting;
    return Panel(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SoftIcon(
            check.isFine ? Icons.check_rounded : Icons.priority_high_rounded,
            tone: check.isFine ? palette.mint : palette.butter,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(check.title, style: text.titleMedium),
                const SizedBox(height: 2),
                Text(check.detail, style: text.bodyMedium),
                if (setting != null) ...[
                  const SizedBox(height: 12),
                  PillButton(
                    label: 'Open settings',
                    tone: palette.butter,
                    onPressed: () => onFix(setting),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
