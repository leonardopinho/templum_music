import 'package:flutter/material.dart';
import 'package:templum_music/templum_music.dart';
import 'package:templum_music_midi/templum_music_midi.dart';

/// Fretboard driven by [ScorePlayer]: plays a D Dorian exercise, lighting up
/// each position as it sounds, with the same exercise in tablature below.
/// Tapping a fret plays that note.
class FretboardDemo extends StatefulWidget {
  const FretboardDemo({super.key});

  @override
  State<FretboardDemo> createState() => _FretboardDemoState();
}

enum _Exercise { scale, arpeggio }

class _FretboardDemoState extends State<FretboardDemo> {
  final SoloudNoteOutput _output = SoloudNoteOutput();
  late final ScorePlayer _player = ScorePlayer(
    output: _output,
    tempo: 110,
    loop: true,
  );
  _Exercise _exercise = _Exercise.scale;
  late List<Measure> _measures = _build(_exercise);

  static const _tuning = Tuning.standardGuitar;

  @override
  void initState() {
    super.initState();
    _player.setMeasures(_measures, tuning: _tuning);
    _player.addListener(_onPlayer);
  }

  void _onPlayer() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _player.removeListener(_onPlayer);
    _player.dispose();
    _output.dispose();
    super.dispose();
  }

  static List<Measure> _build(_Exercise exercise) {
    // (string, fret) pairs in 5th position.
    const scaleUp = [
      (5, 5), (5, 7), (5, 8), (4, 5), (4, 7), (3, 4), (3, 5), (3, 7), //
    ];
    const arpUp = [
      (5, 5), (5, 8), (4, 7), (3, 5), (3, 7), (2, 6), (1, 5), (1, 8), //
    ];
    final up = exercise == _Exercise.scale ? scaleUp : arpUp;
    final down = up.reversed.toList();

    Measure bar(int number, List<(int, int)> notes) => Measure(
      number: number,
      notes: [
        for (var i = 0; i < notes.length; i++)
          Note.tab(
            positions: [TabPosition(notes[i].$1, notes[i].$2)],
            duration: NoteDuration.eighth,
            startBeat: i * 0.5,
          ),
      ],
    );
    return [bar(1, up), bar(2, down)];
  }

  void _setExercise(_Exercise e) {
    setState(() {
      _exercise = e;
      _measures = _build(e);
      _player.setMeasures(_measures, tuning: _tuning);
    });
  }

  List<TabPosition> _activeAt(double? beat) => beat == null
      ? const []
      : [for (final e in _player.soundingAt(beat)) ...e.note.tabPositions];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return SingleChildScrollView(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'CustomFretboard + ScorePlayer',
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
                  SegmentedButton<_Exercise>(
                    segments: const [
                      ButtonSegment(
                        value: _Exercise.scale,
                        label: Text('Ré dórico'),
                      ),
                      ButtonSegment(
                        value: _Exercise.arpeggio,
                        label: Text('Arpejo Dm7'),
                      ),
                    ],
                    selected: {_exercise},
                    onSelectionChanged: (s) => _setExercise(s.first),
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
                  SizedBox(
                    width: 220,
                    child: Row(
                      children: [
                        Text('${_player.tempo.round()} bpm'),
                        Expanded(
                          child: Slider(
                            min: 40,
                            max: 220,
                            value: _player.tempo,
                            onChanged: (v) => _player.tempo = v,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ValueListenableBuilder<double?>(
                valueListenable: _player.playhead,
                builder: (context, beat, _) => CustomFretboard(
                  highlightedNotes: const ['D', 'E', 'F', 'G', 'A', 'B', 'C'],
                  rootNote: 'D',
                  noteDegrees: const {
                    'D': 'R',
                    'E': '2',
                    'F': 'b3',
                    'G': '4',
                    'A': '5',
                    'B': '6',
                    'C': 'b7',
                  },
                  showDegrees: true,
                  activePositions: _activeAt(beat),
                  onNoteTapped: (note, string, fret) => _player.preview(
                    Note.tab(
                      positions: [TabPosition(string, fret)],
                      duration: NoteDuration.quarter,
                      startBeat: 0,
                    ),
                  ),
                  style: FretboardStyle(
                    markerColor: isDark
                        ? const Color(0xFF4F46E5)
                        : const Color(0xFF6366F1),
                    glowColor: const Color(0xFF10B981),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: TablatureView(
                  measures: _measures,
                  tuning: _tuning,
                  playbackBeat: _player.playhead,
                  onNoteTap: (note, _) => _player.preview(note),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Toque numa casa do braço para ouvir a nota.',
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
