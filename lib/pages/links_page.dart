import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../app/format.dart';
import '../app/navigation.dart';
import '../app/palette.dart';
import '../controllers/messages_controller.dart';
import '../models/scan_report.dart';
import '../services/phone_guard.dart';
import '../services/settings_service.dart';
import '../widgets/controller_scope.dart';
import '../widgets/controls.dart';
import '../widgets/dot_grid.dart';

/// Checks one pasted link, or every link in the phone's messages. Opens none of them.
class LinksPage extends StatelessWidget {
  const LinksPage({super.key});

  @override
  Widget build(BuildContext context) => ControllerScope(
    create: MessagesController.new,
    builder: (context, controller) => Scaffold(
      appBar: AppBar(title: const Text('Links and messages')),
      body: Obx(
        () => CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
              sliver: SliverList.list(
                children: [
                  const _PasteBox(),
                  const SectionTitle('Your messages'),
                  if (!controller.isAllowed.value)
                    _Permission(controller)
                  else
                    _Overview(controller),
                  const SizedBox(height: 10),
                ],
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                20,
                0,
                20,
                28 + MediaQuery.paddingOf(context).bottom,
              ),
              sliver: SliverList.separated(
                itemCount: controller.checked.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, index) =>
                    _MessageTile(controller.checked[index]),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _PasteBox extends StatefulWidget {
  const _PasteBox();

  @override
  State<_PasteBox> createState() => _PasteBoxState();
}

class _PasteBoxState extends State<_PasteBox> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text case final text? when mounted) _text.text = text;
  }

  void _check() {
    FocusScope.of(context).unfocus();
    if (!openLinkReport(_text.text)) {
      showNote(context, 'There is no link in this text.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final tone = palette.lilac;
    final text = Theme.of(context).textTheme;
    return Panel(
      color: tone.fill,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Got a strange link?',
            style: text.headlineMedium!.copyWith(color: tone.ink),
          ),
          const SizedBox(height: 4),
          Text(
            'Paste the link or the whole message. It is judged by its address '
            'and never opened.',
            style: text.bodyMedium!.copyWith(color: tone.ink),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _text,
            minLines: 2,
            maxLines: 5,
            autocorrect: false,
            style: text.bodyLarge,
            decoration: InputDecoration(
              hintText: 'Payment link or SMS',
              suffixIcon: IconButton(
                tooltip: 'Paste',
                color: palette.ink,
                icon: const Icon(Icons.content_paste_rounded),
                onPressed: _paste,
              ),
            ),
          ),
          const SizedBox(height: 12),
          PillButton.onTone(label: 'Check it', tone: tone, onPressed: _check),
        ],
      ),
    );
  }
}

class _Permission extends StatelessWidget {
  const _Permission(this.controller);

  final MessagesController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _content(context));

  Widget _content(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Panel(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Check every SMS with a link', style: text.titleLarge),
          const SizedBox(height: 6),
          Text(
            'Eagles AV finds the links in your messages, and in new ones as '
            'they arrive. It opens nothing, and no message leaves the phone.',
            style: text.bodyMedium,
          ),
          const SizedBox(height: 16),
          PillButton(
            label: 'Check my messages',
            icon: Icons.sms_rounded,
            onPressed: controller.allow,
          ),
          if (controller.wasDenied.value) ...[
            const SizedBox(height: 16),
            Text(
              'Android said no. On Android 15 and newer, open App info, tap the '
              'three dots, choose "Allow restricted settings", then try again.',
              style: text.bodySmall,
            ),
            const SizedBox(height: 10),
            PillButton(
              label: 'App info',
              tone: Palette.of(context).sky,
              onPressed: () => Get.find<PhoneGuard>().openSettings('app'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview(this.controller);

  final MessagesController controller;

  @override
  Widget build(BuildContext context) => Obx(() => _content(context));

  Widget _content(BuildContext context) {
    final palette = Palette.of(context);
    final text = Theme.of(context).textTheme;
    final settings = Get.find<SettingsService>();
    final total = controller.checked.length;
    final risky = controller.count(Verdict.danger);
    final unclear = controller.count(Verdict.caution);
    final title = controller.isBusy.value
        ? 'Checking your messages'
        : total == 0
        ? 'No message has a link'
        : risky > 0
        ? '${countOf(risky, 'dangerous message')} found'
        : unclear > 0
        ? '${countOf(unclear, 'message')} to be careful with'
        : 'All links look fine';
    return Column(
      children: [
        Panel(
          padding: const EdgeInsets.all(20),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleLarge),
                const SizedBox(height: 2),
                Text(
                  '${countOf(total, 'message')} with a link checked',
                  style: text.bodySmall,
                ),
                if (total > 0) ...[
                  const SizedBox(height: 16),
                  DotGrid(
                    semanticLabel: 'One dot for each message with a link',
                    dots: [
                      for (final verdict in Verdict.values.reversed)
                        (
                          palette.forVerdict(verdict).mid,
                          controller.count(verdict),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        SwitchPanel(
          title: 'Check new messages',
          detail: 'Warns you when a dangerous link arrives.',
          value: settings.watchesMessages.value,
          onChanged: settings.setWatchesMessages,
        ),
      ],
    );
  }
}

class _MessageTile extends StatelessWidget {
  const _MessageTile(this.checked);

  final CheckedMessage checked;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final message = checked.message;
    final date = message.date;
    return Panel(
      onTap: () => openLinkReport(message.body, sender: message.sender),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  message.sender.isEmpty ? 'Unknown sender' : message.sender,
                  style: text.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 12),
              VerdictPill(checked.worst.verdict),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: Text(
              message.body.replaceAll(RegExp(r'\s+'), ' '),
              style: text.bodyMedium,
              textDirection: _directionOf(message.body),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            [checked.worst.site, if (date != null) timeAgo(date)].join(' · '),
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }

  static TextDirection _directionOf(String body) {
    final letter = RegExp(r'\p{L}', unicode: true).firstMatch(body)?[0] ?? 'a';
    return RegExp(r'[\u0590-\u08FF]').hasMatch(letter)
        ? TextDirection.rtl
        : TextDirection.ltr;
  }
}
