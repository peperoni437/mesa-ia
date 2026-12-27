# Change log

## Unreleased

- Try layouts in the bilingual [browser planner](https://peperoni437.github.io/mesa-ia/), open an exported layout and download JSON to reproduce the result with `mesa-plan`.
- The menu now reports the outcome of **Preview** and **Export layout** separately. Cancelling the save dialog keeps the previous status.

## 1.0.1

- After an interrupted undo, the English and Spanish Accessibility prompts now direct you back to **Undo last layout**. Starting another arrangement could replace the saved window positions.
- Clarified that the JSON examples use values beyond the menu presets.

## 1.0.0

First public edition of Mesa IA, adapted from a fixed three-window setup.

- Choose one to eight windows, including multiple windows from one app.
- Use a single laptop display, a second monitor, a pinned screen or the display under the pointer.
- Split available space into weighted rows or columns and adapt to the actual minimum sizes reported by apps.
- Preview a plan, export geometry to JSON, cancel an arrangement or undo the last successful layout.
- Reuse the Swift library or run `mesa-plan` to generate JSON and SVG without accessing the desktop.
- English and Spanish menus. No third-party packages.
