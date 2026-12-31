/// Groups digits as 1,234,567.
String groupThousands(num value, {int decimals = 0}) =>
    _group(value, decimals, 3);

/// Groups digits the Indian way, as 12,34,567.
String groupLakhs(num value, {int decimals = 0}) => _group(value, decimals, 2);

String _group(num value, int decimals, int rest) {
  final fixed = value.abs().toStringAsFixed(decimals);
  final dot = fixed.indexOf('.');
  final whole = dot < 0 ? fixed : fixed.substring(0, dot);
  final fraction = dot < 0 ? '' : fixed.substring(dot);
  final parts = <String>[];
  var end = whole.length;
  var size = 3;
  while (end > 0) {
    final start = end - size < 0 ? 0 : end - size;
    parts.insert(0, whole.substring(start, end));
    end = start;
    size = rest;
  }
  // -0.4 shown without decimals is 0, not -0.
  final negative = value < 0 && RegExp('[1-9]').hasMatch(fixed);
  return '${negative ? '-' : ''}${parts.join(',')}$fraction';
}
