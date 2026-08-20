# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

qmdv is a read-only Markdown viewer: a thin Qt Quick shell around the
`QTextDocument` Markdown importer, licensed GPL-3.0-or-later. Rendering quality
and gaps are the importer's, not ours — see the README before proposing to fix a
rendering limitation.

## Commands

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH=$HOME/Qt/<version>/gcc_64
cmake --build build -j
ctest --test-dir build --output-on-failure
cmake --build build --target all_qmllint     # qmllint over qml/, part of no other target
./build/qmdv README.md
```

One test function, or one data row:

```bash
./build/tests/tst_documentquery -platform offscreen isTextAt
./build/tests/tst_documentquery -platform offscreen 'isTextAt:past end of short line'
```

Reconfigure from scratch when the Qt kit changes: `build/` pins the old kit's
`qt.toolchain.cmake` and fails confusingly once that kit is uninstalled.

## Architecture

`src/main.cpp` is CLI only — one window per file argument, each loaded with
`engine.loadFromModule("Qmdv", "Main")` and initial properties. All layout,
navigation, gestures and shortcuts live in `qml/Main.qml`; the C++ types exist
only to reach things QML cannot.

`MarkdownDocument` owns file loading, `QFileSystemWatcher` reload and link
resolution. `TextDocument::source` is deliberately unused (tech preview, no
watching, won't re-read the same URL).

`DocumentAttachment` is the base for helpers that operate on the `TextArea`'s
backing `QTextDocument`. It resolves the document from its **parent item's**
`textDocument` property at component completion, so subclasses are declared as
plain children of the `TextArea` with no wiring:

- `CodeBlockStyler` — walks the block list on `contentsChanged` and tints code
  blocks; re-entrancy guarded by `m_applying`.
- `DocumentQuery` — hit tests and block ranges over the laid-out document.

That parent lookup is duck-typed, invisible to QML tooling, and warns then stays
inert when the object is declared anywhere else.

## Invariants

Each of these was a real bug, and each fails **silently** — no exception, no
warning, just a feature that quietly does nothing.

1. **Never toggle `Flickable.interactive` to control selection.**
   `QQuickFlickable::wheelEvent` returns early when it is false, so the wheel
   dies wherever the pointer rests. Scroll-versus-select is arbitrated entirely
   by `selectByMouse`: `QQuickTextEdit` keeps the mouse grab if and only if that
   property is set, and a `Flickable` will not steal a drag from a child that
   keeps its grab.
2. **Hit testing is `Qt::ExactHit`** in `DocumentQuery` — the only accuracy that
   means "on the glyphs" rather than "in the line box". Its coordinates are
   document-space, so call sites subtract the item's padding.
3. **Never pair a `StandardKey` with a literal that duplicates it** in one
   `Shortcut`. `QShortcutMap` flags the activation ambiguous and
   `QQuickShortcut` then emits `activatedAmbiguously()` instead of
   `activated()`. Also always use `sequences` for a `StandardKey`, never
   `sequence`, which takes only the first of its platform bindings.
4. **Open context menus by popping `view.ContextMenu.menu` directly.** Letting a
   `QContextMenuEvent` reach `TextEdit` moves the menu to the cursor rectangle
   instead of the pointer.
5. **Qt 6.9 is the minimum**, for the styles' default `TextEditingContextMenu`.
6. **Markdown source indices are not rendered document positions.** Anything
   that needs the latter belongs in `DocumentQuery`, not in QML against
   `doc.text`.

## Conventions

Every source file carries a two-line SPDX header (`GPL-3.0-or-later`,
`Keith Kyzivat <kamaji@gmail.com>`); add it to new files, including CMake ones.

Verify Qt behaviour against the source tree shipped with the Qt install
(`Qt/<version>/Src`) and the Qt Documentation MCP rather than from recall — every
invariant above came from reading it, and several contradicted a plausible-looking
assumption.

The gesture layer has no automated coverage and cannot easily get any: verify it
by hand, with `tests/navigation-fixture.md` for the link-following and
back-navigation branches. Note that `-platform offscreen` reports fewer key
bindings than a real desktop, so a clean offscreen startup does **not** prove a
clean startup for the user.

## Roadmap

`docs/ROADMAP.md` holds the agreed direction and the design tensions already
worked through. Read it before proposing feature work.
