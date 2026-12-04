# Agent Roles and Model Tiers

All software development, personal and work, uses three agent roles. The
session the user talks to is the **Planner** (`planner`); it analyses,
proposes, and calls the **Executor** and **Utility** agents for all work.
`ai/AGENTS.md` carries the binding rule for every coding agent; this document
explains it and records the model assignments.

Decided on 2026-12-03: every role runs on the Claude Team seat, in personal and
work projects alike. The ChatGPT and OpenCode Go profiles below are recorded
alternatives, not configured. Also on 2026-12-03 the separate Orchestrator
(`main`) was removed: the Planner talks to the user and routes the work, and
never implements.

## Roles

| Display name | Agent ID | Owns |
|---|---|---|
| Planner | `planner` | Talks to the user, answers straightforward questions, and owns requirements, architecture, difficult diagnosis, cross-artifact analysis, and substantive review: `constitution`, `specify`, `clarify`, `plan`, `analyze`, `staff-review-run`. Never writes code or implements; writes only planning documents and delegates every implementation and task. |
| Executor | `executor` | Turns an agreed plan into tasks, implements changes, runs probes and reproductions, and verifies acceptance criteria: `tasks`, `implement`, `checklist`, `qa-run`. Hands its state to the Utility agent for shipping instead of committing or publishing. |
| Utility | `utility` | Bounded tasks with clear inputs and outputs: broad searches, summaries, mechanical edits, `tldr-generate`, `agent-context-update`, `taskstoissues`, `ship-run`. Also shipping (commit, push, pull request, CI follow-up), defined checks without fixing them, installs of built artifacts, and cleanup. |

The Executor and Utility return results to the Planner, which decides the
next step. The user can also address one directly. Delegation never expands
authorization: a Utility task can prepare a commit, issue, or release, but any
external action still needs the same authorization as a direct request.

## Routing

| Request | Route |
|---|---|
| Straightforward question or status check | Answer in `planner` when the answer is at hand or takes a few small, read-only reads. |
| Broad or slow lookup (several branches, Lab or device state), long log, big diff, summary, or mechanical edit, including during a Planner investigation | `utility`. The Planner keeps only small, targeted reads. |
| Shipping: commit, push, pull request, CI follow-up, cleanup, installing a built artifact | `utility`, always; see Shipping. |
| Implementation with agreed requirements | `executor` directly; skip planning unless a material gap appears. |
| New feature with open requirements, architectural change, or difficult bug | Planner analyses first, brings unresolved decisions to the user, then passes the agreed plan to `executor`. Probes and reproductions also go to `executor`. |
| Substantive final review | `planner`, with the diff, acceptance criteria, and verification results. |

For a full Spec Kit feature, the usual path is `specify` → `clarify` → `plan`,
then `tasks`, then `analyze` when the spec, plan, and tasks need a consistency
check. Once they agree, the Executor runs `implement` and `qa-run`. A small
change does not need every stage.

### Why delegate

Keeping every change in the Executor and Utility separates deciding from
doing: the Planner's conversation holds the analysis and decisions, and each
specialist works in a fresh context and returns only the result. Delegation
has a fixed cost (a new system prompt and task context), so the Planner still
does small read-only lookups itself.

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

### Shipping

Shipping always goes through the Utility agent, even when the Executor still
has the context:

1. The Executor finishes and hands off its state: branch, worktree, diff
   summary, checks run with results, and what it verified. It does not
   commit, push, or open pull requests.
2. The Utility agent searches for duplicate issues and pull requests and
   lists candidates with links and a one-line summary each. The Planner
   decides whether any is a duplicate.
3. The Utility agent drafts the commit message and pull request title and
   body under the project's rules (for example `unslop`, the `AI usage:`
   line, `fixes:`/`related to:`). The Planner approves or edits the text.
4. With the approved text and the user's authorization, the Utility agent
   runs the defined checks, commits, pushes, opens the pull request, and
   follows CI, reporting results and summarising any failing log.
5. The Utility agent stops and returns on a rebase conflict, a failing check,
   or anything off the script. Fixes go to the Executor.

### Escalation

1. If the Executor fails the same task twice with a concrete verification
   failure, or the fix would change the agreed design, the Planner diagnoses
   the failed checks and hands a revised approach back to the Executor. Agent
   models are fixed, so escalation moves the reasoning, not the
   implementation, to the stronger model.
2. If the Planner is stuck on a hard problem, retry with `xhigh` reasoning
   before considering a larger model.

## Models

| Role | Model | Escalation |
|---|---|---|
| Planner | Opus 5.5, `high` | Opus 5.5, `xhigh` |
| Executor | Sonnet 5.5, `medium` | Planner diagnoses; Executor retries |
| Utility | Haiku 5.5, `low` | Sonnet 5.5 |

The Planner is now the longest session, so its input is resent most often on
the most expensive model. If the Team weekly limit becomes the bottleneck,
trial the Planner at `medium` for conversation and routing before weakening
the Executor, because a weaker Executor causes more rework.

## Configuration

Model IDs depend on the harness, so the role definitions above stay
harness-neutral and each harness maps them:

| Role | OpenCode (`config/opencode/agents/`) | Claude Code (`ai/agents/`) |
|---|---|---|
| Planner | `planner.md`, primary and `default_agent`, `claude-agent/opus#high`, may call subagents | `planner.md`, `model: opus`, `effort: high`; start a session with `claude --agent planner` |
| Executor | `executor.md`, `claude-agent/sonnet#medium`, subagents denied | `executor.md`, `model: sonnet`, `effort: medium` |
| Utility | `utility.md`, `claude-agent/haiku#low`, subagents denied | `utility.md`, `model: haiku`, `effort: low` |

In OpenCode, `claude-agent` is the provider backed by the Claude Team seat.
The Executor and Utility cannot launch further subagents, so routing stays
with the Planner. They use `mode: all`: the Planner calls them as subagents,
and you can also select one directly with `/agents`, Ctrl+X then A, or
Shift+Tab, or start a session with `opencode --agent executor`. The Planner's
no-implementation rule is in its prompt; its edit permission stays open so it
can write planning documents.

In Claude Code, a plain session keeps the default model from
`~/.claude/settings.json` and follows the Planner rule behaviourally through
`ai/AGENTS.md`; `claude --agent planner` runs the session on the Planner's
prompt and model. Use `@executor` and `@utility` for delegated work.
Subagents cannot launch subagents there, so `@planner` returns a plan instead
of delegating. The OpenCode and Claude Code prompts are duplicated because the
two frontmatter formats are incompatible; change both together. Codex is not
configured with these agents; it follows the same sequence within one
session.

## Alternatives (not configured)

Recorded in case Team quota or policy changes. Keep work code on approved
providers.

| Role | ChatGPT (personal Plus) | OpenCode Go |
|---|---|---|
| Planner | `openai/gpt-6.2-sol#high` | `opencode-go/kimi-k3.1-pro` or `glm-5.3` at `high` |
| Executor | `openai/gpt-6.1-terra#medium`, escalate to Sol | `opencode-go/glm-5.3` |
| Utility | `openai/gpt-6-luna#low` | `opencode-go/deepseek-v4.1-flash` |

- Avoid Claude through OpenCode Zen (`opencode/claude-*`): it is billed per
  token while the Team seat already covers it.
- Exclude Go models with training enabled or without zero data retention from
  work code; see the [Go model catalog](https://opencode.ai/zen/go/v1/models).
- Reserve `xhigh`/`max`, Fable, and Astra for escalation.

## Pilot

1. Run the Planner on three representative requests: a simple question, a
   bounded utility task, and a feature that needs planning and execution.
   Check that it never edits code itself, picks the right agent, passes the
   verbatim request, avoids needless delegation, and reports only checks that
   ran.
2. Track Team quota for a week with Opus as the default session. If it runs
   out, trial the Planner at `medium` on the same requests and keep it only if
   analysis and handoff quality hold.
3. Confirm whether company policy allows the Team seat on personal projects;
   if not, switch personal sessions to the ChatGPT profile.
