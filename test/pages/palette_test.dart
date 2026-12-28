import 'package:eagles/app/format.dart';
import 'package:eagles/app/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  double contrast(Color a, Color b) {
    final light = a.computeLuminance() + .05;
    final dark = b.computeLuminance() + .05;
    return light > dark ? light / dark : dark / light;
  }

  for (final (name, palette) in [
    ('light', Palette.light),
    ('dark', Palette.dark),
  ]) {
    test('$name pastels keep text readable', () {
      final pairs = [
        for (final background in [palette.canvas, palette.surface]) ...[
          (palette.ink, background),
          (palette.inkSoft, background),
        ],
        (palette.ink, palette.raised),
        for (final tone in palette.tones) ...[
          (tone.ink, tone.fill),
          (tone.ink, tone.mid),
          (tone.fill, tone.ink),
          (tone.text, tone.soft),
          (tone.text, palette.surface),
        ],
      ];
      for (final (text, background) in pairs) {
        expect(
          contrast(text, background),
          greaterThanOrEqualTo(4.5),
          reason: '$text on $background',
        );
      }
    });
  }

  test('writes times and sizes the way people say them', () {
    final now = DateTime(2026, 12, 20, 12);
    String ago(Duration passed) => timeAgo(now.subtract(passed), now: now);
    expect(ago(const Duration(seconds: 20)), 'Just now');
    expect(ago(const Duration(minutes: 1)), '1 min ago');
    expect(ago(const Duration(hours: 1)), '1 hour ago');
    expect(ago(const Duration(days: 3)), '3 days ago');
    expect(ago(const Duration(days: 12)), '2026-12-08');
    expect(fileSize(900), '1 KB');
    expect(fileSize(4400000), '4.2 MB');
    expect(fileSize(52000000), '50 MB');
  });
}
