# Changelog

All notable changes to qmdv are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/) — pre-1.0, so a minor bump may carry
user-visible changes.

The version lives in two places that must be bumped together: `project(... VERSION)`
in `CMakeLists.txt` and `setApplicationVersion()` in `src/main.cpp`.

## [0.3.0] - 2026-11-03

Zoom you can reach with the pointer, and a small toolbar that shows what the zoom
is.

### Added

- Zoom with `Ctrl`+wheel and with a two-finger pinch, on a touchscreen or a
  touchpad, alongside the existing keyboard zoom.
- A floating toolbar with zoom out, zoom in, the zoom as a percentage, Reset and
  Pin. It slides in from the top edge when the pointer moves over the window, when
  the zoom changes, and when you tap empty space on a touchscreen, and retracts
  after three still seconds or when the pointer leaves. At the default zoom it is
  dimmed, so a zoomed viewer is what stands out.
- Pin keeps the toolbar up. A grip on its left drags it along the top edge, or
  down to dock it at the bottom edge. A mouse can drag it whether or not it is
  pinned; touch can once it is pinned. Pin state and position are remembered.
- Qt Quick Test coverage of the toolbar (`tst_floatingtoolbar`): hover, idle,
  pin, drag, docking and touch.
- A roadmap section for reading comfort and the toolbar, with the ideas and the
  open questions recorded.

### Changed

- All zoom changes go through one clamped path, so every input respects the same
  limits.
- `CLAUDE.md` gains an invariant on hover and overlays, and no longer says the
  gesture layer has no automated coverage.

### Fixed

- Links show a pointing-hand cursor instead of the text I-beam.

### Known issues

- A tap on empty space on a touchscreen occasionally fails to reveal the toolbar.
  Much improved by a larger tap tolerance, but not eliminated; the findings are in
  `docs/ROADMAP.md` §6.

## [0.2.0] - 2026-08-22

The first tagged version: a working read-only Markdown viewer, installable and
registered as a Markdown handler on the desktop.

### Added

- A read-only Markdown viewer on Qt Quick, rendering through the
  `QTextDocument` Markdown importer, with one window per file argument.
- Code-block tinting derived from the palette, so it follows light and dark mode.
- Reload when the file changes on disk, preserving the scroll position;
  `Ctrl+R` / `F5` reload by hand, and `--no-watch` turns watching off.
- Link following: relative Markdown links open in the same window with `Alt+Left`
  (or `Backspace`) to go back; other links open externally.
- Keyboard zoom (`Ctrl++`, `Ctrl+-`, `Ctrl+0`), persisted with the window
  geometry.
- Desktop registration: a `.desktop` entry for `text/markdown` and a scalable
  icon, generated from a single `QMDV_DESKTOP_ID`, so qmdv appears in a file
  manager's *Open With*.
- `cmake --install` and an uninstaller, both as a build-tree target and as a
  script installed beside the application, that remove exactly what the install
  wrote and refresh the desktop database.
- Hit-test and block-range tests (`tst_documentquery`), a hand fixture for link
  following, an agent guide (`CLAUDE.md`) and a roadmap (`docs/ROADMAP.md`).

### Changed

- The project and its executable are named `qmdv`.
- Scrolling is the default gesture everywhere: a mouse drag selects only when it
  starts on the glyphs themselves, and panning covers margins, line ends and gaps.
  Touch drags always pan, and a long press on text selects that paragraph and
  offers the editing menu.

### Fixed

- The context menu opens at the pointer, not at the text cursor rectangle.
- The zoom-out, back and reload shortcuts no longer collide with themselves, which
  had made them silently do nothing.
- An installed binary runs from a kit under `~/Qt`: its RUNPATH now records the
  kit's library directory instead of resolving to the distribution's older Qt.

[0.3.0]: https://github.com/keithel/qmdv/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/keithel/qmdv/releases/tag/v0.2.0
