import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Durations, curves and switches shared by every widget in the package.
@immutable
class SteadyMotion {
  /// Creates motion settings. The defaults are short on purpose: feedback
  /// that people see many times a day has to stay out of the way.
  const SteadyMotion({
    this.press = const Duration(milliseconds: 110),
    this.release = const Duration(milliseconds: 180),
    this.enter = const Duration(milliseconds: 240),
    this.exit = const Duration(milliseconds: 140),
    this.settle = const Duration(milliseconds: 420),
    this.curve = const Cubic(.23, 1, .32, 1),
    this.haptics = true,
    this.reduceMotion,
  });

  /// Time a surface takes to go down under a finger.
  final Duration press;

  /// Time it takes to come back up.
  final Duration release;

  /// Time for something to appear.
  final Duration enter;

  /// Time for something to leave. Shorter than [enter], because nobody waits
  /// for things that are going away.
  final Duration exit;

  /// Time for a value, such as an amount, to reach its new state.
  final Duration settle;

  /// Curve for entrances and settling: fast at first, then gentle.
  final Curve curve;

  /// Whether widgets give haptic feedback.
  final bool haptics;

  /// Forces reduced motion on or off. Null follows the system setting.
  final bool? reduceMotion;

  /// Returns a copy with some values replaced.
  SteadyMotion copyWith({
    Duration? press,
    Duration? release,
    Duration? enter,
    Duration? exit,
    Duration? settle,
    Curve? curve,
    bool? haptics,
    bool? reduceMotion,
  }) => SteadyMotion(
    press: press ?? this.press,
    release: release ?? this.release,
    enter: enter ?? this.enter,
    exit: exit ?? this.exit,
    settle: settle ?? this.settle,
    curve: curve ?? this.curve,
    haptics: haptics ?? this.haptics,
    reduceMotion: reduceMotion ?? this.reduceMotion,
  );

  /// Gives light feedback if [haptics] is on.
  void tick() {
    if (haptics) HapticFeedback.selectionClick();
  }

  /// Gives stronger feedback for a finished action if [haptics] is on.
  void confirm() {
    if (haptics) HapticFeedback.mediumImpact();
  }

  @override
  bool operator ==(Object other) =>
      other is SteadyMotion &&
      other.press == press &&
      other.release == release &&
      other.enter == enter &&
      other.exit == exit &&
      other.settle == settle &&
      other.curve == curve &&
      other.haptics == haptics &&
      other.reduceMotion == reduceMotion;

  @override
  int get hashCode => Object.hash(
    press,
    release,
    enter,
    exit,
    settle,
    curve,
    haptics,
    reduceMotion,
  );
}

/// Provides [SteadyMotion] to the widgets below it. Optional: without it the
/// defaults apply.
class SteadyTheme extends InheritedWidget {
  /// Creates a theme.
  const SteadyTheme({super.key, required this.motion, required super.child});

  /// The settings.
  final SteadyMotion motion;

  /// The nearest settings, or the defaults.
  static SteadyMotion of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SteadyTheme>()?.motion ??
      const SteadyMotion();

  /// Whether movement should be left out here.
  ///
  /// Fades and progress stay, because they carry meaning without causing
  /// discomfort. Sliding, scaling, rolling and tilting do not run.
  static bool reduce(BuildContext context) =>
      of(context).reduceMotion ??
      MediaQuery.maybeDisableAnimationsOf(context) ??
      false;

  @override
  bool updateShouldNotify(SteadyTheme oldWidget) => motion != oldWidget.motion;
}
