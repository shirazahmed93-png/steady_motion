import 'dart:async';

import 'package:flutter/widgets.dart';

import 'pressable.dart';
import 'success_check.dart';
import 'swap.dart';
import 'theme.dart';

/// What an [ActionButton] is showing.
enum ActionState {
  /// Ready.
  idle,

  /// The action is running. Taps do nothing.
  busy,

  /// The action finished.
  done,

  /// The action failed. The button can be pressed again.
  failed,
}

/// A button for work that takes time, such as a payment or a save.
///
/// While [onPressed] runs, further taps are ignored, so an impatient double
/// tap cannot pay twice. The button keeps its width in every state, so nothing
/// around it jumps.
///
/// This only guards the button. A server still has to reject duplicates, for
/// example with an idempotency key.
class ActionButton extends StatefulWidget {
  /// Creates a button.
  const ActionButton({
    super.key,
    required this.onPressed,
    required this.label,
    this.busyLabel,
    this.doneLabel,
    this.failedLabel = 'Try again',
    this.onError,
    this.color = const Color(0xFF1A4FD6),
    this.failedColor = const Color(0xFFB3261E),
    this.foreground = const Color(0xFFFFFFFF),
    this.doneFor = const Duration(milliseconds: 1600),
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    this.textStyle,
    this.expand = false,
  });

  /// The work. A completed future means success, an exception means failure.
  /// Null disables the button.
  final Future<void> Function()? onPressed;

  /// Text when ready.
  final String label;

  /// Text while busy. Defaults to [label].
  final String? busyLabel;

  /// Text after success. Defaults to [label].
  final String? doneLabel;

  /// Text after a failure.
  final String failedLabel;

  /// Receives the exception. Without it the error is reported to
  /// [FlutterError], so that a failure is never silent.
  final void Function(Object error, StackTrace stack)? onError;

  /// Background colour.
  final Color color;

  /// Background colour after a failure.
  final Color failedColor;

  /// Text and icon colour.
  final Color foreground;

  /// How long success stays visible. Null keeps it, for a screen that is about
  /// to close.
  final Duration? doneFor;

  /// Space around the label.
  final EdgeInsetsGeometry padding;

  /// Corner radius.
  final BorderRadius borderRadius;

  /// Merged over the ambient text style.
  final TextStyle? textStyle;

  /// Whether to fill the available width.
  final bool expand;

  @override
  State<ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<ActionButton> {
  ActionState _state = ActionState.idle;
  Timer? _reset;

  Future<void> _run() async {
    // Checked here and not only through the disabled look, because two taps
    // can arrive before the next frame.
    if (_state == ActionState.busy || _state == ActionState.done) return;
    final work = widget.onPressed;
    if (work == null) return;
    final motion = SteadyTheme.of(context);
    setState(() => _state = ActionState.busy);
    try {
      await work();
      if (!mounted) return;
      motion.confirm();
      setState(() => _state = ActionState.done);
      final wait = widget.doneFor;
      if (wait != null) {
        _reset = Timer(wait, () {
          if (mounted) setState(() => _state = ActionState.idle);
        });
      }
    } catch (error, stack) {
      if (mounted) setState(() => _state = ActionState.failed);
      if (widget.onError case final handler?) {
        handler(error, stack);
      } else {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'steady_motion',
            context: ErrorDescription('while running an ActionButton'),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  String _text(ActionState state) => switch (state) {
    ActionState.idle => widget.label,
    ActionState.busy => widget.busyLabel ?? widget.label,
    ActionState.done => widget.doneLabel ?? widget.label,
    ActionState.failed => widget.failedLabel,
  };

  Widget _face(ActionState state) => Row(
    key: ValueKey(state),
    mainAxisSize: MainAxisSize.min,
    children: [
      if (state == ActionState.busy)
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 10),
          child: _Spinner(color: widget.foreground),
        ),
      if (state == ActionState.done)
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: SuccessCheck(size: 20, color: widget.foreground),
        ),
      Flexible(child: Text(_text(state), textAlign: TextAlign.center)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final ready = _state == ActionState.idle || _state == ActionState.failed;
    return Semantics(
      liveRegion: _state != ActionState.idle,
      child: Pressable(
        onPressed: enabled && ready ? _run : null,
        semanticLabel: _text(_state),
        borderRadius: widget.borderRadius,
        focusColor: widget.color,
        child: AnimatedOpacity(
          // Finishing is not the same as unavailable, so only fade at rest.
          opacity: enabled || !ready ? 1 : .45,
          duration: SteadyTheme.of(context).enter,
          child: AnimatedContainer(
            duration: SteadyTheme.of(context).enter,
            width: widget.expand ? double.infinity : null,
            padding: widget.padding,
            decoration: BoxDecoration(
              color: _state == ActionState.failed
                  ? widget.failedColor
                  : widget.color,
              borderRadius: widget.borderRadius,
            ),
            child: DefaultTextStyle.merge(
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 16,
                height: 1.25,
              ).merge(widget.textStyle).copyWith(color: widget.foreground),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Invisible copies of every state reserve the largest size.
                  for (final s in ActionState.values)
                    ExcludeSemantics(
                      child: Visibility.maintain(
                        visible: false,
                        child: _Reserve(
                          text: _text(s),
                          icon: s == ActionState.busy || s == ActionState.done,
                        ),
                      ),
                    ),
                  Swap(child: _face(_state)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Reserve extends StatelessWidget {
  const _Reserve({required this.text, required this.icon});

  final String text;
  final bool icon;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (icon) const SizedBox(width: 28, height: 20),
      Flexible(child: Text(text, textAlign: TextAlign.center)),
    ],
  );
}

class _Spinner extends StatefulWidget {
  const _Spinner({required this.color});

  final Color color;

  @override
  State<_Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<_Spinner>
    with SingleTickerProviderStateMixin {
  // A quick spinner makes the same wait feel shorter.
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..repeat();

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final arc = CustomPaint(
      size: const Size.square(18),
      painter: _ArcPainter(widget.color),
    );
    // With reduced motion the spinner pulses in place.
    return SteadyTheme.reduce(context)
        ? FadeTransition(
            opacity: Tween(begin: 1.0, end: .4).animate(
              CurvedAnimation(parent: _turn, curve: const _ThereAndBack()),
            ),
            child: arc,
          )
        : RotationTransition(turns: _turn, child: arc);
  }
}

class _ThereAndBack extends Curve {
  const _ThereAndBack();

  @override
  double transformInternal(double t) => t < .5 ? t * 2 : 2 - t * 2;

  @override
  double transform(double t) => transformInternal(t);
}

class _ArcPainter extends CustomPainter {
  const _ArcPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    final rect = (Offset.zero & size).deflate(1.2);
    canvas
      ..drawArc(rect, 0, 6.2832, false, paint..color = color.withAlpha(70))
      ..drawArc(rect, -1.57, 1.7, false, paint..color = color);
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.color != color;
}
