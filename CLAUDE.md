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

cmake --install build                        # configure with -DCMAKE_INSTALL_PREFIX=$HOME/.local
cmake --build build --target uninstall       # or cmake -P <prefix>/share/qmdv/uninstall.cmake
```

A user install must go to `$HOME/.local`, not `$HOME`: `XDG_DATA_HOME` defaults to
`$HOME/.local/share`, and nothing searches `$HOME/share`, so a `$HOME` prefix
installs a desktop entry that is simply invisible.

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

`share/` and `cmake/` are the packaging half, driven entirely from the single
`QMDV_DESKTOP_ID` in `CMakeLists.txt`: a configured `.desktop` entry, a scalable
icon, and one uninstall template configured twice — into the build tree for the
`uninstall` target, and into `<prefix>/share/qmdv` during the install, so an
install can be undone without the build tree. The README's *Desktop integration*
section carries the reasoning behind each desktop-entry key.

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

Each of these was either a real bug here or a trap this code sets, and each fails
**silently** — no exception, no warning, just a feature that quietly does nothing.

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
7. **`install(SCRIPT)` stays the last install rule.** It writes the installed
   uninstaller from `CMAKE_INSTALL_MANIFEST_FILES`, which is only complete once
   every rule above it has run — the manifest *file* does not exist until the
   whole install finishes, which is why there is no post-install hook to use
   instead. Declare an install rule after it and the generated uninstaller
   quietly omits those files, leaving an incomplete uninstall nobody notices.
8. **Do not drop `CMAKE_INSTALL_RPATH_USE_LINK_PATH`.** Qt gives installed
   binaries a relocatable `$ORIGIN:$ORIGIN/../lib`, which only resolves when Qt
   is deployed beside them. Against a kit under `~/Qt` it is not, so the
   installed binary binds the distro's older `libQt6Core`, cannot find
   `libQt6QuickControls2`, and dies at launch — which, started from a file
   manager, looks like nothing happening at all. The build tree keeps working
   throughout, so this is invisible until you run what you installed.
9. **`QMDV_DESKTOP_ID` has three consumers that must agree**: the `.desktop`
   file name, the icon file name, and `setDesktopFileName()` in `main()`. Skew
   any one and the window stops matching its launcher entry, with no diagnostic.
   Pass it without the `.desktop` suffix; `setDesktopFileName()` warns and strips
   one. It is reverse-DNS because a `DBusActivatable` application's bus name is
   its desktop file ID minus `.desktop`, and renaming later would invalidate the
   `xdg-mime` association and any pinned launcher.
10. **No `HoverHandler` on an item stacked above content that needs hover.** Once an
   item or `HoverHandler` under the pointer is hovered, `deliverHoverEventRecursive`
   stops offering the event to siblings beneath it and only walks up to ancestors
   (a `Control`, such as a `Pane`, is hoverable too). An overlay with its own
   `HoverHandler` therefore starves `textHover` and `selectByMouse` below it, with
   no warning. `FloatingToolbar` parents its window-wide handler to the overlay's
   parent for this reason, and restricts it to mouse and touchpad because a finger's
   release counts as leaving. `tests/tst_floatingtoolbar.qml` covers both.

## Conventions

Every source file carries a two-line SPDX header (`GPL-3.0-or-later`,
`Keith Kyzivat <kamaji@gmail.com>`); add it to new files, including CMake ones.

Verify Qt behaviour against the source tree shipped with the Qt install
(`Qt/<version>/Src`) and the Qt Documentation MCP rather than from recall — every
invariant above came from reading it, and several contradicted a plausible-looking
assumption.

The gesture layer in `Main.qml` has no automated coverage and cannot easily get
any: verify it by hand, with `tests/navigation-fixture.md` for the link-following
and back-navigation branches. The exception is `FloatingToolbar`, which is plain
QML with no C++ behind it and so runs under Qt Quick Test
(`tests/tst_floatingtoolbar.qml`) with real hover, drag and touch events — pull
new gesture logic out into a component like that when you can. Synthetic touch
drags need small steps; a single large jump is not a drag any touchscreen sends. Note that `-platform offscreen` reports fewer key
bindings than a real desktop, so a clean offscreen startup does **not** prove a
clean startup for the user.

Desktop integration has no automated coverage either, and `desktop-file-validate`
passing proves only that the entry parses. Verify it by installing and
double-clicking a `.md` in the file manager, then uninstalling and confirming it
falls back to the previous handler — the second half is what proves the
uninstall-time `mimeinfo.cache` rebuild worked rather than leaving a dead entry on
offer. Check `ldd` on the *installed* binary too, per invariant 8.

## Roadmap

`docs/ROADMAP.md` holds the agreed direction and the design tensions already
worked through. Read it before proposing feature work.
