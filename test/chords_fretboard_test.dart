import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:templum_music/templum_music.dart';

void main() {
  group('ChordDefinition.voicing', () {
    test('open chord with muted strings (Dm7)', () {
      const dm7 = ChordDefinition(
        name: 'Dm7',
        placements: [
          ChordPlacement(string: 3, fret: 2, finger: 2),
          ChordPlacement(string: 2, fret: 1, finger: 1),
          ChordPlacement(string: 1, fret: 1, finger: 1),
        ],
        stringMarkers: [
          ChordStringMarker.none,
          ChordStringMarker.none,
          ChordStringMarker.none,
          ChordStringMarker.open,
          ChordStringMarker.muted,
          ChordStringMarker.muted,
        ],
      );
      expect(dm7.voicing, const [
        TabPosition(4, 0),
        TabPosition(3, 2),
        TabPosition(2, 1),
        TabPosition(1, 1),
      ]);
      final pitches = dm7.toNote().withTuning(Tuning.standardGuitar).pitches;
      expect(pitches.map((p) => p.name), ['D3', 'A3', 'C4', 'F4']);
    });

    test('barre covers its range; highest fret wins (F major)', () {
      const f = ChordDefinition(
        name: 'F',
        placements: [
          ChordPlacement(string: 6, fret: 1, finger: 1, barreEndString: 1),
          ChordPlacement(string: 5, fret: 3, finger: 3),
          ChordPlacement(string: 4, fret: 3, finger: 4),
          ChordPlacement(string: 3, fret: 2, finger: 2),
        ],
      );
      expect(f.voicing, const [
        TabPosition(6, 1),
        TabPosition(5, 3),
        TabPosition(4, 3),
        TabPosition(3, 2),
        TabPosition(2, 1),
        TabPosition(1, 1),
      ]);
    });
  });

  test('ScorePlayer.strum staggers chord notes lowest first', () async {
    final out = SilentNoteOutput();
    final player = ScorePlayer(
      output: out,
      strum: const Duration(milliseconds: 20),
    );
    await player.preview(
      const Note.chord(
        pitches: [Pitch.g4, Pitch.c4, Pitch.e4],
        duration: NoteDuration.whole,
        startBeat: 0,
      ),
    );
    expect(out.events, [(true, 60)]);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(out.events.take(3), [(true, 60), (true, 64), (true, 67)]);
    player.dispose();
  });

  test('ScorePlayer.soundingAt', () {
    final player = ScorePlayer(output: SilentNoteOutput());
    player.setMeasures([
      const Measure(
        number: 1,
        notes: [
          Note(pitch: Pitch.c4, duration: NoteDuration.half, startBeat: 0),
          Note(pitch: Pitch.e4, duration: NoteDuration.half, startBeat: 2),
        ],
      ),
    ]);
    expect(player.soundingAt(1).single.midiNotes, [60]);
    expect(player.soundingAt(2.5).single.midiNotes, [64]);
    expect(player.soundingAt(4), isEmpty);
    player.dispose();
  });

  testWidgets('CustomFretboard accepts activePositions', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CustomFretboard(
            highlightedNotes: [],
            activePositions: [TabPosition(5, 3), TabPosition(1, 0)],
          ),
        ),
      ),
    );
    expect(find.byType(CustomFretboard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
