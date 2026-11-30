/// Destination for note events produced by [ScorePlayer].
///
/// The core `templum_music` package only defines this contract so that it stays
/// free of native audio dependencies. Use `templum_music_midi` for a
/// cross-platform synthesizer, or implement it yourself (e.g. to drive an
/// external MIDI device).
abstract class NoteOutput {
  const NoteOutput();

  /// Prepares the audio engine. Must be safe to call more than once.
  Future<void> init();

  /// Optional hint with every MIDI key a score will use, so the output can
  /// pre-render or pre-load them and avoid latency on the first note.
  Future<void> prepare(Iterable<int> midiNotes) async {}

  /// Starts [midi] (0-127). Several keys may sound at once (polyphony).
  void noteOn(int midi, {int velocity = 90});

  /// Releases [midi].
  void noteOff(int midi);

  /// Releases every sounding key.
  void allNotesOff();

  /// Frees audio resources.
  Future<void> dispose();
}

/// A [NoteOutput] that makes no sound and records events. Useful in tests and
/// for visual-only playback (cursor/highlight without audio).
class SilentNoteOutput extends NoteOutput {
  SilentNoteOutput();

  /// Recorded events as `(isOn, midi)` in the order they happened.
  final List<(bool, int)> events = [];
  final Set<int> sounding = {};

  @override
  Future<void> init() async {}

  @override
  void noteOn(int midi, {int velocity = 90}) {
    events.add((true, midi));
    sounding.add(midi);
  }

  @override
  void noteOff(int midi) {
    events.add((false, midi));
    sounding.remove(midi);
  }

  @override
  void allNotesOff() {
    for (final m in sounding.toList()) {
      noteOff(m);
    }
  }

  @override
  Future<void> dispose() async => allNotesOff();
}
