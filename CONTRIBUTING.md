# Contributing to Mesa IA

Useful contributions include reproducible layouts that fail, native app compatibility notes, better accessibility for keyboard or VoiceOver users, and translations. The most useful report is often a tiny JSON file that another person can run against the planner.

## Reproduce a problem

1. From the menu, select **Export layout**. Inspect the resulting geometry before sharing.
2. Run `bash Scripts/test.sh`, then `.build/mesa/mesa-plan example.json`.
3. Include your macOS and Swift versions, the expected arrangement, the observed result and whether undo succeeded. If the behavior depends on an app's minimum size, include the measurements. Leave out personal paths, document names, screenshots of conversations and customer data.
4. For security concerns, follow [the reporting guide](SECURITY.md).

## Develop locally

Use Swift 6. The test script relies on the compiler directly, so it works with Apple's standalone Command Line Tools. The Swift Testing entry points also support `swift test` on a complete Swift toolchain. Both paths use the same test functions. On a constrained or cloud-backed filesystem, start with the scripts to avoid SwiftPM build database issues.

```sh
bash Scripts/test.sh
bash Scripts/build.sh                   # macOS only
xcrun swift-format lint --strict --recursive Package.swift Sources Tests Scripts/Icon.swift
```

Set `MESA_BUILD_DIR` to an absolute, dedicated directory if you want to redirect the generated files. The default is `.build/mesa`. Keep generated modules, binaries and ZIP files out of the source tree. An optional [GitHub Actions template](docs/ci.example.yml) can be installed as `.github/workflows/checks.yml` in your fork.

| Location | Responsibility |
| --- | --- |
| [MesaLayout](Sources/MesaLayout) | Integer layout, selection rules, placement, cancellation and rollback |
| [MesaPlanner](Sources/MesaPlanner) | JSON input and SVG output |
| [MesaIA](Sources/MesaIA) | Menu, local preferences, display discovery and macOS Accessibility adapter |
| [Tests](Tests/MesaLayoutTests) | Known examples, invalid data, 64,000 generated layouts, simulated window failures and recovery |
| [Scripts](Scripts) | Compiler setup, icon generation, tests and packaging |

The preview in the README is generated. If you change the renderer deliberately, run `bash Scripts/compiler.sh` and regenerate the file with `.build/mesa/mesa-plan --svg Examples/desk.json > docs/desk.svg`. Inspect the result, run all checks and explain the visual change.

## Check the browser planner

Open `docs/index.html` locally. Its JavaScript implementation of `Layout.frames()` runs independently of the Mac app. Keep `layout-engine` free of DOM calls and put interface changes in `layout-app`. Node.js 18 or later is only needed for the browser checks. The Swift targets and app bundle use neither these scripts nor the page.

Run `node Scripts/browser/check.mjs` to compare the engine with [Swift reference cases](Scripts/browser/swift-vectors.json), check the UI script's syntax and verify the three Content Security Policy (CSP) hashes. The check never launches the UI. Try both languages in a browser and compare a downloaded recipe with `mesa-plan`.

After editing either inline script or the stylesheet, run `node Scripts/browser/check.mjs --hashes`. Review the changes, copy the new hashes into the matching `script-src` and `style-src` directives in the CSP meta tag, then rerun the check without `--hashes`. Whitespace inside the tags counts. Both commands leave the page untouched.

## Manual checks before a release

Use disposable windows with no sensitive content. The automated suite does not grant system permissions or interact with the live desktop.

- With Accessibility disabled, launch the local app. Verify that nothing moves. Preview and export a layout, then run the exported JSON through the CLI.
- With access granted, try two resizable windows and set one to 2×. Undo and compare their previous positions and sizes.
- After arranging, revoke Accessibility and choose **Undo last layout**. Check the first and repeated permission prompts in English and Spanish. Restore access and choose **Undo last layout** again. Verify both original frames.
- Choose one browser twice. Confirm two windows move and a third untouched window stays put.
- Repeat on a monitor to the left of the primary and a vertical display above it. Pin a monitor and disconnect it. Another display should not silently take over.
- Test a window with a large minimum, a missing app, a minimized window and a full-screen window. Check rollback and any warnings.
- Make the shortcut unavailable in another app and verify menu operation remains possible. Verify quitting releases the shortcut.
- Inspect the archive after extraction with `codesign --verify --strict --verbose=2 "Mesa IA.app"` in an ordinary local directory. Synced folders may attach Finder metadata that prevents strict verification.

## Cómo contribuir

Para informar de un error, guarda una disposición con **Exportar disposición**, comprueba sus medidas y explica qué esperabas, qué ha ocurrido y si funcionó Deshacer. Indica las versiones de macOS y Swift. Evita nombres de archivos, conversaciones y datos personales. Si haces cambios, ejecuta las pruebas anteriores y añade un caso mínimo que reproduzca el problema. Los cambios de interfaz deben conservar los textos en español e inglés.
