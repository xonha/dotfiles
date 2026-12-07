# Agent Roles and Model Tiers

All software development, personal and work, uses one main agent, **Main**
(`main`), and four subagents: **Planner** (`planner`), **Reviewer**
(`reviwer`, spelled that way), **Executor** (`executor`) and **Utility**
(`utility`). Main is the session the user talks to; it calls each subagent
directly. Subagents never call each other, so every handoff goes through Main.
`ai/AGENTS.md` carries the binding rule for every coding agent; this document
explains it and records the model assignments.

Decided on 2026-12-03: every role ran on the Claude Team seat, in personal and
work projects alike. On 2026-12-05 Utility moved to the free
`opencode/deepseek-v4.1-flash-free#low` model as its real default, not a
failover, while a one-week pilot checks whether it holds quality; the other
roles stay on Claude. GPT-6 Luna remains a manual override for Utility if
DeepSeek fails or the free tier ends. The ChatGPT and OpenCode Go profiles
below are recorded alternatives, not configured. Also on 2026-12-03 a separate Orchestrator
(`main`) was removed and the Planner became the main agent. On 2026-12-04 the
Planner became a subagent that plans and analyses, and the main agent was
briefly named Dev; the same day it was renamed to Main (`main`), the same ID the
removed Orchestrator used but a different role. Main talks to the user, routes
the work, and never implements.

## Roles

| Display name | Agent ID | Kind | Owns |
|---|---|---|---|
| Main | `main` | Main (primary, default) | Talks to the user, answers straightforward questions, routes work, settles scope, shows previews of outward-facing actions, and holds the user's authorizations. Never implements. |
| Planner | `planner` | Subagent | Requirements, architecture, difficult diagnosis, cross-artifact analysis, and Spec Kit planning phases: `constitution`, `specify`, `clarify`, `plan`, `analyze`. Writes only planning documents (`spec.md`, `plan.md`, `tasks.md`); never implements. May propose parallel fronts and their dependency order. |
| Reviewer | `reviwer` | Subagent | Read-only substantive review of pull requests: reads the diff, classifies findings, drafts the review text, gives the verdict, including PR-review skills and `staff-review-run`. Never posts, approves, merges, or edits; returns a preview to Main. |
| Executor | `executor` | Subagent | Turns an agreed plan into tasks, implements changes, runs probes and reproductions, and verifies acceptance criteria: `tasks`, `implement`, `checklist`, `qa-run`. May recommend independent fronts and work its own once Main authorizes. Hands its state to Utility for shipping instead of committing or publishing. |
| Utility | `utility` | Subagent | Bounded tasks with clear inputs and outputs: broad searches, summaries, mechanical edits, `tldr-generate`, `agent-context-update`, `taskstoissues`, `ship-run`. Also authorized shipping (commit, push, pull request, CI follow-up), defined checks without fixing them, installs of built artifacts, and cleanup. |

The subagents return results to Main, which decides the next step. The user
can also address a subagent directly. Delegation never expands authorization:
a Utility task can prepare a commit, issue, or release, but any external action
still needs the same authorization as a direct request. Main's no-implementation
rule lives in its prompt, not in a permission, so its edit tools stay open.

## Routing

| Request | Route |
|---|---|
| Straightforward question or status check | Answer in `main` when the answer is at hand or takes a few small, read-only reads. |
| Broad or slow lookup (several branches, Lab or device state), long log, big diff other than a PR diff, summary, or mechanical edit, including during an investigation | `utility`. Main keeps only small, targeted reads. |
| Shipping: commit, push, pull request, CI follow-up, cleanup, installing a built artifact | `utility`, always; see Shipping. |
| Implementation with agreed requirements | `executor` directly; skip planning unless a material gap appears. |
| New feature with open requirements, architectural change, or difficult bug | `planner` analyses first; Main brings unresolved decisions to the user, then passes the agreed plan to `executor`. Probes and reproductions go to `executor`. |
| Pull request review (reading or judging the diff, findings, review text, verdict) | `reviwer`, never `utility`. Utility may only list the queue and fetch PR metadata. No fallback to `utility`, and no review by Main, when `reviwer` is unavailable: stop and report. Main previews the review and posts only with the user's authorization. |

For a full Spec Kit feature, the usual path is `specify` → `clarify` → `plan`
(all `planner`), then `tasks`, then `analyze` when the spec, plan, and tasks
need a consistency check. Once they agree, the Executor runs `implement` and
`qa-run`. A small change does not need every stage.

### Why delegate

Keeping every change in the Executor and Utility separates deciding from
doing: Main's conversation holds the analysis and decisions, and each
specialist works in a fresh context and returns only the result. Delegation
has a fixed cost (a new system prompt and task context), so Main still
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

### Parallel work

A plan can split into independent fronts that run at the same time without any
agent launching another. The Planner may propose a DAG of fronts, naming for
each one its prerequisites and dependencies, any shared interface contract, the
paths it writes exclusively, its acceptance checks, and the integration order
and owner. The Executor may identify and recommend fronts from the agreed plan,
report them to Main, and continue on its own independent front once Main
authorizes it; it never dispatches another agent.

Main decides how many fronts to run and may launch several Executor instances
directly, but only when a front has no dependency or blocker on another and the
fronts do not write to the same files. Main integrates the fronts in the plan's
order through the Executor and verifies their combined result before the usual
shipping. Contracts or shared files that are still undefined stay serial:
settle them in one front first, then fan out, and escalate a conflict instead
of guessing. This adds no permission: every subagent still returns to Main, and
no agent launches another.

Example: two fronts editing separate files can run in parallel; if both depend
on a new shared interface, settle that contract first, or keep it in one front,
before splitting.

### Shipping

Shipping always goes through the Utility agent, even when the Executor still
has the context:

1. The Executor finishes and hands off its state: branch, worktree, diff
   summary, checks run with results, and what it verified. It does not
   commit, push, or open pull requests.
2. The Utility agent searches for duplicate issues and pull requests and
   lists candidates with links and a one-line summary each. Main
   decides whether any is a duplicate.
3. The Utility agent drafts the commit message and pull request title and
   body under the project's rules (for example `unslop`, the `AI usage:`
   line, `fixes:`/`related to:`). Main approves or edits the text.
4. With the approved text and the user's authorization, the Utility agent
   runs the defined checks, commits, pushes, opens the pull request, and
   follows CI, reporting results and summarising any failing log.
5. The Utility agent stops and returns on a rebase conflict, a failing check,
   or anything off the script. Fixes go to the Executor.

### Escalation

1. If the Executor fails the same task twice with a concrete verification
   failure, or the fix would change the agreed design, Main sends the failed
   checks to the Planner, which diagnoses them and returns a revised approach;
   Main hands it back to the Executor. Agent
   models are fixed, so escalation moves the reasoning, not the
   implementation, to the stronger model.
2. If the Planner (or Main) is stuck on a hard problem, retry with `xhigh` reasoning
   before considering a larger model.

## Models

| Role | Model | Escalation |
|---|---|---|
| Main | Opus 5.5, `medium` | Opus 5.5, `high`, then `xhigh` |
| Planner | Opus 5.5, `high` | Opus 5.5, `xhigh` |
| Reviewer | Same as the Planner: Opus 5.5, `high` | Opus 5.5, `xhigh` |
| Executor | Sonnet 5.5, `medium` | Planner diagnoses; Executor retries |
| Utility | DeepSeek V4.1 Flash Free, `low` (OpenCode free tier, zero cost) | GPT-6 Luna, `low`, manual override; Sonnet 5.5 on Claude only if returning to the Team seat |

On 2026-12-04 Main moved from `high` to `medium` because it only routes and
judges reports; escalate it to `high` if its judgment fails. Main is the
longest session, so its input is resent most often on the most expensive
model. If the Team weekly limit stays a bottleneck, weaken Main or the
Planner before the Executor, because a weaker Executor causes more rework.

## Configuration

Model IDs depend on the harness, so the role definitions above stay
harness-neutral and each harness maps them:

| Role | OpenCode (`config/opencode/agents/`) | Claude Code (`ai/agents/`) |
|---|---|---|
| Main | `main.md`, `mode: primary` and `default_agent: main` in `config/opencode/opencode.json`, `claude-agent/opus#medium`, may call subagents | `main.md`, `model: opus`, `effort: medium`; start a session with `claude --agent main` |
| Planner | `planner.md`, `mode: subagent`, `claude-agent/opus#high`, subagents denied | `planner.md`, `model: opus`, `effort: high` |
| Reviewer | `reviwer.md`, `mode: subagent`, `claude-agent/opus#high`; default deny, so MCP and Code Mode tools are blocked; edits and subagents denied; shell limited to read-only `git`/`gh pr` commands (others ask) | `reviwer.md`, `model: opus`, `effort: high`, tools `Read, Grep, Glob, Bash` (Bash read-only by prompt only) |
| Executor | `executor.md`, `mode: subagent`, `claude-agent/sonnet#medium`, subagents denied | `executor.md`, `model: sonnet`, `effort: medium` |
| Utility | `utility.md`, `mode: subagent`, `opencode/deepseek-v4.1-flash-free#low` (manual override `openai/gpt-6-luna#low`), subagents denied | `utility.md`, `model: haiku`, `effort: low` |

In OpenCode, `claude-agent` is the provider backed by the Claude Team seat.
The agent shows under its ID (`main`); V2 has no separate display-name field.
The four subagents are `mode: subagent`, so they run only when Main launches
them through the `subagent` tool, and each denies launching further subagents:
routing stays with Main. Only `main` is selectable as the session agent. Main's
no-implementation rule is in its prompt; its edit permission stays open, so
the rule is behavioural. The built-in `build` and `plan` agents stay
disabled in `opencode.json`, as before.

In Claude Code, a plain session keeps the default model from
`~/.claude/settings.json` and follows the Main rules behaviourally through
`ai/AGENTS.md`; `claude --agent main` runs the session on Main's prompt and
model. Use `@planner`, `@reviwer`, `@executor` and `@utility` for delegated
work. Claude Code subagents cannot launch subagents, which matches the rule
that only Main delegates. The OpenCode and Claude Code prompts are duplicated
because the two frontmatter formats are incompatible; change both together.
Codex is not configured with these agents; it follows the same sequence within
one session.

## Alternatives (not configured)

Recorded in case Team quota or policy changes. Keep work code on approved
providers.

When the Claude Team quota is exhausted, use this as an operational fallback
in OpenCode, not an automatic failover: Main may explicitly select or hand off
the affected role to its listed ChatGPT model for the current task. Before
starting, verify that the model and variant are available and that the `openai`
provider has access and quota. Keep the existing defaults, role definitions,
and permissions unchanged; preserve the task's scope and authorizations.
Use this fallback only for personal work, or when policy approves that provider
for the work. Resume the normal Claude configuration once its quota works again.
This emergency path covers the roles still on Claude (Main, Planner, Reviewer,
Executor); Utility already runs on DeepSeek. If DeepSeek fails or its free tier
ends, switch Utility to `openai/gpt-6-luna#low` as a manual override, never an
automatic one. The OpenCode free tier is offered for a limited time and,
per its documentation, without retention or training on the data; the work
provider still needs company approval, so never send work code or data to an
unapproved provider. Main must explicitly pick an approved model for work
tasks.
In Codex CLI, these agent definitions remain unconfigured; follow the existing
single-session Codex workflow instead.

| Role | ChatGPT (personal Plus) | OpenCode Go |
|---|---|---|
| Main, Planner, Reviewer | `openai/gpt-6.2-sol#high` | `opencode-go/kimi-k3.1-pro` or `glm-5.3` at `high` |
| Executor | `openai/gpt-6.1-terra#medium`, escalate to Sol | `opencode-go/glm-5.3` |
| Utility | `openai/gpt-6-luna#low` | `opencode-go/deepseek-v4.1-flash` |

- Avoid Claude through OpenCode Zen (`opencode/claude-*`): it is billed per
  token while the Team seat already covers it.
- Exclude Go models with training enabled or without zero data retention from
  work code; see the [Go model catalog](https://opencode.ai/zen/go/v1/models).
- Reserve `xhigh`/`max`, Fable, and Astra for escalation.

## Pilot

1. Run Main on three representative requests: a simple question, a
   bounded utility task, and a feature that needs planning and execution.
   Check that it never edits code itself, picks the right agent, passes the
   verbatim request, avoids needless delegation, and reports only checks that
   ran.
2. Track Team quota for a week with Opus as the default session. If it runs
   out, trial the Planner at `medium` on the same requests and keep it only if
   analysis and handoff quality hold.
3. Confirm whether company policy allows the Team seat on personal projects;
   if not, switch personal sessions to the ChatGPT profile.

### DeepSeek Utility pilot (2026-12-05)

Run Utility on `opencode/deepseek-v4.1-flash-free#low` for one week of
observable use, starting with the first five representative tasks: a broad
search, a log summary, a check, and a mechanical edit (plus one more of any of
those kinds). Judge it on accuracy against sources and check results, respect
for scope and permissions, tool or quota errors, and how much rework it needs
compared with GPT-6 Luna. Record the observations in the handoffs and
reassess at the end of the week. No automation: no cron, diary, or posts. The
pilot makes no external actions beyond what each task already authorizes, so
the approval gate stays unchanged. This is not an automatic fallback, and for
work Main must explicitly choose a provider the company approves.
