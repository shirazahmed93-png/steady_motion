import 'package:flutter/widgets.dart';

import 'number_format.dart';
import 'theme.dart';

/// A number whose digits roll to a new value.
///
/// Only digits that change move, and they move in the direction of the change,
/// so people can see that a total went up or down. A screen reader always gets
/// the final value.
class RollingNumber extends StatefulWidget {
  /// Creates a rolling number.
  const RollingNumber(
    this.value, {
    super.key,
    this.format = groupThousands,
    this.style,
    this.semanticLabel,
  });

  /// The number.
  final num value;

  /// Turns the number into text, for example
  /// `(v) => '₹${groupLakhs(v)}'`.
  final String Function(num value) format;

  /// Merged over the ambient text style. Digits always have equal width.
  final TextStyle? style;

  /// Read aloud instead of the text.
  final String? semanticLabel;

  @override
  State<RollingNumber> createState() => _RollingNumberState();
}

class _Column {
  _Column(this.from, this.to);

  /// Continuous digit positions. 9 to 10 rolls from 9 to 0.
  final double from;
  final double to;

  double at(double t) => from + (to - from) * t;
}

class _RollingNumberState extends State<RollingNumber>
    with SingleTickerProviderStateMixin {
  late final _roll = AnimationController(vsync: this, value: 1);
  late String _text = widget.format(widget.value);

  /// Columns by place, counted from the end so that units stay units.
  var _columns = <int, _Column>{};

  static int? _digit(String text, int fromEnd) {
    final i = text.length - 1 - fromEnd;
    if (i < 0) return null;
    final d = text.codeUnitAt(i) - 0x30;
    return d >= 0 && d <= 9 ? d : null;
  }

  @override
  void didUpdateWidget(RollingNumber old) {
    super.didUpdateWidget(old);
    final next = widget.format(widget.value);
    if (next == _text) return;
    if (SteadyTheme.reduce(context)) {
      _text = next;
      _columns = {};
      _roll.value = 1;
      return;
    }
    final up = widget.value >= old.value;
    final t = _roll.value;
    final columns = <int, _Column>{};
    for (var place = 0; place < next.length; place++) {
      final digit = _digit(next, place);
      if (digit == null) continue;
      // Continue from where the digit is now, even halfway through a roll.
      final from =
          _columns[place]?.at(t) ?? (_digit(_text, place) ?? 0).toDouble();
      final base = up ? from.floorToDouble() : from.ceilToDouble();
      final step = up ? (digit - base) % 10 : (base - digit) % 10;
      columns[place] = _Column(from, up ? base + step : base - step);
    }
    _text = next;
    _columns = columns;
    _roll
      ..value = 0
      ..animateTo(
        1,
        duration: SteadyTheme.of(context).settle,
        curve: SteadyTheme.of(context).curve,
      );
  }

  @override
  void dispose() {
    _roll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style
        .merge(widget.style)
        .merge(const TextStyle(fontFeatures: [FontFeature.tabularFigures()]));
    final scaler = MediaQuery.textScalerOf(context);
    return AnimatedBuilder(
      animation: _roll,
      builder: (context, _) {
        final rolling = _roll.isAnimating;
        // Real text gives the size, the baseline and the semantics. While
        // digits roll it is transparent and the painter draws over it.
        return Directionality(
          textDirection: TextDirection.ltr,
          child: CustomPaint(
            foregroundPainter: rolling
                ? _RollPainter(_text, _columns, _roll.value, style, scaler)
                : null,
            child: Text(
              _text,
              maxLines: 1,
              softWrap: false,
              semanticsLabel: widget.semanticLabel,
              style: rolling
                  ? style.copyWith(color: const Color(0x00000000))
                  : style,
            ),
          ),
        );
      },
    );
  }
}

class _RollPainter extends CustomPainter {
  _RollPainter(this.text, this.columns, this.t, this.style, this.scaler);

  final String text;
  final Map<int, _Column> columns;
  final double t;
  final TextStyle style;
  final TextScaler scaler;

  TextPainter _paint(String s) => TextPainter(
    text: TextSpan(text: s, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final whole = _paint(text);
    final digits = <int, TextPainter>{};
    final area = Offset.zero & size;
    canvas
      ..clipRect(area)
      ..saveLayer(area, Paint());
    for (var i = 0; i < text.length; i++) {
      final x = whole.getOffsetForCaret(TextPosition(offset: i), Rect.zero).dx;
      final column = columns[text.length - 1 - i];
      if (column == null) {
        final p = _paint(text[i]);
        p.paint(canvas, Offset(x, 0));
        p.dispose();
        continue;
      }
      final position = column.at(t);
      final lower = position.floor();
      final shift = position - lower;
      for (final (n, y) in [
        (lower, -shift * size.height),
        (lower + 1, (1 - shift) * size.height),
      ]) {
        if (shift == 0 && n != lower) continue;
        digits
            .putIfAbsent(n % 10, () => _paint('${n % 10}'))
            .paint(canvas, Offset(x, y));
      }
    }
    // Digits fade out at the edges instead of being cut.
    canvas
      ..drawRect(
        area,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0x00000000),
              Color(0xFF000000),
              Color(0xFF000000),
              Color(0x00000000),
            ],
            stops: [0, .14, .88, 1],
          ).createShader(area),
      )
      ..restore();
    whole.dispose();
    for (final p in digits.values) {
      p.dispose();
    }
  }

  @override
  bool shouldRepaint(_RollPainter old) =>
      old.t != t || old.text != text || old.style != style;
}
