# Roadmap

The theme is **make the viewer really easy to bring up**, so that reading
Markdown rendered is the path of least resistance. None of this changes
rendering; it all removes steps between "there is a `.md` file" and "it is on
screen, rendered".

Two standing constraints: qmdv stays a lightweight *reader*, and nothing here may
make startup slower or dismissal harder. `Esc` closing the window is deliberate.

## 1. Desktop registration — done, except D-Bus activation

Bounded, conventional, and the item that changes daily use most. Shipped and
verified by hand: double-clicking a `.md` in Nautilus opens qmdv, and falls back
to the previous handler once qmdv is uninstalled. See the README's *Desktop
integration* for the reasoning behind each key.

- **Done.** `com.kyzivat.qmdv.desktop` with
  `MimeType=text/markdown;text/x-markdown;`, a scalable icon, and `Exec=… %F` —
  `%F`, not `%f`, so a Nautilus multi-select opens one process for several files,
  which the one-window-per-file `main()` already handles. No MIME type is
  declared: `shared-mime-info` already defines `text/markdown` and maps `.md`.
- **Done.** Install and uninstall both refresh the applications directory's
  `mimeinfo.cache`, which is what actually makes the association take and release.
  Choosing the *default* handler stays a per-user `xdg-mime default` call. Note
  that with no competing claimant, resolution already falls through the cache to
  qmdv without one.
- **Remaining: `DBusActivatable=true`** with the `org.freedesktop.Application`
  interface, so the desktop hands files to a running instance instead of paying
  cold start. This is the real "easy to bring up" win, and it is also where
  resident mode (§4) lives — which is why it is deferred rather than done: there
  is no long-lived process to hand files to yet, so today it would be pure added
  surface. The entry is already named reverse-DNS to keep the door open, since a
  D-Bus activatable application's bus name is its desktop file ID minus
  `.desktop`, and renaming later would invalidate the `xdg-mime` association and
  any pinned launcher.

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

## 5. Flatpak

Packaging, so bringing qmdv up does not start with building Qt against the right
kit. It reuses §1 rather than competing with it, and the §1 decisions already fit:
`com.kyzivat.qmdv` satisfies Flathub's app ID rules (reverse-DNS, three
components, lowercase domain, no generic final term), the scalable SVG satisfies
its icon requirement, and because `Exec` is generated from
`CMAKE_INSTALL_PREFIX` the manifest's `-DCMAKE_INSTALL_PREFIX=/app` produces a
correct entry with no second code path.

Runtime: `org.kde.Platform`/`org.kde.Sdk`, which ship Qt and carry branches 6.9,
6.10 and 6.11 on Flathub today — so the 6.9 floor is met and 6.11 matches the kit
used locally. The branch numbers track Qt minor versions by KDE's convention
rather than by anything the runtime metadata states; confirm the actual Qt version
on the first build. Building against `org.freedesktop.Platform` instead would mean
building Qt in the manifest, which is not worth it for a viewer this size.

Still to write: the manifest, and an AppStream metainfo file
(`share/metainfo/com.kyzivat.qmdv.metainfo.xml`) whose ID must match the app ID
exactly. Flathub requires the metainfo to pass validation, and it is what GNOME
Software reads; it wants a license, screenshots, an OARS content rating and a
`<releases>` history, which means a tagged release rather than a moving `master`.

### The sandbox is the design work

The permissions are the whole of it, and two of qmdv's existing features are
exactly what a sandbox makes awkward:

- **Relative link following breaks under the document portal.** A file handed
  over by the file manager arrives as a `/run/user/<uid>/doc/...` path granting
  that *one* file. `MarkdownDocument`'s link resolution — and relative image
  paths — reach siblings that the portal has not granted, so
  `tests/navigation-fixture.md` would stop navigating. That argues for
  `--filesystem=host:ro`, which is honest for a read-only viewer and keeps the
  sandbox meaningful by still refusing writes and network. Decide this
  deliberately; it is the difference between a viewer that follows links and one
  that opens single files.
- **Reload wants inotify on a path the portal owns.** `QFileSystemWatcher` over
  the portal's FUSE mount is the thing to test first, because reload-on-change is
  not a nicety here. `--filesystem=host:ro` sidesteps it by watching the real
  path.
- **No network is a feature.** The README's warning that any non-`PlainText`
  format loads inline images over the network is neutralised by simply never
  granting `--share=network`.
- Otherwise the conventional set: `--socket=wayland`, `--socket=fallback-x11`,
  `--share=ipc`, `--device=dri`.

### Where it conflicts with the rest of this roadmap

Worth settling before either is built, because the tension is real: **§4's
document sources are host-integration features that a sandbox largely forbids.**
Reading the focused window's `/proc/<pid>/cwd`, the host's
`~/.local/share/recently-used.xbel`, shell history, and shelling out to
`git ls-files` all assume a view of the host that a Flatpak does not get — and
`recently-used.xbel` in particular is per-sandbox unless shared explicitly. §3's
search provider needs checking too: whether Flatpak's exports cover
`share/gnome-shell/search-providers` at all, and if so, what the provider could
still see. So Flatpak favours the plain-viewer roadmap (§1, §2) and fights the
resident-mode one (§3, §4). If resident mode is the destination, Flatpak is a
convenience build for people who want the viewer, not the primary channel.

Sequencing, then: an in-tree manifest plus a locally built bundle first —
`flatpak` and `flatpak-builder` are both already installed — and a Flathub
submission only once §2/§4 direction has settled, since Flathub adds tagged
releases, screenshots and a maintained manifest to the standing cost. Note that
the gesture layer still has no automated coverage, so a sandboxed build needs the
same hand verification, with the added question of whether touch and the wheel
behave identically through the portal.
