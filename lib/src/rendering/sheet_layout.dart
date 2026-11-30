import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import 'package:templum_music/src/models/musical_models.dart';
import 'package:templum_music/src/rendering/smufl/smufl.dart';

/// Engraving layout for a list of measures.
///
/// All horizontal values are absolute canvas X coordinates. All vertical
/// values inside a [LaidOutSystem] are relative to that system's middle staff
/// line (`y = 0`), negative = up. [LaidOutSystem.middleY] gives the absolute
/// position of that line.
class SheetLayout {
  final double staffSpace;
  final List<LaidOutSystem> systems;
  final Size size;

  /// Total duration of the score in beats.
  final double totalBeats;

  const SheetLayout({
    required this.staffSpace,
    required this.systems,
    required this.size,
    required this.totalBeats,
  });

  /// Playback cursor at absolute [beat]: X and the system's middle-line Y.
  ({double x, double middleY})? cursorAt(double beat) {
    final headHalf = Smufl.data(SmuflGlyph.noteheadBlack).width * staffSpace / 2;
    for (final s in systems) {
      for (final m in s.measures) {
        final beats = m.measure.beatsPerMeasure;
        if (beat >= m.startBeat && beat < m.startBeat + beats) {
          final ratio = (beat - m.startBeat) / beats;
          return (
            x: m.noteXStart + ratio * (m.noteXEnd - m.noteXStart) + headHalf,
            middleY: s.middleY,
          );
        }
      }
    }
    return null;
  }

  /// Returns the note/rest under [position] (canvas coordinates), if any.
  LaidOutNote? hitTest(Offset position) {
    for (final system in systems) {
      final local = position.translate(0, -system.middleY);
      for (final measure in system.measures) {
        for (final note in measure.notes) {
          if (note.hitRect.contains(local)) return note;
        }
      }
    }
    return null;
  }
}

class LaidOutSystem {
  /// Absolute Y of the middle staff line.
  final double middleY;
  final double left;
  final double right;
  final ClefType clef;
  final SmuflGlyph clefGlyph;
  final Offset clefOrigin;
  final List<PlacedGlyph> timeSignature;
  final List<LaidOutMeasure> measures;

  const LaidOutSystem({
    required this.middleY,
    required this.left,
    required this.right,
    required this.clef,
    required this.clefGlyph,
    required this.clefOrigin,
    required this.timeSignature,
    required this.measures,
  });
}

enum BarlineType { regular, finalBar }

class LaidOutMeasure {
  final int index;
  final Measure measure;
  final double left;
  final double right;

  /// Absolute beat (from the start of the score) at which this measure begins.
  final double startBeat;
  final ClefType clef;

  /// Glyphs drawn at the start of the measure (cue-size clef change and/or a
  /// time-signature change).
  final List<PlacedGlyph> prefixGlyphs;
  final List<LaidOutNote> notes;
  final List<List<Offset>> beams;
  final BarlineType barline;

  /// X of a notehead's left edge at beat 0 and at the end of the measure.
  final double noteXStart;
  final double noteXEnd;

  const LaidOutMeasure({
    required this.index,
    required this.measure,
    required this.left,
    required this.right,
    required this.startBeat,
    required this.clef,
    required this.prefixGlyphs,
    required this.notes,
    required this.beams,
    required this.barline,
    required this.noteXStart,
    required this.noteXEnd,
  });
}

/// A glyph with its origin; Y relative to the system's middle line.
class PlacedGlyph {
  final SmuflGlyph glyph;
  final Offset origin;
  final double scale;
  final GlyphRole role;

  const PlacedGlyph(this.glyph, this.origin, this.role, {this.scale = 1.0});
}

enum GlyphRole { clef, timeSignature, notehead, accidental, flag, rest }

/// One rhythmic event (note, chord or rest) after layout.
class LaidOutNote {
  final Note note;
  final int measureIndex;

  /// Absolute beat (from the start of the score).
  final double absoluteStartBeat;
  final double absoluteEndBeat;

  /// Noteheads, accidentals, flags and rest glyphs.
  final List<PlacedGlyph> glyphs = [];

  /// Ledger line Y positions and horizontal extent.
  final List<double> ledgerYs = [];
  double ledgerLeft = 0;
  double ledgerRight = 0;

  /// Stem rectangle, if the note has a stem.
  Rect? stem;

  Rect hitRect = Rect.zero;

  // Working data used while laying out.
  final List<int> _positions;
  bool _stemUp = true;
  double _x = 0;

  LaidOutNote._({
    required this.note,
    required this.measureIndex,
    required this.absoluteStartBeat,
    required List<int> positions,
  }) : absoluteEndBeat = absoluteStartBeat + note.duration.beats,
       _positions = positions;

  bool isSoundingAt(double beat) =>
      beat >= absoluteStartBeat && beat < absoluteEndBeat;
}

/// Computes the layout of [measures] for the given canvas [width].
///
/// [minMeasureWidth] and [systemGap] are expressed in staff spaces.
SheetLayout computeSheetLayout({
  required List<Measure> measures,
  required double width,
  required double staffSpace,
  ClefType clef = ClefType.treble,
  double minMeasureWidth = 18.0,
  double systemGap = 3.0,
  double minHeight = 0.0,
}) {
  final sp = staffSpace;
  final padX = 1.5 * sp;
  final left = padX;
  final right = math.max(left + minMeasureWidth * sp, width - padX);

  // Absolute start beat of each measure.
  final measureStarts = <double>[];
  var beatCursor = 0.0;
  for (final m in measures) {
    measureStarts.add(beatCursor);
    beatCursor += m.beatsPerMeasure;
  }

  final systems = <LaidOutSystem>[];
  var currentClef = clef;
  var idx = 0;
  double? previousContentWidth;
  var y = 0.0;

  while (idx < measures.length) {
    final first = measures[idx];
    final systemClef = first.clef ?? currentClef;
    final showTime =
        idx == 0 ||
        first.beatsPerMeasure != measures[idx - 1].beatsPerMeasure;

    // ---- System header: clef (+ time signature) ----
    final clefGlyph = _clefGlyph(systemClef);
    final clefOrigin = Offset(left + 0.5 * sp, _clefY(systemClef, sp));
    var headerRight = clefOrigin.dx + Smufl.data(clefGlyph).bboxRight * sp;
    final timeGlyphs = <PlacedGlyph>[];
    if (showTime) {
      final x0 = headerRight + 1.0 * sp;
      final w = _placeTimeSignature(first, x0, sp, timeGlyphs);
      headerRight = x0 + w;
    }
    final measuresLeft = headerRight + 1.0 * sp;
    final available = right - measuresLeft;

    // ---- Decide how many measures fit ----
    var count = math.max(1, (available / (minMeasureWidth * sp)).floor());
    count = math.min(count, measures.length - idx);
    final isLastSystem = idx + count >= measures.length;

    // Extra width needed by mid-system clef / time-signature changes.
    final prefixWidths = <double>[];
    var clefTracker = systemClef;
    for (var k = 0; k < count; k++) {
      final mi = idx + k;
      final m = measures[mi];
      var w = 0.0;
      if (k > 0) {
        if (m.clef != null && m.clef != clefTracker) {
          w += Smufl.data(_clefGlyph(m.clef!)).bboxRight * sp * _cueScale +
              0.8 * sp;
        }
        if (m.beatsPerMeasure != measures[mi - 1].beatsPerMeasure) {
          w += _timeSignatureWidth(m, sp) + 1.2 * sp;
        }
      }
      if (m.clef != null) clefTracker = m.clef!;
      prefixWidths.add(w);
    }
    final totalPrefix = prefixWidths.fold(0.0, (a, b) => a + b);
    var contentWidth = (available - totalPrefix) / count;
    // Don't stretch a short final system across the whole page.
    if (isLastSystem &&
        systems.isNotEmpty &&
        previousContentWidth != null &&
        contentWidth > previousContentWidth) {
      contentWidth = previousContentWidth;
    }
    previousContentWidth = contentWidth;

    // ---- Lay out the measures of this system ----
    final laidMeasures = <LaidOutMeasure>[];
    var x = measuresLeft;
    var measureClef = systemClef;
    for (var k = 0; k < count; k++) {
      final mi = idx + k;
      final m = measures[mi];
      final mLeft = x;
      final mRight = x + prefixWidths[k] + contentWidth;
      final prefix = <PlacedGlyph>[];
      var px = mLeft + 0.5 * sp;
      if (k > 0 && m.clef != null && m.clef != measureClef) {
        final g = _clefGlyph(m.clef!);
        prefix.add(
          PlacedGlyph(
            g,
            Offset(px, _clefY(m.clef!, sp)),
            GlyphRole.clef,
            scale: _cueScale,
          ),
        );
        px += Smufl.data(g).bboxRight * sp * _cueScale + 0.8 * sp;
      }
      if (k > 0 && m.beatsPerMeasure != measures[mi - 1].beatsPerMeasure) {
        px += _placeTimeSignature(m, px, sp, prefix) + 1.2 * sp;
      }
      if (m.clef != null) measureClef = m.clef!;

      final isFinal = mi == measures.length - 1;
      laidMeasures.add(
        _layoutMeasure(
          measure: m,
          index: mi,
          left: mLeft,
          contentLeft: mLeft + prefixWidths[k],
          right: mRight,
          startBeat: measureStarts[mi],
          clef: measureClef,
          sp: sp,
          prefix: prefix,
          barline: isFinal ? BarlineType.finalBar : BarlineType.regular,
        ),
      );
      x = mRight;
    }
    currentClef = measureClef;

    // ---- Vertical extent of this system ----
    var minY = -2.0 * sp;
    var maxY = 2.0 * sp;
    void include(Rect r) {
      minY = math.min(minY, r.top);
      maxY = math.max(maxY, r.bottom);
    }

    include(Smufl.bounds(clefGlyph, clefOrigin, sp));
    for (final lm in laidMeasures) {
      for (final g in lm.prefixGlyphs) {
        include(Smufl.bounds(g.glyph, g.origin, sp, scale: g.scale));
      }
      for (final n in lm.notes) {
        for (final g in n.glyphs) {
          include(Smufl.bounds(g.glyph, g.origin, sp, scale: g.scale));
        }
        if (n.stem != null) include(n.stem!);
      }
      for (final beam in lm.beams) {
        for (final p in beam) {
          minY = math.min(minY, p.dy);
          maxY = math.max(maxY, p.dy);
        }
      }
    }

    final topMargin = systems.isEmpty ? 1.0 * sp : systemGap * sp;
    final middleY = y + topMargin - minY;
    y = middleY + maxY;

    systems.add(
      LaidOutSystem(
        middleY: middleY,
        left: left,
        right: x,
        clef: systemClef,
        clefGlyph: clefGlyph,
        clefOrigin: clefOrigin,
        timeSignature: timeGlyphs,
        measures: laidMeasures,
      ),
    );
    idx += count;
  }

  final height = math.max(minHeight, y + 1.0 * sp);
  return SheetLayout(
    staffSpace: sp,
    systems: systems,
    size: Size(width, height),
    totalBeats: beatCursor,
  );
}

const double _cueScale = 0.75;

SmuflGlyph _clefGlyph(ClefType clef) => switch (clef) {
  ClefType.treble => SmuflGlyph.gClef,
  ClefType.treble8vb => SmuflGlyph.gClef8vb,
  ClefType.bass => SmuflGlyph.fClef,
  ClefType.alto || ClefType.tenor => SmuflGlyph.cClef,
  ClefType.percussion => SmuflGlyph.percussionClef,
};

/// Y of the clef origin (the line the clef "names"), relative to middle line.
double _clefY(ClefType clef, double sp) => switch (clef) {
  ClefType.treble || ClefType.treble8vb => 1.0 * sp, // G on 2nd line
  ClefType.bass => -1.0 * sp, // F on 4th line
  ClefType.alto => 0.0, // C on 3rd line
  ClefType.tenor => -1.0 * sp, // C on 4th line
  ClefType.percussion => 0.0,
};

int _numerator(Measure m) => m.beatsPerMeasure.round();

List<SmuflGlyph> _digits(int value) =>
    value.toString().split('').map((d) => Smufl.timeSigDigit(int.parse(d))).toList();

double _digitsWidth(List<SmuflGlyph> glyphs, double sp) =>
    glyphs.fold(0.0, (w, g) => w + Smufl.data(g).advance * sp);

double _timeSignatureWidth(Measure m, double sp) => math.max(
  _digitsWidth(_digits(_numerator(m)), sp),
  _digitsWidth(_digits(4), sp),
);

/// Places a time signature (numerator over /4) starting at [x0]; returns its
/// width.
double _placeTimeSignature(
  Measure m,
  double x0,
  double sp,
  List<PlacedGlyph> out,
) {
  final top = _digits(_numerator(m));
  final bottom = _digits(4);
  final width = math.max(_digitsWidth(top, sp), _digitsWidth(bottom, sp));
  void row(List<SmuflGlyph> glyphs, double y) {
    var x = x0 + (width - _digitsWidth(glyphs, sp)) / 2;
    for (final g in glyphs) {
      out.add(PlacedGlyph(g, Offset(x, y), GlyphRole.timeSignature));
      x += Smufl.data(g).advance * sp;
    }
  }

  row(top, -1.0 * sp);
  row(bottom, 1.0 * sp);
  return width;
}

SmuflGlyph _noteheadGlyph(NoteDuration d) => switch (d) {
  NoteDuration.whole => SmuflGlyph.noteheadWhole,
  NoteDuration.half => SmuflGlyph.noteheadHalf,
  _ => SmuflGlyph.noteheadBlack,
};

SmuflGlyph _restGlyph(NoteDuration d) => switch (d) {
  NoteDuration.whole => SmuflGlyph.restWhole,
  NoteDuration.half => SmuflGlyph.restHalf,
  NoteDuration.quarter => SmuflGlyph.restQuarter,
  NoteDuration.eighth => SmuflGlyph.rest8th,
  NoteDuration.sixteenth => SmuflGlyph.rest16th,
};

SmuflGlyph _accidentalGlyph(int alter) => switch (alter) {
  -2 => SmuflGlyph.accidentalDoubleFlat,
  -1 => SmuflGlyph.accidentalFlat,
  1 => SmuflGlyph.accidentalSharp,
  2 => SmuflGlyph.accidentalDoubleSharp,
  _ => SmuflGlyph.accidentalNatural,
};

bool _isBeamable(Note n) =>
    !n.isRest &&
    n.pitches.isNotEmpty &&
    (n.duration == NoteDuration.eighth || n.duration == NoteDuration.sixteenth);

/// Stem direction for a set of staff positions: the note furthest from the
/// middle line decides; notes on/above the middle line get stems down.
bool _stemUpFor(int minPos, int maxPos) => (minPos + maxPos) < 0;

LaidOutMeasure _layoutMeasure({
  required Measure measure,
  required int index,
  required double left,
  required double contentLeft,
  required double right,
  required double startBeat,
  required ClefType clef,
  required double sp,
  required List<PlacedGlyph> prefix,
  required BarlineType barline,
}) {
  const eps = 1e-6;
  final sorted = [...measure.notes]
    ..sort((a, b) => a.startBeat.compareTo(b.startBeat));

  final notes = <LaidOutNote>[];
  for (final n in sorted) {
    final positions = n.pitches.map(clef.staffPosition).toList()..sort();
    notes.add(
      LaidOutNote._(
        note: n,
        measureIndex: index,
        absoluteStartBeat: startBeat + n.startBeat,
        positions: positions,
      ),
    );
  }

  // ---- Accidentals (persist until the end of the measure) ----
  final memory = <int, int>{};
  // For each note: list of (position, glyph) needing an accidental.
  final accidentals = <LaidOutNote, List<(int, SmuflGlyph)>>{};
  for (final ln in notes) {
    final pitches = [...ln.note.pitches]
      ..sort((a, b) => a.diatonicIndex.compareTo(b.diatonicIndex));
    final list = <(int, SmuflGlyph)>[];
    for (final p in pitches) {
      final shown = memory[p.diatonicIndex] ?? 0;
      if (p.alter != shown) {
        list.add((clef.staffPosition(p), _accidentalGlyph(p.alter)));
        memory[p.diatonicIndex] = p.alter;
      }
    }
    if (list.isNotEmpty) accidentals[ln] = list;
  }

  // Assign accidental columns (top to bottom, avoid vertical clashes).
  final accidentalColumns = <LaidOutNote, List<(int, SmuflGlyph, int)>>{};
  for (final entry in accidentals.entries) {
    final items = [...entry.value]..sort((a, b) => b.$1.compareTo(a.$1));
    final columns = <List<int>>[];
    final placed = <(int, SmuflGlyph, int)>[];
    for (final (pos, glyph) in items) {
      var col = 0;
      while (col < columns.length &&
          columns[col].any((p) => (p - pos).abs() < 6)) {
        col++;
      }
      if (col == columns.length) columns.add([]);
      columns[col].add(pos);
      placed.add((pos, glyph, col));
    }
    accidentalColumns[entry.key] = placed;
  }

  // ---- Horizontal positions ----
  const accColumnWidth = 1.2;
  var lead = 1.5 * sp;
  for (final ln in notes) {
    if (ln.note.startBeat.abs() < eps && accidentalColumns[ln] != null) {
      final cols =
          accidentalColumns[ln]!.map((e) => e.$3).reduce(math.max) + 1;
      lead = math.max(lead, 1.0 * sp + cols * accColumnWidth * sp);
    }
  }
  final xStart = contentLeft + lead;
  final xEnd = right - 1.5 * sp - Smufl.data(SmuflGlyph.noteheadBlack).width * sp;
  double xAt(double beat) =>
      xStart + (beat / measure.beatsPerMeasure) * math.max(0.0, xEnd - xStart);

  for (final ln in notes) {
    final n = ln.note;
    final fullMeasureRest =
        n.isRest &&
        notes.length == 1 &&
        n.startBeat.abs() < eps &&
        n.duration.beats >= measure.beatsPerMeasure - eps;
    if (fullMeasureRest) {
      final w = Smufl.data(_restGlyph(n.duration)).width * sp;
      ln._x = (contentLeft + right) / 2 - w / 2;
    } else {
      ln._x = xAt(n.startBeat);
    }
  }

  // ---- Beam groups ----
  final groupSpan = measure.beatsPerMeasure == 4.0 ? 2.0 : 1.0;
  final groups = <List<LaidOutNote>>[];
  List<LaidOutNote>? current;
  for (final ln in notes) {
    final n = ln.note;
    if (!_isBeamable(n)) {
      current = null;
      continue;
    }
    final prev = current?.last.note;
    final sameSpan =
        prev != null &&
        ((prev.startBeat + eps) / groupSpan).floor() ==
            ((n.startBeat + eps) / groupSpan).floor();
    final contiguous = prev != null && (n.startBeat - prev.endBeat).abs() < eps;
    if (current != null && sameSpan && contiguous) {
      current.add(ln);
    } else {
      current = [ln];
      groups.add(current);
    }
  }
  final beamGroups = groups.where((g) => g.length >= 2).toList();
  final beamed = <LaidOutNote>{for (final g in beamGroups) ...g};

  // ---- Stem directions ----
  for (final ln in notes) {
    if (ln._positions.isEmpty) continue;
    ln._stemUp = _stemUpFor(ln._positions.first, ln._positions.last);
  }
  for (final g in beamGroups) {
    final all = g.expand((ln) => ln._positions);
    final up = _stemUpFor(all.reduce(math.min), all.reduce(math.max));
    for (final ln in g) {
      ln._stemUp = up;
    }
  }

  // ---- Noteheads, ledger lines, accidentals, rests ----
  double yOf(int pos) => -pos * sp / 2;
  final stemW = EngravingDefaults.stemThickness * sp;
  for (final ln in notes) {
    final n = ln.note;
    if (ln._positions.isEmpty) {
      // Tab-only notes (fret without pitch) have nothing to draw on a staff.
      if (!n.isRest) continue;
      final g = _restGlyph(n.duration);
      final ry = n.duration == NoteDuration.whole ? -1.0 * sp : 0.0;
      final origin = Offset(ln._x, ry);
      ln.glyphs.add(PlacedGlyph(g, origin, GlyphRole.rest));
      ln.hitRect = Smufl.bounds(g, origin, sp).inflate(0.4 * sp);
      continue;
    }

    final headGlyph = _noteheadGlyph(n.duration);
    final headW = Smufl.data(headGlyph).width * sp;
    final pos = ln._positions;
    final up = ln._stemUp;
    final displaced = List<bool>.filled(pos.length, false);
    if (up || n.duration == NoteDuration.whole) {
      for (var i = 1; i < pos.length; i++) {
        displaced[i] = pos[i] - pos[i - 1] == 1 && !displaced[i - 1];
      }
    } else {
      for (var i = pos.length - 2; i >= 0; i--) {
        displaced[i] = pos[i + 1] - pos[i] == 1 && !displaced[i + 1];
      }
    }
    final shift = n.duration == NoteDuration.whole
        ? headW
        : (up ? headW - stemW : -(headW - stemW));

    var minX = ln._x;
    var maxX = ln._x + headW;
    for (var i = 0; i < pos.length; i++) {
      final hx = displaced[i] ? ln._x + shift : ln._x;
      minX = math.min(minX, hx);
      maxX = math.max(maxX, hx + headW);
      ln.glyphs.add(
        PlacedGlyph(headGlyph, Offset(hx, yOf(pos[i])), GlyphRole.notehead),
      );
    }

    // Ledger lines.
    final ext = EngravingDefaults.legerLineExtension * sp;
    ln.ledgerLeft = minX - ext;
    ln.ledgerRight = maxX + ext;
    for (var l = 6; l <= pos.last; l += 2) {
      ln.ledgerYs.add(yOf(l));
    }
    for (var l = -6; l >= pos.first; l -= 2) {
      ln.ledgerYs.add(yOf(l));
    }

    // Accidentals.
    var accLeft = minX;
    for (final (apos, glyph, col) in accidentalColumns[ln] ?? const <(int, SmuflGlyph, int)>[]) {
      final colRight = minX - 0.25 * sp - col * accColumnWidth * sp;
      final w = Smufl.data(glyph).width * sp;
      final origin = Offset(colRight - w, yOf(apos));
      ln.glyphs.add(PlacedGlyph(glyph, origin, GlyphRole.accidental));
      accLeft = math.min(accLeft, origin.dx);
    }

    ln.hitRect = Rect.fromLTRB(
      accLeft - 0.3 * sp,
      yOf(pos.last) - 1.0 * sp,
      maxX + 0.3 * sp,
      yOf(pos.first) + 1.0 * sp,
    );
  }

  // ---- Stems and flags for unbeamed notes ----
  for (final ln in notes) {
    final n = ln.note;
    if (ln._positions.isEmpty || n.duration == NoteDuration.whole) continue;
    if (beamed.contains(ln)) continue;
    final topY = yOf(ln._positions.last);
    final bottomY = yOf(ln._positions.first);
    final headGlyph = _noteheadGlyph(n.duration);
    final hasFlag =
        n.duration == NoteDuration.eighth || n.duration == NoteDuration.sixteenth;
    final extra = n.duration == NoteDuration.sixteenth ? 0.5 * sp : 0.0;
    if (ln._stemUp) {
      final a = Smufl.anchor(headGlyph, 'stemUpSE');
      final stemRight = ln._x + a.dx * sp;
      final end = math.min(topY - 3.5 * sp - extra, 0.0);
      ln.stem = Rect.fromLTRB(stemRight - stemW, end, stemRight, bottomY + a.dy * sp);
      if (hasFlag) {
        final flag = n.duration == NoteDuration.eighth
            ? SmuflGlyph.flag8thUp
            : SmuflGlyph.flag16thUp;
        final fa = Smufl.anchor(flag, 'stemUpNW');
        ln.glyphs.add(
          PlacedGlyph(
            flag,
            Offset(stemRight - stemW - fa.dx * sp, end - fa.dy * sp),
            GlyphRole.flag,
          ),
        );
      }
    } else {
      final a = Smufl.anchor(headGlyph, 'stemDownNW');
      final stemLeft = ln._x + a.dx * sp;
      final end = math.max(bottomY + 3.5 * sp + extra, 0.0);
      ln.stem = Rect.fromLTRB(stemLeft, topY + a.dy * sp, stemLeft + stemW, end);
      if (hasFlag) {
        final flag = n.duration == NoteDuration.eighth
            ? SmuflGlyph.flag8thDown
            : SmuflGlyph.flag16thDown;
        final fa = Smufl.anchor(flag, 'stemDownSW');
        ln.glyphs.add(
          PlacedGlyph(
            flag,
            Offset(stemLeft - fa.dx * sp, end - fa.dy * sp),
            GlyphRole.flag,
          ),
        );
      }
    }
    ln.hitRect = ln.hitRect.expandToInclude(ln.stem!);
  }

  // ---- Beams ----
  final beams = <List<Offset>>[];
  final beamT = EngravingDefaults.beamThickness * sp;
  final beamGap = (EngravingDefaults.beamThickness + EngravingDefaults.beamSpacing) * sp;
  for (final g in beamGroups) {
    final up = g.first._stemUp;
    const headGlyph = SmuflGlyph.noteheadBlack;
    final aUp = Smufl.anchor(headGlyph, 'stemUpSE');
    final aDown = Smufl.anchor(headGlyph, 'stemDownNW');

    // Stem x (left edge), stem start y and natural stem end for each note.
    final stemLeft = <double>[];
    final start = <double>[];
    final natural = <double>[];
    final anySixteenth = g.any((ln) => ln.note.duration == NoteDuration.sixteenth);
    final len = 3.5 * sp + (anySixteenth ? 0.25 * sp : 0.0);
    for (final ln in g) {
      final topY = yOf(ln._positions.last);
      final bottomY = yOf(ln._positions.first);
      if (up) {
        stemLeft.add(ln._x + aUp.dx * sp - stemW);
        start.add(bottomY + aUp.dy * sp);
        natural.add(topY - len);
      } else {
        stemLeft.add(ln._x + aDown.dx * sp);
        start.add(topY + aDown.dy * sp);
        natural.add(bottomY + len);
      }
    }
    final centers = [for (final l in stemLeft) l + stemW / 2];
    final x0 = centers.first;
    final x1 = centers.last;
    final span = math.max(x1 - x0, 1e-3);

    // Slope follows first→last note, limited to one staff space; flat when an
    // inner note is more extreme than both ends.
    var rise = ((natural.last - natural.first) * 0.5).clamp(-sp, sp).toDouble();
    if (g.length > 2) {
      final inner = natural.sublist(1, natural.length - 1);
      final ends = [natural.first, natural.last];
      final innerExtreme = up
          ? inner.reduce(math.min) < ends.reduce(math.min)
          : inner.reduce(math.max) > ends.reduce(math.max);
      if (innerExtreme) rise = 0;
    }
    double t(int i) => (centers[i] - x0) / span;
    var b = up ? double.infinity : double.negativeInfinity;
    for (var i = 0; i < g.length; i++) {
      final candidate = natural[i] - rise * t(i);
      b = up ? math.min(b, candidate) : math.max(b, candidate);
    }
    // Stems of notes far outside the staff reach at least the middle line.
    double beamY(double x) => b + rise * ((x - x0) / span);
    if (up) {
      final lowest = [for (final c in centers) beamY(c)].reduce(math.max);
      if (lowest > 0) b -= lowest;
    } else {
      final highest = [for (final c in centers) beamY(c)].reduce(math.min);
      if (highest < 0) b -= highest;
    }

    for (var i = 0; i < g.length; i++) {
      final ln = g[i];
      final end = beamY(centers[i]);
      ln.stem = up
          ? Rect.fromLTRB(stemLeft[i], end, stemLeft[i] + stemW, start[i])
          : Rect.fromLTRB(stemLeft[i], start[i], stemLeft[i] + stemW, end);
      ln.hitRect = ln.hitRect.expandToInclude(ln.stem!);
    }

    List<Offset> beamPoly(double xa, double xb, double offset) {
      final dir = up ? 1.0 : -1.0;
      final ya = beamY(xa) + offset * dir;
      final yb = beamY(xb) + offset * dir;
      return [
        Offset(xa, ya),
        Offset(xb, yb),
        Offset(xb, yb + beamT * dir),
        Offset(xa, ya + beamT * dir),
      ];
    }

    final firstLeft = stemLeft.first;
    final lastRight = stemLeft.last + stemW;
    beams.add(beamPoly(firstLeft, lastRight, 0));

    // Secondary beams for sixteenths.
    bool is16(int i) => g[i].note.duration == NoteDuration.sixteenth;
    for (var i = 0; i < g.length; i++) {
      if (!is16(i)) continue;
      final hasNext = i + 1 < g.length && is16(i + 1);
      final hasPrev = i > 0 && is16(i - 1);
      if (hasNext) {
        beams.add(beamPoly(stemLeft[i], stemLeft[i + 1] + stemW, beamGap));
      } else if (!hasPrev) {
        // Fractional beam (hook) pointing into the group.
        final hook = 1.1 * sp;
        if (i == g.length - 1) {
          beams.add(beamPoly(stemLeft[i] + stemW - hook, stemLeft[i] + stemW, beamGap));
        } else {
          beams.add(beamPoly(stemLeft[i], stemLeft[i] + hook, beamGap));
        }
      }
    }
  }

  return LaidOutMeasure(
    index: index,
    measure: measure,
    left: left,
    right: right,
    startBeat: startBeat,
    clef: clef,
    prefixGlyphs: prefix,
    notes: notes,
    beams: beams,
    barline: barline,
    noteXStart: xStart,
    noteXEnd: math.max(xStart, xEnd),
  );
}
