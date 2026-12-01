# Global agent instructions

Shared by every coding agent: Claude Code imports it as `@AGENTS.md` from
`~/.claude/CLAUDE.md`, Codex reads it as `~/.codex/AGENTS.override.md`, and
OpenCode as `~/.config/opencode/AGENTS.md`. Skills live in `~/.agents/skills`
(and `~/.claude/skills`) for all of them.

## Command output

Shell commands pass through RTK, which condenses their output. When your
instructions do not already include RTK's notes, read `~/.codex/RTK.md` or
`~/.claude/RTK.md` (whichever exists) once for how to treat that output.

## Where development runs

- Run all software development (dependency installs, builds, tests, lint, dev
  servers, editing project checkouts) in the Lab: use the `lab` skill and
  `ssh lab`, not the local machine.
- Exception: work for an employer or client whose skill assigns it to a
  dedicated work machine runs there, as that skill describes. Never copy that
  code into the Lab or onto the client machine, and never use a work machine
  for anything outside the scope its skill defines. Other client work is
  ordinary development and runs in the Lab.
- Work skills live in a private checkout (`~/Dotfiles/private`), not in this
  public repository. Never move their content, internal names, hosts or
  client data into tracked files here.
- Not development: changes to this machine's own dotfiles or desktop config
  and Bazzite host operations stay where they are (`dotfiles`, `omarchy`,
  `bazzite` skills).
- When the session already runs inside the Lab or on a work machine, work
  locally there instead of opening SSH to itself.

## graphify

When the user types `/graphify`, use the installed `graphify` skill before
doing anything else.
