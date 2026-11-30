import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:templum_music/src/rendering/sheet_layout.dart';
import 'package:templum_music/src/rendering/sheet_music_style.dart';
import 'package:templum_music/src/rendering/smufl/smufl.dart';

/// Paints a precomputed [SheetLayout] using SMuFL (Bravura) glyphs.
///
/// When [playbackBeat] is provided the painter repaints on every change and
/// colors the sounding notes with [SheetMusicStyle.highlightColor], without
/// rebuilding any widget.
class SheetMusicPainter extends CustomPainter {
  final SheetLayout layout;
  final SheetMusicStyle style;
  final ValueListenable<double?>? playbackBeat;
  final bool showPlaybackCursor;

  SheetMusicPainter({
    required this.layout,
    this.style = const SheetMusicStyle(),
    this.playbackBeat,
    this.showPlaybackCursor = true,
  }) : super(repaint: playbackBeat);

  @override
  void paint(Canvas canvas, Size size) {
    final sp = layout.staffSpace;
    final beat = playbackBeat?.value;

    Paint fill(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final staffPaint = fill(style.staffLineColor);
    final barPaint = fill(style.barlineColor);
    final clefPaint = fill(style.clefColor);
    final timePaint = fill(style.timeSignatureColor);
    final notePaint = fill(style.noteColor);
    final stemPaint = fill(style.stemColor);
    final accPaint = fill(style.accidentalColor);
    final restPaint = fill(style.restColor);
    final hiPaint = fill(style.highlightColor);

    final staffT = EngravingDefaults.staffLineThickness * sp;
    final ledgerT = EngravingDefaults.legerLineThickness * sp;
    final thinT = EngravingDefaults.thinBarlineThickness * sp;
    final thickT = EngravingDefaults.thickBarlineThickness * sp;
    final barGap = EngravingDefaults.thinThickBarlineSeparation * sp;

    Paint glyphPaint(PlacedGlyph g, bool active) {
      if (active && g.role != GlyphRole.rest) return hiPaint;
      return switch (g.role) {
        GlyphRole.clef => clefPaint,
        GlyphRole.timeSignature => timePaint,
        GlyphRole.notehead || GlyphRole.flag => notePaint,
        GlyphRole.accidental => accPaint,
        GlyphRole.rest => restPaint,
      };
    }

    void drawGlyph(PlacedGlyph g, Paint p) =>
        Smufl.draw(canvas, g.glyph, g.origin, sp, p, scale: g.scale);

    for (final system in layout.systems) {
      canvas.save();
      canvas.translate(0, system.middleY);

      // Staff lines.
      for (var i = -2; i <= 2; i++) {
        final y = i * sp;
        canvas.drawRect(
          Rect.fromLTRB(system.left, y - staffT / 2, system.right, y + staffT / 2),
          staffPaint,
        );
      }

      // Clef and time signature.
      Smufl.draw(
        canvas,
        system.clefGlyph,
        system.clefOrigin,
        sp,
        clefPaint,
      );
      for (final g in system.timeSignature) {
        drawGlyph(g, timePaint);
      }

      final top = -2 * sp - staffT / 2;
      final bottom = 2 * sp + staffT / 2;

      for (final m in system.measures) {
        for (final g in m.prefixGlyphs) {
          drawGlyph(g, glyphPaint(g, false));
        }

        // Barline.
        if (m.barline == BarlineType.finalBar) {
          canvas.drawRect(
            Rect.fromLTRB(m.right - thickT, top, m.right, bottom),
            barPaint,
          );
          final thinRight = m.right - thickT - barGap;
          canvas.drawRect(
            Rect.fromLTRB(thinRight - thinT, top, thinRight, bottom),
            barPaint,
          );
        } else {
          canvas.drawRect(
            Rect.fromLTRB(m.right - thinT, top, m.right, bottom),
            barPaint,
          );
        }

        for (final n in m.notes) {
          final active = beat != null && n.isSoundingAt(beat);

          // Ledger lines.
          for (final y in n.ledgerYs) {
            canvas.drawRect(
              Rect.fromLTRB(
                n.ledgerLeft,
                y - ledgerT / 2,
                n.ledgerRight,
                y + ledgerT / 2,
              ),
              staffPaint,
            );
          }
          if (n.stem != null) {
            canvas.drawRect(n.stem!, active ? hiPaint : stemPaint);
          }
          for (final g in n.glyphs) {
            drawGlyph(g, glyphPaint(g, active));
          }
        }

        for (final beam in m.beams) {
          final path = Path()..addPolygon(beam, true);
          canvas.drawPath(path, stemPaint);
        }
      }
      canvas.restore();
    }

    if (showPlaybackCursor && beat != null) {
      final c = layout.cursorAt(beat);
      if (c != null) {
        canvas.drawRect(
          Rect.fromLTWH(c.x - 0.1 * sp, c.middleY - 3.5 * sp, 0.2 * sp, 7 * sp),
          Paint()..color = style.highlightColor.withValues(alpha: 0.55),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant SheetMusicPainter oldDelegate) =>
      !identical(oldDelegate.layout, layout) ||
      oldDelegate.style != style ||
      oldDelegate.showPlaybackCursor != showPlaybackCursor ||
      oldDelegate.playbackBeat != playbackBeat;
}
