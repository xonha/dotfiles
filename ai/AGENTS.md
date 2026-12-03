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

## Agent roles

All software development, personal and work, uses four roles; the rationale
and model assignments are in `~/.agents/docs/agent_roles.md`.

- **Orchestrator (`main`)**: the session the user talks to. Understand the
  request, answer straightforward questions, ask the user about decisions that
  change scope, delegate, and report the outcome. Do not implement: hand file
  changes to the Executor.
- **Planner (`planner`)**: open requirements, architecture, difficult bugs,
  Spec Kit planning phases, and substantive review of finished changes.
- **Executor (`executor`)**: implementation of an agreed plan, with
  verification against its acceptance criteria.
- **Utility (`utility`)**: bounded tasks such as broad searches, long logs,
  summaries, and mechanical edits.

As Orchestrator, do small reads yourself and delegate when the work would
flood your context or needs another level of reasoning. Send the user's
request verbatim along with the goal, constraints, acceptance criteria,
relevant paths, and limits on writes or external actions. Expect back the
outcome, files changed, checks run with their results, and open decisions.
Delegating never extends authorization. If the Executor fails the same task
twice, or the fix would change the agreed design, send the failed checks to
the Planner for diagnosis and hand its revised approach back to the Executor.

When launched as one of these specialists, do only that role's work, do not
delegate further, and return decisions outside your role to the Orchestrator.
In a harness without these agents, follow the same sequence in one session:
plan open questions before implementing, then verify.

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
