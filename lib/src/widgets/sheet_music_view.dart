import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:templum_music/src/models/musical_models.dart';
import 'package:templum_music/src/rendering/sheet_layout.dart';
import 'package:templum_music/src/rendering/sheet_music_painter.dart';
import 'package:templum_music/src/rendering/sheet_music_style.dart';

/// Called when the user taps a note, chord or rest.
typedef SheetNoteTapCallback = void Function(Note note, int measureIndex);

/// Renders standard music notation (single staff) with SMuFL glyphs.
///
/// * [clef] — initial clef (a [Measure.clef] can change it mid-piece).
/// * [style] — colors; defaults to all-black engraving.
/// * [playbackBeat] — absolute beat position (use `ScorePlayer.playhead`);
///   notes sounding at that beat are painted with the highlight color. A
///   `null` value means "not playing": everything is drawn in normal colors.
/// * [onNoteTap] — tap handler, handy for previewing notes.
class SheetMusicView extends StatelessWidget {
  final List<Measure> measures;
  final ClefType clef;
  final SheetMusicStyle? style;

  /// Size of one staff space in logical pixels (staff height = 4 spaces).
  final double staffSpaceSize;

  final double? width;

  /// Minimum height; the view grows to fit all systems.
  final double height;

  /// Minimum width of a measure, in staff spaces.
  final double minMeasureWidth;

  /// Vertical gap between systems, in staff spaces.
  final double systemGap;

  final ValueListenable<double?>? playbackBeat;
  final bool showPlaybackCursor;
  final SheetNoteTapCallback? onNoteTap;

  @Deprecated('Use style: SheetMusicStyle(staffLineColor: ...)')
  final Color? lineColor;

  @Deprecated('Use style: SheetMusicStyle(noteColor: ...)')
  final Color? noteColor;

  const SheetMusicView({
    super.key,
    required this.measures,
    this.clef = ClefType.treble,
    this.style,
    this.staffSpaceSize = 8.0,
    this.width,
    this.height = 120.0,
    this.minMeasureWidth = 18.0,
    this.systemGap = 3.0,
    this.playbackBeat,
    this.showPlaybackCursor = true,
    this.onNoteTap,
    @Deprecated('Use style') this.lineColor,
    @Deprecated('Use style') this.noteColor,
  });

  SheetMusicStyle _resolveStyle() {
    if (style != null) return style!;
    // ignore: deprecated_member_use_from_same_package
    final line = lineColor;
    // ignore: deprecated_member_use_from_same_package
    final note = noteColor;
    if (line == null && note == null) return const SheetMusicStyle();
    const base = SheetMusicStyle();
    return base.copyWith(
      staffLineColor: line,
      barlineColor: line,
      clefColor: note,
      timeSignatureColor: note,
      noteColor: note,
      stemColor: note,
      accidentalColor: note,
      restColor: note,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double finalWidth =
            width ??
            (constraints.maxWidth.isInfinite ? 500.0 : constraints.maxWidth);

        final layout = computeSheetLayout(
          measures: measures,
          width: finalWidth,
          staffSpace: staffSpaceSize,
          clef: clef,
          minMeasureWidth: minMeasureWidth,
          systemGap: systemGap,
          minHeight: height,
        );

        Widget child = CustomPaint(
          size: layout.size,
          painter: SheetMusicPainter(
            layout: layout,
            style: _resolveStyle(),
            playbackBeat: playbackBeat,
            showPlaybackCursor: showPlaybackCursor,
          ),
        );

        if (onNoteTap != null) {
          child = GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) {
              final hit = layout.hitTest(details.localPosition);
              if (hit != null) onNoteTap!(hit.note, hit.measureIndex);
            },
            child: child,
          );
        }

        return SizedBox(
          width: layout.size.width,
          height: layout.size.height,
          child: child,
        );
      },
    );
  }
}
