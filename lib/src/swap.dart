import 'package:flutter/widgets.dart';

import 'theme.dart';

/// Replaces one child with another. The old one leaves faster than the new one
/// arrives, so the two never compete.
///
/// Give each child a different [Key], as with [AnimatedSwitcher].
class Swap extends StatelessWidget {
  /// Creates a swap.
  const Swap({
    super.key,
    required this.child,
    this.alignment = Alignment.center,
  });

  /// The current child.
  final Widget child;

  /// How children of different sizes line up.
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final motion = SteadyTheme.of(context);
    final reduce = SteadyTheme.reduce(context);
    return AnimatedSwitcher(
      duration: motion.enter,
      reverseDuration: motion.exit,
      switchInCurve: motion.curve,
      switchOutCurve: Curves.easeOut,
      layoutBuilder: (current, previous) => Stack(
        alignment: alignment,
        children: [
          // What is leaving must not take taps or be read aloud.
          for (final p in previous)
            ExcludeSemantics(child: IgnorePointer(child: p)),
          ?current,
        ],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: reduce
            ? child
            : ScaleTransition(
                scale: Tween(begin: .96, end: 1.0).animate(animation),
                child: child,
              ),
      ),
      child: child,
    );
  }
}
