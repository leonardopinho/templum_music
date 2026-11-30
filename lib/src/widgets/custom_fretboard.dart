import 'package:flutter/widgets.dart';
import 'package:templum_music/src/models/musical_models.dart';
import 'package:templum_music/src/rendering/fretboard_painter.dart';

/// Posição a ser destacada programaticamente no braço (ex.: a nota que está
/// sendo tocada por um sequenciador/scale player).
///
/// [string] é 1-indexado (1 = mi agudo, 6 = mi grave); [fret] 0 = corda solta.
/// [id] identifica de forma única cada disparo: mesmo que duas notas consecutivas
/// caiam na mesma posição (string, fret), mudar o [id] reinicia a animação.
@immutable
class FretboardFlashNote {
  final int string;
  final int fret;
  final Object id;

  const FretboardFlashNote({
    required this.string,
    required this.fret,
    required this.id,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FretboardFlashNote &&
          string == other.string &&
          fret == other.fret &&
          id == other.id;

  @override
  int get hashCode => Object.hash(string, fret, id);
}

class FretboardStyle {
  final Color woodColor;
  final Color fretWireColor;
  final Color stringColor;
  final Color markerColor;
  final Color rootMarkerColor;
  final Color noteTextColor;
  final Color glowColor;
  final Color inlayDotColor;

  const FretboardStyle({
    this.woodColor = const Color(0xFF2E1C0C),
    this.fretWireColor = const Color(0xFFB0BEC5),
    this.stringColor = const Color(0xFFCFD8DC),
    this.markerColor = const Color(0xFF4F46E5),
    this.rootMarkerColor = const Color(0xFFEF4444),
    this.noteTextColor = const Color(0xFFFFFFFF),
    this.glowColor = const Color(0xFF10B981),
    this.inlayDotColor = const Color(0x99B0BEC5), // grey/silver inlay dots
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FretboardStyle &&
        other.woodColor == woodColor &&
        other.fretWireColor == fretWireColor &&
        other.stringColor == stringColor &&
        other.markerColor == markerColor &&
        other.rootMarkerColor == rootMarkerColor &&
        other.noteTextColor == noteTextColor &&
        other.glowColor == glowColor &&
        other.inlayDotColor == inlayDotColor;
  }

  @override
  int get hashCode => Object.hash(
    woodColor,
    fretWireColor,
    stringColor,
    markerColor,
    rootMarkerColor,
    noteTextColor,
    glowColor,
    inlayDotColor,
  );
}

class CustomFretboard extends StatefulWidget {
  final List<String> tuning;
  final int startFret;
  final int endFret;
  final List<String> highlightedNotes;
  final String? rootNote;
  final Map<String, String>? noteDegrees;
  final bool showDegrees;
  final bool showOpenStrings;
  final void Function(String note, int string, int fret)? onNoteTapped;
  final FretboardStyle style;

  /// Posição destacada programaticamente (ex.: nota tocada por um
  /// sequenciador). Quando muda, um glow animado (fade + expansão) pisca na
  /// posição dada. Veja [FretboardFlashNote].
  final FretboardFlashNote? flashNote;

  /// Positions sounding right now (e.g. `ScorePlayer.soundingAt(beat)` mapped
  /// to their tab positions). Drawn with a steady glow; supports chords.
  final List<TabPosition> activePositions;

  const CustomFretboard({
    super.key,
    this.tuning = const ['E', 'A', 'D', 'G', 'B', 'E'],
    this.startFret = 0,
    this.endFret = 12,
    required this.highlightedNotes,
    this.rootNote,
    this.noteDegrees,
    this.showDegrees = false,
    this.showOpenStrings = true,
    this.onNoteTapped,
    this.style = const FretboardStyle(),
    this.flashNote,
    this.activePositions = const [],
  });

  static const List<String> _chromaticSharps = [
    'C',
    'C#',
    'D',
    'D#',
    'E',
    'F',
    'F#',
    'G',
    'G#',
    'A',
    'A#',
    'B',
  ];
  static const List<String> _chromaticFlats = [
    'C',
    'Db',
    'D',
    'Eb',
    'E',
    'F',
    'Gb',
    'G',
    'Ab',
    'A',
    'Bb',
    'B',
  ];

  static String normalize(String note) {
    String n = note.trim().toUpperCase();
    if (n == 'C#') return 'DB';
    if (n == 'D#') return 'EB';
    if (n == 'F#') return 'GB';
    if (n == 'G#') return 'AB';
    if (n == 'A#') return 'BB';
    if (n == 'DB') return 'DB';
    if (n == 'EB') return 'EB';
    if (n == 'GB') return 'GB';
    if (n == 'AB') return 'AB';
    if (n == 'BB') return 'BB';
    return n;
  }

  static bool areNotesEquivalent(String note1, String note2) {
    return normalize(note1) == normalize(note2);
  }

  static String getNoteAt(String openNote, int fret) {
    int openIdx = _chromaticSharps.indexWhere(
      (n) => areNotesEquivalent(n, openNote),
    );
    if (openIdx == -1) {
      openIdx = _chromaticFlats.indexWhere(
        (n) => areNotesEquivalent(n, openNote),
      );
    }
    if (openIdx == -1) return openNote;

    int targetIdx = (openIdx + fret) % 12;
    return _chromaticSharps[targetIdx];
  }

  @override
  State<CustomFretboard> createState() => _CustomFretboardState();
}

class _CustomFretboardState extends State<CustomFretboard>
    with SingleTickerProviderStateMixin {
  int? _tappedString;
  int? _tappedFret;

  late final AnimationController _flashController;
  FretboardFlashNote? _lastFlash;

  @override
  void initState() {
    super.initState();
    _flashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    if (widget.flashNote != null) {
      _lastFlash = widget.flashNote;
      _flashController.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(covariant CustomFretboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reinicia a animação sempre que chega um novo flashNote (com id distinto).
    if (widget.flashNote != _lastFlash) {
      _lastFlash = widget.flashNote;
      if (widget.flashNote != null) {
        _flashController.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _flashController.dispose();
    super.dispose();
  }

  bool get _showOpenStringsOnCanvas =>
      widget.showOpenStrings && widget.startFret == 0;

  int get _firstDisplayedFret => widget.startFret == 0 ? 1 : widget.startFret;

  void _handleTap(TapUpDetails details) {
    final double localX = details.localPosition.dx;
    final double localY = details.localPosition.dy;

    final double fretWidth = 80.0;
    final double openStringAreaWidth = _showOpenStringsOnCanvas ? 60.0 : 0.0;
    final double leftEdge = openStringAreaWidth + 20.0;
    final double topMargin = 20.0;
    final double bottomMargin = 20.0;
    const double height = 240.0;
    final double fretboardHeight = height - topMargin - bottomMargin;

    final List<String> visualStrings = List.from(widget.tuning.reversed);
    final int stringCount = visualStrings.length;
    final double stringSpacing = fretboardHeight / (stringCount - 1);

    // Resolve visual string index to canonical numbering (1 = high E, 6 = low E).
    final double relativeY = localY - topMargin;
    final double stringIdxDouble = relativeY / stringSpacing;
    final int stringIdx = stringIdxDouble.round().clamp(0, stringCount - 1);
    final int stringNum = stringIdx + 1; // 1-indexed (1 = High E, 6 = Low E)

    // 2. Resolve Fret
    int tappedFret = -1;
    if (_showOpenStringsOnCanvas && localX >= 20.0 && localX < leftEdge) {
      tappedFret = 0; // Open string
    } else if (localX >= leftEdge) {
      final double relativeX = localX - leftEdge;
      tappedFret = _firstDisplayedFret + (relativeX / fretWidth).floor();
    }

    if (tappedFret >= widget.startFret && tappedFret <= widget.endFret) {
      final String openNote = visualStrings[stringIdx];
      final String noteName = CustomFretboard.getNoteAt(openNote, tappedFret);

      setState(() {
        _tappedString = stringNum;
        _tappedFret = tappedFret;
      });

      if (widget.onNoteTapped != null) {
        widget.onNoteTapped!(noteName, stringNum, tappedFret);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final double fretWidth = 80.0;
    final int fretCount = widget.endFret - widget.startFret;
    final double openStringAreaWidth = _showOpenStringsOnCanvas ? 60.0 : 0.0;
    final double totalWidth =
        openStringAreaWidth + (fretCount * fretWidth) + 40.0;
    const double height = 240.0;

    final List<String> visualStrings = List.from(widget.tuning.reversed);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: GestureDetector(
        onTapUp: _handleTap,
        child: Container(
          width: totalWidth,
          height: height,
          margin: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: AnimatedBuilder(
            animation: _flashController,
            builder: (context, _) {
              return CustomPaint(
                size: Size(totalWidth, height),
                painter: FretboardPainter(
                  strings: visualStrings,
                  startFret: widget.startFret,
                  endFret: widget.endFret,
                  highlightedNotes: widget.highlightedNotes,
                  rootNote: widget.rootNote,
                  noteDegrees: widget.noteDegrees,
                  showDegrees: widget.showDegrees,
                  showOpenStrings: _showOpenStringsOnCanvas,
                  fretWidth: fretWidth,
                  openStringAreaWidth: openStringAreaWidth,
                  tappedString: _tappedString,
                  tappedFret: _tappedFret,
                  flashNote: _lastFlash,
                  activePositions: widget.activePositions,
                  flashProgress: _flashController.value,
                  style: widget.style,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
