import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

/// Colors used by [SheetMusicView]. Everything defaults to black, like
/// printed music; [highlightColor] marks the notes sounding during playback.
@immutable
class SheetMusicStyle {
  final Color staffLineColor;
  final Color barlineColor;
  final Color clefColor;
  final Color timeSignatureColor;
  final Color noteColor;
  final Color stemColor;
  final Color accidentalColor;
  final Color restColor;
  final Color highlightColor;

  const SheetMusicStyle({
    this.staffLineColor = _black,
    this.barlineColor = _black,
    this.clefColor = _black,
    this.timeSignatureColor = _black,
    this.noteColor = _black,
    this.stemColor = _black,
    this.accidentalColor = _black,
    this.restColor = _black,
    this.highlightColor = _defaultHighlight,
  });

  /// Every element in [color] (useful for dark backgrounds).
  const SheetMusicStyle.monochrome(
    Color color, {
    this.highlightColor = _defaultHighlight,
  }) : staffLineColor = color,
       barlineColor = color,
       clefColor = color,
       timeSignatureColor = color,
       noteColor = color,
       stemColor = color,
       accidentalColor = color,
       restColor = color;

  static const Color _black = Color(0xFF000000);
  static const Color _defaultHighlight = Color(0xFF2563EB);

  SheetMusicStyle copyWith({
    Color? staffLineColor,
    Color? barlineColor,
    Color? clefColor,
    Color? timeSignatureColor,
    Color? noteColor,
    Color? stemColor,
    Color? accidentalColor,
    Color? restColor,
    Color? highlightColor,
  }) => SheetMusicStyle(
    staffLineColor: staffLineColor ?? this.staffLineColor,
    barlineColor: barlineColor ?? this.barlineColor,
    clefColor: clefColor ?? this.clefColor,
    timeSignatureColor: timeSignatureColor ?? this.timeSignatureColor,
    noteColor: noteColor ?? this.noteColor,
    stemColor: stemColor ?? this.stemColor,
    accidentalColor: accidentalColor ?? this.accidentalColor,
    restColor: restColor ?? this.restColor,
    highlightColor: highlightColor ?? this.highlightColor,
  );

  @override
  bool operator ==(Object other) =>
      other is SheetMusicStyle &&
      other.staffLineColor == staffLineColor &&
      other.barlineColor == barlineColor &&
      other.clefColor == clefColor &&
      other.timeSignatureColor == timeSignatureColor &&
      other.noteColor == noteColor &&
      other.stemColor == stemColor &&
      other.accidentalColor == accidentalColor &&
      other.restColor == restColor &&
      other.highlightColor == highlightColor;

  @override
  int get hashCode => Object.hash(
    staffLineColor,
    barlineColor,
    clefColor,
    timeSignatureColor,
    noteColor,
    stemColor,
    accidentalColor,
    restColor,
    highlightColor,
  );
}
