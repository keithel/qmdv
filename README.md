# mdv - a lightweight cross-platform markdown viewer

A lightweight cross-platform markdown viewer written in C++ with Qt Quick

Rendering is `TextEdit.MarkdownText`, which is the same `QTextDocument` Markdown
importer the widget version uses — so the output and its limitations are
identical. The tinting is the reason this isn't pure QML: code-block backgrounds
require the backing `QTextDocument`, and only `TextEdit`/`TextArea` expose it
(via `textDocument`). `Text` does not.

## Layout

```
CMakeLists.txt
qml/Main.qml            window, layout, navigation, shortcuts
src/main.cpp            CLI, one window per file
src/markdowndocument.*  file loading + watching, link resolution
src/codeblockstyler.*   walks the QTextDocument, tints code blocks
```

## Build

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH=$HOME/Qt/6.11.0/gcc_64
cmake --build build -j
install -Dm755 build/mdview ~/.local/bin/mdview
```

## Usage

```
mdview [-n|--no-watch] file.md [more.md ...]
```

| Key | Action |
| --- | --- |
| `Ctrl+R`, `F5` | Reload (preserves scroll position) |
| `Alt+Left` | Back |
| `Ctrl++` / `Ctrl+-` / `Ctrl+0` | Zoom in / out / reset |
| `Esc`, `Ctrl+W`, `Ctrl+Q` | Close |

Window geometry and zoom persist through the `Settings` QML type. Desktop
integration (`.desktop` file, Windows registry keys) is unchanged from the
widget build.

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
