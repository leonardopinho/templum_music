import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:templum_music/src/rendering/tablature_layout.dart';

class TablaturePainter extends CustomPainter {
  final TabLayout layout;
  final Color lineColor;
  final Color numberColor;
  final Color backgroundColor;
  final Color highlightColor;
  final bool showPlaybackCursor;
  final ValueListenable<double?>? playbackBeat;

  TablaturePainter({
    required this.layout,
    this.lineColor = const Color(0xDD000000),
    this.numberColor = const Color(0xFF000000),
    this.backgroundColor = const Color(0xFFFFFFFF),
    this.highlightColor = const Color(0xFF2563EB),
    this.showPlaybackCursor = true,
    this.playbackBeat,
  }) : super(repaint: playbackBeat);

  @override
  void paint(Canvas canvas, Size size) {
    if (layout.systems.isEmpty) return;
    final beat = playbackBeat?.value;

    final linePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    final barlinePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    final maskPaint = Paint()
      ..color = backgroundColor
      ..style = PaintingStyle.fill;
    final activeMaskPaint = Paint()
      ..color = Color.alphaBlend(
        highlightColor.withValues(alpha: 0.18),
        backgroundColor,
      )
      ..style = PaintingStyle.fill;

    for (final system in layout.systems) {
      // Strings: visual top = string 1 (highest).
      for (var i = 0; i < layout.stringCount; i++) {
        final y = system.topY + i * layout.stringSpacing;
        canvas.drawLine(
          Offset(system.startX, y),
          Offset(system.endX, y),
          linePaint,
        );
      }
      canvas.drawLine(
        Offset(system.startX, system.topY),
        Offset(system.startX, system.bottomY),
        barlinePaint,
      );

      // "TAB" label.
      final tabPainter = TextPainter(
        text: TextSpan(
          text: 'T\nA\nB',
          style: TextStyle(
            color: lineColor.withValues(alpha: 0.8),
            fontSize: 13.0,
            fontWeight: FontWeight.bold,
            height: 0.95,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tabPainter.paint(
        canvas,
        Offset(system.startX + 8.0, system.centerY - tabPainter.height / 2.0),
      );

      for (final m in system.measures) {
        canvas.drawLine(
          Offset(m.endX, system.topY),
          Offset(m.endX, system.bottomY),
          barlinePaint,
        );
        if (m.isLast) {
          canvas.drawLine(
            Offset(m.endX - 4, system.topY),
            Offset(m.endX - 4, system.bottomY),
            Paint()
              ..color = lineColor
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4.0,
          );
        }

        for (final n in m.notes) {
          final active = beat != null && n.isSoundingAt(beat);
          for (final mark in n.marks) {
            canvas.drawCircle(
              mark.center,
              8.5,
              active ? activeMaskPaint : maskPaint,
            );
            final tp = TextPainter(
              text: TextSpan(
                text: mark.fret.toString(),
                style: TextStyle(
                  color: active ? highlightColor : numberColor,
                  fontSize: 12.0,
                  fontWeight: FontWeight.bold,
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();
            tp.paint(
              canvas,
              Offset(
                mark.center.dx - tp.width / 2,
                mark.center.dy - tp.height / 2,
              ),
            );
          }
        }
      }
    }

    // Playback cursor.
    if (showPlaybackCursor && beat != null) {
      final c = layout.cursorAt(beat);
      if (c != null) {
        canvas.drawLine(
          Offset(c.x, c.top),
          Offset(c.x, c.bottom),
          Paint()
            ..color = highlightColor.withValues(alpha: 0.7)
            ..strokeWidth = 2.0,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant TablaturePainter oldDelegate) =>
      !identical(oldDelegate.layout, layout) ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.numberColor != numberColor ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.highlightColor != highlightColor ||
      oldDelegate.showPlaybackCursor != showPlaybackCursor ||
      oldDelegate.playbackBeat != playbackBeat;
}
