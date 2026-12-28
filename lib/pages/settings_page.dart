import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../app/palette.dart';
import '../services/history_service.dart';
import '../services/settings_service.dart';
import '../widgets/controls.dart';

/// API keys, privacy and looks.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _settings = Get.find<SettingsService>();
  late final _virusTotal = TextEditingController(
    text: _settings.virusTotalKey.value,
  );
  late final _gemini = TextEditingController(text: _settings.geminiKey.value);

  @override
  void dispose() {
    _virusTotal.dispose();
    _gemini.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    String message;
    try {
      await _settings.saveKeys(
        virusTotal: _virusTotal.text,
        gemini: _gemini.text,
      );
      message = 'Keys saved';
    } catch (_) {
      message = "This phone couldn't store the keys.";
    }
    if (mounted) showNote(context, message);
  }

  Future<void> _clearHistory() async {
    await Get.find<HistoryService>().clear();
    if (mounted) showNote(context, 'History cleared');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Text('Online checks', style: text.headlineMedium),
          const SizedBox(height: 4),
          Text(
            'Both are optional and have free keys. They are stored encrypted on '
            'this phone.',
            style: text.bodyMedium,
          ),
          const SizedBox(height: 18),
          _KeyField(
            controller: _virusTotal,
            label: 'VirusTotal API key',
            help: 'Asks about 70 antivirus engines. Get it at virustotal.com.',
          ),
          const SizedBox(height: 18),
          _KeyField(
            controller: _gemini,
            label: 'Gemini API key',
            help:
                'Explains the result in plain words. Get it at '
                'aistudio.google.com.',
          ),
          const SizedBox(height: 18),
          PillButton(label: 'Save keys', onPressed: _save),
          const SizedBox(height: 28),
          Obx(
            () => SwitchPanel(
              title: 'Upload unknown apps',
              detail:
                  'VirusTotal shares uploaded files with security companies. '
                  'Leave this off for private or work apps.',
              value: _settings.allowUploads.value,
              onChanged: _settings.setAllowUploads,
            ),
          ),
          const SizedBox(height: 10),
          Obx(
            () => SwitchPanel(
              title: 'Dark mode',
              detail: 'Turn it off for a white background.',
              value: _settings.isDark.value,
              onChanged: _settings.setDark,
            ),
          ),
          const SizedBox(height: 28),
          Obx(() {
            final isEmpty = Get.find<HistoryService>().reports.isEmpty;
            return PillButton(
              label: 'Clear history',
              icon: Icons.delete_outline_rounded,
              tone: Palette.of(context).rose,
              onPressed: isEmpty ? null : _clearHistory,
            );
          }),
        ],
      ),
    );
  }
}

class _KeyField extends StatefulWidget {
  const _KeyField({
    required this.controller,
    required this.label,
    required this.help,
  });

  final TextEditingController controller;
  final String label;
  final String help;

  @override
  State<_KeyField> createState() => _KeyFieldState();
}

class _KeyFieldState extends State<_KeyField> {
  bool _isHidden = true;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: text.titleMedium),
        const SizedBox(height: 8),
        TextField(
          controller: widget.controller,
          obscureText: _isHidden,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: TextInputType.visiblePassword,
          style: text.bodyLarge,
          decoration: InputDecoration(
            hintText: 'Paste your key',
            suffixIcon: IconButton(
              tooltip: _isHidden ? 'Show key' : 'Hide key',
              color: Palette.of(context).inkSoft,
              icon: Icon(
                _isHidden
                    ? Icons.visibility_rounded
                    : Icons.visibility_off_rounded,
              ),
              onPressed: () => setState(() => _isHidden = !_isHidden),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(widget.help, style: text.bodySmall),
      ],
    );
  }
}
