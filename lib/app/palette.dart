import 'package:flutter/material.dart';

import '../models/finding.dart';
import '../models/scan_report.dart';

/// One pastel and the colors that go with it.
@immutable
class Tone {
  const Tone({
    required this.fill,
    required this.mid,
    required this.ink,
    required this.soft,
    required this.text,
  });

  /// The pastel itself, always used as a solid block.
  final Color fill;

  /// Shapes drawn on [fill].
  final Color mid;

  /// Text and icons on [fill].
  final Color ink;

  /// A hint of the pastel, behind an icon on a dark or white surface.
  final Color soft;

  /// Text and icons on [soft] or straight on the background.
  final Color text;

  static Tone lerp(Tone a, Tone b, double t) => Tone(
    fill: Color.lerp(a.fill, b.fill, t)!,
    mid: Color.lerp(a.mid, b.mid, t)!,
    ink: Color.lerp(a.ink, b.ink, t)!,
    soft: Color.lerp(a.soft, b.soft, t)!,
    text: Color.lerp(a.text, b.text, t)!,
  );
}

/// Every color in the app. Nothing outside this file names a color.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.canvas,
    required this.surface,
    required this.raised,
    required this.line,
    required this.ink,
    required this.inkSoft,
    required this.mint,
    required this.butter,
    required this.rose,
    required this.lilac,
    required this.sky,
    required this.aqua,
    required this.orchid,
  });

  final Color canvas;
  final Color surface;

  /// One step above [surface]: inputs, chips and dots that are not lit yet.
  final Color raised;
  final Color line;
  final Color ink;
  final Color inkSoft;

  /// Mint, butter and rose always mean a verdict.
  final Tone mint;
  final Tone butter;
  final Tone rose;

  /// The other four never do. They tell the tools apart.
  final Tone lilac;
  final Tone sky;
  final Tone aqua;
  final Tone orchid;

  static Palette of(BuildContext context) =>
      Theme.of(context).extension<Palette>()!;

  List<Tone> get tones => [mint, butter, rose, lilac, sky, aqua, orchid];

  Tone forVerdict(Verdict? verdict) => switch (verdict) {
    Verdict.safe => mint,
    Verdict.caution => butter,
    Verdict.danger => rose,
    null => lilac,
  };

  Tone forSeverity(Severity severity) => switch (severity) {
    Severity.good => mint,
    Severity.info || Severity.low => sky,
    Severity.medium => butter,
    Severity.high || Severity.critical => rose,
  };

  static const dark = Palette(
    canvas: Color(0xFF17131F),
    surface: Color(0xFF231E2E),
    raised: Color(0xFF332C42),
    line: Color(0xFF3A334B),
    ink: Color(0xFFF6F2FC),
    inkSoft: Color(0xFFB9B0CB),
    mint: Tone(
      fill: Color(0xFFB4EFCF),
      mid: Color(0xFF94E0B7),
      ink: Color(0xFF0E3B27),
      soft: Color(0xFF29413B),
      text: Color(0xFFB4EFCF),
    ),
    butter: Tone(
      fill: Color(0xFFFFE394),
      mid: Color(0xFFFFD067),
      ink: Color(0xFF4A3300),
      soft: Color(0xFF473C31),
      text: Color(0xFFFFE394),
    ),
    rose: Tone(
      fill: Color(0xFFFFC0C8),
      mid: Color(0xFFFFA5B1),
      ink: Color(0xFF560B1D),
      soft: Color(0xFF4B2F3D),
      text: Color(0xFFFFC0C8),
    ),
    lilac: Tone(
      fill: Color(0xFFCFC2FF),
      mid: Color(0xFFB9A7FB),
      ink: Color(0xFF2A1A63),
      soft: Color(0xFF3D3556),
      text: Color(0xFFCFC2FF),
    ),
    sky: Tone(
      fill: Color(0xFFAEDBFF),
      mid: Color(0xFF8AC8FA),
      ink: Color(0xFF07345A),
      soft: Color(0xFF2F3B54),
      text: Color(0xFFAEDBFF),
    ),
    aqua: Tone(
      fill: Color(0xFFA9EDEB),
      mid: Color(0xFF82DEDC),
      ink: Color(0xFF063D3E),
      soft: Color(0xFF29404A),
      text: Color(0xFFA9EDEB),
    ),
    orchid: Tone(
      fill: Color(0xFFF9C2EE),
      mid: Color(0xFFF2A4E2),
      ink: Color(0xFF4F0E44),
      soft: Color(0xFF45304A),
      text: Color(0xFFF9C2EE),
    ),
  );

  static const light = Palette(
    canvas: Color(0xFFFFFFFF),
    surface: Color(0xFFF5F2FB),
    raised: Color(0xFFE5DFF1),
    line: Color(0xFFE1DAEE),
    ink: Color(0xFF211A30),
    inkSoft: Color(0xFF62587A),
    mint: Tone(
      fill: Color(0xFFBDF2D5),
      mid: Color(0xFF9CE4BE),
      ink: Color(0xFF0E3B27),
      soft: Color(0xFFD9F6E6),
      text: Color(0xFF14613E),
    ),
    butter: Tone(
      fill: Color(0xFFFFE79F),
      mid: Color(0xFFFFD676),
      ink: Color(0xFF4A3300),
      soft: Color(0xFFFFF1C9),
      text: Color(0xFF755200),
    ),
    rose: Tone(
      fill: Color(0xFFFFC7CF),
      mid: Color(0xFFFFADB9),
      ink: Color(0xFF560B1D),
      soft: Color(0xFFFFDEE3),
      text: Color(0xFF9B1D39),
    ),
    lilac: Tone(
      fill: Color(0xFFD5CAFF),
      mid: Color(0xFFC0B0FC),
      ink: Color(0xFF2A1A63),
      soft: Color(0xFFE7E1FF),
      text: Color(0xFF4F3AA6),
    ),
    sky: Tone(
      fill: Color(0xFFB8E0FF),
      mid: Color(0xFF95CEFB),
      ink: Color(0xFF07345A),
      soft: Color(0xFFDCEFFF),
      text: Color(0xFF135A92),
    ),
    aqua: Tone(
      fill: Color(0xFFB2F0EE),
      mid: Color(0xFF8BE2E0),
      ink: Color(0xFF063D3E),
      soft: Color(0xFFD6F7F6),
      text: Color(0xFF0B6263),
    ),
    orchid: Tone(
      fill: Color(0xFFFBCBF1),
      mid: Color(0xFFF4AEE6),
      ink: Color(0xFF4F0E44),
      soft: Color(0xFFFDE4F8),
      text: Color(0xFF8A2A79),
    ),
  );

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      canvas: mix(canvas, other.canvas),
      surface: mix(surface, other.surface),
      raised: mix(raised, other.raised),
      line: mix(line, other.line),
      ink: mix(ink, other.ink),
      inkSoft: mix(inkSoft, other.inkSoft),
      mint: Tone.lerp(mint, other.mint, t),
      butter: Tone.lerp(butter, other.butter, t),
      rose: Tone.lerp(rose, other.rose, t),
      lilac: Tone.lerp(lilac, other.lilac, t),
      sky: Tone.lerp(sky, other.sky, t),
      aqua: Tone.lerp(aqua, other.aqua, t),
      orchid: Tone.lerp(orchid, other.orchid, t),
    );
  }
}
