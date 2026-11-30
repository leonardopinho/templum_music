import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// The seven natural note letters, with their semitone offset from C.
enum NoteLetter {
  c(0),
  d(2),
  e(4),
  f(5),
  g(7),
  a(9),
  b(11);

  /// Semitones above C within the same octave.
  final int semitones;

  const NoteLetter(this.semitones);

  /// Upper-case letter, e.g. `'C'`.
  String get symbol => name.toUpperCase();
}

/// A spelled pitch: letter + octave (scientific pitch notation, C4 = middle C)
/// + alteration (-2 = double flat … +2 = double sharp).
///
/// Spelling matters for notation (C♯4 and D♭4 sit on different staff
/// positions) while [midi] gives the sounding key for playback.
@immutable
class Pitch implements Comparable<Pitch> {
  final NoteLetter letter;
  final int octave;

  /// Alteration in semitones: -2 (𝄫), -1 (♭), 0 (♮), 1 (♯), 2 (𝄪).
  final int alter;

  const Pitch(this.letter, this.octave, {this.alter = 0})
    : assert(alter >= -2 && alter <= 2, 'alter must be between -2 and 2');

  /// Parses names like `C4`, `F#3`, `Bb5`, `Ebb2`, `Gx4`, `C♯4`.
  factory Pitch.parse(String text) {
    final match = RegExp(
      r'^([A-Ga-g])(##|#|x|bb|b|♯|♭|𝄪|𝄫)?(-?\d+)$',
    ).firstMatch(text.trim());
    if (match == null) {
      throw FormatException('Invalid pitch name', text);
    }
    final letter = NoteLetter.values.byName(match.group(1)!.toLowerCase());
    final alter = switch (match.group(2)) {
      null => 0,
      '#' || '♯' => 1,
      '##' || 'x' || '𝄪' => 2,
      'b' || '♭' => -1,
      'bb' || '𝄫' => -2,
      _ => 0,
    };
    return Pitch(letter, int.parse(match.group(3)!), alter: alter);
  }

  /// Builds a pitch from a MIDI key number (60 = C4). Black keys are spelled
  /// with sharps unless [preferFlats] is true.
  factory Pitch.fromMidi(int midi, {bool preferFlats = false}) {
    assert(midi >= 0 && midi <= 127, 'MIDI key must be 0..127');
    final octave = midi ~/ 12 - 1;
    final pc = midi % 12;
    const sharps = <(NoteLetter, int)>[
      (NoteLetter.c, 0), (NoteLetter.c, 1), (NoteLetter.d, 0),
      (NoteLetter.d, 1), (NoteLetter.e, 0), (NoteLetter.f, 0),
      (NoteLetter.f, 1), (NoteLetter.g, 0), (NoteLetter.g, 1),
      (NoteLetter.a, 0), (NoteLetter.a, 1), (NoteLetter.b, 0),
    ];
    const flats = <(NoteLetter, int)>[
      (NoteLetter.c, 0), (NoteLetter.d, -1), (NoteLetter.d, 0),
      (NoteLetter.e, -1), (NoteLetter.e, 0), (NoteLetter.f, 0),
      (NoteLetter.g, -1), (NoteLetter.g, 0), (NoteLetter.a, -1),
      (NoteLetter.a, 0), (NoteLetter.b, -1), (NoteLetter.b, 0),
    ];
    final (letter, alter) = (preferFlats ? flats : sharps)[pc];
    return Pitch(letter, octave, alter: alter);
  }

  /// Number of diatonic steps above C0. Two pitches with the same letter and
  /// octave share a staff position regardless of [alter].
  int get diatonicIndex => octave * 7 + letter.index;

  /// MIDI key number (C4 = 60).
  int get midi => (octave + 1) * 12 + letter.semitones + alter;

  /// Frequency in Hz (A4 = 440 Hz, equal temperament).
  double get frequency => 440.0 * math.pow(2, (midi - 69) / 12.0);

  /// Legacy treble-clef step (0 = E4 on the bottom line, as in 0.2.x).
  @Deprecated('Use ClefType.staffPosition(pitch) instead.')
  int get step => diatonicIndex - 30; // E4 = 4 * 7 + 2

  /// Name such as `C4`, `F#3`, `Bb5`.
  String get name {
    const symbols = {-2: 'bb', -1: 'b', 0: '', 1: '#', 2: 'x'};
    return '${letter.symbol}${symbols[alter]}$octave';
  }

  Pitch copyWith({NoteLetter? letter, int? octave, int? alter}) => Pitch(
    letter ?? this.letter,
    octave ?? this.octave,
    alter: alter ?? this.alter,
  );

  @override
  int compareTo(Pitch other) {
    final byMidi = midi.compareTo(other.midi);
    return byMidi != 0 ? byMidi : diatonicIndex.compareTo(other.diatonicIndex);
  }

  @override
  bool operator ==(Object other) =>
      other is Pitch &&
      other.letter == letter &&
      other.octave == octave &&
      other.alter == alter;

  @override
  int get hashCode => Object.hash(letter, octave, alter);

  @override
  String toString() => name;

  // Natural pitches kept from the 0.2.x enum for source compatibility.
  static const c4 = Pitch(NoteLetter.c, 4);
  static const d4 = Pitch(NoteLetter.d, 4);
  static const e4 = Pitch(NoteLetter.e, 4);
  static const f4 = Pitch(NoteLetter.f, 4);
  static const g4 = Pitch(NoteLetter.g, 4);
  static const a4 = Pitch(NoteLetter.a, 4);
  static const b4 = Pitch(NoteLetter.b, 4);
  static const c5 = Pitch(NoteLetter.c, 5);
  static const d5 = Pitch(NoteLetter.d, 5);
  static const e5 = Pitch(NoteLetter.e, 5);
  static const f5 = Pitch(NoteLetter.f, 5);
  static const g5 = Pitch(NoteLetter.g, 5);
  static const a5 = Pitch(NoteLetter.a, 5);

  /// The pitches that existed in the 0.2.x `Pitch` enum.
  static const List<Pitch> values = [
    c4, d4, e4, f4, g4, a4, b4, c5, d5, e5, f5, g5, a5, //
  ];
}

enum NoteDuration {
  whole(4.0, 'Whole'),
  half(2.0, 'Half'),
  quarter(1.0, 'Quarter'),
  eighth(0.5, 'Eighth'),
  sixteenth(0.25, 'Sixteenth');

  final double beats;
  final String name;

  const NoteDuration(this.beats, this.name);
}

/// Supported clefs. Each clef is defined by the pitch that sits on the middle
/// staff line, from which every other staff position is derived.
enum ClefType {
  /// G clef on the 2nd line (middle line = B4).
  treble(Pitch(NoteLetter.b, 4)),

  /// G clef sounding an octave lower (guitar / tenor voice). Middle line = B3.
  treble8vb(Pitch(NoteLetter.b, 3)),

  /// F clef on the 4th line (middle line = D3).
  bass(Pitch(NoteLetter.d, 3)),

  /// C clef on the 3rd line (middle line = C4).
  alto(Pitch(NoteLetter.c, 4)),

  /// C clef on the 4th line (middle line = A3).
  tenor(Pitch(NoteLetter.a, 3)),

  /// Neutral percussion clef; pitches are placed as in treble clef.
  percussion(Pitch(NoteLetter.b, 4));

  /// The pitch written on the middle staff line.
  final Pitch middleLine;

  const ClefType(this.middleLine);

  /// Vertical staff position of [pitch] in half staff-spaces relative to the
  /// middle line: 0 = middle line, +1 = space above, -4 = bottom line,
  /// +4 = top line. Positions beyond ±5 need ledger lines.
  int staffPosition(Pitch pitch) =>
      pitch.diatonicIndex - middleLine.diatonicIndex;
}

/// A note, chord, rest or tablature event inside a [Measure].
///
/// * Single note: `Note(pitch: Pitch.c4, ...)`
/// * Chord: `Note.chord(pitches: [Pitch.c4, Pitch.e4, Pitch.g4], ...)`
/// * Rest: `Note(duration: ..., startBeat: ...)` or `Note.rest(...)`
/// * Tablature: `Note(string: 6, fret: 3, ...)` (optionally with a pitch).
@immutable
class Note {
  final Pitch? _pitch;
  final List<Pitch> _chord;
  final List<TabPosition> _tab;
  final NoteDuration duration;

  /// Start position inside the measure, in beats (0 = downbeat).
  final double startBeat;

  final int? string;
  final int? fret; // Fret number (0 for open string)

  /// MIDI velocity used for playback (1..127).
  final int velocity;

  const Note({
    Pitch? pitch,
    required this.duration,
    required this.startBeat,
    this.string,
    this.fret,
    this.velocity = 90,
  }) : _pitch = pitch,
       _chord = const [],
       _tab = const [];

  /// Several pitches struck together, sharing one stem. [tab] optionally gives
  /// the string/fret of each pitch for tablature.
  const Note.chord({
    required List<Pitch> pitches,
    required this.duration,
    required this.startBeat,
    this.velocity = 90,
    List<TabPosition> tab = const [],
  }) : _pitch = null,
       _chord = pitches,
       _tab = tab,
       string = null,
       fret = null;

  /// A tablature event: one or more string/fret positions. [pitches] may be
  /// left empty; resolve them from a [Tuning] with [withTuning].
  const Note.tab({
    required List<TabPosition> positions,
    required this.duration,
    required this.startBeat,
    this.velocity = 90,
    List<Pitch> pitches = const [],
  }) : _pitch = null,
       _chord = pitches,
       _tab = positions,
       string = null,
       fret = null;

  const Note.rest({required this.duration, required this.startBeat})
    : _pitch = null,
      _chord = const [],
      _tab = const [],
      string = null,
      fret = null,
      velocity = 0;

  /// The single pitch, or the first pitch of a chord. Null for rests and
  /// tab-only notes.
  Pitch? get pitch => _pitch ?? (_chord.isEmpty ? null : _chord.first);

  /// All pitches of this event (empty for rests).
  List<Pitch> get pitches =>
      _pitch != null ? List<Pitch>.unmodifiable([_pitch]) : _chord;

  /// String/fret positions for tablature (empty when the note has none).
  List<TabPosition> get tabPositions => (string != null && fret != null)
      ? List<TabPosition>.unmodifiable([TabPosition(string!, fret!)])
      : _tab;

  bool get isChord => pitches.length > 1;

  bool get isRest => pitches.isEmpty && tabPositions.isEmpty;

  double get endBeat => startBeat + duration.beats;

  /// Returns a copy whose [pitches] are derived from [tabPositions] and
  /// [tuning] when the note has tab positions but no pitches. Notes that
  /// already have pitches (or are rests) are returned unchanged.
  Note withTuning(Tuning tuning) {
    if (pitches.isNotEmpty) return this;
    final positions = tabPositions;
    if (positions.isEmpty) return this;
    return Note.tab(
      positions: positions,
      pitches: [for (final p in positions) tuning.pitchAt(p.string, p.fret)],
      duration: duration,
      startBeat: startBeat,
      velocity: velocity,
    );
  }

  /// Copy with some fields replaced (handy for editors).
  Note copyWith({
    NoteDuration? duration,
    double? startBeat,
    int? velocity,
    List<Pitch>? pitches,
    List<TabPosition>? tabPositions,
  }) {
    final ps = pitches ?? this.pitches;
    final tab = tabPositions ?? this.tabPositions;
    final d = duration ?? this.duration;
    final b = startBeat ?? this.startBeat;
    final v = velocity ?? this.velocity;
    if (ps.isEmpty && tab.isEmpty) return Note.rest(duration: d, startBeat: b);
    return Note.tab(
      positions: tab,
      pitches: ps,
      duration: d,
      startBeat: b,
      velocity: v,
    );
  }

  @override
  String toString() {
    if (isRest) return 'Rest(${duration.name})';
    if (pitches.isEmpty) {
      final tab = tabPositions.map((t) => '${t.string}/${t.fret}').join(' ');
      return 'TabNote($tab, ${duration.name})';
    }
    if (isChord) {
      return 'Chord(${pitches.map((p) => p.name).join(' ')}, ${duration.name})';
    }
    return 'Note(${pitch!.name}, ${duration.name})';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Note &&
        listEquals(other.pitches, pitches) &&
        listEquals(other.tabPositions, tabPositions) &&
        other.duration == duration &&
        other.startBeat == startBeat &&
        other.velocity == velocity;
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(pitches),
    Object.hashAll(tabPositions),
    duration,
    startBeat,
    velocity,
  );
}

class Measure {
  final int number;
  final List<Note> notes;
  final double beatsPerMeasure; // Defaults to 4.0 (4/4 time signature)

  /// Optional clef change that takes effect at the start of this measure.
  final ClefType? clef;

  const Measure({
    required this.number,
    required this.notes,
    this.beatsPerMeasure = 4.0,
    this.clef,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Measure &&
        other.number == number &&
        listEquals(other.notes, notes) &&
        other.beatsPerMeasure == beatsPerMeasure &&
        other.clef == clef;
  }

  /// Copy with pitches resolved from tablature (see [Note.withTuning]).
  Measure withTuning(Tuning tuning) => copyWith(
    notes: [for (final n in notes) n.withTuning(tuning)],
  );

  Measure copyWith({
    int? number,
    List<Note>? notes,
    double? beatsPerMeasure,
    ClefType? clef,
  }) => Measure(
    number: number ?? this.number,
    notes: notes ?? this.notes,
    beatsPerMeasure: beatsPerMeasure ?? this.beatsPerMeasure,
    clef: clef ?? this.clef,
  );

  @override
  int get hashCode =>
      Object.hash(number, Object.hashAll(notes), beatsPerMeasure, clef);
}

/// A string/fret location. String 1 is the highest-pitched string.
@immutable
class TabPosition {
  final int string;
  final int fret;

  const TabPosition(this.string, this.fret);

  @override
  bool operator ==(Object other) =>
      other is TabPosition && other.string == string && other.fret == fret;

  @override
  int get hashCode => Object.hash(string, fret);

  @override
  String toString() => 'TabPosition($string, $fret)';
}

/// Open-string pitches of a fretted instrument, from string 1 (highest) down.
@immutable
class Tuning {
  final String name;
  final List<Pitch> strings;

  const Tuning(this.strings, {this.name = 'Custom'});

  static const standardGuitar = Tuning([
    Pitch(NoteLetter.e, 4),
    Pitch(NoteLetter.b, 3),
    Pitch(NoteLetter.g, 3),
    Pitch(NoteLetter.d, 3),
    Pitch(NoteLetter.a, 2),
    Pitch(NoteLetter.e, 2),
  ], name: 'Standard (E A D G B E)');

  static const dropD = Tuning([
    Pitch(NoteLetter.e, 4),
    Pitch(NoteLetter.b, 3),
    Pitch(NoteLetter.g, 3),
    Pitch(NoteLetter.d, 3),
    Pitch(NoteLetter.a, 2),
    Pitch(NoteLetter.d, 2),
  ], name: 'Drop D');

  static const sevenString = Tuning([
    Pitch(NoteLetter.e, 4),
    Pitch(NoteLetter.b, 3),
    Pitch(NoteLetter.g, 3),
    Pitch(NoteLetter.d, 3),
    Pitch(NoteLetter.a, 2),
    Pitch(NoteLetter.e, 2),
    Pitch(NoteLetter.b, 1),
  ], name: '7-string (B E A D G B E)');

  static const standardBass = Tuning([
    Pitch(NoteLetter.g, 2),
    Pitch(NoteLetter.d, 2),
    Pitch(NoteLetter.a, 1),
    Pitch(NoteLetter.e, 1),
  ], name: 'Bass (E A D G)');

  int get stringCount => strings.length;

  /// Sounding pitch at [string] (1-based) and [fret].
  Pitch pitchAt(int string, int fret, {bool preferFlats = false}) {
    assert(string >= 1 && string <= strings.length, 'string out of range');
    return Pitch.fromMidi(
      strings[string - 1].midi + fret,
      preferFlats: preferFlats,
    );
  }

  /// Every place [pitch] can be played up to [maxFret], lowest fret first.
  /// Useful when converting notation to tablature in an editor.
  List<TabPosition> positionsOf(Pitch pitch, {int maxFret = 24}) {
    final result = <TabPosition>[];
    for (var s = 1; s <= strings.length; s++) {
      final fret = pitch.midi - strings[s - 1].midi;
      if (fret >= 0 && fret <= maxFret) result.add(TabPosition(s, fret));
    }
    result.sort((a, b) => a.fret.compareTo(b.fret));
    return result;
  }

  @override
  bool operator ==(Object other) =>
      other is Tuning && listEquals(other.strings, strings);

  @override
  int get hashCode => Object.hashAll(strings);
}

class ChordPlacement {
  final int string; // 1-indexed (1 = High E, 6 = Low E)
  final int fret; // Fret number relative to nut (e.g., 1, 2, 3)
  final int? finger; // Optional: 1, 2, 3, 4
  final int? barreEndString;

  const ChordPlacement({
    required this.string,
    required this.fret,
    this.finger,
    this.barreEndString,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ChordPlacement &&
        other.string == string &&
        other.fret == fret &&
        other.finger == finger &&
        other.barreEndString == barreEndString;
  }

  @override
  int get hashCode => Object.hash(string, fret, finger, barreEndString);
}

enum ChordStringMarker { none, muted, open }

class ChordDefinition {
  final String name; // e.g., "Dm7"
  final int startFret;
  final List<ChordPlacement> placements;

  // High E (index 0) to Low E (index 5) markers
  final List<ChordStringMarker> stringMarkers;

  const ChordDefinition({
    required this.name,
    this.startFret = 1,
    required this.placements,
    this.stringMarkers = const [
      ChordStringMarker.none,
      ChordStringMarker.none,
      ChordStringMarker.none,
      ChordStringMarker.none,
      ChordStringMarker.none,
      ChordStringMarker.none,
    ],
  });

  /// The string/fret actually sounded by this chord, from the lowest string
  /// (6) to the highest (1) — i.e. strum order. Barres
  /// ([ChordPlacement.barreEndString]) cover every string in their range; the
  /// highest fret pressed on a string wins; open strings sound at fret 0;
  /// muted strings and strings with no placement are skipped.
  List<TabPosition> get voicing {
    final markers = effectiveStringMarkers;
    final result = <TabPosition>[];
    for (var s = 6; s >= 1; s--) {
      if (markers[s - 1] == ChordStringMarker.muted) continue;
      int? fret;
      for (final p in placements) {
        final end = p.barreEndString ?? p.string;
        final lo = p.string < end ? p.string : end;
        final hi = p.string < end ? end : p.string;
        if (s >= lo && s <= hi && (fret == null || p.fret > fret)) {
          fret = p.fret;
        }
      }
      if (fret == null && markers[s - 1] == ChordStringMarker.open) fret = 0;
      if (fret != null) result.add(TabPosition(s, fret));
    }
    return result;
  }

  /// This chord as a tab event (pitches can be resolved with
  /// [Note.withTuning], or automatically by [ScorePlayer]).
  Note toNote({
    NoteDuration duration = NoteDuration.whole,
    double startBeat = 0,
    int velocity = 90,
  }) => Note.tab(
    positions: voicing,
    duration: duration,
    startBeat: startBeat,
    velocity: velocity,
  );

  // High E (index 0) to Low E (index 5), with open markers inferred from fret-0 placements.
  List<ChordStringMarker> get effectiveStringMarkers {
    final resolved = List<ChordStringMarker>.filled(6, ChordStringMarker.none);

    for (int i = 0; i < stringMarkers.length && i < 6; i++) {
      resolved[i] = stringMarkers[i];
    }

    for (final placement in placements) {
      if (placement.fret != 0) continue;
      final markerIndex = placement.string - 1;
      if (markerIndex < 0 || markerIndex >= 6) continue;
      if (resolved[markerIndex] == ChordStringMarker.none) {
        resolved[markerIndex] = ChordStringMarker.open;
      }
    }

    return List.unmodifiable(resolved);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ChordDefinition &&
        other.name == name &&
        other.startFret == startFret &&
        listEquals(other.placements, placements) &&
        listEquals(other.stringMarkers, stringMarkers);
  }

  @override
  int get hashCode => Object.hash(
    name,
    startFret,
    Object.hashAll(placements),
    Object.hashAll(stringMarkers),
  );
}
