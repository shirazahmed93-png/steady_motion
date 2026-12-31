import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'theme.dart';

/// A button that has to be held, for actions that cannot be undone.
///
/// Holding is impossible or tiring for some people, so a keyboard or a screen
/// reader uses two presses instead: the first one asks, the second confirms.
class HoldToConfirm extends StatefulWidget {
  /// Creates a button. It is disabled when [onConfirmed] is null.
  const HoldToConfirm({
    super.key,
    required this.onConfirmed,
    required this.label,
    this.armedLabel = 'Press again to confirm',
    this.duration = const Duration(milliseconds: 1200),
    this.color = const Color(0xFFB3261E),
    this.background = const Color(0xFFFBE9E7),
    this.foreground = const Color(0xFFFFFFFF),
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    this.textStyle,
  });

  /// Called once when the hold completes.
  final VoidCallback? onConfirmed;

  /// Button text, for example "Hold to cancel booking".
  final String label;

  /// Shown and read aloud between the two presses.
  final String armedLabel;

  /// How long to hold.
  final Duration duration;

  /// Fill and text colour.
  final Color color;

  /// Colour before holding.
  final Color background;

  /// Text colour on top of the fill.
  final Color foreground;

  /// Space around the label.
  final EdgeInsetsGeometry padding;

  /// Corner radius.
  final BorderRadius borderRadius;

  /// Merged over the ambient text style.
  final TextStyle? textStyle;

  @override
  State<HoldToConfirm> createState() => _HoldToConfirmState();
}

class _HoldToConfirmState extends State<HoldToConfirm>
    with SingleTickerProviderStateMixin {
  late final _fill = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed && _holding) _complete();
    });
  bool _holding = false;
  bool _focused = false;
  bool _armed = false;
  Timer? _disarm;

  bool get _enabled => widget.onConfirmed != null;

  void _start() {
    _holding = true;
    // The fill also runs with reduced motion. It is progress, not decoration.
    _fill.animateTo(
      1,
      duration: widget.duration * (1 - _fill.value),
      curve: Curves.linear,
    );
  }

  void _stop() {
    _holding = false;
    // Deliberate on the way in, quick on the way out.
    _fill.animateBack(
      0,
      duration: SteadyTheme.of(context).release,
      curve: SteadyTheme.of(context).curve,
    );
  }

  void _complete() {
    _holding = false;
    SteadyTheme.of(context).confirm();
    widget.onConfirmed?.call();
    if (mounted) _stop();
  }

  void _twoStep() {
    if (!_enabled) return;
    if (_armed) {
      _disarm?.cancel();
      setState(() => _armed = false);
      SteadyTheme.of(context).confirm();
      widget.onConfirmed!();
      return;
    }
    setState(() => _armed = true);
    _disarm?.cancel();
    _disarm = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _armed = false);
    });
  }

  @override
  void dispose() {
    _disarm?.cancel();
    _fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _armed ? widget.armedLabel : widget.label;
    final style = const TextStyle(
      fontWeight: FontWeight.w600,
      fontSize: 16,
      height: 1.25,
    ).merge(widget.textStyle);
    Widget face(Color color, Color background) => Container(
      padding: widget.padding,
      alignment: Alignment.center,
      color: background,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: style.copyWith(color: color),
      ),
    );

    return Semantics(
      container: true,
      button: true,
      enabled: _enabled,
      liveRegion: _armed,
      label: text,
      excludeSemantics: true,
      onTap: _enabled ? _twoStep : null,
      child: FocusableActionDetector(
        enabled: _enabled,
        mouseCursor: _enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter, includeRepeats: false):
              ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space, includeRepeats: false):
              ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _twoStep();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: _enabled ? (_) => _start() : null,
          onTapUp: _enabled ? (_) => _stop() : null,
          onTapCancel: _enabled ? _stop : null,
          child: Opacity(
            opacity: _enabled ? 1 : .45,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: widget.borderRadius,
                border: _focused
                    ? Border.all(
                        color: widget.color,
                        width: 2.5,
                        strokeAlign: BorderSide.strokeAlignOutside,
                      )
                    : null,
              ),
              child: ClipRRect(
                borderRadius: widget.borderRadius,
                child: IntrinsicWidth(
                  child: Stack(
                    children: [
                      face(widget.color, widget.background),
                      // The same label in the other colours, uncovered by the
                      // fill. Text stays readable at every point.
                      Positioned.fill(
                        child: ClipRect(
                          clipper: _FillClipper(
                            _fill,
                            Directionality.of(context),
                          ),
                          child: face(widget.foreground, widget.color),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FillClipper extends CustomClipper<Rect> {
  _FillClipper(this.progress, this.direction) : super(reclip: progress);

  final Animation<double> progress;
  final TextDirection direction;

  @override
  Rect getClip(Size size) {
    final width = size.width * progress.value;
    return Rect.fromLTWH(
      direction == TextDirection.ltr ? 0 : size.width - width,
      0,
      width,
      size.height,
    );
  }

  @override
  bool shouldReclip(_FillClipper old) => old.direction != direction;
}
