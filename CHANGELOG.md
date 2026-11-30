# Changelog

## 0.2.1 (2026-11-30)

### Fixed

- When Agent Wall fails from its key, the error toast now says which step failed and where the whole error is:
  every error from `rex-wall` also goes to `~/.local/state/rex-wall/errors.log`. Before, the toast cut the message
  off before anything useful.
- `demo/start.sh` hands the Claudes their tasks even when the wall is already up. It looked for each one by its
  tab's name, which the wall had merged into one tab.

### Added

- `demo/start.sh --asks K`: K of the Claudes start with `--permission-mode default`, so they stop and ask, and a
  recording shows agents waiting on you.

### Changed

- The README's GIF walks through the wall with six Claude Code agents on Haiku: the keys, and a close-up of each
  status mark the first time it shows.

## 0.2.0 (2026-11-30)

### Added

- **Agent Wall shows what each agent is doing.** While the wall is up, each pane's name carries its agent's status:
  ⏳ working (with its progress, when the agent reports it), 🔵 waiting on you (for a permission, a question or a login,
  and for how long), ✅ done until you click into the pane, 🔴 error. The wall's tab counts who's waiting
  (`6 agents · 🔵 2 waiting`), so it shows from any other tab. It reads Rex's
  [Program Status](https://www.superlogical.com/rex/docs/build/program-status), which Claude Code reports by itself.
  `status = false` in the `require` line, or `rex-wall --no-status`, keeps the names plain.
- `demo/try-wall.sh`: four stand-in agents on the wall (no Claude, no usage) that work, stop to ask and finish, to
  see the marks in a minute. The stand-ins report status like a real agent.

### Fixed

- New Claude switches to the new tab every time, waiting a moment so the app has it first.
- New Claude no longer fails on configs without `rex.sleep`.
- `demo/start.sh --stop` also clears the wall's saved state when the demo closed with the wall up.

## 0.1.0 (2026-10-23)

- Agent Wall (`Cmd+Shift+A`): every tab of a session tiled into one grid tab, and back.
- New Claude (`Cmd+Shift+C`): a new tab with Claude Code started, in the session you're looking at.
- `demo/start.sh`: a Rex session of Claude Code agents, or stand-ins, to record the wall.
