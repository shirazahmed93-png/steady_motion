import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:steady_motion/steady_motion.dart';

/// No Material on purpose: the package must work in any app.
Widget app(
  Widget child, {
  bool reduce = false,
  TextDirection direction = TextDirection.ltr,
  SteadyMotion motion = const SteadyMotion(),
  bool center = true,
}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduce),
  child: Directionality(
    textDirection: direction,
    child: SteadyTheme(
      motion: motion,
      child: DefaultTextStyle(
        style: const TextStyle(color: Color(0xFF101828), fontSize: 16),
        child: center ? Center(child: child) : child,
      ),
    ),
  ),
);

double scaleOf(WidgetTester tester, Finder within) => tester
    .widget<Transform>(
      find.descendant(of: within, matching: find.byType(Transform)).first,
    )
    .transform
    .getMaxScaleOnAxis();

void main() {
  group('Pressable', () {
    testWidgets('goes down, comes back and calls once', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        app(
          Pressable(
            onPressed: () => taps++,
            child: const SizedBox(width: 100, height: 50),
          ),
        ),
      );
      final target = find.byType(Pressable);
      final gesture = await tester.startGesture(tester.getCenter(target));
      await tester.pump(kPressTimeout);
      await tester.pump(const Duration(milliseconds: 200));
      expect(scaleOf(tester, target), closeTo(1, .031));
      expect(
        tester
            .widget<Transform>(
              find.descendant(of: target, matching: find.byType(Transform)),
            )
            .transform
            .entry(0, 0),
        closeTo(.97, .001),
      );
      await gesture.up();
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('does not move with reduced motion, but still works', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        app(
          reduce: true,
          Pressable(
            onPressed: () => taps++,
            child: const SizedBox(width: 100, height: 50),
          ),
        ),
      );
      final g = await tester.press(find.byType(Pressable));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.hasRunningAnimations, isFalse);
      await g.up();
      expect(taps, 1);
    });

    testWidgets('works with the keyboard and a screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(
        app(
          Pressable(
            autofocus: true,
            onPressed: () => taps++,
            child: const Text('Book'),
          ),
        ),
      );
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(taps, 2);
      final node = tester.getSemantics(find.byType(Pressable));
      expect(node.label, 'Book');
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(
        find.descendant(
          of: find.byType(Pressable),
          matching: find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.button == true,
          ),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('removal in the middle of a press is safe', (tester) async {
      await tester.pumpWidget(
        app(
          Pressable(
            onPressed: () {},
            child: const SizedBox(width: 100, height: 50),
          ),
        ),
      );
      final g = await tester.startGesture(
        tester.getCenter(find.byType(Pressable)),
      );
      await tester.pump(const Duration(milliseconds: 120));
      await g.up();
      await tester.pumpWidget(app(const SizedBox()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('ActionButton', () {
    testWidgets('an impatient user cannot start the work twice', (
      tester,
    ) async {
      var calls = 0;
      final work = Completer<void>();
      await tester.pumpWidget(
        app(
          ActionButton(
            label: 'Pay',
            busyLabel: 'Paying',
            doneLabel: 'Paid',
            onPressed: () {
              calls++;
              return work.future;
            },
          ),
        ),
      );
      final button = find.byType(ActionButton);
      // Two taps before a single frame is drawn.
      await tester.tap(button);
      await tester.tap(button);
      await tester.pump();
      await tester.tap(button);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(button);
      expect(calls, 1);
      expect(find.text('Paying').hitTestable(), findsOneWidget);
      work.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SuccessCheck), findsOneWidget);
      await tester.tap(button);
      expect(calls, 1);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.byType(SuccessCheck), findsNothing);
      await tester.tap(button);
      expect(calls, 2);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
    });

    testWidgets('keeps its size in every state', (tester) async {
      final work = Completer<void>();
      await tester.pumpWidget(
        app(
          ActionButton(
            label: 'Go',
            busyLabel: 'Sending your request',
            doneLabel: 'OK',
            doneFor: null,
            onPressed: () => work.future,
          ),
        ),
      );
      final size = tester.getSize(find.byType(ActionButton));
      await tester.tap(find.byType(ActionButton));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 60));
        expect(tester.getSize(find.byType(ActionButton)), size);
      }
      work.complete();
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(ActionButton)), size);
    });

    testWidgets('does not fade when the work itself disables it', (
      tester,
    ) async {
      Future<void> Function()? pay;
      late StateSetter rebuild;
      pay = () async => rebuild(() => pay = null);
      await tester.pumpWidget(
        app(
          StatefulBuilder(
            builder: (_, set) {
              rebuild = set;
              return ActionButton(label: 'Pay', onPressed: pay);
            },
          ),
        ),
      );
      double opacity() =>
          tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;
      await tester.tap(find.byType(ActionButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SuccessCheck), findsOneWidget);
      expect(opacity(), 1);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(opacity(), lessThan(.5));
    });

    testWidgets('failure is reported and can be tried again', (tester) async {
      var calls = 0;
      Object? seen;
      await tester.pumpWidget(
        app(
          ActionButton(
            label: 'Save',
            onError: (e, _) => seen = e,
            onPressed: () async {
              if (calls++ == 0) throw StateError('offline');
            },
          ),
        ),
      );
      await tester.tap(find.byType(ActionButton));
      await tester.pumpAndSettle();
      expect(seen, isStateError);
      expect(find.text('Try again').hitTestable(), findsOneWidget);
      await tester.tap(find.byType(ActionButton));
      await tester.pump(const Duration(milliseconds: 300));
      expect(calls, 2);
      expect(find.byType(SuccessCheck), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
    });

    testWidgets('an unhandled failure is never silent', (tester) async {
      await tester.pumpWidget(
        app(
          ActionButton(
            label: 'Save',
            onPressed: () async => throw StateError('lost'),
          ),
        ),
      );
      await tester.tap(find.byType(ActionButton));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isStateError);
    });

    testWidgets('leaving the screen while busy is safe', (tester) async {
      final work = Completer<void>();
      await tester.pumpWidget(
        app(ActionButton(label: 'Pay', onPressed: () => work.future)),
      );
      await tester.tap(find.byType(ActionButton));
      await tester.pump();
      await tester.pumpWidget(app(const SizedBox()));
      work.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('tells a screen reader what is happening', (tester) async {
      final semantics = tester.ensureSemantics();
      final work = Completer<void>();
      await tester.pumpWidget(
        app(
          ActionButton(
            label: 'Pay',
            busyLabel: 'Paying',
            onPressed: () => work.future,
          ),
        ),
      );
      expect(find.bySemanticsLabel('Pay'), findsOneWidget);
      await tester.tap(find.byType(ActionButton));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.bySemanticsLabel('Paying'), findsOneWidget);
      expect(find.bySemanticsLabel('Pay'), findsNothing);
      work.complete();
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      semantics.dispose();
    });

    testWidgets('fits a narrow screen with large text', (tester) async {
      await tester.pumpWidget(
        app(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2.5)),
            child: SizedBox(
              width: 200,
              child: ActionButton(
                label: 'Confirm and pay now',
                onPressed: () async {},
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('HoldToConfirm', () {
    Widget hold(VoidCallback f) =>
        app(HoldToConfirm(label: 'Hold to delete', onConfirmed: f));

    testWidgets('confirms once after the full time', (tester) async {
      var confirmed = 0;
      await tester.pumpWidget(hold(() => confirmed++));
      final g = await tester.startGesture(
        tester.getCenter(find.byType(HoldToConfirm)),
      );
      await tester.pump(kPressTimeout);
      await tester.pump(const Duration(milliseconds: 1100));
      expect(confirmed, 0);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(confirmed, 1);
      await tester.pump(const Duration(seconds: 3));
      expect(confirmed, 1);
      await g.up();
      await tester.pumpAndSettle();
      expect(confirmed, 1);
    });

    testWidgets('letting go early or sliding away does nothing', (
      tester,
    ) async {
      var confirmed = 0;
      await tester.pumpWidget(hold(() => confirmed++));
      final at = tester.getCenter(find.byType(HoldToConfirm));
      final early = await tester.startGesture(at);
      await tester.pump(kPressTimeout);
      await tester.pump(const Duration(milliseconds: 900));
      await early.up();
      await tester.pumpAndSettle();
      final slide = await tester.startGesture(at);
      await tester.pump(kPressTimeout);
      await tester.pump(const Duration(milliseconds: 500));
      await slide.moveBy(const Offset(0, 80));
      await tester.pump(const Duration(seconds: 2));
      await slide.up();
      await tester.pumpAndSettle();
      expect(confirmed, 0);
    });

    testWidgets('a keyboard uses two presses, and one expires', (tester) async {
      var confirmed = 0;
      await tester.pumpWidget(hold(() => confirmed++));
      Focus.of(
        tester.element(
          find
              .descendant(
                of: find.byType(HoldToConfirm),
                matching: find.byType(GestureDetector),
              )
              .first,
        ),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(confirmed, 0);
      expect(find.text('Press again to confirm'), findsWidgets);
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('Press again to confirm'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(confirmed, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(confirmed, 1);
    });

    testWidgets('a screen reader uses two presses', (tester) async {
      final semantics = tester.ensureSemantics();
      var confirmed = 0;
      await tester.pumpWidget(hold(() => confirmed++));
      void activate(String label) =>
          tester.semantics.tap(find.semantics.byLabel(label));
      activate('Hold to delete');
      await tester.pump();
      expect(confirmed, 0);
      activate('Press again to confirm');
      await tester.pump();
      expect(confirmed, 1);
      semantics.dispose();
    });

    testWidgets('a mouse click alone never confirms', (tester) async {
      var confirmed = 0;
      await tester.pumpWidget(hold(() => confirmed++));
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.byType(HoldToConfirm));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
      expect(confirmed, 0);
    });
  });

  group('RollingNumber', () {
    testWidgets('ends on the exact value, also when interrupted', (
      tester,
    ) async {
      for (final v in [999, 1000, 87, 120500, 0, -5]) {
        await tester.pumpWidget(app(RollingNumber(v)));
        await tester.pump(const Duration(milliseconds: 90));
      }
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
      expect(find.text('-5'), findsOneWidget);
      final text = tester.widget<Text>(find.text('-5'));
      expect(text.style!.color, const Color(0xFF101828));
    });

    testWidgets('a screen reader gets the new value at once', (tester) async {
      final semantics = tester.ensureSemantics();
      String rupees(num v) => '₹${groupLakhs(v)}';
      await tester.pumpWidget(app(RollingNumber(1200, format: rupees)));
      await tester.pumpWidget(app(RollingNumber(125000, format: rupees)));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.bySemanticsLabel('₹1,25,000'), findsOneWidget);
      await tester.pumpAndSettle();
      semantics.dispose();
    });

    testWidgets('does not roll with reduced motion', (tester) async {
      await tester.pumpWidget(app(reduce: true, const RollingNumber(1)));
      await tester.pumpWidget(app(reduce: true, const RollingNumber(2)));
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('aligns with text next to it', (tester) async {
      await tester.pumpWidget(
        app(
          const Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              RollingNumber(12, style: TextStyle(fontSize: 40)),
              Text('/hour'),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  test('number grouping', () {
    expect(groupThousands(1234567), '1,234,567');
    expect(groupLakhs(1234567), '12,34,567');
    expect(groupLakhs(100000), '1,00,000');
    expect(groupLakhs(999), '999');
    expect(groupLakhs(-1234.5, decimals: 2), '-1,234.50');
    expect(groupThousands(0), '0');
    expect(groupThousands(-.4), '0');
  });

  group('TiltCard', () {
    testWidgets('leans, comes to rest and lets taps through', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        app(
          TiltCard(
            child: GestureDetector(
              onTap: () => taps++,
              child: Container(
                width: 200,
                height: 120,
                color: const Color(0xFF224488),
              ),
            ),
          ),
        ),
      );
      final card = find.byType(TiltCard);
      Matrix4 matrix() => tester
          .widget<Transform>(
            find.descendant(of: card, matching: find.byType(Transform)).first,
          )
          .transform;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getTopRight(card) + const Offset(-8, 8));
      await tester.pump();
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(matrix().entry(0, 2), isNot(closeTo(0, .01)));
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      expect(matrix().entry(0, 2), closeTo(0, 1e-9));
      await mouse.removePointer();
      await tester.tap(card);
      expect(taps, 1);
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('rounds its child unless told not to', (tester) async {
      await tester.pumpWidget(
        app(const TiltCard(child: SizedBox.square(dimension: 99))),
      );
      final clip = tester.widget<ClipRRect>(find.byType(ClipRRect));
      expect(clip.clipBehavior, Clip.antiAlias);
      expect(clip.borderRadius, BorderRadius.circular(20));
    });

    testWidgets('does not stop a list from scrolling', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        app(
          center: false,
          ListView(
            controller: controller,
            children: [
              for (var i = 0; i < 9; i++)
                const TiltCard(child: SizedBox(height: 200)),
            ],
          ),
        ),
      );
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(controller.offset, greaterThan(200));
    });

    testWidgets('stays flat with reduced motion', (tester) async {
      await tester.pumpWidget(
        app(
          reduce: true,
          const TiltCard(child: SizedBox.square(dimension: 99)),
        ),
      );
      await tester.press(find.byType(TiltCard), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('Reveal', () {
    testWidgets('is tappable from the first frame and then stops', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        app(
          Reveal(
            index: 7,
            child: GestureDetector(
              onTap: () => taps++,
              child: const SizedBox(width: 90, height: 90, child: Text('x')),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(Reveal));
      expect(taps, 1);
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('long lists do not wait, and scrolling never animates', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          center: false,
          RevealGroup(
            child: ListView.builder(
              itemCount: 200,
              itemBuilder: (_, i) => Reveal(
                index: i,
                child: SizedBox(height: 60, child: Text('row $i')),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
      await tester.drag(find.byType(ListView), const Offset(0, -900));
      await tester.pump();
      final row = find.ancestor(
        of: find.text('row 20'),
        matching: find.byType(FadeTransition),
      );
      expect(tester.widget<FadeTransition>(row.first).opacity.value, 1);
      await tester.pumpAndSettle();
    });
  });

  group('Skeleton', () {
    Widget skeleton(bool loading, {bool reduce = false}) => app(
      reduce: reduce,
      Skeleton(
        loading: loading,
        placeholder: const SizedBox(
          width: 200,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [Bone.circle(size: 40), Bone(), Bone(width: 80)],
          ),
        ),
        child: const Text('Turf A'),
      ),
    );

    testWidgets('announces loading, then shows content and stops', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(skeleton(true));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.bySemanticsLabel('Loading'), findsOneWidget);
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpWidget(skeleton(false));
      await tester.pumpAndSettle();
      expect(find.text('Turf A'), findsOneWidget);
      expect(find.byType(Bone), findsNothing);
      semantics.dispose();
    });

    testWidgets('is really visible, moving or still', (tester) async {
      for (final reduce in [true, false]) {
        await tester.pumpWidget(
          app(
            reduce: reduce,
            const RepaintBoundary(
              child: Skeleton(
                loading: true,
                placeholder: Bone(width: 100, height: 40),
                child: SizedBox(),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        final box = tester.renderObject<RenderRepaintBoundary>(
          find
              .ancestor(
                of: find.byType(Skeleton),
                matching: find.byType(RepaintBoundary),
              )
              .first,
        );
        final alpha = await tester.runAsync(() async {
          final image = await box.toImage();
          final data = (await image.toByteData())!;
          final at = (image.height ~/ 2 * image.width + image.width ~/ 2) * 4;
          image.dispose();
          return data.getUint8(at + 3);
        });
        expect(alpha, inInclusiveRange(24, 55), reason: 'reduce: $reduce');
      }
    });

    testWidgets('is still with reduced motion', (tester) async {
      await tester.pumpWidget(skeleton(true, reduce: true));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('a bone works on its own', (tester) async {
      await tester.pumpWidget(app(const Bone(width: 50)));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('Swap ignores taps on the child that is leaving', (tester) async {
    final log = <String>[];
    Widget side(String name) => GestureDetector(
      key: ValueKey(name),
      behavior: HitTestBehavior.opaque,
      onTap: () => log.add(name),
      child: SizedBox(width: name == 'old' ? 300 : 40, height: 40),
    );
    await tester.pumpWidget(app(Swap(child: side('old'))));
    await tester.pumpWidget(app(Swap(child: side('new'))));
    await tester.pump(const Duration(milliseconds: 40));
    final centre = tester.getCenter(find.byType(Swap));
    await tester.tapAt(centre + const Offset(120, 0));
    await tester.tapAt(centre);
    expect(log, ['new']);
    await tester.pumpAndSettle();
  });

  testWidgets('SuccessCheck draws once; right-to-left layouts work', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        direction: TextDirection.rtl,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SuccessCheck(semanticLabel: 'Done'),
            HoldToConfirm(label: 'x', onConfirmed: () {}),
            ActionButton(label: 'y', onPressed: () async {}),
            const RollingNumber(1234),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('the theme can override the system and switch haptics off', (
    tester,
  ) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call.method);
        return null;
      },
    );
    for (final haptics in [true, false]) {
      calls.clear();
      await tester.pumpWidget(
        app(
          motion: SteadyMotion(reduceMotion: true, haptics: haptics),
          Pressable(
            onPressed: () {},
            child: const SizedBox(width: 90, height: 50),
          ),
        ),
      );
      await tester.tap(find.byType(Pressable));
      await tester.pump();
      expect(calls.contains('HapticFeedback.vibrate'), haptics);
      expect(tester.hasRunningAnimations, isFalse);
    }
    expect(const SteadyMotion(), const SteadyMotion().copyWith());
    expect(const SteadyMotion().hashCode, const SteadyMotion().hashCode);
  });

  for (final reduce in [true, false]) {
    testWidgets('every widget can leave at once (reduce: $reduce)', (
      tester,
    ) async {
      final widgets = <Widget>[
        Pressable(onPressed: () {}, child: const Text('a')),
        const Swap(child: Text('a')),
        const SuccessCheck(),
        ActionButton(label: 'a', onPressed: () async {}),
        HoldToConfirm(label: 'a', onConfirmed: () {}),
        const RollingNumber(1),
        const TiltCard(child: Text('a')),
        const RevealGroup(child: Reveal(child: Text('a'))),
        const Skeleton(loading: true, placeholder: Bone(), child: Text('a')),
        const Skeleton(loading: false, placeholder: Bone(), child: Text('a')),
      ];
      for (final widget in widgets) {
        await tester.pumpWidget(app(reduce: reduce, widget));
        await tester.pumpWidget(const SizedBox());
        expect(tester.takeException(), isNull, reason: '$widget');
      }
    });
  }
}
