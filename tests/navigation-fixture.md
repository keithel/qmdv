# Navigation fixture

Hand fixture for the link-following and back-navigation paths. Open it with
`build/mdview tests/navigation-fixture.md`.

## Links that should navigate in place

- [The project README](../README.md) — relative, resolves against this file,
  and `isMarkdown()` recognises the suffix. Follow it, then press `Alt+Left` to
  come back here.
- [This file again](navigation-fixture.md) — reloads the same document as a new
  navigation, so `Alt+Left` should still return.

## Links that should not navigate in place

- [Qt's Markdown notes](https://doc.qt.io/qt-6/richtext-html-subset.html) —
  external, so it opens in the browser.
- [A file that is not Markdown](../CMakeLists.txt) — handed to the desktop
  rather than rendered.
- [A missing document](does-not-exist.md) — navigates, then shows the error
  footer.
- [An intra-document anchor](#navigation-fixture) — deliberately does nothing;
  the Markdown importer emits no named anchors.

## Filler, so there is something to scroll

A paragraph long enough to wrap, giving the ragged right edge and the blank
space below it that a mouse drag should pan from rather than select.

    an indented code block

- a list item
- another one, so a touch long press has a short block to select
