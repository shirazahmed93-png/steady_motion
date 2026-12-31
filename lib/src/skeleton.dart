import 'package:flutter/widgets.dart';

import 'swap.dart';
import 'theme.dart';

/// Shows [placeholder] while [loading], then swaps to [child].
///
/// Build the placeholder from [Bone]s. All bones below share one animation, so
/// the light crosses them as a single surface and a long list costs one ticker.
class Skeleton extends StatefulWidget {
  /// Creates a skeleton.
  const Skeleton({
    super.key,
    required this.loading,
    required this.placeholder,
    required this.child,
    this.semanticLabel = 'Loading',
    this.alignment = Alignment.topCenter,
  });

  /// Whether to show the placeholder.
  final bool loading;

  /// Shape of the content to come.
  final Widget placeholder;

  /// The content.
  final Widget child;

  /// Read aloud while loading. The bones themselves are silent.
  final String semanticLabel;

  /// How placeholder and content line up.
  final AlignmentGeometry alignment;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(Skeleton old) {
    super.didUpdateWidget(old);
    _update();
  }

  void _update() {
    if (widget.loading && !SteadyTheme.reduce(context)) {
      if (!_sweep.isAnimating) _sweep.repeat();
    } else {
      _sweep.stop();
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Swap(
    alignment: widget.alignment,
    child: widget.loading
        ? Semantics(
            key: const ValueKey('steady_motion.placeholder'),
            label: widget.semanticLabel,
            child: ExcludeSemantics(
              child: _SkeletonScope(
                sweep: _sweep,
                area: () => context.findRenderObject() as RenderBox?,
                child: widget.placeholder,
              ),
            ),
          )
        : KeyedSubtree(
            key: const ValueKey('steady_motion.content'),
            child: widget.child,
          ),
  );
}

class _SkeletonScope extends InheritedWidget {
  const _SkeletonScope({
    required this.sweep,
    required this.area,
    required super.child,
  });

  final Animation<double> sweep;
  final RenderBox? Function() area;

  @override
  bool updateShouldNotify(_SkeletonScope old) => sweep != old.sweep;
}

/// One grey shape of a [Skeleton].
class Bone extends StatelessWidget {
  /// Creates a rectangle.
  const Bone({
    super.key,
    this.width,
    this.height = 14,
    this.radius = 6,
    this.color,
  });

  /// Creates a circle, for avatars.
  const Bone.circle({super.key, required double size, this.color})
    : width = size,
      height = size,
      radius = size / 2;

  /// Width. Null fills the available space.
  final double? width;

  /// Height.
  final double height;

  /// Corner radius.
  final double radius;

  /// Base colour. Defaults to a tint of the text colour, which works on light
  /// and dark backgrounds.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_SkeletonScope>();
    final base =
        color ??
        (DefaultTextStyle.of(context).style.color ?? const Color(0xFF000000))
            .withValues(alpha: .1);
    return CustomPaint(
      size: Size(width ?? double.infinity, height),
      painter: _BonePainter(
        base,
        radius,
        SteadyTheme.reduce(context) ? null : scope?.sweep,
        () {
          final area = scope?.area();
          final self = context.findRenderObject();
          if (area == null || self is! RenderBox || !area.hasSize) return null;
          return (self.localToGlobal(Offset.zero, ancestor: area), area.size);
        },
      ),
      child: SizedBox(width: width ?? double.infinity, height: height),
    );
  }
}

class _BonePainter extends CustomPainter {
  _BonePainter(this.color, this.radius, this.sweep, this.place)
    : super(repaint: sweep);

  final Color color;
  final double radius;
  final Animation<double>? sweep;
  final (Offset, Size)? Function() place;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final where = sweep == null ? null : place();
    if (where != null) {
      final (at, area) = where;
      final band = area.width * .5;
      // The gradient is placed in the coordinates of the whole skeleton.
      final x = (area.width + band * 2) * sweep!.value - band - at.dx;
      // A shader is multiplied by the opacity of the paint, so reset it.
      paint.color = const Color(0xFF000000);
      paint.shader = LinearGradient(
        colors: [
          color,
          color.withValues(alpha: (color.a * 2).clamp(0, 1)),
          color,
        ],
      ).createShader(Rect.fromLTWH(x, 0, band, size.height));
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      paint,
    );
  }

  @override
  bool shouldRepaint(_BonePainter old) =>
      old.color != color || old.radius != radius || old.sweep != sweep;
}
