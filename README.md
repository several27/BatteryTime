# BatteryTime

A tiny macOS menu bar app that shows how much battery time you have left. That's all it does.

```
 5:59
```

| State | Shows |
|---|---|
| On battery | `5:59`, time to empty (h:mm) |
| Charging | `⚡︎1:20`, time to full |
| Plugged in, full | `⚡︎` |
| macOS still estimating | `…` |

Click it to toggle **Launch at Login** or **Quit**.

## Why another battery app

Most menu bar battery tools poll on a timer, so they wake the CPU (and drain the battery) just to watch the battery. BatteryTime polls nothing:

- **No timers, no polling.** It subscribes to IOKit power source notifications (`IOPSNotificationCreateRunLoopSource` plus `com.apple.system.powersources.timeremaining`). macOS pushes an update when the battery reports new data, about once a minute on battery, and the app sleeps otherwise.
- **0 idle wakeups, 0.0% CPU** as measured with `top -stats cpu,idlew`.
- **Redraws only when the text changes.**
- **Narrow.** It uses a compact `h:mm` format and sizes itself to the text, without the default status item padding, so it doesn't push other icons off a notched menu bar.

The estimate is the same one macOS uses (`kIOPSTimeToEmptyKey`), so it follows the drain when CPU load spikes, smoothed over a minute or two.

## Build

Requires macOS 13+ and the Swift toolchain (Xcode or Command Line Tools). No Xcode project.

```bash
./build.sh
open build/BatteryTime.app
```

To keep it around and launch it at login, copy it to `/Applications` first:

```bash
cp -R build/BatteryTime.app /Applications/
```

## Tip: tighter menu bar spacing

macOS controls the gap between all menu bar items. To tighten it for every icon, then log out and back in:

```bash
defaults -currentHost write -globalDomain NSStatusItemSpacing -int 6
```

Undo with `defaults -currentHost delete -globalDomain NSStatusItemSpacing`.

## Layout

```
Sources/main.swift   the whole app (~90 lines)
build.sh             compiles with swiftc, writes Info.plist, ad-hoc signs
```

## License

MIT
