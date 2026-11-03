# qmdv - a lightweight cross-platform markdown viewer

A lightweight cross-platform markdown viewer written in C++ with Qt Quick

Rendering is `TextEdit.MarkdownText`, which is the same `QTextDocument` Markdown
importer the widget version uses — so the output and its limitations are
identical. The tinting is the reason this isn't pure QML: code-block backgrounds
require the backing `QTextDocument`, and only `TextEdit`/`TextArea` expose it
(via `textDocument`). `Text` does not.

Where it is going next: [`docs/ROADMAP.md`](docs/ROADMAP.md) — chiefly making a
rendered `.md` file trivial to bring up. Desktop registration is done; stdin and
clipboard input are next.

## Layout

```
CMakeLists.txt
share/applications/        desktop entry, configured for the install prefix
share/icons/               scalable app icon
qml/Main.qml               window, layout, navigation, shortcuts, gestures
qml/FloatingToolbar.qml    hover-revealed zoom/pin toolbar (plain QML, tested alone)
src/main.cpp               CLI, one window per file
src/markdowndocument.*     file loading + watching, link resolution
src/documentattachment.*   base for helpers that attach to a text item's document
src/codeblockstyler.*      walks the QTextDocument, tints code blocks
src/documentquery.*        hit tests and block ranges over the laid-out document
tests/tst_documentquery.*  hit-test and block-range coverage
tests/tst_floatingtoolbar.*  Qt Quick Test over the toolbar: hover, pin, drag, touch
```

## Build

Qt 6.9 or newer, for the default text editing context menu the touch long-press
reuses.

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH=$HOME/Qt/6.11.2/gcc_64 \
      -DCMAKE_INSTALL_PREFIX=$HOME/.local
cmake --build build -j
cmake --install build
```

Install through CMake rather than copying the binary: the desktop entry's `Exec`
is generated from `CMAKE_INSTALL_PREFIX` at configure time, so the two have to
agree. See [Desktop integration](#desktop-integration).

`CMAKE_INSTALL_RPATH_USE_LINK_PATH` defaults to `TRUE` here, which records the
kit's library directory in the installed binary. Qt's own default RUNPATH,
`$ORIGIN:$ORIGIN/../lib`, assumes Qt is deployed next to the binary; against a Qt
from the online installer it is not, so without this the installed qmdv binds to
the distro's older `libQt6Core` and cannot find `libQt6QuickControls2` — it fails
at launch, which from a file manager looks like nothing happening. CMake omits
directories already on the implicit linker path, so a build against a system Qt
gains nothing; packagers can set `CMAKE_SKIP_INSTALL_RPATH`. The recorded path is
the exact kit, so changing kits means reconfigure and reinstall. A system install is the
same with `-DCMAKE_INSTALL_PREFIX=/usr/local` and `sudo cmake --install build`;
don't install to both, since the same desktop ID under `XDG_DATA_HOME` shadows
the one under `XDG_DATA_DIRS`.

To remove it again, either from the build tree:

```bash
cmake --build build --target uninstall
```

or from the install itself, with no build tree needed:

```bash
cmake -P ~/.local/share/qmdv/uninstall.cmake      # or <prefix>/share/qmdv/…
```

CMake has no built-in uninstall target — the install location is only known at
install time — so the build-tree route is the recipe from its FAQ: a configured
script walking `build/install_manifest.txt`. It removes what the *most recent*
install from this build tree wrote, which is the right set even if the prefix has
since been reconfigured, and it errors out rather than doing nothing when that
manifest is missing.

The installed script is the same template with its file list baked in, written by
the last `install(SCRIPT)` rule. That ordering is the whole trick: there is no
post-install hook, because `install_manifest.txt` is only written after every
rule has run — but `CMAKE_INSTALL_MANIFEST_FILES` is readable from install-time
code and complete by then. Reading it there also picks up a
`cmake --install --prefix` override, which a path fixed at configure time would
get wrong. The script lists itself, so it cannot outlive what it describes, and
it prunes `share/qmdv` on the way out.

Both honour `DESTDIR`, so a staged install can be undone the same way, and both
rebuild the desktop database afterwards — a removed entry otherwise lingers in
`mimeinfo.cache` and `text/markdown` keeps resolving to a binary that is gone.
When no entries are left at all they drop the stale cache instead of recreating
it, so uninstalling leaves nothing behind.

Tests are CTest targets, built unless `-DBUILD_TESTING=OFF`:

```bash
ctest --test-dir build --output-on-failure
```

## Usage

```
qmdv [-n|--no-watch] file.md [more.md ...]
```

Reading comes first, so scrolling is the default everywhere and selecting is the
gesture that has to be aimed.

| Gesture | Action |
| --- | --- |
| Wheel, scrollbar | Scroll |
| Mouse drag on the text itself | Select |
| Mouse drag anywhere else | Pan (margins, padding, the ragged end of a line, gaps between blocks, below the text) |
| Right click | The usual editing menu, at the pointer (Copy needs a selection) |
| `Ctrl` + wheel | Zoom in / out |
| Two-finger pinch (touchscreen or touchpad) | Zoom |
| Touch drag | Pan, always |
| Touch long press on text | Select that paragraph and open the same menu |

Any pan clears the selection.

| Key | Action |
| --- | --- |
| `Ctrl+R`, `F5` | Reload (preserves scroll position) |
| `Alt+Left` | Back |
| `Ctrl++` / `Ctrl+-` / `Ctrl+0` | Zoom in / out / reset |
| `Esc`, `Ctrl+W`, `Ctrl+Q` | Close |

A small toolbar drops from the top edge while the pointer moves over the window,
whenever the zoom changes, and on a touchscreen tap on empty space. It has `−`,
`+` and *Reset* for zoom, dimmed at the default zoom and bold otherwise, and
retracts after three still seconds or when the pointer leaves the window.

*Pin* keeps it up. A grip at its left drags it along the top edge, or down toward
the bottom edge to dock it there. A mouse finds the grip by hovering the toolbar,
pinned or not; touch has no hover, so for touch the grip is there once the toolbar
is pinned. Where it sits, and whether it is pinned, are remembered. Pin here means
"keep this toolbar visible", not the roadmap's "keep this window open when focus
is lost".

Window geometry, zoom and the toolbar's pin and position persist through the
`Settings` QML type.

## Desktop integration

`cmake --install` puts a desktop entry and a scalable icon under the prefix, so
qmdv appears in a file manager's *Open With* for Markdown. Nothing declares a MIME
type: `shared-mime-info` already defines `text/markdown` and maps `.md` to it.

The install also rebuilds that directory's `mimeinfo.cache`, since the entry does
not resolve for `text/markdown` until something refreshes it — except under
`DESTDIR`, where the cache would land in the staging tree and ship as a file the
package manager generates from its own triggers, so it is left to the packager.

Becoming the *default* handler is a per-user choice, so that part is left to you:

```bash
xdg-mime default com.kyzivat.qmdv.desktop text/markdown
xdg-mime query default text/markdown                  # confirms the association
```

Three details are deliberate, and each is load-bearing:

- **`Exec` carries the absolute path**, generated from `CMAKE_INSTALL_PREFIX`.
  A bare `qmdv` only resolves for prefixes that happen to be on the desktop
  session's `PATH`, which `~/.local/bin` often is not.
- **`Exec=… %F`, not `%f`.** `%F` passes each selected local file as its own
  argument, so a multi-select in the file manager opens one process — which
  `main()`'s loop over positional arguments already handles. `%f` would make the
  launcher spawn a process per file.
- **`NoDisplay=true`.** qmdv with no file argument prints its help and exits, so a
  launcher entry would look broken. `NoDisplay` hides it from the menus without
  touching the MIME association, so double-click and *Open With* still work.

The entry is named `com.kyzivat.qmdv.desktop` rather than `qmdv.desktop` because a
`DBusActivatable` application's bus name is its desktop file ID minus `.desktop`.
D-Bus activation isn't implemented yet ([roadmap](docs/ROADMAP.md) §1), but
renaming a desktop file later would invalidate the `xdg-mime` association and any
pinned launcher, so the name that keeps that door open is the one used now.
`main()` passes the same ID to `QGuiApplication::setDesktopFileName()`, without
the suffix; left unset, `QXcbWindow` derives one from `organizationDomain` plus
the executable name, which matches no installed entry.

## How the tinting works

`CodeBlockStyler` connects to `QTextDocument::contentsChanged` and walks the
block list, setting a background on each code block. Two details matter:

1. **Detection needs two checks.** The importer sets
   `QTextBlockFormat::nonBreakableLines()` on *fenced* code blocks only.
   Four-space-indented blocks are identifiable solely by the `monospace` family
   on the block char format.
2. **Re-entrancy.** Setting block formats emits `contentsChanged`, which would
   retrigger the restyle forever. The `m_applying` guard is set across
   `beginEditBlock()`/`endEditBlock()`, so the signal our own edit produces is
   swallowed.

The tint colour is derived in QML from `palette.base` lightness rather than
`Qt.lighter()`, which is a no-op on pure black.

## How scroll-versus-select works

One property decides it: `selectByMouse`, bound to whether a glyph is under the
pointer.

1. **`QQuickTextEdit::mousePressEvent` calls `setKeepMouseGrab(selectByMouse &&
   isMouse)`**, and `QQuickFlickablePrivate::filterMouseEvent` refuses to steal a
   drag from a child that keeps its grab. So a press on text selects, a press on
   empty space is stolen by the `Flickable` past the drag threshold and pans, and
   touch — never `isMouse` — always pans.
2. **`flick.interactive` is deliberately left alone.**
   `QQuickFlickable::wheelEvent` returns early when it is false, so toggling it
   for selection would kill the wheel wherever the pointer rested over text.
3. **The hit test is `QAbstractTextDocumentLayout::hitTest(point, Qt::ExactHit)`**
   in `DocumentQuery`. `QTextDocumentLayout` only reports an exact hit inside a
   line's `naturalTextRect()`, i.e. on the glyphs, not the line box that runs out
   to the wrap width. Padding, short lines' trailing space, blank lines, block
   margins and everything below the last block all miss, for free.
4. **Both menus are the style's own, popped by hand.** `TextArea` installs
   `TextEditingContextMenu` through the `ContextMenu` attached property (Qt 6.9),
   and reading `view.ContextMenu.menu` forces that deferred menu into existence,
   so a `TapHandler` can `popup()` it at the pointer. Letting a
   `QContextMenuEvent` reach `TextEdit` instead — which is what Qt does for a
   right click on its own — puts the menu at the cursor rectangle, i.e. the far
   end of whatever was just selected. Handling the right button in a `TapHandler`
   also suppresses Qt's synthesis, because it skips it while a right-button
   `TapHandler` holds a passive grab. The context menu *key* still takes Qt's
   path, correctly: there is no pointer position to honour.

`DocumentQuery` and `CodeBlockStyler` share `DocumentAttachment`, which reads the
parent item's `textDocument` property at component completion, so both are
declared as plain children of the `TextArea` with nothing to wire up. That lookup
is duck-typed and invisible to QML tooling; declared anywhere else, they warn and
stay inert.

## Design notes

- **`TextDocument::source` is not used.** Qt 6.7 added it, but it's tech
  preview, has no file watching, and won't re-read the same URL — which is
  precisely what reload needs. `MarkdownDocument` reads the file instead.
- **`Fusion` style is forced** unless `QT_QUICK_CONTROLS_STYLE` is set. `Basic`
  does not follow the system palette, and the code-block tint is derived from
  `palette.base`.
- **`baseUrl: doc.source`** on the `TextArea`, or relative image paths resolve
  against the `.qml` file instead of the document.
- **`textFormat` is explicit.** `AutoText` uses `Qt::mightBeRichText()`, which
  only sniffs for HTML tags and cannot detect Markdown.

## What it does not do

Same importer, same gaps as the widget version — no fenced-block syntax
highlighting, no Mermaid, no TeX, no footnotes, no working `#heading` anchors.
Qt's own docs additionally note that with `MarkdownText`, block quotes are
indented but get no vertical rule.

Front matter extraction landed in Qt 6.8, so on 6.11 a leading `---` block is
handled correctly.

**Untrusted content:** any `textFormat` other than `PlainText` will load inline
images over the network. Fine for your own notes; not fine for Markdown you
didn't write.

## License

Copyright © 2026 Keith Kyzivat &lt;kamaji@gmail.com&gt;

GPL-3.0-or-later: you may redistribute and modify it under the terms of the GNU
General Public License as published by the Free Software Foundation, either
version 3 of the License, or (at your option) any later version. It is
distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY,
without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR
PURPOSE. See the GNU General Public License for more details.

`LICENSE` holds the text of version 3; the *or later* permission is granted by
this notice and by the `SPDX-License-Identifier: GPL-3.0-or-later` header each
source file carries. A copy of the license should have come with this program;
if not, see <https://www.gnu.org/licenses/>.
