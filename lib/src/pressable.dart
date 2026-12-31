import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'theme.dart';

/// Makes any widget feel like it moves under the finger.
///
/// Keyboard activation works with Enter and Space and is instant, because an
/// animation on a key press only adds delay.
class Pressable extends StatefulWidget {
  /// Creates a pressable surface. It is disabled when [onPressed] is null.
  const Pressable({
    super.key,
    required this.onPressed,
    required this.child,
    this.scale = .97,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    this.focusColor,
    this.semanticLabel,
    this.autofocus = false,
  }) : assert(scale > 0 && scale <= 1);

  /// Called on tap, Enter or Space.
  final VoidCallback? onPressed;

  /// The surface.
  final Widget child;

  /// Size while pressed. Values between 0.95 and 0.98 feel natural.
  final double scale;

  /// Shape of the focus ring.
  final BorderRadius borderRadius;

  /// Colour of the focus ring. Defaults to the text colour.
  final Color? focusColor;

  /// Replaces the child's semantics.
  final String? semanticLabel;

  /// Whether to take focus when first shown.
  final bool autofocus;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable>
    with SingleTickerProviderStateMixin {
  late final _press = AnimationController(vsync: this);
  bool _focused = false;

  bool get _enabled => widget.onPressed != null;

  void _down(TapDownDetails _) {
    if (SteadyTheme.reduce(context)) return;
    _press.animateTo(
      1,
      duration: SteadyTheme.of(context).press,
      curve: Curves.easeOut,
    );
  }

  Future<void> _up() async {
    if (_press.value == 0 && !_press.isAnimating) return;
    // A quick tap still deserves visible feedback, so the press finishes
    // before the release starts.
    if (_press.status == AnimationStatus.forward) {
      await _press
          .animateTo(1, duration: SteadyTheme.of(context).press * .6)
          .orCancel
          .catchError((Object _) {});
      if (!mounted) return;
    }
    await _press
        .animateBack(
          0,
          duration: SteadyTheme.of(context).release,
          curve: SteadyTheme.of(context).curve,
        )
        .orCancel
        .catchError((Object _) {});
  }

  void _activate() {
    if (!_enabled) return;
    SteadyTheme.of(context).tick();
    widget.onPressed!();
  }

  @override
  void didUpdateWidget(Pressable old) {
    super.didUpdateWidget(old);
    if (!_enabled) _up();
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ring =
        widget.focusColor ??
        DefaultTextStyle.of(context).style.color ??
        const Color(0xFF1A66FF);
    return Semantics(
      container: true,
      button: true,
      enabled: _enabled,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      onTap: _enabled ? _activate : null,
      child: FocusableActionDetector(
        enabled: _enabled,
        autofocus: widget.autofocus,
        mouseCursor: _enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _activate();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: _enabled ? _down : null,
          onTapUp: _enabled ? (_) => _up() : null,
          onTapCancel: _enabled ? _up : null,
          onTap: _enabled ? _activate : null,
          child: AnimatedBuilder(
            animation: _press,
            builder: (context, child) => Transform.scale(
              scale: 1 - (1 - widget.scale) * _press.value,
              child: child,
            ),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: widget.borderRadius,
                border: _focused
                    ? Border.all(
                        color: ring,
                        width: 2.5,
                        strokeAlign: BorderSide.strokeAlignOutside,
                      )
                    : null,
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
