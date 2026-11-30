import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:templum_music/src/models/musical_models.dart';
import 'package:templum_music/src/playback/note_output.dart';

/// A note (or chord) placed on the score's absolute timeline.
@immutable
class ScoreEvent {
  /// Absolute start in beats from the beginning of the score.
  final double startBeat;
  final double durationBeats;
  final List<int> midiNotes;
  final int velocity;
  final Note note;
  final int measureIndex;

  const ScoreEvent({
    required this.startBeat,
    required this.durationBeats,
    required this.midiNotes,
    required this.velocity,
    required this.note,
    required this.measureIndex,
  });

  double get endBeat => startBeat + durationBeats;
}

/// Flattens [measures] into time-ordered [ScoreEvent]s (rests are skipped).
/// Tab-only notes (string/fret without pitch) are resolved with [tuning].
List<ScoreEvent> scoreEventsFromMeasures(
  List<Measure> measures, {
  Tuning tuning = Tuning.standardGuitar,
}) {
  final events = <ScoreEvent>[];
  var offset = 0.0;
  for (var i = 0; i < measures.length; i++) {
    final m = measures[i];
    for (final n in m.notes) {
      final pitches = n.withTuning(tuning).pitches;
      if (pitches.isEmpty) continue;
      events.add(
        ScoreEvent(
          startBeat: offset + n.startBeat,
          durationBeats: n.duration.beats,
          midiNotes: [for (final p in pitches) p.midi],
          velocity: n.velocity,
          note: n,
          measureIndex: i,
        ),
      );
    }
    offset += m.beatsPerMeasure;
  }
  events.sort((a, b) => a.startBeat.compareTo(b.startBeat));
  return events;
}

/// Total length of [measures] in beats.
double totalBeatsOf(List<Measure> measures) =>
    measures.fold(0.0, (sum, m) => sum + m.beatsPerMeasure);

enum ScorePlayerState { stopped, playing, paused }

/// Plays a list of measures through a [NoteOutput], with polyphony (chords and
/// overlapping notes), tempo, looping and a [position] you can pass straight
/// to `SheetMusicView.playbackBeat` for live highlighting.
///
/// ```dart
/// final player = ScorePlayer(output: SoloudNoteOutput(), tempo: 100);
/// player.setMeasures(measures);
/// await player.play();
/// ```
class ScorePlayer extends ChangeNotifier {
  ScorePlayer({
    required this.output,
    double tempo = 90,
    this.loop = false,
    this.strum = Duration.zero,
    this.tickInterval = const Duration(milliseconds: 5),
  }) : _tempo = tempo;

  /// Delay between the notes of a chord, lowest first (like a guitar strum).
  /// [Duration.zero] plays all chord notes at once.
  Duration strum;

  final NoteOutput output;

  /// Restart from the beginning when the end is reached.
  bool loop;

  /// How often the scheduler checks for due events.
  final Duration tickInterval;

  final ValueNotifier<double> _position = ValueNotifier<double>(0);
  final ValueNotifier<double?> _playhead = ValueNotifier<double?>(null);
  List<ScoreEvent> _events = const [];
  double _totalBeats = 0;
  double _tempo;
  Tuning _tuning = Tuning.standardGuitar;
  ScorePlayerState _state = ScorePlayerState.stopped;

  Timer? _timer;
  final Stopwatch _clock = Stopwatch();
  double _anchorBeat = 0;
  int _nextEvent = 0;
  final List<ScoreEvent> _active = [];
  final List<Timer> _strumTimers = [];
  Future<void>? _ready;
  bool _disposed = false;

  /// Current position in beats (absolute, from the start of the score).
  ValueListenable<double> get position => _position;

  /// Same as [position] while playing, `null` otherwise (paused/stopped).
  /// Pass this to `SheetMusicView.playbackBeat` / `TablatureView.playbackBeat`
  /// so notes are only highlighted during playback.
  ValueListenable<double?> get playhead => _playhead;

  ScorePlayerState get state => _state;
  bool get isPlaying => _state == ScorePlayerState.playing;
  double get totalBeats => _totalBeats;
  List<ScoreEvent> get events => _events;

  /// Beats per minute (a beat = quarter note).
  double get tempo => _tempo;
  set tempo(double bpm) {
    assert(bpm > 0);
    if (isPlaying) _rebase(_currentBeat());
    _tempo = bpm;
    notifyListeners();
  }

  /// Tuning used to turn tab-only notes into pitches.
  Tuning get tuning => _tuning;

  /// Loads a score. Playback position is kept when possible, so this can be
  /// called on every edit. Tab-only notes are resolved with [tuning].
  void setMeasures(
    List<Measure> measures, {
    Tuning tuning = Tuning.standardGuitar,
  }) {
    _releaseAll();
    _tuning = tuning;
    _events = scoreEventsFromMeasures(measures, tuning: tuning);
    _totalBeats = totalBeatsOf(measures);
    final keys = {for (final e in _events) ...e.midiNotes};
    _ready = output.init().then((_) => output.prepare(keys));
    final pos = _position.value.clamp(0.0, _totalBeats).toDouble();
    _position.value = pos;
    _nextEvent = _firstEventAtOrAfter(pos);
    if (isPlaying) _rebase(pos);
  }

  Future<void> play() async {
    if (isPlaying || _events.isEmpty) return;
    await (_ready ?? output.init());
    if (_disposed) return;
    if (_position.value >= _totalBeats) _position.value = 0;
    _nextEvent = _firstEventAtOrAfter(_position.value);
    _rebase(_position.value);
    _timer?.cancel();
    _timer = Timer.periodic(tickInterval, (_) => _tick());
    _state = ScorePlayerState.playing;
    _playhead.value = _position.value;
    notifyListeners();
    _tick();
  }

  void pause() {
    if (!isPlaying) return;
    _position.value = _currentBeat();
    _halt();
    _state = ScorePlayerState.paused;
    notifyListeners();
  }

  void stop() {
    _halt();
    _position.value = 0;
    _nextEvent = 0;
    _state = ScorePlayerState.stopped;
    notifyListeners();
  }

  Future<void> toggle() async {
    if (isPlaying) {
      pause();
    } else {
      await play();
    }
  }

  /// Jumps to [beat] (absolute).
  void seek(double beat) {
    _releaseAll();
    final pos = beat.clamp(0.0, _totalBeats).toDouble();
    _position.value = pos;
    _nextEvent = _firstEventAtOrAfter(pos);
    if (isPlaying) _rebase(pos);
  }

  /// Events sounding at absolute [beat] (e.g. to light up a fretboard).
  List<ScoreEvent> soundingAt(double beat) => [
    for (final e in _events)
      if (beat >= e.startBeat && beat < e.endBeat) e,
  ];

  /// Sounds a single note or chord right away (e.g. when the user taps it),
  /// independently of the score timeline. [strum] defaults to [this.strum].
  Future<void> preview(Note note, {Duration? duration, Duration? strum}) async {
    final keys = [for (final p in note.withTuning(_tuning).pitches) p.midi];
    if (keys.isEmpty) return;
    await output.init();
    _strike(keys, note.velocity, strum ?? this.strum);
    final ms = duration?.inMilliseconds ??
        (note.duration.beats * 60000 / _tempo).round();
    Timer(Duration(milliseconds: ms), () {
      if (_disposed) return;
      for (final k in keys) {
        output.noteOff(k);
      }
    });
  }

  // ---------------------------------------------------------------------------

  double _currentBeat() =>
      _anchorBeat + _clock.elapsedMicroseconds / 1e6 * _tempo / 60.0;

  void _rebase(double beat) {
    _anchorBeat = beat;
    _clock
      ..reset()
      ..start();
  }

  int _firstEventAtOrAfter(double beat) {
    for (var i = 0; i < _events.length; i++) {
      if (_events[i].startBeat >= beat - 1e-9) return i;
    }
    return _events.length;
  }

  void _tick() {
    if (!isPlaying) return;
    var beat = _currentBeat();

    // Releases first, so a repeated key is re-struck cleanly.
    _active.removeWhere((e) {
      if (e.endBeat <= beat) {
        for (final k in e.midiNotes) {
          output.noteOff(k);
        }
        return true;
      }
      return false;
    });

    while (_nextEvent < _events.length &&
        _events[_nextEvent].startBeat <= beat) {
      final e = _events[_nextEvent++];
      _strike(e.midiNotes, e.velocity, strum);
      _active.add(e);
    }

    if (beat >= _totalBeats) {
      _releaseAll();
      if (loop) {
        beat = 0;
        _nextEvent = 0;
        _rebase(0);
      } else {
        _halt();
        _state = ScorePlayerState.stopped;
        _position.value = 0;
        _nextEvent = 0;
        notifyListeners();
        return;
      }
    }
    _position.value = beat;
    _playhead.value = beat;
  }

  /// Note-on for [keys], staggered lowest-first by [strum] when it is > 0.
  void _strike(List<int> keys, int velocity, Duration strum) {
    if (strum <= Duration.zero || keys.length < 2) {
      for (final k in keys) {
        output.noteOn(k, velocity: velocity);
      }
      return;
    }
    final ordered = [...keys]..sort();
    output.noteOn(ordered.first, velocity: velocity);
    for (var i = 1; i < ordered.length; i++) {
      final key = ordered[i];
      late final Timer t;
      t = Timer(strum * i, () {
        _strumTimers.remove(t);
        if (!_disposed) output.noteOn(key, velocity: velocity);
      });
      _strumTimers.add(t);
    }
  }

  void _releaseAll() {
    for (final t in _strumTimers) {
      t.cancel();
    }
    _strumTimers.clear();
    for (final e in _active) {
      for (final k in e.midiNotes) {
        output.noteOff(k);
      }
    }
    _active.clear();
  }

  void _halt() {
    _timer?.cancel();
    _timer = null;
    _playhead.value = null;
    _clock.stop();
    _releaseAll();
  }

  /// Stops playback. The [output] is not disposed (you own it).
  @override
  void dispose() {
    _disposed = true;
    _halt();
    _position.dispose();
    _playhead.dispose();
    super.dispose();
  }
}
