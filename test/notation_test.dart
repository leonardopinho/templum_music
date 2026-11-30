import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:templum_music/src/rendering/sheet_layout.dart';
import 'package:templum_music/src/rendering/smufl/smufl.dart';
import 'package:templum_music/templum_music.dart';

List<Measure> _scale() => [
  Measure(
    number: 1,
    notes: [
      for (var i = 0; i < 4; i++)
        Note(
          pitch: Pitch.values[i],
          duration: NoteDuration.quarter,
          startBeat: i.toDouble(),
        ),
    ],
  ),
];

void main() {
  group('Pitch', () {
    test('parse / name / midi', () {
      expect(Pitch.parse('C4').midi, 60);
      expect(Pitch.parse('A4').midi, 69);
      expect(Pitch.parse('F#3').midi, 54);
      expect(Pitch.parse('Bb5').midi, 82);
      expect(Pitch.parse('Ebb2').alter, -2);
      expect(Pitch.parse('Gx4').alter, 2);
      expect(Pitch.parse('Db4').name, 'Db4');
      expect(() => Pitch.parse('H2'), throwsFormatException);
    });

    test('fromMidi spells sharps or flats', () {
      expect(Pitch.fromMidi(61), Pitch.parse('C#4'));
      expect(Pitch.fromMidi(61, preferFlats: true), Pitch.parse('Db4'));
      expect(Pitch.fromMidi(21).name, 'A0');
    });

    test('legacy constants keep working', () {
      expect(Pitch.values.length, 13);
      expect(Pitch.d4.name, 'D4');
      // ignore: deprecated_member_use_from_same_package
      expect(Pitch.c4.step, -2);
    });

    test('frequency of A4 is 440 Hz', () {
      expect(Pitch.a4.frequency, closeTo(440, 1e-9));
    });
  });

  group('ClefType', () {
    test('middle line of each clef sits at position 0', () {
      for (final clef in ClefType.values) {
        expect(clef.staffPosition(clef.middleLine), 0);
      }
    });

    test('bass, alto and tenor reference lines', () {
      // F3 on the 4th line of the bass clef.
      expect(ClefType.bass.staffPosition(Pitch.parse('F3')), 2);
      // Middle C on the 3rd line of the alto clef.
      expect(ClefType.alto.staffPosition(Pitch.c4), 0);
      // Middle C on the 4th line of the tenor clef.
      expect(ClefType.tenor.staffPosition(Pitch.c4), 2);
      // G3 on the 2nd line of the treble 8vb clef.
      expect(ClefType.treble8vb.staffPosition(Pitch.parse('G3')), -2);
    });
  });

  group('Note', () {
    test('chords expose all pitches', () {
      const c = Note.chord(
        pitches: [Pitch.c4, Pitch.e4, Pitch.g4],
        duration: NoteDuration.half,
        startBeat: 0,
      );
      expect(c.isChord, isTrue);
      expect(c.isRest, isFalse);
      expect(c.pitch, Pitch.c4);
      expect(c.pitches.length, 3);
    });

    test('Note.rest is a rest', () {
      const r = Note.rest(duration: NoteDuration.quarter, startBeat: 0);
      expect(r.isRest, isTrue);
      expect(r.pitches, isEmpty);
    });
  });

  group('Layout', () {
    test('stems: below middle line up, on/above middle line down', () {
      final layout = computeSheetLayout(
        measures: [
          Measure(
            number: 1,
            notes: [
              const Note(pitch: Pitch.e4, duration: NoteDuration.quarter, startBeat: 0),
              const Note(pitch: Pitch.b4, duration: NoteDuration.quarter, startBeat: 1),
              const Note(pitch: Pitch.f5, duration: NoteDuration.quarter, startBeat: 2),
            ],
          ),
        ],
        width: 600,
        staffSpace: 10,
      );
      final notes = layout.systems.single.measures.single.notes;
      // Stem up => stem extends above the notehead (negative Y).
      expect(notes[0].stem!.top, lessThan(-10));
      // Stem down => stem extends below the notehead.
      expect(notes[1].stem!.bottom, greaterThan(20));
      expect(notes[2].stem!.bottom, greaterThan(0));
    });

    test('middle C gets one ledger line in treble clef, none in alto', () {
      final m = [
        const Measure(
          number: 1,
          notes: [Note(pitch: Pitch.c4, duration: NoteDuration.whole, startBeat: 0)],
        ),
      ];
      final treble = computeSheetLayout(measures: m, width: 400, staffSpace: 8);
      final alto = computeSheetLayout(
        measures: m,
        width: 400,
        staffSpace: 8,
        clef: ClefType.alto,
      );
      expect(treble.systems.single.measures.single.notes.single.ledgerYs.length, 1);
      expect(alto.systems.single.measures.single.notes.single.ledgerYs, isEmpty);
    });

    test('accidentals persist until the barline', () {
      final fSharp = Pitch.parse('F#4');
      final layout = computeSheetLayout(
        measures: [
          Measure(
            number: 1,
            notes: [
              Note(pitch: fSharp, duration: NoteDuration.quarter, startBeat: 0),
              Note(pitch: fSharp, duration: NoteDuration.quarter, startBeat: 1),
              const Note(pitch: Pitch.f4, duration: NoteDuration.quarter, startBeat: 2),
            ],
          ),
        ],
        width: 600,
        staffSpace: 8,
      );
      int accidentals(LaidOutNote n) =>
          n.glyphs.where((g) => g.role == GlyphRole.accidental).length;
      final notes = layout.systems.single.measures.single.notes;
      expect(accidentals(notes[0]), 1); // sharp
      expect(accidentals(notes[1]), 0); // still sharp
      expect(accidentals(notes[2]), 1); // natural
      expect(
        notes[2].glyphs.firstWhere((g) => g.role == GlyphRole.accidental).glyph,
        SmuflGlyph.accidentalNatural,
      );
    });

    test('consecutive eighths are beamed, not flagged', () {
      final layout = computeSheetLayout(
        measures: [
          Measure(
            number: 1,
            notes: [
              for (var i = 0; i < 4; i++)
                Note(
                  pitch: Pitch.values[i + 2],
                  duration: NoteDuration.eighth,
                  startBeat: i * 0.5,
                ),
              const Note.rest(duration: NoteDuration.half, startBeat: 2),
            ],
          ),
        ],
        width: 600,
        staffSpace: 8,
      );
      final m = layout.systems.single.measures.single;
      expect(m.beams, hasLength(1));
      final flags = m.notes.expand((n) => n.glyphs).where((g) => g.role == GlyphRole.flag);
      expect(flags, isEmpty);
    });

    test('chord with a second displaces one notehead', () {
      final layout = computeSheetLayout(
        measures: [
          Measure(
            number: 1,
            notes: [
              Note.chord(
                pitches: [Pitch.f4, Pitch.g4, Pitch.b4],
                duration: NoteDuration.quarter,
                startBeat: 0,
              ),
            ],
          ),
        ],
        width: 400,
        staffSpace: 8,
      );
      final heads = layout.systems.single.measures.single.notes.single.glyphs
          .where((g) => g.role == GlyphRole.notehead)
          .map((g) => g.origin.dx)
          .toSet();
      expect(heads.length, 2); // two columns
    });

    test('long scores wrap into several systems', () {
      final measures = [
        for (var i = 0; i < 12; i++)
          Measure(number: i + 1, notes: _scale().first.notes),
      ];
      final layout = computeSheetLayout(measures: measures, width: 500, staffSpace: 8);
      expect(layout.systems.length, greaterThan(1));
      expect(layout.totalBeats, 48);
      for (var i = 1; i < layout.systems.length; i++) {
        expect(
          layout.systems[i].middleY,
          greaterThan(layout.systems[i - 1].middleY),
        );
      }
    });
  });

  group('Smufl', () {
    test('every glyph builds a non-empty path', () {
      for (final g in SmuflGlyph.values) {
        expect(Smufl.unitPath(g).getBounds().isEmpty, isFalse, reason: g.name);
      }
    });
  });

  group('SheetMusicView', () {
    for (final clef in ClefType.values) {
      testWidgets('renders with $clef', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SheetMusicView(measures: _scale(), clef: clef),
            ),
          ),
        );
        expect(find.byType(SheetMusicView), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('onNoteTap reports the tapped note', (tester) async {
      Note? tapped;
      final measures = _scale();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SheetMusicView(
                measures: measures,
                width: 600,
                onNoteTap: (n, _) => tapped = n,
              ),
            ),
          ),
        ),
      );
      final layout = computeSheetLayout(
        measures: measures,
        width: 600,
        staffSpace: 8,
        minHeight: 120,
      );
      final system = layout.systems.single;
      final target = system.measures.single.notes[2];
      final local = target.hitRect.center.translate(0, system.middleY);
      final origin = tester.getTopLeft(find.byType(SheetMusicView));
      await tester.tapAt(origin + local);
      expect(tapped, measures.single.notes[2]);
    });
  });

  group('ScorePlayer', () {
    test('builds absolute events with chords', () {
      final events = scoreEventsFromMeasures([
        const Measure(
          number: 1,
          notes: [
            Note(pitch: Pitch.c4, duration: NoteDuration.half, startBeat: 0),
            Note.rest(duration: NoteDuration.half, startBeat: 2),
          ],
        ),
        const Measure(
          number: 2,
          notes: [
            Note.chord(
              pitches: [Pitch.c4, Pitch.e4, Pitch.g4],
              duration: NoteDuration.whole,
              startBeat: 0,
            ),
          ],
        ),
      ]);
      expect(events, hasLength(2));
      expect(events[1].startBeat, 4);
      expect(events[1].midiNotes, [60, 64, 67]);
    });

    test('plays every note on and off, then stops', () async {
      final out = SilentNoteOutput();
      final player = ScorePlayer(output: out, tempo: 1200); // 20 beats/s
      player.setMeasures(_scale());
      await player.play();
      expect(player.isPlaying, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(player.state, ScorePlayerState.stopped);
      final ons = out.events.where((e) => e.$1).map((e) => e.$2).toList();
      final offs = out.events.where((e) => !e.$1).map((e) => e.$2).toSet();
      expect(ons, [60, 62, 64, 65]);
      expect(offs, {60, 62, 64, 65});
      expect(out.sounding, isEmpty);
      expect(player.playhead.value, isNull); // nothing highlighted when stopped
      player.dispose();
    });
  });
}
