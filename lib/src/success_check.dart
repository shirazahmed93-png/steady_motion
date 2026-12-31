import 'dart:ui' show PathMetric;

import 'package:flutter/widgets.dart';

import 'theme.dart';

/// A tick that draws itself once.
class SuccessCheck extends StatefulWidget {
  /// Creates a tick.
  const SuccessCheck({
    super.key,
    this.size = 24,
    this.color,
    this.strokeWidth,
    this.semanticLabel,
  });

  /// Width and height.
  final double size;

  /// Line colour. Defaults to the text colour.
  final Color? color;

  /// Line width. Defaults to a tenth of [size].
  final double? strokeWidth;

  /// Read aloud when set. Leave it out when text next to it says the same.
  final String? semanticLabel;

  @override
  State<SuccessCheck> createState() => _SuccessCheckState();
}

class _SuccessCheckState extends State<SuccessCheck>
    with SingleTickerProviderStateMixin {
  late final _draw = AnimationController(vsync: this);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (SteadyTheme.reduce(context)) {
      _draw.value = 1;
    } else {
      _draw.animateTo(
        1,
        duration: SteadyTheme.of(context).settle,
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.semanticLabel,
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: _CheckPainter(
        _draw,
        widget.color ??
            DefaultTextStyle.of(context).style.color ??
            const Color(0xFF000000),
        widget.strokeWidth ?? widget.size / 10,
      ),
    ),
  );
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.progress, this.color, this.width)
    : super(repaint: progress);

  final Animation<double> progress;
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress.value == 0) return;
    final path = Path()
      ..moveTo(size.width * .2, size.height * .53)
      ..lineTo(size.width * .42, size.height * .74)
      ..lineTo(size.width * .81, size.height * .29);
    final PathMetric metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * progress.value),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) =>
      old.color != color || old.width != width;
}
