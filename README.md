# Templum Music

A lightweight, declarative, and vector-based music notation, tablature, interactive fretboard, and chord diagram rendering suite for Flutter.

Built entirely using native Canvas drawing (`CustomPainter`). Music symbols are engraved with [SMuFL](https://www.smufl.org) glyph outlines taken from the Bravura font and embedded as vector paths — no font asset to bundle or load — so notation is crisp at any size on all platforms (iOS, Android, macOS, Web, Windows, Linux).

---

## Key Features

*   **Sheet Music (`SheetMusicView`)**: Treble, treble 8vb, bass, alto, tenor and percussion clefs (with mid-piece clef changes), chords, accidentals (with measure memory), beams, flags, rests, ledger lines and time signatures. All-black engraving by default, fully customizable through `SheetMusicStyle`. Automatic line-wrapping, tap-to-select notes and live playback highlight.

*   **Playback (`ScorePlayer`)**: Polyphonic playback of the measures (chords and overlapping notes), tempo, loop, seek, chord strum and a `playhead` listenable that drives the highlight and cursor of every view. Sound comes from any `NoteOutput`; the companion package [`templum_music_midi`](https://github.com/leonardopinho/templum_music_midi) provides one for every Flutter platform (Android, iOS, macOS, Windows, Linux, Web).
  
* **Tablature (`TablatureView`)**: Guitar/bass tablature for any `Tuning` (standard, drop D, 7-string, bass or custom), tab chords, automatic placement of notes that only have pitches, playback highlight + cursor, `onNoteTap` and `onCellTap` (string + beat of an empty cell — the building block for an editor). Supports automatic wrapping.
  
* **Guitar Fretboard (`CustomFretboard`)**: Renders a realistic rosewood fretboard with scale markers, intervals, `O(1)` tap coordinates mapping, click callbacks (`onNoteTapped`), `activePositions` to light up what is sounding (chords included), and customizable styles via `FretboardStyle`.
  
* **Chord Diagrams (`ChordDiagramView`)**: Renders vertical chord charts with barre indicators, finger placements, and open (○) or muted (✕) string markers (explicit or inferred from `fret: 0`). `ChordDefinition.voicing` / `toNote()` turn a diagram into playable notes.

---

## Getting Started

Add the package dependency to your `pubspec.yaml` file:

```yaml
dependencies:
  flutter:
    sdk: flutter
  templum_music:
    git: https://github.com/leonardopinho/tenplum_music.git
  # Optional, for audio playback:
  templum_music_midi:
    git: https://github.com/leonardopinho/templum_music_midi.git
```

Import the library in your Dart code:

```dart
import 'package:templum_music/templum_music.dart';
```

---

## Usage Examples

### 1. Sheet Music (`SheetMusicView`)
Renders notes, chords and rests on a 5-line staff with responsive line-wrapping.

```dart
SheetMusicView(
  clef: ClefType.treble, // treble, treble8vb, bass, alto, tenor, percussion
  measures: [
    Measure(
      number: 1,
      notes: [
        Note(pitch: Pitch.c4, duration: NoteDuration.quarter, startBeat: 0.0), // Middle C
        Note(pitch: Pitch.parse('F#4'), duration: NoteDuration.eighth, startBeat: 1.0),
        Note(pitch: Pitch.parse('A4'), duration: NoteDuration.eighth, startBeat: 1.5),
        Note.chord(
          pitches: [Pitch.c4, Pitch.e4, Pitch.g4],
          duration: NoteDuration.half,
          startBeat: 2.0,
        ),
      ],
    ),
    // A clef change from measure 2 on:
    Measure(number: 2, clef: ClefType.bass, notes: [
      Note(pitch: Pitch.parse('G2'), duration: NoteDuration.whole, startBeat: 0),
    ]),
  ],
  style: const SheetMusicStyle(), // all black; see SheetMusicStyle.monochrome / copyWith
  staffSpaceSize: 8.0, // distance between staff lines
  onNoteTap: (note, measureIndex) => print(note),
)
```

**Preview:**

![Sheet Music](https://raw.githubusercontent.com/leonardopinho/templum_music/main/doc/screenshots/sheet_music.png)

---

### 1b. Playback (`ScorePlayer` + `templum_music_midi`)

```yaml
dependencies:
  templum_music_midi:
    git: https://github.com/leonardopinho/templum_music_midi.git
```

```dart
import 'package:templum_music_midi/templum_music_midi.dart';

final output = SoloudNoteOutput(); // synthesized piano-like tone, no assets
final player = ScorePlayer(output: output, tempo: 96)..setMeasures(measures);

SheetMusicView(
  measures: measures,
  playbackBeat: player.playhead, // highlights sounding notes while playing
  onNoteTap: (note, _) => player.preview(note),
);

await player.play(); // pause(), stop(), seek(beat), tempo = 120, loop = true
```

`ScorePlayer` only depends on the `NoteOutput` interface, so you can also send
notes to an external MIDI device or use `SilentNoteOutput` for visual-only
playback and tests. `SoloudNoteOutput.sampled(samples: [...])` plays your own
recorded notes (WAV/MP3/OGG/FLAC), re-pitching the nearest one for each key.

---

### 2. Tablature (`TablatureView`)
Renders fret numbers with an opaque circular background mask under the strings to prevent line/number intersections.

```dart
TablatureView(
  tuning: Tuning.standardGuitar, // or Tuning.dropD, Tuning.standardBass, Tuning([...])
  measures: [
    Measure(
      number: 1,
      notes: [
        Note(string: 6, fret: 0, duration: NoteDuration.quarter, startBeat: 0.0), // Low E Open
        Note(string: 6, fret: 3, duration: NoteDuration.quarter, startBeat: 1.0), // G (String 6 Fret 3)
        Note(pitch: Pitch.c4, string: 5, fret: 3, duration: NoteDuration.quarter, startBeat: 2.0), // C (String 5 Fret 3)
        Note.tab( // a chord: one position per string
          positions: [TabPosition(5, 0), TabPosition(4, 2), TabPosition(3, 2)],
          duration: NoteDuration.quarter,
          startBeat: 3.0,
        ),
      ],
    ),
  ],
  lineColor: Colors.black87,
  numberColor: Colors.black87,
  backgroundColor: Colors.white,
  stringSpacing: 14.0,
  playbackBeat: player.playhead,             // highlight + cursor while playing
  onNoteTap: (note, _) => player.preview(note),
  onCellTap: (measureIndex, string, beat) {/* insert a note here */},
)
```

Tab notes don't need pitches: `ScorePlayer.setMeasures(measures, tuning: ...)`
resolves them, and `measure.withTuning(tuning)` gives the same measures with
pitches so they can be shown in a `SheetMusicView` (use `ClefType.treble8vb`
for guitar). Going the other way, `tuning.positionsOf(pitch)` lists every
string/fret where a pitch can be played.

**Preview:**

![Tablature](https://raw.githubusercontent.com/leonardopinho/templum_music/main/doc/screenshots/tablature.png)

---

### 3. Interactive Fretboard (`CustomFretboard`)
An interactive fretboard widget. Captures click gestures, resolves the note automatically, and highlights note degrees/tonics.

```dart
CustomFretboard(
  tuning: const ['E', 'A', 'D', 'G', 'B', 'E'],
  startFret: 0,
  endFret: 12,
  highlightedNotes: const ['D', 'F#', 'A', 'C'], // Notes to display (D7 Arpeggio)
  rootNote: 'D', // Tonic note displays as a red rounded square
  noteDegrees: const {
    'D': 'R',
    'F#': '3',
    'A': '5',
    'C': 'b7',
  },
  showDegrees: true, // Display harmonic intervals instead of note letters
  // Light up what the player is sounding (several positions for chords):
  activePositions: [
    for (final e in player.soundingAt(beat)) ...e.note.tabPositions,
  ],
  showOpenStrings: true,
  onNoteTapped: (note, string, fret) {
    print('Tapped note: $note at String $string, Fret $fret');
    // Trigger audio playback or state updates here
  },
  // Custom visual styling configurations
  style: const FretboardStyle(
    woodColor: Color(0xFF2E1C0C),      // Dark brown rosewood background
    fretWireColor: Color(0xFFB0BEC5),  // Silver frets
    markerColor: Colors.indigo,        // Scale notes marker fill
    rootMarkerColor: Colors.red,       // Root/tonic marker fill
    glowColor: Color(0xFF10B981),      // Active glow ring on click
  ),
)
```

**Preview:**

![Interactive Fretboard](https://raw.githubusercontent.com/leonardopinho/templum_music/main/doc/screenshots/fretboard.png)

---

### 4. Chord Diagrams (`ChordDiagramView`)
Renders standard vertical guitar chord charts with support for multiple configurations.

`ChordDefinition` supports open strings in two equivalent ways:
- Set `ChordStringMarker.open` in `stringMarkers`
- Or provide `ChordPlacement(..., fret: 0)` and let `effectiveStringMarkers` infer the open marker

```dart
ChordDiagramView(
  chord: ChordDefinition(
    name: 'Bm7',
    startFret: 2,
    placements: [
      ChordPlacement(string: 5, fret: 2, finger: 1), // Barre begins (finger 1)
      ChordPlacement(string: 4, fret: 4, finger: 3), // Finger 3 on fret 4
      ChordPlacement(string: 3, fret: 2, finger: 1), 
      ChordPlacement(string: 2, fret: 3, finger: 2), // Finger 2 on fret 3
      ChordPlacement(string: 1, fret: 2, finger: 1), 
    ],
    stringMarkers: [
      ChordStringMarker.muted, // Muted String 6 (X)
      ChordStringMarker.none,
      ChordStringMarker.none,
      ChordStringMarker.none,
      ChordStringMarker.none,
      ChordStringMarker.none,
    ],
  ),
  lineColor: Colors.black87,
  textColor: Colors.black87,
  dotColor: Colors.indigo,
)
```

Play a diagram — `voicing` resolves barres, open and muted strings into the
sounded string/fret list (lowest string first):

```dart
final player = ScorePlayer(
  output: SoloudNoteOutput(),
  strum: const Duration(milliseconds: 30), // guitar-like strum
);
player.preview(bm7.toNote(duration: NoteDuration.half));

// A progression: one measure per chord.
player.setMeasures([
  for (final (i, chord) in [dm7, g7, cmaj7].indexed)
    Measure(number: i + 1, notes: [chord.toNote()]),
]);
await player.play();
```

**Preview:**

![Chord Diagrams](https://raw.githubusercontent.com/leonardopinho/templum_music/main/doc/screenshots/chords.png)

---

## Theoretical Music Model

All components use a shared, clean set of domain models located in `src/models/musical_models.dart`:

*   **`Pitch`**: Spelled pitch — letter, octave and alteration (`Pitch(NoteLetter.f, 4, alter: 1)`, `Pitch.parse('F#4')`, `Pitch.fromMidi(66)`), with `midi` and `frequency`. Constants such as `Pitch.c4` are kept for convenience.
*   **`ClefType`**: Clef definitions; `clef.staffPosition(pitch)` gives the vertical position on the staff.
*   **`NoteDuration`**: Rhythmic duration fraction mappings (e.g., `NoteDuration.whole` = 4 beats, `NoteDuration.quarter` = 1 beat).
*   **`Note`**: A note, chord (`Note.chord`), rest (`Note.rest`) or tab event (pitch(es), duration, start beat, velocity, string/fret).
*   **`Measure`**: Groups notes together inside a numbered bar, with optional `clef` change. `copyWith` / `withTuning` for editing.
*   **`TabPosition`** / **`Tuning`**: String/fret locations and open-string pitches (`pitchAt`, `positionsOf`).
*   **`ChordDefinition`**: Contains diagram placements and string markers, with `effectiveStringMarkers` resolving inferred open strings and `voicing` / `toNote()` for playback.
*   **`ScorePlayer`** / **`NoteOutput`**: Timeline playback (`play`, `pause`, `stop`, `seek`, `tempo`, `loop`, `strum`, `playhead`, `soundingAt`, `preview`) through any audio/MIDI output.

---

## Example app

`example/` has one tab per component, all with playback:

* **Sheet Music** — clef switching, chords, accidentals, beams; play/tap to hear.
* **Tablature** — notation and TAB in sync, tuning selector and a small editor
  (tap an empty string to insert, tap a number to delete).
* **Fretboard** — D Dorian / Dm7 arpeggio exercise lighting up the neck.
* **Chords** — tap a diagram to strum it; ii–V–I–vi progression playback.

The example depends on `templum_music_midi` from GitHub. To develop both
packages side by side, add an `example/pubspec_overrides.yaml` (git-ignored):

```yaml
dependency_overrides:
  templum_music:
    path: ../
  templum_music_midi:
    path: ../../templum_music_midi
```

---

## License

This project is licensed under the **Apache License 2.0**.

Copyright (c) 2026 Leonardo Pinho.

You are free to use, copy, modify, distribute and include this library in personal, educational, open source or commercial projects, provided that the original copyright notice and license are preserved.

Commercial use is allowed under this license. However, this license does not grant rights to use the project author's name, brand, identity or trademarks to endorse derivative products without permission.

See the [`LICENSE`](LICENSE) file for details.

Music glyph outlines are derived from the [Bravura](https://github.com/steinbergmedia/bravura) font © Steinberg Media Technologies GmbH, licensed under the SIL Open Font License 1.1 — see [`LICENSE_BRAVURA.txt`](LICENSE_BRAVURA.txt).

## Attribution

When using this library, please keep the original copyright and license notice:

```text
    Templum Music Tools
    Copyright (c) 2026 Leonardo Pinho
    Licensed under the Apache License, Version 2.0
```

## Disclaimer

This software is provided as-is, without warranties or guarantees of any kind.

## Author

Created by **Leonardo Pinho**.

- Email: contato@leonardopinho.com
- GitHub: https://github.com/leonardopinho
- LinkedIn: https://www.linkedin.com/in/leonardo-pinho
