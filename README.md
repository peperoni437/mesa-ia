# Mesa IA

[Español](README.es.md) · [Swift API & JSON](docs/layout.md) · [Contributing](CONTRIBUTING.md) · [MIT](LICENSE)

Arrange a set of Mac windows with one shortcut. Give your editor twice the space of your terminal, compare three AI assistants, or stack browser windows on a portrait display.

**[Try the layout planner in your browser](https://peperoni437.github.io/mesa-ia/)** without installing anything. Choose **Desk** and set **Width** to `1641`. The windows need one more point. At `1642` they fit exactly. Choose **Download JSON** to check the same layout in Swift.

**What happens when an app refuses to shrink?** Mesa IA measures the result, reserves the space that window needs and divides the rest again. If the windows still overlap or a display disconnects, it tries to restore the previous layout.

![A layout calculated by mesa-plan. The first column needs at least 520 points. The other two receive 885 and 443 points.](docs/desk.svg)

This preview comes from [desk.json](Examples/desk.json). The same Swift code drives the menu bar app, the command-line planner and the reusable [MesaLayout](Sources/MesaLayout) library. No accounts, model APIs or third-party packages are required.

The JSON examples use some sizes and spacing values outside the menu presets. To try your own settings, choose **Export layout** in the Mac app and load the file under **Open a recipe** in the browser. The planner calculates the frames locally and leaves your windows alone.

## Check a layout in Swift

Use a Swift 6 toolchain. On macOS, [Apple's Command Line Tools](https://developer.apple.com/xcode/resources/) are enough. From the repository root, run

```sh
bash Scripts/test.sh
.build/mesa/mesa-plan Examples/desk.json
.build/mesa/mesa-plan --svg Examples/portrait.json > portrait.svg
```

To compare the browser result, save the download as `mesa-layout.json` in the repository root and run `.build/mesa/mesa-plan mesa-layout.json`. At 1,642 points the three widths should be `520`, `660` and `390`.

Calling the scripts with `bash` works even if a web upload removed their executable flags. The test script compiles the planner and runs the same layout engine against simulated windows. Open `portrait.svg` in a browser to see three rows on a vertical display. You can also use `swift run mesa-plan Examples/desk.json` with Swift Package Manager.

## Build the menu bar app

Use macOS 14 or newer and Swift 6. Check out the source and build locally.

```sh
git clone https://github.com/peperoni437/mesa-ia.git
cd mesa-ia
bash Scripts/build.sh
open .build/mesa
```

The script generates the icon, builds for your current CPU architecture, signs the bundle locally and checks the signature. It also creates a ZIP of that bundle. This is an ad hoc build without Developer ID or notarization. Move **Mesa IA.app** to Applications before granting access and open it there. Nothing starts at login.

1. Find the three-column icon in the menu bar. Launching Mesa IA leaves your desktop alone.
2. Open the windows you want on your current desktop. In **Windows**, keep the ChatGPT, Claude and Gemini preset or replace any slot. Repeating an app selects different windows of that app. Separate browser tabs into windows first.
3. Choose **Display** and **Layout**. Check **Preview** to see expected sizes before any app is touched.
4. Choose **Arrange windows**. On the first attempt, [grant Accessibility access](https://support.apple.com/guide/mac-help/allow-accessibility-apps-to-access-your-mac-mh43185/mac) if you trust this build, then choose Arrange again.
5. Turn on **⌃⌥⌘3** if you want a global shortcut. **Undo last layout** restores the latest successful arrangement's captured positions and sizes while the app remains open.

If **Undo last layout** asks for Accessibility, grant access and choose **Undo last layout** again. Each successful **Arrange windows** replaces the saved positions.

## Set up your desk

| Goal | Controls |
| --- | --- |
| Focus on the middle app | In **Windows**, choose the middle slot and set **Relative size** to 2×. Leave both neighbors at 1×. |
| Fit a narrow laptop | Remove a slot, switch to rows or reduce the gap and margin. |
| Pick the destination | Automatic uses the second distinct display if available, then the primary. You can choose the primary, the screen under the pointer, or pin a particular display until quit. |
| Compare browser windows | Select the same browser in multiple slots and open a separate window for each. Mesa IA does not inspect tabs or URLs. |
| Start closed apps | Turn on **Open missing apps**. It starts an installed app once and waits for a window. An already-running app with no windows must be opened manually. |
| Reproduce a sizing issue | **Export layout** saves geometry as JSON for `mesa-plan`. It omits app names, bundle IDs, display names and window contents. |

One to eight slots are supported. Among eligible windows, visible standard windows rank first, followed by main-window status, focus and placement on the target display. Full-screen windows, dialogs and fixed-size windows are skipped. Hidden and minimized windows require a separate opt-in. The preview and export use the requested settings. Actual window minimums are discovered during arrangement.

## Boundaries

- The app works with windows on a normal desktop. It does not change Spaces, Stage Manager or full-screen settings. If a window is missing, unminimize it and put the windows on the same desktop.
- **Cancel and restore** stops a pending arrangement at the next checkpoint. If restoration cannot be verified, Mesa IA identifies the affected slot numbers. Undo cannot reopen a closed window, reconnect a display, reverse focus changes or quit apps it launched.
- Accessibility is a powerful macOS permission. The app uses it for window geometry and state. No Screen Recording permission, browser extensions or keyboard monitoring are needed. Read [privacy and limitations](SECURITY.md) before granting access.

For a reproducible example, try [the CLI reference](docs/layout.md). To work on the app, see the [test and release checklist](CONTRIBUTING.md).
