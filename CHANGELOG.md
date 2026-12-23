# Changelog

All notable changes to Klyp will be documented in this file. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and this project uses
[Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.24] - 2026-12-23

### Fixed
- Keep a single keyboard shortcut event tap across wake and unlock. Retire the
  previous tap when replacing it so disabled taps do not accumulate.
- A busy Klyp no longer holds up typing in other apps, including just after
  wake. Its keyboard shortcut event tap now answers macOS from its own thread.

## [0.1.23] - 2026-10-12

### Fixed
- Centered the menu bar card stack visually with neighboring icons, including
  its hover, pressed, and open states.

## [0.1.22] - 2026-09-25

### Fixed
- Clicking a history item now completes its paste even if the picker dismisses
  during the pressed feedback. Klyp waits for the destination app to regain
  focus before sending ⌘V, and ignores inside clicks in its outside-click
  monitor.

## [0.1.21] - 2026-09-24

### Fixed
- History rows now receive mouse clicks in the cursor picker. Selecting a row
  shows its pressed state, then restores the clip and pastes it.

## [0.1.20] - 2026-09-24

### Changed
- Clicking a history row now shows a pressed highlight and checkmark before
  Klyp pastes or copies it. A newer click replaces the pending choice, and
  closing the picker cancels it.

## [0.1.19] - 2026-09-24

### Fixed
- A physical shortcut press could reach both Carbon and the Accessibility
  event tap more than 150 ms apart, opening and immediately closing the picker.
  Klyp now suppresses delayed duplicate delivery across those paths. Closing
  the popover also completes before its cursor anchor is hidden.

## [0.1.18] - 2026-09-24

### Fixed
- Klyp now offers Accessibility access at launch and provides a menu bar link
  to the setting. The popover explains how to replace a grant for an older
  development build, which cannot authorize the installed app. Klyp starts the
  shortcut's event tap after the next app switch when access is granted, without
  requiring another restart.

## [0.1.17] - 2026-09-24

### Changed
- `⌃Space` opens the history picker beside the mouse pointer. It stays within
  the current display's visible area. Clicking the menu bar icon still opens
  the picker below the icon.

## [0.1.16] - 2026-08-10

### Fixed
- **Global shortcuts silently failing despite successful registration.** Klyp
  now uses an Accessibility-backed session event tap as an independent fallback
  when Carbon reports success but stops delivering shortcut events. The fallback
  is restored after wake and unlock, automatically re-enabled if macOS disables
  it, and debounced so both delivery paths cannot trigger the same action twice.

## [0.1.15] - 2026-07-21

### Added
- **Paste as plain text (`⇧↵`).** Smart-trim is heuristic on purpose, so text
  copied out of a narrow Claude Code / Codex window sometimes kept its gutter
  bars, its indentation, or the hard newlines the terminal inserted at the wrap
  column. The new mode — `⇧↵`, or "Paste as Plain Text" in the row's context
  menu — is deterministic: it always strips leading gutter glyphs (`⏺ ⎿ │ ▎`),
  indentation and stray tabs, always rejoins soft-wrapped lines, and drops rich
  text so the paste lands unstyled. Paragraphs, list items, headings, tables,
  fenced code and `tree` output keep their line breaks. `⌥↵` still pastes the
  original bytes.
- **Paste without formatting (`⌃⇧V` globally, `⌃↵` in the popover).** Copying
  from VS Code (or any editor offering an RTF flavor) carries syntax colors and
  a highlight background into the destination. This mode drops the rich-text
  payload and pastes the characters exactly as copied — indentation and line
  breaks untouched — so the text adopts the destination's own styling. The
  global `⌃⇧V` pastes the newest clip without opening the popover, and waits
  for the modifier keys to be released so the synthesized `⌘V` isn't polluted
  by the still-held `⌃⇧`.

### Fixed
- **Global hotkeys that stopped working after hours of uptime.** Registration
  was treated as a launch-time event: five retries over 32 s, then silence. If
  another app claimed `⌃Space` later, or a sleep/wake cycle invalidated the
  Carbon hot-key ref, the shortcut died until Klyp was restarted — with no way
  to tell from the UI. Klyp now retries indefinitely on a capped back-off
  (2/4/8/16/32/60 s), and force re-registers every binding on wake, screen
  wake, session activation and screen unlock.

## [0.1.14] - 2026-06-09

### Fixed
- **Clip row click feedback.** Clicking a previous clip now visibly selects
  the row before the popover closes and paste runs, matching the feedback you
  already get when moving through clips with the arrow keys.

## [0.1.13] - 2026-06-09

### Added
- **Menu bar feedback.** The tray icon now tints on hover and flashes a
  short pressed state when clicked, so closing the popover gives immediate
  visual confirmation instead of feeling like the click disappeared.

## [0.1.12] - 2026-05-18

### Fixed
- **Launch at login by default.** Klyp is a menu-bar utility — useless if it
  doesn't survive a reboot. On first run we now register the app as a login
  item automatically. Toggling Settings → Launch at login off still sticks
  across upgrades (guarded by a one-shot `klyp.didSeedLoginItem` flag).
- **⌃Space registration races.** On a fresh login another process
  (input-source switcher, Spotlight, Raycast/Alfred) can briefly own
  ⌃Space, causing `RegisterEventHotKey` to fail silently and Klyp's
  shortcut to do nothing until the next restart. The Carbon return value
  is now checked and the registration is retried on an exponential
  back-off (2/4/8/16/32 s) with diagnostic logging.

## [0.1.11] - 2026-05-15

### Added
- **TUI gutter stripping on paste.** When you copy a reply out of a TUI
  agent (Claude Code, Codex CLI, etc.), Klyp now strips the decorative
  status bullet (`⏺`), blockquote bar (`▎`), and tool-result marker (`⎿`)
  before handing the text to the existing soft-wrap collapse. The result
  is clean paragraphs ready to paste into a chat box or PR comment.
  Conservative by design: requires the same gutter glyph on at least two
  lines, gated on the master trim toggle + `Terminal aggressiveness ≠
  Off`, and only fires when the source was a terminal and the target
  isn't. Box-drawing characters (`│ ┃ ├ └`) are deliberately excluded so
  `git log --graph`, `tree`, and framed table output survive intact.

## [0.1.10] - 2026-05-14

### Added
- **Source-aware soft-wrap collapse.** Klyp now records the bundle ID of the
  app that wrote each clipboard entry. When you copy from a terminal whose
  window is narrow enough to wrap a long message into hard-newlined chunks
  (Ghostty, iTerm, Terminal, Warp, etc.) and then paste into a non-terminal
  target (chat, email, notes), Klyp joins those wrapped lines back into a
  single line — preserving real paragraph breaks. Gated on the existing
  master trim toggle and `Terminal aggressiveness ≠ Off`. Pasting back into
  a terminal keeps the line breaks (you pulled them out for a reason).

### Fixed
- Verified that pinned items survive a restart end-to-end with regression
  tests against a real on-disk history file, not just the in-memory store.



### Build
- The release `.app` is now notarized by Apple and stapled, in addition to
  the existing Developer ID signature. First-launch Gatekeeper prompts
  ("downloaded from the internet") are gone, and a fresh install no longer
  requires a quarantine bypass. No behavior changes vs. 0.1.8.

## [0.1.8] - 2026-05-12

### Added
- **Markdown extraction on paste into terminals.** When the target app is a
  terminal, Klyp now pulls runnable content out of Markdown-shaped text
  before flattening: fenced code blocks (``` … ``` or `~~~ … ~~~`, with or
  without a language tag) have their bodies extracted, and text that's
  uniformly indented (e.g. commands quoted under a chat bullet) is
  dedented. Surrounding prose is dropped. Pastes into non-terminal apps
  keep the original Markdown — the trim is only applied where it helps.
  New toggle in Settings → Trimming ("Extract code from Markdown
  (terminals)"), on by default. The `⌥`-held raw paste still bypasses it.

## [0.1.7] - 2026-05-11

### Fixed
- Smart-trim now actually fires when pasting into terminals. v0.1.6 looked
  up the frontmost app at paste time, but Klyp had already activated itself
  to show the popover — so the lookup returned `com.edihasaj.klyp` and the
  terminal-aggressiveness branch was never taken. Klyp now snapshots the
  previously frontmost app *before* activating, and uses that bundle ID
  when deciding whether to trim.

## [0.1.6] - 2026-05-11

### Added
- **Smart-trim on paste.** Multi-line shell snippets you copy from blogs,
  READMEs, or chat output (with backslash continuations, prompt gutters,
  pipes across lines, box-drawing characters) are flattened into a single
  runnable line at paste time — but only when the focused app is a terminal
  (Terminal, iTerm, Ghostty, Warp, kitty, WezTerm, Hyper, Alacritty).
  Prose, Markdown, bullet lists, YAML/JSON, and Python blocks are left
  alone. The original clipboard entry is never mutated, so the same item
  pastes flat into Ghostty and unchanged into TextEdit.
- New **Trimming** tab in Settings with a master toggle, separate
  aggressiveness pickers (Off / Low / Normal / High) for terminals vs.
  general apps, and switches for blank-line preservation and box-drawing
  stripping. Default: on, Normal in terminals, Off elsewhere.
- Hold `⌥` (Option) while pasting — by click, `↵`, or `⌘1`–`⌘9` — to skip
  the trim and paste the original text. The popover footer now shows the
  `⌥↵ Raw` hint and each row's context menu has a "Paste Original" entry.

## [0.1.5] - 2026-05-09

### Added
- App icon — gradient squircle with a stacked-cards mark and a warm pin
  accent, rendered at every macOS size (16 px through 1024 px). Replaces
  the default Xcode icon in the Applications folder, Dock, and About window.
- Menu-bar icon now matches the brand: a custom stacked-cards mark that
  renders as a template (auto-tints to white in dark menu bars / black in
  light) when idle, and switches to brand pink while the popover is open
  (mirrors the active-state pattern used by ChirpGo).

## [0.1.4] - 2026-05-09

### Fixed
- `⌘1`–`⌘9` quick-paste and `⌘P` pin shortcuts (advertised in the footer)
  are now actually wired up.
- Clicking a row used to take 1–3 seconds to register because a single-tap
  selection gesture and a double-tap paste gesture were fighting over the
  same hit area; clicking a row now pastes immediately, matching how other
  clipboard managers behave.
- File previewability detection no longer hits the filesystem on every
  redraw — results are cached per path so scrolling a long history stays
  smooth.

## [0.1.3] - 2026-05-09

### Added
- File-based clipboard items (screenshots, photos, videos, PDFs copied from
  Finder, Photos, etc.) now show real QuickLook thumbnails in the history
  list instead of a generic doc icon. Thumbnails are generated asynchronously
  with a memory + on-disk cache under `~/Library/Application Support/Klyp/Thumbnails/`,
  and fall back gracefully to the doc icon when QuickLook can't render.

## [0.1.2] - 2026-05-09

### Changed
- Release builds are now notarized and stapled by Apple, so first launch via
  Homebrew or a direct download no longer trips Gatekeeper's "developer cannot
  be verified" dialog and the manual `xattr` quarantine workaround is gone.

## [0.1.1] - 2026-05-07

### Fixed
- Pin/unpin from the row context menu now updates immediately (was a missed
  `@Observable` change notification when mutating array elements through a
  subscript).
- Image previews in the history list are now 56×56 with `.fit` so the whole
  image is visible at a glance, and image rows have a subtle border.

## [0.1.0] - 2026-05-07

### Added
- Initial release: menu-bar clipboard history for text, rich text, images,
  file references, and URLs.
- Configurable history size (5–200, default 10) with pinned-item retention.
- Search-as-you-type popover with `⌘1–9` quick paste.
- Global hotkey `⌃Space` (Carbon-registered) to toggle the popover.
- Paste-back synthesizes `⌘V` to the previously-frontmost app.
- Settings window with launch-at-login toggle (`SMAppService`).
- About window showing build version.
- Persisted history under `~/Library/Application Support/Klyp/`.
