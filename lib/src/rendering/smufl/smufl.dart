/// Vector music glyphs following the SMuFL standard, with outlines taken from
/// the Bravura font (SIL Open Font License 1.1).
///
/// Glyphs are stored as path commands in staff-space units, so they render
/// crisply at any size without bundling or loading a font asset.
library;

import 'dart:ui';

part 'smufl_glyph_data.dart';

/// The SMuFL glyphs used by the notation renderer.
enum SmuflGlyph {
  gClef,
  gClef8vb,
  cClef,
  fClef,
  percussionClef,
  noteheadWhole,
  noteheadHalf,
  noteheadBlack,
  flag8thUp,
  flag8thDown,
  flag16thUp,
  flag16thDown,
  restWhole,
  restHalf,
  restQuarter,
  rest8th,
  rest16th,
  accidentalFlat,
  accidentalNatural,
  accidentalSharp,
  accidentalDoubleSharp,
  accidentalDoubleFlat,
  timeSig0,
  timeSig1,
  timeSig2,
  timeSig3,
  timeSig4,
  timeSig5,
  timeSig6,
  timeSig7,
  timeSig8,
  timeSig9,
}

/// Outline and metrics of one glyph. All values are in staff spaces, relative
/// to the SMuFL glyph origin, with the Y axis pointing down (canvas space).
class SmuflGlyphData {
  final int codepoint;
  final double advance;
  final double bboxLeft;
  final double bboxTop;
  final double bboxRight;
  final double bboxBottom;

  /// Stem attachment anchors (e.g. `stemUpSE`), already in canvas space.
  final Map<String, Offset> anchors;

  /// Encoded path: 0=moveTo 1=lineTo 2=cubicTo 3=close 4=quadTo.
  final List<double> commands;

  const SmuflGlyphData({
    required this.codepoint,
    required this.advance,
    required this.bboxLeft,
    required this.bboxTop,
    required this.bboxRight,
    required this.bboxBottom,
    required this.anchors,
    required this.commands,
  });

  double get width => bboxRight - bboxLeft;
}

/// Draws SMuFL glyphs on a canvas.
abstract final class Smufl {
  static final Map<SmuflGlyph, Path> _pathCache = {};

  static SmuflGlyphData data(SmuflGlyph glyph) => _glyphData[glyph]!;

  /// Glyph outline at 1 staff space = 1 logical pixel.
  static Path unitPath(SmuflGlyph glyph) =>
      _pathCache.putIfAbsent(glyph, () => _buildPath(data(glyph).commands));

  /// Paints [glyph] with its SMuFL origin at [origin], sized for a staff whose
  /// spaces are [staffSpace] pixels tall. [scale] shrinks/enlarges the glyph
  /// (e.g. 0.75 for a cue-sized clef change).
  static void draw(
    Canvas canvas,
    SmuflGlyph glyph,
    Offset origin,
    double staffSpace,
    Paint paint, {
    double scale = 1.0,
  }) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.scale(staffSpace * scale);
    canvas.drawPath(unitPath(glyph), paint);
    canvas.restore();
  }

  /// Bounding box of [glyph] drawn at [origin].
  static Rect bounds(
    SmuflGlyph glyph,
    Offset origin,
    double staffSpace, {
    double scale = 1.0,
  }) {
    final d = data(glyph);
    final s = staffSpace * scale;
    return Rect.fromLTRB(
      origin.dx + d.bboxLeft * s,
      origin.dy + d.bboxTop * s,
      origin.dx + d.bboxRight * s,
      origin.dy + d.bboxBottom * s,
    );
  }

  /// Anchor [name] of [glyph] in staff spaces (canvas orientation), or
  /// [Offset.zero] when the font defines none.
  static Offset anchor(SmuflGlyph glyph, String name) =>
      data(glyph).anchors[name] ?? Offset.zero;

  /// Time-signature digit glyph for 0-9.
  static SmuflGlyph timeSigDigit(int digit) {
    assert(digit >= 0 && digit <= 9);
    return SmuflGlyph.values[SmuflGlyph.timeSig0.index + digit];
  }

  static Path _buildPath(List<double> c) {
    final path = Path();
    var i = 0;
    while (i < c.length) {
      final op = c[i++].toInt();
      switch (op) {
        case 0:
          path.moveTo(c[i], c[i + 1]);
          i += 2;
        case 1:
          path.lineTo(c[i], c[i + 1]);
          i += 2;
        case 2:
          path.cubicTo(c[i], c[i + 1], c[i + 2], c[i + 3], c[i + 4], c[i + 5]);
          i += 6;
        case 3:
          path.close();
        case 4:
          path.quadraticBezierTo(c[i], c[i + 1], c[i + 2], c[i + 3]);
          i += 4;
        default:
          throw StateError('Unknown glyph path command $op');
      }
    }
    return path;
  }
}
