# steady_motion

Finished, animated widgets for the moments that matter in an app: paying,
deleting, loading and changing a total. No dependencies, and no Material or
Cupertino needed.

![A ferry ticket screen using every widget](https://raw.githubusercontent.com/shirazahmed93-png/steady_motion/main/doc/demo.webp)

## Pay without paying twice

```dart
ActionButton(
  label: 'Pay ₹640',
  busyLabel: 'Paying',
  doneLabel: 'Paid',
  onPressed: () => payments.pay(order),
  onError: (error, stack) => log(error),
)
```

`onPressed` returns a `Future`. While it runs, the button shows a spinner and
ignores every other tap, including two taps that land before the next frame.
Then it draws a tick, or turns red and offers another try. The button never
changes size.

This stops double taps on one button. It cannot stop a retry after a lost
connection from charging twice, so your server still needs its own check, such
as an idempotency key.

## Delete on purpose

```dart
HoldToConfirm(
  label: 'Hold to delete',
  onConfirmed: deleteProject,
)
```

People hold it until it fills. Letting go early or sliding away cancels. With a
keyboard or a screen reader it takes two presses instead, because holding is not
possible for everyone.

## Everything else

| Widget | What it does |
| --- | --- |
| `Pressable` | Makes any child a button that moves under the finger. Works with Tab, Enter, Space and screen readers. |
| `RollingNumber` | Rolls only the digits that changed, up or down. Includes `groupThousands` (1,250,000) and `groupLakhs` (12,50,000). |
| `TiltCard` | A card that leans towards the finger or mouse. Buttons inside it and scrolling around it still work. |
| `Skeleton`, `Bone` | Loading placeholders that share one sweep of light, so the page looks like one piece. |
| `RevealGroup`, `Reveal` | Lets the first rows arrive one after another. Rows you scroll to appear at once. |
| `Swap` | Changes one child for another. The one that leaves cannot be tapped. |
| `SuccessCheck` | A tick that draws itself. |

```dart
RollingNumber(total, format: (n) => '₹${groupLakhs(n)}')

Skeleton(
  loading: place == null,
  placeholder: const Bone(width: 160, height: 20),
  child: Text(place?.name ?? ''),
)
```

## Set it once

```dart
SteadyTheme(
  motion: const SteadyMotion(haptics: false),
  child: app,
)
```

This is optional. `SteadyMotion` holds every duration, the curve, haptics and
`reduceMotion`.

When the phone is set to reduce motion, movement stops and only short fades
stay. You do not need to do anything for this.

## Tested

The tests cover fast double taps, failures, leaving the screen in the middle of
an action, keyboards, screen reader labels, reduced motion, large text and
right-to-left layouts. They run on Flutter 3.32.0 and on the current stable
version.

They are automated tests. The package has not yet been checked by hand with
TalkBack and VoiceOver on many phones, so reports are welcome.

## Example

`example/lib/main.dart` is one screen that uses every widget. The ferry company
in it is invented. To run it:

```sh
cd example
flutter create .
flutter run
```

## Licence

MIT. Made by [ZS ProApps](https://zsproapps.in).
