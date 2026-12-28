import 'package:flutter/material.dart';

import '../app/palette.dart';
import '../app/verdict_text.dart';
import '../models/scan_report.dart';

/// A full-width or side-by-side pill. Without a [tone] it takes the app's accent.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.tone,
  }) : _onTone = false;

  /// A dark pill for use on a pastel block of the same [tone].
  const PillButton.onTone({
    super.key,
    required this.label,
    required this.onPressed,
    required Tone this.tone,
    this.icon,
  }) : _onTone = true;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Tone? tone;
  final bool _onTone;

  @override
  Widget build(BuildContext context) {
    final tone = this.tone ?? Palette.of(context).lilac;
    final color = _onTone ? tone.ink : tone.fill;
    final ink = _onTone ? tone.fill : tone.ink;
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: ink,
        disabledBackgroundColor: color.withValues(alpha: .4),
        disabledForegroundColor: ink.withValues(alpha: .6),
        minimumSize: const Size(0, 58),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: const StadiumBorder(),
        textStyle: Theme.of(context).textTheme.labelLarge,
        elevation: 0,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 22),
            const SizedBox(width: 10),
          ],
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}

/// Two widgets side by side, or stacked when the text is too large for that.
class Pair extends StatelessWidget {
  const Pair({super.key, required this.first, required this.second});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
      if (constraints.maxWidth / textScale < 300) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [first, const SizedBox(height: 10), second],
        );
      }
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: first),
            const SizedBox(width: 10),
            Expanded(child: second),
          ],
        ),
      );
    },
  );
}

/// A pastel tile that opens a tool. Its icon is large enough to be the picture.
class ToolTile extends StatelessWidget {
  const ToolTile({
    super.key,
    required this.title,
    required this.detail,
    required this.icon,
    required this.tone,
    required this.onTap,
    this.isWide = false,
  });

  final String title;
  final String detail;
  final IconData icon;

  /// Takes the whole row, so the text can end before the icon.
  final bool isWide;
  final Tone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: tone.fill,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Positioned(
              right: -8,
              bottom: -12,
              child: Icon(icon, size: 84, color: tone.mid),
            ),
            Container(
              constraints: BoxConstraints(minHeight: isWide ? 104 : 124),
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(18, 16, isWide ? 104 : 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: text.titleLarge!.copyWith(color: tone.ink),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    detail,
                    style: text.bodySmall!.copyWith(color: tone.ink),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A round button on a pastel block.
class BlockIconButton extends StatelessWidget {
  const BlockIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.tone,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final Tone tone;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    icon: Icon(icon, size: 23),
    style: IconButton.styleFrom(
      backgroundColor: tone.ink.withValues(alpha: .1),
      foregroundColor: tone.ink,
      fixedSize: const Size.square(48),
    ),
  );
}

/// A verdict as a small solid pill.
class VerdictPill extends StatelessWidget {
  const VerdictPill(this.verdict, {super.key});

  final Verdict verdict;

  @override
  Widget build(BuildContext context) {
    final tone = Palette.of(context).forVerdict(verdict);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: ShapeDecoration(
        color: tone.fill,
        shape: const StadiumBorder(),
      ),
      child: Text(
        verdict.label,
        maxLines: 1,
        style: Theme.of(
          context,
        ).textTheme.labelMedium!.copyWith(color: tone.ink),
      ),
    );
  }
}

/// An icon on a hint of its color, for rows on a [Panel].
class SoftIcon extends StatelessWidget {
  const SoftIcon(this.icon, {super.key, required this.tone, this.size = 44});

  final IconData icon;
  final Tone tone;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: tone.soft,
      borderRadius: BorderRadius.circular(size * .34),
    ),
    child: Icon(icon, size: size * .52, color: tone.text),
  );
}

/// A plain rounded surface.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
    this.color,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Material(
    color: color ?? Palette.of(context).surface,
    clipBehavior: Clip.antiAlias,
    borderRadius: BorderRadius.circular(26),
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// The title of a part of a page.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.detail, this.action});

  final String title;
  final String? detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 28, 0, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.headlineMedium),
                if (detail != null) ...[
                  const SizedBox(height: 4),
                  Text(detail!, style: text.bodyMedium),
                ],
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// A switch with an explanation. The whole panel can be tapped.
class SwitchPanel extends StatelessWidget {
  const SwitchPanel({
    super.key,
    required this.title,
    required this.detail,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String detail;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Panel(
        onTap: () => onChanged(!value),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: text.titleMedium),
                  const SizedBox(height: 3),
                  Text(detail, style: text.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

/// What a list shows when it has nothing to show.
class EmptyNote extends StatelessWidget {
  const EmptyNote({super.key, required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            Text(title, style: text.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(detail, style: text.bodyMedium, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

void showNote(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
