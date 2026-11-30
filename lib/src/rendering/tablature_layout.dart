import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:templum_music/src/models/musical_models.dart';
import 'package:templum_music/src/rendering/measure_layout.dart';

/// Geometry shared by [TablatureView]'s painter and its tap handling.
class TabLayout {
  final List<TabSystem> systems;
  final double stringSpacing;
  final int stringCount;
  final double totalBeats;

  const TabLayout({
    required this.systems,
    required this.stringSpacing,
    required this.stringCount,
    required this.totalBeats,
  });

  TabLaidOutNote? hitTest(Offset position) {
    for (final s in systems) {
      for (final m in s.measures) {
        for (final n in m.notes) {
          if (n.hitRect.contains(position)) return n;
        }
      }
    }
    return null;
  }

  /// String/beat cell under [position], useful for editors: returns the
  /// measure index, the 1-based string and the beat inside the measure.
  ({int measureIndex, int string, double beat})? cellAt(Offset position) {
    for (final s in systems) {
      final half = stringSpacing / 2;
      if (position.dy < s.topY - half || position.dy > s.bottomY + half) {
        continue;
      }
      for (final m in s.measures) {
        if (position.dx < m.startX || position.dx > m.endX) continue;
        final string = ((position.dy - s.topY) / stringSpacing).round() + 1;
        final ratio = ((position.dx - m.contentLeft) /
                math.max(1.0, m.contentRight - m.contentLeft))
            .clamp(0.0, 1.0)
            .toDouble();
        return (
          measureIndex: m.index,
          string: string.clamp(1, stringCount),
          beat: ratio * m.measure.beatsPerMeasure,
        );
      }
    }
    return null;
  }

  /// X/Y span of the playback cursor at absolute [beat], or null.
  ({double x, double top, double bottom})? cursorAt(double beat) {
    for (final s in systems) {
      for (final m in s.measures) {
        final end = m.startBeat + m.measure.beatsPerMeasure;
        if (beat >= m.startBeat && beat < end) {
          final ratio = (beat - m.startBeat) / m.measure.beatsPerMeasure;
          return (
            x: m.contentLeft + ratio * (m.contentRight - m.contentLeft),
            top: s.topY - stringSpacing * 0.6,
            bottom: s.bottomY + stringSpacing * 0.6,
          );
        }
      }
    }
    return null;
  }
}

class TabSystem {
  final double centerY;
  final double topY;
  final double bottomY;
  final double startX;
  final double endX;
  final List<TabMeasure> measures;

  const TabSystem({
    required this.centerY,
    required this.topY,
    required this.bottomY,
    required this.startX,
    required this.endX,
    required this.measures,
  });
}

class TabMeasure {
  final int index;
  final Measure measure;
  final double startX;
  final double endX;

  /// Absolute start beat of this measure.
  final double startBeat;
  final bool isLast;
  final List<TabLaidOutNote> notes;

  const TabMeasure({
    required this.index,
    required this.measure,
    required this.startX,
    required this.endX,
    required this.startBeat,
    required this.isLast,
    required this.notes,
  });

  double get contentLeft => startX + 20.0;
  double get contentRight => endX - 20.0;
}

class TabMark {
  final Offset center;
  final int string;
  final int fret;

  const TabMark(this.center, this.string, this.fret);
}

class TabLaidOutNote {
  final Note note;
  final int measureIndex;
  final double absoluteStartBeat;
  final double absoluteEndBeat;
  final List<TabMark> marks;
  final Rect hitRect;

  const TabLaidOutNote({
    required this.note,
    required this.measureIndex,
    required this.absoluteStartBeat,
    required this.absoluteEndBeat,
    required this.marks,
    required this.hitRect,
  });

  bool isSoundingAt(double beat) =>
      beat >= absoluteStartBeat && beat < absoluteEndBeat;
}

/// Lays out tab measures. Notes with pitches but no tab positions are placed
/// on the lowest fret available in [tuning].
TabLayout computeTabLayout({
  required List<Measure> measures,
  required double width,
  required double stringSpacing,
  required int stringCount,
  required Tuning tuning,
  int maxFret = 24,
}) {
  const startX = 16.0;
  final endX = width - 16.0;
  final availableWidth = endX - startX;
  const leftMargin = 40.0;
  const minMeasureWidth = 140.0;
  const systemSpacing = 120.0;

  final base = buildMeasureLayout(
    measures: measures,
    availableWidth: availableWidth,
    leftMargin: leftMargin,
    minMeasureWidth: minMeasureWidth,
  );

  final starts = <double>[];
  var cursor = 0.0;
  for (final m in measures) {
    starts.add(cursor);
    cursor += m.beatsPerMeasure;
  }

  final halfOffset = (stringCount - 1) / 2.0;
  final systems = <TabSystem>[];
  var measureIndex = 0;
  for (var lineIdx = 0; lineIdx < base.lines.length; lineIdx++) {
    final line = base.lines[lineIdx];
    final centerY = 50.0 + lineIdx * systemSpacing;
    final topY = centerY - halfOffset * stringSpacing;
    final bottomY = centerY + halfOffset * stringSpacing;
    final measureWidth = (availableWidth - leftMargin) / line.length;

    final tabMeasures = <TabMeasure>[];
    for (var k = 0; k < line.length; k++) {
      final m = line[k];
      final mi = measureIndex++;
      final mStart = startX + leftMargin + k * measureWidth;
      final mEnd = mStart + measureWidth;
      final notes = <TabLaidOutNote>[];
      for (final n in m.notes) {
        var positions = n.tabPositions;
        if (positions.isEmpty && n.pitches.isNotEmpty) {
          positions = _autoPositions(n.pitches, tuning, maxFret);
        }
        if (positions.isEmpty) continue;
        final x =
            mStart + 20.0 + (n.startBeat / m.beatsPerMeasure) * (measureWidth - 40.0);
        final marks = <TabMark>[];
        for (final p in positions) {
          if (p.string < 1 || p.string > stringCount) continue;
          final y = centerY - (halfOffset - (p.string - 1)) * stringSpacing;
          marks.add(TabMark(Offset(x, y), p.string, p.fret));
        }
        if (marks.isEmpty) continue;
        final ys = marks.map((t) => t.center.dy);
        final hit = Rect.fromLTRB(
          x - 10,
          ys.reduce(math.min) - stringSpacing / 2,
          x + 10,
          ys.reduce(math.max) + stringSpacing / 2,
        );
        notes.add(
          TabLaidOutNote(
            note: n,
            measureIndex: mi,
            absoluteStartBeat: starts[mi] + n.startBeat,
            absoluteEndBeat: starts[mi] + n.endBeat,
            marks: marks,
            hitRect: hit,
          ),
        );
      }
      tabMeasures.add(
        TabMeasure(
          index: mi,
          measure: m,
          startX: mStart,
          endX: mEnd,
          startBeat: starts[mi],
          isLast: mi == measures.length - 1,
          notes: notes,
        ),
      );
    }
    systems.add(
      TabSystem(
        centerY: centerY,
        topY: topY,
        bottomY: bottomY,
        startX: startX,
        endX: endX,
        measures: tabMeasures,
      ),
    );
  }

  return TabLayout(
    systems: systems,
    stringSpacing: stringSpacing,
    stringCount: stringCount,
    totalBeats: cursor,
  );
}

/// Picks a playable position for each pitch: lowest fret, one pitch per
/// string, highest pitch on the highest available string.
List<TabPosition> _autoPositions(
  List<Pitch> pitches,
  Tuning tuning,
  int maxFret,
) {
  final used = <int>{};
  final result = <TabPosition>[];
  final sorted = [...pitches]..sort((a, b) => b.midi.compareTo(a.midi));
  for (final p in sorted) {
    for (final pos in tuning.positionsOf(p, maxFret: maxFret)) {
      if (used.add(pos.string)) {
        result.add(pos);
        break;
      }
    }
  }
  return result;
}
