# Roadmap

The theme is **make the viewer really easy to bring up**, so that reading
Markdown rendered is the path of least resistance. None of this changes
rendering; it all removes steps between "there is a `.md` file" and "it is on
screen, rendered".

Two standing constraints: qmdv stays a lightweight *reader*, and nothing here may
make startup slower or dismissal harder. `Esc` closing the window is deliberate.

## 1. Desktop registration

Bounded, conventional, and the item that changes daily use most.

- `.desktop` file with `MimeType=text/markdown;text/x-markdown;`, an icon, and
  `Exec=qmdv %F` — `%F`, not `%f`, so a Nautilus multi-select opens one process
  for several files, which the one-window-per-file `main()` already handles.
- `xdg-mime default qmdv.desktop text/markdown` so double-clicking works.
- `DBusActivatable=true` with the `org.freedesktop.Application` interface, so the
  desktop hands files to a running instance instead of paying cold start. This is
  the real "easy to bring up" win, and it is also where resident mode (§4) lives.

## 2. Input paths beyond a filename argument

- `qmdv -` reads Markdown from stdin: `git show HEAD:README.md | qmdv -`. High
  value per line of code.
- `--clipboard` renders Markdown *text* from the clipboard, with no file at all.
- `qmdv <dir>` lists the `.md` files in a directory, or opens its `README.md`.

## 3. GNOME Shell search provider

`org.gnome.Shell.SearchProvider2` plus a file in
`/usr/share/gnome-shell/search-providers/`, so typing a note's name in the
Activities overview offers to open it here. The native, no-extension answer to
"easy to bring up", and arguably a better version of §4's menu — index-driven
rather than screen-scraped.

## 4. Resident mode (architectural — wants a spec first)

A long-lived process with a GNOME top-bar entry offering documents to open. This
is the point where qmdv stops being a program that runs and becomes a small
daemon holding UI state, so it deserves a design pass rather than growing out of
`Main.qml`. Note GNOME does not admit arbitrary apps to the top bar without the
AppIndicator extension.

### Finding candidate documents

A set of independent, individually toggleable **sources**, each yielding paths
with a recency score, merged into one menu that dedupes and drops files that no
longer exist. Roughly best first:

- **Focused window's pid → `/proc/<pid>/cwd`**, plus `git ls-files '*.md'` from
  there when it is a repository. For "what is this terminal looking at", this is
  more accurate than anything inferred from text.
- **`~/.local/share/recently-used.xbel`** — the freedesktop recent-files list GTK
  apps write. Timestamped, MIME-typed, curated rather than guessed.
- **Shell history.** Bash only writes `~/.bash_history` when the shell exits, so
  the live session — the one whose paths you want — is missing unless
  `shopt -s histappend` and `PROMPT_COMMAND='history -a'` are set. That append is
  cheap (new lines only, no `fsync`); do **not** batch it every *n* commands,
  since the deferred entries are the ones most wanted, and avoid the
  `history -c; history -r` sharing recipe, which re-reads the whole file every
  prompt. History records no working directory, so relative paths in it are
  unresolvable on their own. Formats differ per shell (zsh extended, fish YAML),
  and `HISTCONTROL`/`HISTIGNORE` silently drop entries.
- **A qmdv command log** to resolve those relative paths: `PROMPT_COMMAND`
  appending `$PWD<TAB>$(history 1)` to our own file — not a field injected into
  `~/.bash_history`, which would pollute the user's own `Ctrl+R`. Have the hook
  append only when the command mentions `.md`: the file stays tiny and the
  privacy surface shrinks from "everything I typed" to "the Markdown files I
  touched". Two tiers, then: hook installed gives resolvable paths, plain history
  parsing is the fallback for absolute paths only.
- **Clipboard** (a path, or Markdown text) and qmdv's own recents.

Screenshot + OCR was the original idea for this menu. It is worth keeping on the
list only as one more *source*, added later if the others prove insufficient —
never as the foundation. Its costs are structural: under Wayland, capture goes
through the xdg-desktop-portal ScreenCast API with a permission prompt; OCR adds
latency and mangles paths with underscores, hyphens and slashes in monospace; and
a viewer that captures the whole screen is a privacy surface to justify every
time it wakes.

### Window lifetime, recents, reopen

- **Pin button in a hover-revealed floating toolbar** (Snipaste-style). Pinned
  windows survive losing focus; unpinned ones close when you click away; `Esc`
  closes regardless. Preferred over a hidden rule about which windows are
  transient, because a visible control teaches itself — though provenance can
  still set the *default* pin state (menu-opened unpinned, Nautilus/CLI-opened
  pinned) so common cases need no clicks.
- Dismissal itself is driven by window focus, not by the toolbar, so touch needs
  nothing extra to *close* a window. Reaching the *pin* is the gap, since hover
  cannot reveal the toolbar on a touchscreen: let a **tap on empty space** reveal
  it. `DocumentQuery.isTextAt` already separates glyphs from empty space, so the
  touch grammar stays drag = pan, long press on text = select, tap on empty =
  show the toolbar.
- Show pinned state somewhere persistent (the title), since a hover-only control
  is invisible while hidden. Keep the toolbar to pin, maybe zoom: a floating
  toolbar is exactly where a lightweight viewer accretes a UI it did not want.
- Blur detection must ignore the app's own popups (`Qt::PopupFocusReason`) and a
  link raising the browser. Opening the GNOME top-bar menu **does** deactivate
  the window — the shell takes the input focus — and on Wayland that is
  indistinguishable from the user clicking another app (X11 exposes
  `FocusOut` mode `NotifyGrab`; Wayland exposes nothing). No detection is needed
  though: the menu is ours, so suppress blur-closing while it is open (a
  `StatusNotifier`/DBusMenu tray still signals `AboutToShow`, even though the
  shell draws it). Debounce the close by a couple hundred milliseconds and cancel
  if focus returns, which also covers notifications, the lock screen, Alt-Tab
  previews and workspace switches — none of which mean "dismiss this".
- `Esc`/`Ctrl+W` become "dismiss this window" while only `Ctrl+Q` (or a menu
  item) quits the daemon — which also needs `setQuitOnLastWindowClosed(false)`,
  or the first dismissal kills the resident process and cold starts are back.
- **Reopen last closed** (`Ctrl+Shift+T` by browser convention, as a stack rather
  than a single slot) feels instant only if dismissal *hides* rather than
  destroys — otherwise reopening re-reads, re-renders and re-styles. Keeping the
  last N windows alive trades memory for that; measure before choosing N.
- **Recents** is a reading log: dedupe, prune missing files, cap the length,
  offer a clear action. Persisting scroll offset and zoom per file makes reopen
  continuous — the same idea as the existing reload-time `savedContentY`, made
  durable.
