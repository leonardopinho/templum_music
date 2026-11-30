import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:templum_music/src/rendering/tablature_layout.dart';
import 'package:templum_music/templum_music.dart';

void main() {
  group('Tuning', () {
    test('standard guitar pitches', () {
      const t = Tuning.standardGuitar;
      expect(t.pitchAt(6, 0).name, 'E2');
      expect(t.pitchAt(6, 5).name, 'A2');
      expect(t.pitchAt(1, 0).name, 'E4');
      expect(t.pitchAt(2, 1).name, 'C4');
    });

    test('positionsOf finds every place to play a pitch', () {
      final pos = Tuning.standardGuitar.positionsOf(Pitch.parse('E4'), maxFret: 12);
      expect(pos.first, const TabPosition(1, 0));
      expect(pos, contains(const TabPosition(2, 5)));
      expect(pos, contains(const TabPosition(3, 9)));
    });
  });

  group('Tab notes', () {
    test('withTuning resolves pitches and keeps positions', () {
      const n = Note.tab(
        positions: [TabPosition(5, 3), TabPosition(4, 2)],
        duration: NoteDuration.half,
        startBeat: 0,
      );
      expect(n.pitches, isEmpty);
      expect(n.isRest, isFalse);
      final r = n.withTuning(Tuning.standardGuitar);
      expect(r.pitches.map((p) => p.name), ['C3', 'E3']);
      expect(r.tabPositions, n.tabPositions);
    });

    test('legacy string/fret notes expose tabPositions', () {
      const n = Note(string: 6, fret: 3, duration: NoteDuration.quarter, startBeat: 0);
      expect(n.tabPositions, [const TabPosition(6, 3)]);
      expect(n.withTuning(Tuning.dropD).pitch!.name, 'F2');
    });

    test('ScorePlayer events use the tuning for tab-only notes', () {
      final events = scoreEventsFromMeasures([
        const Measure(
          number: 1,
          notes: [Note(string: 6, fret: 0, duration: NoteDuration.whole, startBeat: 0)],
        ),
      ], tuning: Tuning.dropD);
      expect(events.single.midiNotes, [38]); // D2
    });
  });

  group('Tab layout', () {
    final measures = [
      const Measure(
        number: 1,
        notes: [
          Note(string: 1, fret: 5, duration: NoteDuration.quarter, startBeat: 0),
          Note.tab(
            positions: [TabPosition(6, 3), TabPosition(5, 2)],
            duration: NoteDuration.quarter,
            startBeat: 2,
          ),
        ],
      ),
    ];

    TabLayout layout() => computeTabLayout(
      measures: measures,
      width: 600,
      stringSpacing: 14,
      stringCount: 6,
      tuning: Tuning.standardGuitar,
    );

    test('chords produce one mark per string', () {
      final notes = layout().systems.single.measures.single.notes;
      expect(notes[0].marks.single.fret, 5);
      expect(notes[1].marks.length, 2);
    });

    test('hit test and empty-cell lookup', () {
      final l = layout();
      final n = l.systems.single.measures.single.notes.first;
      expect(l.hitTest(n.hitRect.center)!.note, measures.single.notes.first);

      final s = l.systems.single;
      final m = s.measures.single;
      // String 3, around beat 3.
      final p = Offset(
        m.contentLeft + 0.75 * (m.contentRight - m.contentLeft),
        s.topY + 2 * l.stringSpacing,
      );
      final cell = l.cellAt(p)!;
      expect(cell.string, 3);
      expect(cell.beat, closeTo(3, 0.01));
    });

    test('notes with only pitches are placed automatically', () {
      final l = computeTabLayout(
        measures: [
          const Measure(
            number: 1,
            notes: [Note(pitch: Pitch.c4, duration: NoteDuration.whole, startBeat: 0)],
          ),
        ],
        width: 600,
        stringSpacing: 14,
        stringCount: 6,
        tuning: Tuning.standardGuitar,
      );
      final mark = l.systems.single.measures.single.notes.single.marks.single;
      expect((mark.string, mark.fret), (2, 1));
    });
  });

  testWidgets('TablatureView reports taps on notes and cells', (tester) async {
    Note? tapped;
    (int, int, double)? cell;
    final measures = [
      const Measure(
        number: 1,
        notes: [Note(string: 1, fret: 5, duration: NoteDuration.quarter, startBeat: 0)],
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: TablatureView(
              measures: measures,
              width: 600,
              onNoteTap: (n, _) => tapped = n,
              onCellTap: (m, s, b) => cell = (m, s, b),
            ),
          ),
        ),
      ),
    );
    final l = computeTabLayout(
      measures: measures,
      width: 600,
      stringSpacing: 14,
      stringCount: 6,
      tuning: Tuning.standardGuitar,
    );
    final origin = tester.getTopLeft(find.byType(TablatureView));
    final note = l.systems.single.measures.single.notes.single;
    await tester.tapAt(origin + note.hitRect.center);
    expect(tapped, measures.single.notes.single);

    final s = l.systems.single;
    final m = s.measures.single;
    await tester.tapAt(origin + Offset(m.contentRight - 5, s.bottomY));
    expect(cell!.$1, 0);
    expect(cell!.$2, 6);
  });
}
