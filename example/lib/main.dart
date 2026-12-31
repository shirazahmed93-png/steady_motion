import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:steady_motion/steady_motion.dart';

void main() => runApp(const FerryApp());

const _navy = Color(0xFF12294A);
const _muted = Color(0xFF526480);
const _water = Color(0xFFDDE9EC);
const _paper = Color(0xFFFFFFFF);
const _teal = Color(0xFF0B6470);
const _buoy = Color(0xFFF2B632);

/// An invented ferry company, so the widgets are shown doing real work.
class FerryApp extends StatelessWidget {
  const FerryApp({super.key});

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'steady_motion example',
    color: _teal,
    debugShowCheckedModeBanner: false,
    textStyle: const TextStyle(color: _navy, fontSize: 16, height: 1.35),
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, _, _) => builder(context),
    ),
    home: const TicketScreen(),
  );
}

class TicketScreen extends StatefulWidget {
  const TicketScreen({super.key});

  @override
  State<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends State<TicketScreen> {
  static const _sailings = [('07:40', 240), ('09:15', 320), ('18:05', 390)];

  bool _loading = true;
  int _sailing = 1;
  int _people = 2;
  bool _bought = false;
  bool _offline = false;
  Timer? _timer;

  int get _total => _sailings[_sailing].$2 * _people;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _timer?.cancel();
    _loading = true;
    _timer = Timer(const Duration(milliseconds: 1600), () {
      setState(() => _loading = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Stands in for your payment call.
  Future<void> _pay() async {
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;
    if (_offline) {
      setState(() => _offline = false);
      throw StateError('No connection');
    }
    setState(() => _bought = true);
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: ColoredBox(
      color: _water,
      child: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
              children: [
                _ticket(),
                const SizedBox(height: 28),
                const Text(
                  'Choose a sailing',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Skeleton(
                  loading: _loading,
                  semanticLabel: 'Loading sailings',
                  placeholder: Column(
                    children: [
                      for (var i = 0; i < _sailings.length; i++)
                        const _Row(
                          left: Bone(width: 56, height: 18),
                          right: Bone(width: 44, height: 18),
                        ),
                    ],
                  ),
                  child: RevealGroup(
                    child: Column(
                      children: [
                        for (var i = 0; i < _sailings.length; i++)
                          Reveal(index: i, child: _sailingRow(i)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                _peopleRow(),
                const SizedBox(height: 24),
                ActionButton(
                  label: _bought ? 'Paid' : 'Pay for tickets',
                  busyLabel: 'Paying',
                  doneLabel: 'Paid',
                  failedLabel: 'No connection. Try again',
                  color: _teal,
                  expand: true,
                  onPressed: _loading || _bought ? null : _pay,
                  onError: (error, stack) {},
                ),
                const SizedBox(height: 12),
                HoldToConfirm(
                  label: !_bought
                      ? 'No ticket to cancel'
                      : 'Hold to cancel ticket',
                  onConfirmed: _bought
                      ? () => setState(() => _bought = false)
                      : null,
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _link('Load again', () => setState(_load)),
                    _link(
                      _offline ? 'Next payment will fail' : 'Make payment fail',
                      () => setState(() => _offline = !_offline),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _ticket() => TiltCard(
    child: CustomPaint(
      painter: const _Sea(),
      child: Container(
        height: 210,
        padding: const EdgeInsets.all(22),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: _paper),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Lantern Ferries',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Swap(
                    alignment: Alignment.centerRight,
                    child: !_bought
                        ? const Text('Not paid', key: ValueKey(false))
                        : const Row(
                            key: ValueKey(true),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SuccessCheck(size: 20, color: _buoy),
                              SizedBox(width: 6),
                              Text('Ready to board'),
                            ],
                          ),
                  ),
                ],
              ),
              const Spacer(),
              const Text(
                'Old Pier to\nGull Island',
                style: TextStyle(
                  fontSize: 30,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  Swap(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Leaves ${_sailings[_sailing].$1}',
                      key: ValueKey(_sailing),
                    ),
                  ),
                  const Spacer(),
                  RollingNumber(
                    _people,
                    format: (n) => n == 1 ? '1 person' : '$n people',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _sailingRow(int i) {
    final (time, price) = _sailings[i];
    final chosen = i == _sailing;
    return Semantics(
      selected: chosen,
      child: Pressable(
        onPressed: _bought ? null : () => setState(() => _sailing = i),
        child: _Row(
          chosen: chosen,
          left: Text(
            time,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          right: Text('₹$price each'),
        ),
      ),
    );
  }

  Widget _peopleRow() => Row(
    children: [
      _step('Remove one person', '−', !_bought && _people > 1 ? -1 : null),
      SizedBox(
        width: 48,
        child: Center(
          child: RollingNumber(
            _people,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
        ),
      ),
      _step('Add one person', '+', !_bought && _people < 9 ? 1 : null),
      const Spacer(),
      RollingNumber(
        _total,
        format: (n) => '₹${groupLakhs(n)}',
        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
      ),
    ],
  );

  Widget _step(String label, String sign, int? by) => Pressable(
    semanticLabel: label,
    onPressed: by == null ? null : () => setState(() => _people += by),
    child: Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _paper,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        sign,
        style: TextStyle(
          fontSize: 24,
          height: 1,
          color: by == null ? const Color(0xFFA5B1BF) : _navy,
        ),
      ),
    ),
  );

  Widget _link(String label, VoidCallback onPressed) => Pressable(
    onPressed: onPressed,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Text(label, style: const TextStyle(color: _muted, fontSize: 14)),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.left, required this.right, this.chosen = false});

  final Widget left;
  final Widget right;
  final bool chosen;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: _paper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: chosen ? _teal : const Color(0x00000000),
          width: 2,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [left, right],
      ),
    ),
  );
}

/// The bay between the two stops, drawn as rows of small waves.
class _Sea extends CustomPainter {
  const _Sea();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _navy);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF2B4A78);
    for (var row = 0; row < 5; row++) {
      final y = 72.0 + row * 17;
      var x = size.width * .62 + (row.isOdd ? 14 : 0);
      final path = Path()..moveTo(x, y);
      while (x < size.width + 28) {
        path.relativeQuadraticBezierTo(7, -8, 14, 0);
        path.relativeQuadraticBezierTo(7, 8, 14, 0);
        x += 28;
      }
      canvas.drawPath(path, line);
    }
  }

  @override
  bool shouldRepaint(_Sea old) => false;
}
