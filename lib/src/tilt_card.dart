import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'theme.dart';

/// A card that leans towards the pointer, with light that follows.
///
/// It never takes part in gestures, so buttons inside it and scrolling around
/// it keep working. Use it for one hero element, not for every card in a list.
class TiltCard extends StatefulWidget {
  /// Creates a card.
  const TiltCard({
    super.key,
    required this.child,
    this.maxTilt = 8,
    this.glare = .16,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.clipBehavior = Clip.antiAlias,
  }) : assert(maxTilt >= 0 && maxTilt <= 30),
       assert(glare >= 0 && glare <= 1);

  /// The card.
  final Widget child;

  /// Largest lean in degrees.
  final double maxTilt;

  /// Strength of the light from 0 to 1.
  final double glare;

  /// Shape of the card and of the light on it.
  final BorderRadius borderRadius;

  /// How [child] is clipped to [borderRadius].
  ///
  /// Use [Clip.none] for a child that is already rounded and has a shadow,
  /// because a clip would cut the shadow off.
  final Clip clipBehavior;

  @override
  State<TiltCard> createState() => _TiltCardState();
}

class _TiltCardState extends State<TiltCard>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _now = ValueNotifier<(Offset, double)>((Offset.zero, 0));
  Offset _target = Offset.zero;
  double _light = 0;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    // Not lazily: the first use could be in dispose, which is too late.
    _ticker = createTicker(_advance);
  }

  // Follows the pointer with a little weight instead of sticking to it.
  void _advance(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = elapsed;
    final k = 1 - math.exp(-dt * 11);
    final (lean, light) = _now.value;
    final next = lean + (_target - lean) * k;
    final nextLight = light + (_light - light) * k;
    if ((next - _target).distance < .002 && (nextLight - _light).abs() < .002) {
      _now.value = (_target, _light);
      _ticker.stop();
      return;
    }
    _now.value = (next, nextLight);
  }

  void _aim(Offset local) {
    if (SteadyTheme.reduce(context)) return _rest();
    final size = context.size;
    if (size == null || size.isEmpty) return;
    _target = Offset(
      (local.dx / size.width * 2 - 1).clamp(-1.0, 1.0),
      (local.dy / size.height * 2 - 1).clamp(-1.0, 1.0),
    );
    _light = 1;
    _wake();
  }

  void _rest() {
    _target = Offset.zero;
    _light = 0;
    _wake();
  }

  void _wake() {
    if (_ticker.isActive || _now.value == (_target, _light)) return;
    _last = Duration.zero;
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _now.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    opaque: false,
    onHover: (e) => _aim(e.localPosition),
    onExit: (_) => _rest(),
    child: Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) => _aim(e.localPosition),
      onPointerMove: (e) => _aim(e.localPosition),
      onPointerUp: (_) => _rest(),
      onPointerCancel: (_) => _rest(),
      child: ValueListenableBuilder(
        valueListenable: _now,
        builder: (context, value, child) {
          final (lean, light) = value;
          final angle = widget.maxTilt * math.pi / 180;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, .0012)
              ..rotateX(-lean.dy * angle)
              ..rotateY(lean.dx * angle),
            child: CustomPaint(
              foregroundPainter: light == 0 || widget.glare == 0
                  ? null
                  : _GlarePainter(
                      lean,
                      light * widget.glare,
                      widget.borderRadius,
                    ),
              child: child,
            ),
          );
        },
        child: RepaintBoundary(
          child: ClipRRect(
            borderRadius: widget.borderRadius,
            clipBehavior: widget.clipBehavior,
            child: widget.child,
          ),
        ),
      ),
    ),
  );
}

class _GlarePainter extends CustomPainter {
  _GlarePainter(this.at, this.strength, this.radius);

  final Offset at;
  final double strength;
  final BorderRadius radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRRect(
      radius.toRRect(rect),
      Paint()
        ..shader = RadialGradient(
          center: Alignment(at.dx, at.dy),
          radius: .9,
          colors: [
            const Color(0xFFFFFFFF).withValues(alpha: strength),
            const Color(0x00FFFFFF),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_GlarePainter old) =>
      old.at != at || old.strength != strength || old.radius != radius;
}
