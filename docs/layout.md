# Using MesaLayout

[English overview](../README.md) · [Guía en español](../README.es.md)

The Swift package exposes a library, `MesaLayout`, and the `mesa-plan` executable. The native app is available on macOS only. The library imports no AppKit or Accessibility APIs.

## Command line

```sh
bash Scripts/test.sh
.build/mesa/mesa-plan
.build/mesa/mesa-plan Examples/desk.json
.build/mesa/mesa-plan --svg Examples/portrait.json > portrait.svg
.build/mesa/mesa-plan --svg - < Examples/desk.json > desk.svg
```

An omitted file uses the sample desk. A single dash reads standard input. JSON output is an array of frames in slot order. Invalid arguments, malformed input or impossible layouts return status 2, put a diagnostic on stderr and produce no layout on stdout. Input is capped at 64 KiB.

The menu app's **Export layout** command produces the same data format. Each input must contain all the fields below with these types. Additional JSON fields are ignored.

For a round trip through the [browser planner](index.html), use UTF-8 and a single value for each field. Two JSON readers can choose different values when a key is repeated. The planner refuses those files, including repeated keys in extra objects. It also checks field names in the layout, area and tiles for unpaired Unicode surrogates and limits nesting to 512 containers. A download contains just the geometry fields below, including the screen origin. To share the sizes without revealing monitor positions, first set both origin coordinates to zero.

```json
{
  "area": {"x": -1920, "y": 24, "width": 1920, "height": 1040},
  "axis": "columns",
  "gap": 16,
  "inset": 20,
  "tiles": [
    {"weight": 1, "minimum": 520},
    {"weight": 2, "minimum": 660},
    {"weight": 1, "minimum": 390}
  ]
}
```

| Field | Meaning |
| --- | --- |
| `area` | Available rectangle in logical points. Top-left origin, positive x to the right, positive y down. Negative coordinates are valid. Both ends of each axis must lie within ±1,000,000. Each positive dimension is at most 1,000,000. |
| `axis` | `columns` from left to right or `rows` from top to bottom |
| `gap`, `inset` | Integer points from 0 to 4,096. Gap separates adjacent tiles. Inset trims all four edges. |
| `tiles` | One to eight windows in the desired order |
| `weight` | Integer from 1 to 100. The menu exposes 1–4. |
| `minimum` | Minimum width in columns mode or height in rows mode. Use 0 for automatic sizing. Maximum 1,000,000. Every frame spans at least one point. |

The sample's 1,920 points lose 40 to outer margins and 32 to gaps. A strict 1:2:1 split would give 462, 924 and 462. The first window needs 520, so it gets 520. The remaining 1,328 points split 2:1 into 885 and 443. Integer rounding favors the largest remainder and breaks ties by source order.

## Swift

To try the library in a separate project, create an empty folder named `MesaExample`.
Save this Swift 6 manifest as `MesaExample/Package.swift`. Swift Package Manager
will select a compatible 1.x release starting at 1.0.0.

```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MesaExample",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/peperoni437/mesa-ia.git", from: "1.0.0")
    ],
    targets: [
        .executableTarget(
            name: "MesaExample",
            dependencies: [.product(name: "MesaLayout", package: "mesa-ia")]
        )
    ]
)
```

**Using a local checkout or a source archive?** Place the extracted project
beside `MesaExample` and name its folder `mesa-ia`. If it was extracted as
`mesa-ia-1.0.0`, rename that folder to `mesa-ia` so SwiftPM can match the
package identity. Replace only the `.package(url: …)` line with
`.package(path: "../mesa-ia")`. This works without a Git history or network
access.

Create `MesaExample/Sources/MesaExample/main.swift` with the following code.

```swift
import MesaLayout

let desk = Layout(
    area: Frame(width: 1920, height: 1040),
    tiles: [Tile(minimum: 730), Tile(), Tile()]
)
let frames = try desk.frames()
print(frames.map(\.width))     // [730, 595, 595]
print(desk.fits(frames))       // true
```

From the folder containing `MesaExample`, run

```sh
cd MesaExample
swift run MesaExample
```

The program prints `[730, 595, 595]` followed by `true`.

You can use `Layout.frames()` without any native windows. For a live adapter, implement `WindowHandle` on the main actor and capture each original frame and state before calling `Arrangement.apply`. The app uses [NativeWindow](../Sources/MesaIA/Window.swift) and the suite uses [simulated windows](../Tests/MesaLayoutTests/ArrangementTests.swift).

The driver validates the initial plan and checks display identity before changes. It places all candidates, measures actual sizes and raises the smallest allowed span when a window resists shrinking. Attempts are limited to the number of tiles plus two. A final check after raising requires every window to be visible, inside the original area, without overlap and within two points of each requested edge. Visibility checks compare process IDs and frames, so identical overlapping windows from one app can be ambiguous.

On failure or cancellation, the driver tries to restore every window it touched. The resulting `ArrangementFailure` includes the original error and the zero-based indices that need attention. On success, the caller retains the returned `Arrangement` to support one-step undo.
