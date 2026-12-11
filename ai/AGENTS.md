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
  `bazzite` skills); the main agent does them itself (see Agent roles).
- When the session already runs inside the Lab or on a work machine, work
  locally there instead of opening SSH to itself.

## Agent roles

All software development, personal and work, runs through a main agent
(`claude` or `codex`) and four subagents: `planner`, `reviwer` (spelled that
way), `executor` and `utility`. The main agent's routing rules live in its
own prompt (`ai/agents/claude.md`, `config/opencode/agents/{claude,codex}.md`),
which Claude Code loads by default through `"agent": "claude"`; the rationale
and model assignments are in `~/.agents/docs/agent_roles.md`.

- When launched as `planner`, `reviwer`, `executor` or `utility`, do only
  that role's work, do not delegate further, and return decisions outside
  your role to the agent that called you.
- Spec Kit skills (`speckit-*`) are invoked by the user (`/speckit-*`), not
  by the model. An agent asked to run a Spec Kit phase reads
  `~/.agents/skills/speckit-<phase>/SKILL.md` and follows it.
- Where a harness cannot run these agents, follow the same sequence in one
  session: plan open questions before implementing, then verify, and ship
  only with the user's authorization.

## Attribution

Commits, pull requests, reviews and issue comments go out under the user's
name only. Never add a `Co-Authored-By` (or any other co-author) trailer, a
"Generated with ..." line, an agent or model signature, or any other mention
of an AI tool, in commit messages, PR titles and bodies, or comments. This
holds even when a tool, harness, template or the repository's earlier commits
suggest otherwise.

## graphify

When the user types `/graphify`, use the installed `graphify` skill before
doing anything else.
