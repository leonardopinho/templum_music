## 0.3.0

First release on pub.dev since 0.1.2; it also contains the unreleased
0.2.0 and 0.2.1 changes listed below.

**Breaking changes**

* `Pitch` is now a class (letter + octave + alteration) instead of an enum.
  The old constants (`Pitch.c4` … `Pitch.a5`, `Pitch.values`, `name`) still
  work; `step` is deprecated in favour of `ClefType.staffPosition(pitch)`.
  New: `Pitch.parse('F#4')`, `Pitch.fromMidi(66)`, `midi`, `frequency`.
* `SheetMusicView.lineColor` / `noteColor` are deprecated in favour of
  `style: SheetMusicStyle(...)`. Default colors are now all black.
* Single-staff systems no longer start with a barline and the time signature
  is shown only on the first system (or when it changes), as in engraved
  music.

**Notation**

* New engraving engine based on SMuFL. Clefs, noteheads, flags, rests,
  accidentals and time-signature digits use Bravura glyph outlines embedded as
  vector paths (no font asset). Fixes the truncated treble clef of 0.2.1.
* Clefs: treble, treble 8vb, bass, alto, tenor and percussion, plus
  mid-piece clef changes via `Measure.clef`.
* Chords (`Note.chord`) with a shared stem and displaced seconds.
* Accidentals (♭ ♮ ♯ 𝄪 𝄫) with measure memory.
* Proper stem direction, stem anchors, ledger lines, sloped beams, secondary
  beams for sixteenths and flags. Everything scales with `staffSpaceSize`.
* `SheetMusicStyle` with a color per element (staff, barlines, clef, notes,
  stems, accidentals, rests, highlight).
* `onNoteTap` callback and `playbackBeat` highlight.

**Tablature**

* `Tuning` (standard guitar, drop D, 7-string, bass or custom), `TabPosition`
  and tab chords via `Note.tab(positions: [...])`. `Note.withTuning` /
  `Measure.withTuning` derive pitches from string/fret, and `Tuning.positionsOf`
  goes the other way (notation → tab).
* `TablatureView`: playback highlight + cursor (`playbackBeat`), `onNoteTap`,
  `onCellTap` (string + beat of an empty cell, for editors) and `tuning`.
  Notes that only have pitches are placed on the fretboard automatically.
* `Note.copyWith` / `Measure.copyWith` for runtime editing.

**Chords & fretboard**

* `ChordDefinition.voicing` (sounded string/fret, barres resolved, strum
  order) and `ChordDefinition.toNote()` to play or notate a chord diagram.
* `CustomFretboard.activePositions`: steady glow on the positions sounding now
  (several at once for chords); pair it with `ScorePlayer.soundingAt(beat)`.
* `ScorePlayer.strum` (and `preview(..., strum:)`) staggers chord notes like a
  guitar strum.

**Playback**

* `ScorePlayer`: polyphonic playback with tempo, loop, seek and `position`.
  `setMeasures(..., tuning:)` plays tab-only notes and can be called on every
  edit without stopping playback.
* Playback cursor in `SheetMusicView` and `TablatureView`. Pass
  `ScorePlayer.playhead` (null when paused/stopped) so notes are only
  highlighted while playing.
* `NoteOutput` interface and `SilentNoteOutput`.
* New companion package [`templum_music_midi`](https://github.com/leonardopinho/templum_music_midi)
  with `SoloudNoteOutput` (all Flutter platforms via flutter_soloud).

## 0.2.1

* **Treble clef**: replaced the crude hand-drawn stroked glyph with a
  detailed, filled path derived from the public-domain Wikimedia Commons
  canonical treble clef SVG. Renders with correct internal holes (even-odd
  fill) and is now ~7 staff-spaces tall instead of cramped to staff height.
* **Time signature**: `SheetMusicView` now draws the time signature
  (e.g. 4/4) after the clef, derived from the measure's beats-per-measure.
  Added `MusicGlyphs.paintTimeSignatureDigit`.
* **Beams**: consecutive eighth/sixteenth notes within a measure are now
  grouped under beams instead of individual flags. Single isolated
  eighth/sixteenth notes still use flags.
* **Fixed rest rendering bug**: `MusicGlyphs.paintRest` previously compared
  duration names against the Portuguese strings `'Semibreve'`/`'Mínima'`,
  which never matched the enum's English names — so whole and half rests
  silently fell back to quarter rests. `paintRest` now takes a
  `NoteDuration` enum directly.

## 0.2.0

* Added `FretboardFlashNote` and `CustomFretboard.flashNote`: programmatic,
  animated note highlight (expanding ring + fade) for driving the fretboard
  from an external sequencer/scale player. The animation restarts whenever a
  new `FretboardFlashNote` (with a distinct `id`) is supplied.

## 0.1.2

* Renamed package references to `templum_music` across code, example, and documentation.
* Updated user-facing branding text to "Templum Music".

## 0.1.1

* Finalized release metadata and documentation updates for the 0.1.x line.

## 0.1.0-2

* Fixed README screenshot URLs to use `raw.githubusercontent.com` for better compatibility with pub.dev external image proxy rendering.

## 0.1.0-1

* Improved rendering abstraction by introducing shared measure layout utilities used by `SheetMusicView` and `TablatureView`.
* Fixed fretboard tap mapping and marker positioning when using non-zero `startFret` ranges.
* Improved `CustomPainter.shouldRepaint` stability with value-based comparisons for lists/maps.
* Added value equality for core models (`Note`, `Measure`, `ChordPlacement`, `ChordDefinition`) and `FretboardStyle`.
* Added `ChordDefinition.effectiveStringMarkers` to support open-string marker inference from `fret: 0` placements.
* Updated example app chord tab layout to be more responsive on narrow screens.
* Updated README snippets and screenshot links to align with current API and documentation paths.

## 0.0.1

* Initial release.
