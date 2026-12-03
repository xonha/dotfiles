# Agent Roles and Model Tiers

All software development, personal and work, uses four agent roles. The
session the user talks to is the **Orchestrator** (`main`); it calls the
**Planner**, **Executor**, and **Utility** agents when their work is needed.
`ai/AGENTS.md` carries the binding rule for every coding agent; this document
explains it and records the model assignments.

Decided on 2026-12-03: every role runs on the Claude Team seat, in personal and
work projects alike. The ChatGPT and OpenCode Go profiles below are recorded
alternatives, not configured.

## Roles

| Display name | Agent ID | Owns |
|---|---|---|
| Orchestrator | `main` | Understands the request, answers straightforward questions, asks for decisions that affect scope, routes work, and reports the outcome. Does not implement. |
| Planner | `planner` | Requirements, architecture, difficult diagnosis, cross-artifact analysis, and substantive review: `constitution`, `specify`, `clarify`, `plan`, `analyze`, `staff-review-run`. |
| Executor | `executor` | Turns an agreed plan into tasks, implements changes, and verifies acceptance criteria: `tasks`, `implement`, `checklist`, `qa-run`. |
| Utility | `utility` | Bounded tasks with clear inputs and outputs: broad searches, summaries, mechanical edits, `tldr-generate`, `agent-context-update`, `taskstoissues`, `ship-run`. |

Specialists return results to the Orchestrator, which decides the next step.
The user can also address a specialist directly, for example to iterate on a
plan. Delegation never expands authorization: a Utility task can prepare a
commit, issue, or release, but any external action still needs the same
authorization as a direct request.

## Routing

| Request | Route |
|---|---|
| Straightforward question or status check | Answer in `main` when the answer is at hand or takes a few small reads. |
| Broad lookup, long log, big diff, summary, or mechanical edit | `utility`. |
| Implementation with agreed requirements | `executor` directly; skip planning unless a material gap appears. |
| New feature with open requirements, architectural change, or difficult bug | `planner` first. Bring unresolved decisions back to the user, then pass the agreed plan to `executor`. |
| Substantive final review | `planner`, with the diff, acceptance criteria, and verification results. |

For a full Spec Kit feature, the usual path is `specify` → `clarify` → `plan`,
then `tasks`, then `analyze` when the spec, plan, and tasks need a consistency
check. Once they agree, the Executor runs `implement` and `qa-run`. A small
change does not need every stage.

### Why delegate

The main gain of a subagent is context isolation: it works in a fresh context
and returns only the result, so the Orchestrator's conversation stays short.
Delegation also has a fixed cost (a new system prompt and task context). So
`main` does small reads itself and delegates when the work would flood its
context or needs a different level of reasoning.

### Handoffs

- **Send:** the user's request verbatim, then the goal, scope, constraints,
  acceptance criteria, relevant file paths, and limits on writes or external
  actions. The verbatim request guards against requirements lost in a
  summary.
- **Return:** the outcome, files changed, checks run with their results, and
  any blockers or decisions needed.
- **Keep durable context in the project:** reference `spec.md`, `plan.md`,
  `tasks.md`, and verification results instead of restating them, so the next
  agent does not depend on the chat.

### Escalation

1. A routing or requirements decision outside `main`'s remit goes to the
   Planner. Bring it to the user only if it needs their input.
2. If the Executor fails the same task twice with a concrete verification
   failure, or the fix would change the agreed design, send the failed checks
   to the Planner for diagnosis and hand its revised approach back to the
   Executor. Agent models are fixed, so escalation moves the reasoning, not the
   implementation, to the stronger model.
3. If the Planner is stuck on a hard problem, retry with `xhigh` reasoning
   before considering a larger model.

## Models

| Role | Model | Escalation |
|---|---|---|
| Orchestrator | Sonnet 5.5, `low` | Trial Haiku 5.5 if Team quota runs short; keep Sonnet if Haiku misroutes or drops constraints. |
| Planner | Opus 5.5, `high` | Opus 5.5, `xhigh` |
| Executor | Sonnet 5.5, `medium` | Planner diagnoses; Executor retries |
| Utility | Haiku 5.5, `low` | Sonnet 5.5 |

The Orchestrator sits one tier below the Executor, not two. It is the longest
session, so its input is resent most often, which favours a cheap model; a
misroute, however, costs a whole round of rework. If the Team weekly limit
becomes the bottleneck, move `main` to Haiku first rather than weakening the
Executor, because a weaker Executor causes more rework.

Effort is fixed per agent. The Planner runs at `high` for every phase; split
out a lighter planning agent only if the pilot shows `specify` and `clarify`
spending noticeably.

## Configuration

Model IDs depend on the harness, so the role definitions above stay
harness-neutral and each harness maps them:

| Role | OpenCode (`config/opencode/agents/`) | Claude Code (`ai/agents/`) |
|---|---|---|
| Orchestrator | `main.md`, primary and `default_agent`, `claude-agent/sonnet#low`, file edits denied | Session default in `~/.claude/settings.json`: `model: sonnet`, Sonnet effort `low` |
| Planner | `planner.md`, `claude-agent/opus#high` | `planner.md`, `model: opus`, `effort: high` |
| Executor | `executor.md`, `claude-agent/sonnet#medium` | `executor.md`, `model: sonnet`, `effort: medium` |
| Utility | `utility.md`, `claude-agent/haiku#low` | `utility.md`, `model: haiku`, `effort: low` |

In OpenCode, `claude-agent` is the provider backed by the Claude Team seat.
The specialists cannot launch further subagents, so routing stays with `main`.
In OpenCode they use `mode: all`: `main` calls them as subagents, and you can
also select one directly with `/agents`, Ctrl+X then A, or Shift+Tab, or start
a session with `opencode --agent planner`. In Claude Code, use `@planner`,
`@executor`, `@utility` (or `@agent-planner`) for one task, and
`claude --agent planner` for a whole session.
The OpenCode and Claude Code specialist prompts are duplicated because the two
frontmatter formats are incompatible; change both together.

Claude Code's main session keeps its default system prompt and edit tools, so
the Orchestrator rule there is behavioural, enforced by `ai/AGENTS.md`. Codex is
not configured with these agents; it follows the same sequence within one
session.

## Alternatives (not configured)

Recorded in case Team quota or policy changes. Keep work code on approved
providers.

| Role | ChatGPT (personal Plus) | OpenCode Go |
|---|---|---|
| Orchestrator | `openai/gpt-6.1-terra#low` | `opencode-go/glm-5.3-flash` |
| Planner | `openai/gpt-6.2-sol#high` | `opencode-go/kimi-k3.1-pro` or `glm-5.3` at `high` |
| Executor | `openai/gpt-6.1-terra#medium`, escalate to Sol | `opencode-go/glm-5.3` |
| Utility | `openai/gpt-6-luna#low` | `opencode-go/deepseek-v4.1-flash` |

- Avoid Claude through OpenCode Zen (`opencode/claude-*`): it is billed per
  token while the Team seat already covers it.
- Exclude Go models with training enabled or without zero data retention from
  work code; see the [Go model catalog](https://opencode.ai/zen/go/v1/models).
- Reserve `xhigh`/`max`, Fable, and Astra for escalation.

## Pilot

1. Run `main` on three representative requests: a simple question, a bounded
   utility task, and a feature that needs planning and execution. Check that it
   picks the right role, passes the verbatim request, avoids needless
   delegation, and reports only checks that ran.
2. Track Team quota for a week. If it runs out, trial Haiku as `main` on the
   same requests and keep it only if handoff quality holds.
3. Confirm whether company policy allows the Team seat on personal projects;
   if not, switch personal sessions to the ChatGPT profile.
