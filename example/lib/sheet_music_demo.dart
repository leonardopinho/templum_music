import 'package:flutter/material.dart';
import 'package:templum_music/templum_music.dart';
import 'package:templum_music_midi/templum_music_midi.dart';

/// Sheet music demo: clef switching, chords, accidentals, beams, playback
/// with live highlight and tap-to-preview.
class SheetMusicDemo extends StatefulWidget {
  const SheetMusicDemo({super.key});

  @override
  State<SheetMusicDemo> createState() => _SheetMusicDemoState();
}

class _SheetMusicDemoState extends State<SheetMusicDemo> {
  final SoloudNoteOutput _output = SoloudNoteOutput();
  late final ScorePlayer _player = ScorePlayer(output: _output, tempo: 96);
  ClefType _clef = ClefType.treble;

  static const Map<ClefType, String> _clefLabels = {
    ClefType.treble: 'Sol',
    ClefType.treble8vb: 'Sol 8vb',
    ClefType.alto: 'Dó (3ª)',
    ClefType.tenor: 'Dó (4ª)',
    ClefType.bass: 'Fá',
  };

  /// Octave shift so the same material sits on the staff for each clef.
  static int _octaveShift(ClefType clef) => switch (clef) {
    ClefType.treble || ClefType.percussion => 0,
    ClefType.treble8vb || ClefType.alto || ClefType.tenor => -1,
    ClefType.bass => -2,
  };

  late List<Measure> _measures = _buildScore(_clef);

  @override
  void initState() {
    super.initState();
    _player.setMeasures(_measures);
    _player.addListener(_onPlayerChanged);
  }

  void _onPlayerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _player.removeListener(_onPlayerChanged);
    _player.dispose();
    _output.dispose();
    super.dispose();
  }

  void _setClef(ClefType clef) {
    setState(() {
      _clef = clef;
      _measures = _buildScore(clef);
      _player.setMeasures(_measures);
    });
  }

  static List<Measure> _buildScore(ClefType clef) {
    final shift = _octaveShift(clef);
    Pitch p(String name) {
      final base = Pitch.parse(name);
      return base.copyWith(octave: base.octave + shift);
    }

    Note q(String n, double beat) =>
        Note(pitch: p(n), duration: NoteDuration.quarter, startBeat: beat);
    Note e(String n, double beat) =>
        Note(pitch: p(n), duration: NoteDuration.eighth, startBeat: beat);
    Note s(String n, double beat) =>
        Note(pitch: p(n), duration: NoteDuration.sixteenth, startBeat: beat);
    Note chord(List<String> ns, NoteDuration d, double beat) => Note.chord(
      pitches: [for (final n in ns) p(n)],
      duration: d,
      startBeat: beat,
    );

    return [
      // D Dorian, ascending.
      Measure(
        number: 1,
        clef: clef,
        notes: [q('D4', 0), q('E4', 1), q('F4', 2), q('G4', 3)],
      ),
      Measure(
        number: 2,
        notes: [q('A4', 0), q('B4', 1), q('C5', 2), q('D5', 3)],
      ),
      // Eighths with accidentals (memory lasts until the barline).
      Measure(
        number: 3,
        notes: [
          e('D5', 0), e('C#5', 0.5), e('B4', 1), e('A4', 1.5),
          e('G4', 2), e('F#4', 2.5), e('E4', 3), e('C#5', 3.5),
        ],
      ),
      // Sixteenths, a rest and a half note.
      Measure(
        number: 4,
        notes: [
          s('D4', 0), s('F4', 0.25), s('A4', 0.5), s('C5', 0.75),
          Note.rest(duration: NoteDuration.quarter, startBeat: 1),
          Note(pitch: p('Bb4'), duration: NoteDuration.half, startBeat: 2),
        ],
      ),
      // Chords: Dm7, G7 (with a second) and a whole-note Cmaj7.
      Measure(
        number: 5,
        notes: [
          chord(['D4', 'F4', 'A4', 'C5'], NoteDuration.half, 0),
          chord(['G4', 'B4', 'D5', 'F5'], NoteDuration.quarter, 2),
          chord(['F4', 'G4', 'B4'], NoteDuration.quarter, 3),
        ],
      ),
      Measure(
        number: 6,
        notes: [
          chord(['C4', 'E4', 'G4', 'B4'], NoteDuration.whole, 0),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'SheetMusicView',
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SegmentedButton<ClefType>(
                    segments: [
                      for (final e in _clefLabels.entries)
                        ButtonSegment(value: e.key, label: Text(e.value)),
                    ],
                    selected: {_clef},
                    onSelectionChanged: (s) => _setClef(s.first),
                  ),
                  FilledButton.icon(
                    onPressed: _player.toggle,
                    icon: Icon(
                      _player.isPlaying ? Icons.pause : Icons.play_arrow,
                    ),
                    label: Text(_player.isPlaying ? 'Pausar' : 'Tocar'),
                  ),
                  IconButton(
                    tooltip: 'Parar',
                    onPressed: _player.stop,
                    icon: const Icon(Icons.stop),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Loop'),
                      Switch(
                        value: _player.loop,
                        onChanged: (v) => setState(() => _player.loop = v),
                      ),
                    ],
                  ),
                  SizedBox(
                    width: 220,
                    child: Row(
                      children: [
                        Text('${_player.tempo.round()} bpm'),
                        Expanded(
                          child: Slider(
                            min: 40,
                            max: 200,
                            value: _player.tempo,
                            onChanged: (v) => _player.tempo = v,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Printed-paper look in both light and dark themes.
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: SheetMusicView(
                  measures: _measures,
                  clef: _clef,
                  staffSpaceSize: 9,
                  playbackBeat: _player.playhead,
                  onNoteTap: (note, _) => _player.preview(note),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Toque numa nota para ouvi-la.',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
