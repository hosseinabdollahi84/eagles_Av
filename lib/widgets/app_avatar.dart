import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../app/palette.dart';
import '../services/app_catalog.dart';

/// An app's own icon, or its first letter on a pastel tile when there is none.
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.name,
    this.packageName,
    this.bytes,
    this.size = 46,
  });

  final String name;

  /// Loads the icon of this installed app.
  final String? packageName;

  /// An icon that is already at hand, for APK files.
  final Uint8List? bytes;
  final double size;

  @override
  Widget build(BuildContext context) {
    final package = packageName;
    if (bytes != null || package == null) return _tile(context, bytes);
    return FutureBuilder<Uint8List?>(
      future: Get.find<AppCatalog>().icon(package),
      builder: (context, snapshot) => _tile(context, snapshot.data),
    );
  }

  Widget _tile(BuildContext context, Uint8List? icon) {
    final radius = BorderRadius.circular(size * .32);
    if (icon != null) {
      return ClipRRect(
        borderRadius: radius,
        child: Image.memory(
          icon,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          excludeFromSemantics: true,
          errorBuilder: (context, _, _) => _letter(context, radius),
        ),
      );
    }
    return _letter(context, radius);
  }

  Widget _letter(BuildContext context, BorderRadius radius) {
    final palette = Palette.of(context);
    // Verdict colors are left out, because next to an app they would read as one.
    final tones = [palette.sky, palette.lilac, palette.aqua, palette.orchid];
    final trimmed = name.trim();
    final seed = trimmed.runes.fold(0, (sum, rune) => sum + rune);
    final tone = tones[seed % tones.length];
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: tone.fill, borderRadius: radius),
        child: Text(
          trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase(),
          textScaler: TextScaler.noScaling,
          style: Theme.of(context).textTheme.titleLarge!.copyWith(
            color: tone.ink,
            fontSize: size * .46,
            height: 1,
          ),
        ),
      ),
    );
  }
}
