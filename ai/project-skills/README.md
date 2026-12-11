# Project skills

Skills that only matter inside one project. They are versioned here but are not
in `ai/skills/` (linked globally as `~/.claude/skills` and `~/.agents/skills`),
so they stay out of the skill list of every other session.

Each one is symlinked into its project, as `.claude/skills/<name>` (Claude Code)
and `.agents/skills/<name>` (Codex, OpenCode), and hidden from that project's
git through `.git/info/exclude`:

| Skill | Project |
|-|-|
| `metrolist` | `~/Projects/metrolist` (xonha/metrolist, a fork: never commit the link) |
| `plunz` | `~/Plunz` (plu-nz/.github) |

To recreate the links on a new machine, run `ai/project-skills/link.sh`.
