import 'package:flutter/widgets.dart';

/// Minimal widget host for tests (no Material dependency): gives the widget
/// under test a text direction and loose constraints anchored at the top-left.
class TestHost extends StatelessWidget {
  const TestHost({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Align(alignment: Alignment.topLeft, child: child),
  );
}
