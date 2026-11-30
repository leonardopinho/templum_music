import 'package:flutter/material.dart';
import 'package:templum_music/templum_music.dart';
import 'package:templum_music_midi/templum_music_midi.dart';

/// Tablature + notation driven by one [ScorePlayer], with a tiny editor:
/// in edit mode, tap an empty string to add the selected fret, tap a number
/// to remove it. Playback picks up every edit immediately.
class TablatureDemo extends StatefulWidget {
  const TablatureDemo({super.key});

  @override
  State<TablatureDemo> createState() => _TablatureDemoState();
}

class _TablatureDemoState extends State<TablatureDemo> {
  final SoloudNoteOutput _output = SoloudNoteOutput();
  late final ScorePlayer _player = ScorePlayer(output: _output, tempo: 100);

  Tuning _tuning = Tuning.standardGuitar;
  bool _editing = false;
  int _fret = 5;
  NoteDuration _duration = NoteDuration.eighth;
  late List<Measure> _measures = _initialRiff();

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

  static List<Measure> _initialRiff() {
    Note t(int string, int fret, double beat, [NoteDuration d = NoteDuration.eighth]) =>
        Note.tab(
          positions: [TabPosition(string, fret)],
          duration: d,
          startBeat: beat,
        );
    Note chord(List<TabPosition> p, double beat, NoteDuration d) =>
        Note.tab(positions: p, duration: d, startBeat: beat);

    return [
      // A minor pentatonic lick.
      Measure(
        number: 1,
        clef: ClefType.treble8vb,
        notes: [
          t(6, 5, 0), t(6, 8, 0.5), t(5, 5, 1), t(5, 7, 1.5),
          t(4, 5, 2), t(4, 7, 2.5), t(3, 5, 3), t(3, 7, 3.5),
        ],
      ),
      Measure(
        number: 2,
        notes: [
          t(2, 5, 0), t(2, 8, 0.5), t(1, 5, 1, NoteDuration.quarter),
          t(2, 8, 2), t(2, 5, 2.5), t(3, 7, 3, NoteDuration.quarter),
        ],
      ),
      // Am – E chords.
      Measure(
        number: 3,
        notes: [
          chord(const [
            TabPosition(5, 0), TabPosition(4, 2), TabPosition(3, 2),
            TabPosition(2, 1), TabPosition(1, 0),
          ], 0, NoteDuration.half),
          chord(const [
            TabPosition(6, 0), TabPosition(5, 2), TabPosition(4, 2),
            TabPosition(3, 1), TabPosition(2, 0), TabPosition(1, 0),
          ], 2, NoteDuration.half),
        ],
      ),
      // Empty measure to write in.
      const Measure(
        number: 4,
        notes: [Note.rest(duration: NoteDuration.whole, startBeat: 0)],
      ),
    ];
  }

  void _reload() {
    _player.setMeasures(_measures, tuning: _tuning);
  }

  void _removeNote(Note note, int measureIndex) {
    setState(() {
      final m = _measures[measureIndex];
      final notes = [...m.notes]..remove(note);
      if (notes.isEmpty) {
        notes.add(
          Note.rest(
            duration: NoteDuration.whole,
            startBeat: 0,
          ),
        );
      }
      _measures = [..._measures]..[measureIndex] = m.copyWith(notes: notes);
      _reload();
    });
  }

  void _addAt(int measureIndex, int string, double beat) {
    final m = _measures[measureIndex];
    final step = _duration.beats;
    final snapped = ((beat / step).floor() * step)
        .clamp(0.0, m.beatsPerMeasure - step)
        .toDouble();
    final pos = TabPosition(string, _fret);

    final notes = [...m.notes]..removeWhere((n) => n.isRest);
    final i = notes.indexWhere((n) => (n.startBeat - snapped).abs() < 1e-6);
    if (i >= 0) {
      // Same beat: add to the chord (replacing that string).
      final existing = notes[i];
      final positions = [
        ...existing.tabPositions.where((p) => p.string != string),
        pos,
      ];
      notes[i] = Note.tab(
        positions: positions,
        duration: existing.duration,
        startBeat: existing.startBeat,
      );
    } else {
      notes.add(
        Note.tab(positions: [pos], duration: _duration, startBeat: snapped),
      );
    }
    notes.sort((a, b) => a.startBeat.compareTo(b.startBeat));

    setState(() {
      _measures = [..._measures]..[measureIndex] = m.copyWith(notes: notes);
      _reload();
    });
    _player.preview(notes.firstWhere((n) => n.tabPositions.contains(pos)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Notation needs pitches: derive them from the tab and tuning.
    final notation = [for (final m in _measures) m.withTuning(_tuning)];

    return SingleChildScrollView(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'TablatureView + SheetMusicView',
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
                  DropdownButton<Tuning>(
                    value: _tuning,
                    onChanged: (t) => setState(() {
                      _tuning = t!;
                      _reload();
                    }),
                    items: const [
                      DropdownMenuItem(
                        value: Tuning.standardGuitar,
                        child: Text('Afinação padrão'),
                      ),
                      DropdownMenuItem(
                        value: Tuning.dropD,
                        child: Text('Drop D'),
                      ),
                    ],
                  ),
                  FilterChip(
                    label: const Text('Editar'),
                    selected: _editing,
                    onSelected: (v) => setState(() => _editing = v),
                  ),
                  if (_editing) ...[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Casa'),
                        IconButton(
                          onPressed: _fret > 0
                              ? () => setState(() => _fret--)
                              : null,
                          icon: const Icon(Icons.remove),
                        ),
                        Text('$_fret', style: theme.textTheme.titleMedium),
                        IconButton(
                          onPressed: _fret < 24
                              ? () => setState(() => _fret++)
                              : null,
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    SegmentedButton<NoteDuration>(
                      segments: const [
                        ButtonSegment(
                          value: NoteDuration.quarter,
                          label: Text('♩'),
                        ),
                        ButtonSegment(
                          value: NoteDuration.eighth,
                          label: Text('♪'),
                        ),
                        ButtonSegment(
                          value: NoteDuration.sixteenth,
                          label: Text('𝅘𝅥𝅯'),
                        ),
                      ],
                      selected: {_duration},
                      onSelectionChanged: (s) =>
                          setState(() => _duration = s.first),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  children: [
                    SheetMusicView(
                      measures: notation,
                      clef: ClefType.treble8vb,
                      staffSpaceSize: 8,
                      playbackBeat: _player.playhead,
                      onNoteTap: (note, _) => _player.preview(note),
                    ),
                    TablatureView(
                      measures: _measures,
                      tuning: _tuning,
                      playbackBeat: _player.playhead,
                      onNoteTap: _editing
                          ? _removeNote
                          : (note, _) => _player.preview(note),
                      onCellTap: _editing ? _addAt : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _editing
                    ? 'Toque numa corda vazia para inserir a casa $_fret; '
                          'toque num número para apagar.'
                    : 'Toque num número ou numa nota para ouvir.',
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
