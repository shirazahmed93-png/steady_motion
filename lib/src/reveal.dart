import 'package:flutter/widgets.dart';

import 'theme.dart';

/// Limits [Reveal] to the first moment a screen is shown.
///
/// Put it around a list. Rows that are visible at the start arrive one after
/// another. Rows built later, while scrolling, are simply there.
class RevealGroup extends StatefulWidget {
  /// Creates a group.
  const RevealGroup({super.key, required this.child});

  /// The screen or list.
  final Widget child;

  @override
  State<RevealGroup> createState() => _RevealGroupState();
}

class _RevealGroupState extends State<RevealGroup> {
  bool _open = true;

  @override
  void initState() {
    super.initState();
    // Everything visible at the start is built in the first two frames.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _open = false);
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  @override
  Widget build(BuildContext context) =>
      _RevealScope(state: this, child: widget.child);
}

class _RevealScope extends InheritedWidget {
  const _RevealScope({required this.state, required super.child});

  final _RevealGroupState state;

  @override
  bool updateShouldNotify(_RevealScope oldWidget) => false;
}

/// Fades a widget in and lifts it a few pixels, once.
///
/// The child can be tapped from the first frame.
class Reveal extends StatefulWidget {
  /// Creates a reveal.
  const Reveal({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 10,
  }) : assert(index >= 0);

  /// What appears.
  final Widget child;

  /// Position in a sequence. Later items start later, up to a limit, so a long
  /// list never makes people wait.
  final int index;

  /// Distance in logical pixels.
  final double offset;

  /// Delay between neighbours.
  static const step = Duration(milliseconds: 40);

  /// Items after this one start together.
  static const maxSteps = 7;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this);
  late Animation<double> _shown = _controller;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final scope = context.getInheritedWidgetOfExactType<_RevealScope>();
    if (scope != null && !scope.state._open) {
      _controller.value = 1;
      return;
    }
    final motion = SteadyTheme.of(context);
    final delay = Reveal.step * widget.index.clamp(0, Reveal.maxSteps);
    final total = delay + motion.enter;
    // The delay is part of the animation. A timer could fire after the widget
    // has gone.
    _controller.duration = total;
    _shown = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        total == Duration.zero
            ? 0
            : delay.inMicroseconds / total.inMicroseconds,
        1,
        curve: motion.curve,
      ),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final offset = SteadyTheme.reduce(context) ? 0.0 : widget.offset;
    return AnimatedBuilder(
      animation: _shown,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, offset * (1 - _shown.value)),
        // Position and hit area differ by a few pixels for a moment only.
        child: child,
      ),
      child: FadeTransition(
        opacity: _shown,
        alwaysIncludeSemantics: true,
        child: widget.child,
      ),
    );
  }
}
