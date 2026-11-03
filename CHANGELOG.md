# Changelog

All notable changes to qmdv are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/) — pre-1.0, so a minor bump may carry
user-visible changes.

The version lives in two places that must be bumped together: `project(... VERSION)`
in `CMakeLists.txt` and `setApplicationVersion()` in `src/main.cpp`.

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

[0.2.0]: https://github.com/keithel/qmdv/releases/tag/v0.2.0
