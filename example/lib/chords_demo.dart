import 'package:flutter/material.dart';
import 'package:templum_music/templum_music.dart';
import 'package:templum_music_midi/templum_music_midi.dart';

/// Chord diagrams that play: tap a diagram to strum it, or play the whole
/// progression (ii–V–I–vi in C) with the current chord highlighted on the
/// diagrams, the fretboard and the tablature.
class ChordsDemo extends StatefulWidget {
  const ChordsDemo({super.key});

  @override
  State<ChordsDemo> createState() => _ChordsDemoState();
}

class _ChordsDemoState extends State<ChordsDemo> {
  final SoloudNoteOutput _output = SoloudNoteOutput();
  late final ScorePlayer _player = ScorePlayer(
    output: _output,
    tempo: 90,
    loop: true,
    strum: const Duration(milliseconds: 28),
  );

  static const _tuning = Tuning.standardGuitar;

  static const List<ChordDefinition> _chords = [
    ChordDefinition(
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
    ),
    ChordDefinition(
      name: 'G7',
      placements: [
        ChordPlacement(string: 6, fret: 3, finger: 3),
        ChordPlacement(string: 5, fret: 2, finger: 2),
        ChordPlacement(string: 1, fret: 1, finger: 1),
      ],
      stringMarkers: [
        ChordStringMarker.none,
        ChordStringMarker.open,
        ChordStringMarker.open,
        ChordStringMarker.open,
        ChordStringMarker.none,
        ChordStringMarker.none,
      ],
    ),
    ChordDefinition(
      name: 'Cmaj7',
      placements: [
        ChordPlacement(string: 5, fret: 3, finger: 3),
        ChordPlacement(string: 4, fret: 2, finger: 2),
      ],
      stringMarkers: [
        ChordStringMarker.open,
        ChordStringMarker.open,
        ChordStringMarker.open,
        ChordStringMarker.none,
        ChordStringMarker.none,
        ChordStringMarker.muted,
      ],
    ),
    ChordDefinition(
      name: 'Am7',
      placements: [
        ChordPlacement(string: 4, fret: 2, finger: 2),
        ChordPlacement(string: 2, fret: 1, finger: 1),
      ],
      stringMarkers: [
        ChordStringMarker.open,
        ChordStringMarker.none,
        ChordStringMarker.open,
        ChordStringMarker.none,
        ChordStringMarker.open,
        ChordStringMarker.muted,
      ],
    ),
  ];

  /// Each chord strummed twice (two half notes) per measure.
  static final List<Measure> _measures = [
    for (var i = 0; i < _chords.length; i++)
      Measure(
        number: i + 1,
        notes: [
          _chords[i].toNote(duration: NoteDuration.half, startBeat: 0),
          _chords[i].toNote(duration: NoteDuration.half, startBeat: 2),
        ],
      ),
  ];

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

  /// Index of the chord sounding at [beat] (one chord per 4-beat measure).
  int? _chordAt(double? beat) =>
      beat == null ? null : (beat ~/ 4).clamp(0, _chords.length - 1);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    const accent = Color(0xFF10B981);

    return SingleChildScrollView(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'ChordDiagramView + ScorePlayer',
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
                  FilledButton.icon(
                    onPressed: _player.toggle,
                    icon: Icon(
                      _player.isPlaying ? Icons.pause : Icons.play_arrow,
                    ),
                    label: Text(
                      _player.isPlaying ? 'Pausar' : 'Tocar progressão',
                    ),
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
              ValueListenableBuilder<double?>(
                valueListenable: _player.playhead,
                builder: (context, beat, _) {
                  final active = _chordAt(beat);
                  return Column(
                    children: [
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 16,
                        runSpacing: 16,
                        children: [
                          for (var i = 0; i < _chords.length; i++)
                            GestureDetector(
                              onTap: () => _player.preview(
                                _chords[i].toNote(duration: NoteDuration.half),
                                strum: const Duration(milliseconds: 35),
                              ),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF1E293B)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: i == active
                                        ? accent
                                        : Colors.transparent,
                                    width: 3,
                                  ),
                                ),
                                child: ChordDiagramView(
                                  chord: _chords[i],
                                  width: 150,
                                  height: 190,
                                  lineColor: isDark
                                      ? Colors.white70
                                      : Colors.black87,
                                  textColor: isDark
                                      ? Colors.white
                                      : Colors.black87,
                                  dotColor: i == active
                                      ? accent
                                      : const Color(0xFF4F46E5),
                                ),
                              ),
                            ),
                        ],
                      ),
                      CustomFretboard(
                        endFret: 5,
                        highlightedNotes: const [],
                        activePositions: active == null
                            ? const []
                            : _chords[active].voicing,
                        onNoteTapped: (note, string, fret) => _player.preview(
                          Note.tab(
                            positions: [TabPosition(string, fret)],
                            duration: NoteDuration.quarter,
                            startBeat: 0,
                          ),
                        ),
                        style: const FretboardStyle(glowColor: accent),
                      ),
                    ],
                  );
                },
              ),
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
                'Toque num diagrama para ouvir o acorde.',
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
