import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:templum_music/src/models/musical_models.dart';
import 'package:templum_music/src/rendering/measure_layout.dart';
import 'package:templum_music/src/rendering/tablature_layout.dart';
import 'package:templum_music/src/rendering/tablature_painter.dart';

/// Called when the user taps a tab number (or chord) in a [TablatureView].
typedef TabNoteTapCallback = void Function(Note note, int measureIndex);

/// Called when the user taps an empty string cell — the building block for an
/// editor: [string] is 1-based, [beat] is the position inside the measure.
typedef TabCellTapCallback =
    void Function(int measureIndex, int string, double beat);

class TablatureView extends StatelessWidget {
  final List<Measure> measures;

  /// Used to place notes that only have pitches; defaults to standard guitar.
  final Tuning tuning;
  final Color lineColor;
  final Color numberColor;
  final Color backgroundColor;
  final Color highlightColor;
  final double stringSpacing;

  /// Number of strings drawn; defaults to [tuning]'s string count.
  final int? stringCount;
  final double? width;
  final double height;

  /// Absolute beat position (use `ScorePlayer.playhead`); sounding notes are
  /// highlighted and a cursor is drawn. `null` = not playing (no highlight).
  final ValueListenable<double?>? playbackBeat;
  final bool showPlaybackCursor;
  final TabNoteTapCallback? onNoteTap;
  final TabCellTapCallback? onCellTap;

  const TablatureView({
    super.key,
    required this.measures,
    this.tuning = Tuning.standardGuitar,
    this.lineColor = const Color(0xDD000000),
    this.numberColor = const Color(0xFF000000),
    this.backgroundColor = const Color(0xFFFFFFFF),
    this.highlightColor = const Color(0xFF2563EB),
    this.stringSpacing = 14.0,
    this.stringCount,
    this.width,
    this.height = 180.0,
    this.playbackBeat,
    this.showPlaybackCursor = true,
    this.onNoteTap,
    this.onCellTap,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double finalWidth =
            width ??
            (constraints.maxWidth.isInfinite ? 500.0 : constraints.maxWidth);

        final layout = computeTabLayout(
          measures: measures,
          width: finalWidth,
          stringSpacing: stringSpacing,
          stringCount: stringCount ?? tuning.stringCount,
          tuning: tuning,
        );

        final double finalHeight =
            RenderDimensionEstimator.estimateSystemHeight(
              lineCount: layout.systems.length,
              lineSpacing: 120.0,
              extraPadding: 40.0,
              minHeight: height,
            );

        Widget child = CustomPaint(
          size: Size(finalWidth, finalHeight),
          painter: TablaturePainter(
            layout: layout,
            lineColor: lineColor,
            numberColor: numberColor,
            backgroundColor: backgroundColor,
            highlightColor: highlightColor,
            showPlaybackCursor: showPlaybackCursor,
            playbackBeat: playbackBeat,
          ),
        );

        if (onNoteTap != null || onCellTap != null) {
          child = GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) {
              final hit = layout.hitTest(details.localPosition);
              if (hit != null) {
                onNoteTap?.call(hit.note, hit.measureIndex);
                return;
              }
              final cell = layout.cellAt(details.localPosition);
              if (cell != null) {
                onCellTap?.call(cell.measureIndex, cell.string, cell.beat);
              }
            },
            child: child,
          );
        }

        return SizedBox(width: finalWidth, height: finalHeight, child: child);
      },
    );
  }
}
