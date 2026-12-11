# Agent Roles and Model Tiers

All software development, personal and work, runs through a main agent and
four subagents: **Planner** (`planner`), **Reviewer** (`reviwer`, spelled that
way), **Executor** (`executor`) and **Utility** (`utility`). The main agent
plans and reviews inline by default and calls Planner and Reviewer only for
parallel work. Four main agents share one
prompt: **Claude** (`claude`), **Codex** (`codex`), **OpenCode** (`OpenCode`),
and **Hybrid** (`hybrid`, the OpenCode default). The main agent is the
session the user talks to and calls each
subagent directly. Subagents never call each other, so every handoff goes
through the main agent. Changes to this dotfiles repository and operations on
the Bazzite host are done by the main agent itself, following the `dotfiles`
and `bazzite` skills. `ai/AGENTS.md` carries the binding rule for every
coding agent; this document explains it and records the model assignments.

Decided on 2026-12-03: every role ran on the Claude Team seat, in personal and
work projects alike. Utility ran on free OpenCode Zen models (DeepSeek V4.1
Flash Free, then Big Pickle) from 2026-12-05 until 2026-12-08. Also on
2026-12-03 a separate Orchestrator (`main`) was removed and the Planner became
the main agent. On 2026-12-04 the Planner became a subagent that plans and
analyses, and the main agent was briefly named Dev; the same day it was
renamed to Main (`main`), the same ID the removed Orchestrator used but a
different role. The main agent talks to the user, routes the work, and never
implements. On 2026-12-07 Main was renamed to Claude (`claude`); Codex
(`codex`) was added as a second main agent with the same prompt on
`openai/gpt-6.2-sol#medium`, also the fallback when the Claude quota runs out.
On 2026-12-08 each main agent got its own provider chain: under `claude`
every subagent runs on Anthropic, Utility on Haiku; under `codex` every
subagent runs on OpenAI. There is one set of subagent IDs; the
`provider_chain` plugin picks the model from the calling main agent.
On 2026-12-08 the built-in `build` agent was enabled again, outside the
provider chain (it keeps the global model `claude-agent/sonnet`), and two
agents were added: `dotfiles`, first a primary agent that implemented this
repository's dotfiles changes itself, and `bazzite`, a subagent for Bazzite host operations. The same
day the plugin was fixed so a session switched between `claude` and `codex`
follows its current agent instead of the first one it saw. Later that day the
built-in `build` agent was disabled and replaced by a custom primary agent
`main` that works exactly like it (same permissions, no model override, no
system prompt, same color), since OpenCode has no display-name field to rename
it; the built-in `plan` agent was hidden. This `main` is a different role from
the Main agent removed earlier in this history (now `claude`). Later on
2026-12-08 `dotfiles` moved from primary agent to subagent: the main agents
(`claude`, `codex`) call it for changes to this repository, it runs on Opus
`medium` under `claude` and GPT-6.2 Sol `medium` under `codex`, it never
commits or pushes, and it cannot call `bazzite` (it reports host operations
back to the main agent). The exception to the main agent never implementing
was dropped. The `main` agent color changed to `#89B4FA`.
On 2026-12-09 `OpenCode` was added as a third main agent with its own
`opencode-go` chain. The default was still `claude` at that point.
On 2026-12-09 `hybrid` was added as a fourth main agent, also on
`opencode-go/glm-5.4#high`, with the first chain that mixes providers: `planner`
and `reviwer` run on Anthropic (Opus `high`), because those roles need the
stronger coding models, and the main agent, `executor` and `dotfiles` run on
GLM-5.4 `high`, `utility` on GLM-5.3 Flash `low` and `bazzite` on MiniMax M4
`medium`, all through OpenCode Go. The user also decided that day that the
hybrid chain is valid for work projects; each provider it uses still has to be
approved by the company for that code, and no approval is recorded here. It
exists in OpenCode only, since Claude Code runs only Anthropic models, where
`hybrid` would be the same as `claude`. Later that day OpenCode switched the
default to `hybrid` and disabled the old custom `main`; the built-in `build`
stayed disabled and `claude` remained selectable. Claude Code's default was
unchanged. The `hybrid` main agent later moved to Opus 5.5 `medium` without
changing the subagent routes. On 2026-12-10 `dotfiles` moved to the same tier
as `bazzite`: Sonnet 5.5 `medium` under `claude` and GPT-6.1 Terra `medium`
under `codex`; its `OpenCode` model stayed on GLM-5.4 `high`. Under
`hybrid`, `dotfiles` runs on GPT-6.1 Terra `medium` (OpenAI), like `executor`
and `bazzite`.
On 2026-12-10 `hybrid` also moved its non-Anthropic roles from OpenCode Go to
OpenAI: `executor`, `dotfiles` and `bazzite` on GPT-6.1 Terra `medium` and
`utility` on GPT-6 Luna `low`, the same models as `codex`. `planner`,
`reviwer` and the main agent stay on Anthropic. The `hybrid` Executor quota
fallback to Sonnet on `provider.go-limit` existed only for OpenCode Go and
was removed; a provider or quota failure under `hybrid` now stops and
reports like in the other chains.
On 2026-12-11 the main agent moved to Opus 5.5 `high` under `claude` and
`hybrid`; `codex` and `OpenCode` kept their models. Planner and Reviewer became
shared with the main agent: it plans and reviews inline by default, and the
`planner` and `reviwer` subagents remain but are called only for parallel plan
or review actions (several pull requests reviewed at once, independent
planning fronts) or when the user asks. The `dotfiles` and `bazzite` subagents
were removed from Claude Code, OpenCode and the `provider_chain` plugin; only
their skills remain. The main agent now makes dotfiles changes and Bazzite host
operations itself, an explicit exception to its no-implementation rule limited
to those two scopes (everything else still goes to `executor`). Mutating host
actions still need the user's authorization. Later the same day the main
agent was allowed to commit and push this dotfiles repository itself, straight
to `main`, when the user asks: handing a one-commit change to `utility` costs a
cold subagent start (tens of thousands of tokens) for two `git` commands.
Replanning after two Executor failures is now done by the main agent, and pull
request review no longer stops when `reviwer` is unavailable, since the main
agent reviews itself; `utility` still never judges a diff.

## Roles

| Display name | Agent ID | Kind | Owns |
|---|---|---|---|
| Claude | `claude` | The main agent (primary) | Talks to the user, answers straightforward questions, plans and reviews inline, routes work, settles scope, shows previews of outward-facing actions, and holds the user's authorizations. Does not implement, except dotfiles changes and Bazzite host operations, which it does itself per the `dotfiles` and `bazzite` skills. |
| Codex | `codex` | The main agent (primary) | Same role and prompt as Claude on GPT-6.2 Sol, with its subagents on OpenAI; used when the Claude quota runs out or for a second opinion. |
| OpenCode | `OpenCode` | The main agent (primary) | Same role and prompt as Claude and Codex, on GLM-5.3 with its subagents on OpenCode Go. |
| Hybrid | `hybrid` | The main agent (primary, OpenCode default) | Same role and prompt as Claude, Codex and OpenCode, on Opus 5.5 `high` with `planner` and `reviwer` on Anthropic and the other subagents on OpenAI. OpenCode only. |
| Planner | `planner` | Subagent | For parallel planning fronts only (the main agent plans inline otherwise). Requirements, architecture, difficult diagnosis, cross-artifact analysis, and Spec Kit planning phases: `constitution`, `specify`, `clarify`, `plan`, `analyze`. Writes only planning documents (`spec.md`, `plan.md`, `tasks.md`); never implements. May propose parallel fronts and their dependency order. |
| Reviewer | `reviwer` | Subagent | For parallel reviews only (the main agent reviews inline otherwise). Read-only substantive review of pull requests: reads the diff, classifies findings, drafts the review text, gives the verdict, including PR-review skills and `staff-review-run`. Never posts, approves, merges, or edits; returns a preview to the main agent. |
| Executor | `executor` | Subagent | Turns an agreed plan into tasks, implements changes, runs probes and reproductions, and verifies acceptance criteria: `tasks`, `implement`, `checklist`, `qa-run`. May recommend independent fronts and work its own once the main agent authorizes. Hands its state to Utility for shipping instead of committing or publishing. |
| Utility | `utility` | Subagent | Bounded tasks with clear inputs and outputs: broad searches, summaries, mechanical edits, `tldr-generate`, `agent-context-update`, `taskstoissues`, `ship-run`. Also authorized shipping (commit, push, pull request, CI follow-up), defined checks without fixing them, installs of built artifacts, and cleanup. |

The subagents return results to the main agent, which decides the next step. The user
can also address a subagent directly. Delegation never expands authorization:
a Utility task can prepare a commit, issue, or release, but any external action
still needs the same authorization as a direct request. The main agent's no-implementation
rule, and its dotfiles and Bazzite exception, live in its prompt, not in a permission, so its edit tools stay open.

## Routing

| Request | Route |
|---|---|
| Straightforward question or status check | Answer in the main agent when the answer is at hand or takes a few small, read-only reads. |
| Change to this dotfiles repository, or Bazzite host operation | The main agent itself, per the `dotfiles` and `bazzite` skills; commits and pushes this repository itself, straight to `main`, when the user asks. Mutating or destructive host actions need the user's authorization. |
| Broad or slow lookup (several branches, Lab or device state), long log, big diff other than a PR diff, summary, or mechanical edit, including during an investigation | `utility`. The main agent keeps only small, targeted reads. |
| Shipping: commit, push, pull request, CI follow-up, cleanup, installing a built artifact | `utility`, always; see Shipping. |
| Implementation with agreed requirements | `executor` directly; skip planning unless a material gap appears. |
| New feature with open requirements, architectural change, or difficult bug | The main agent plans inline, brings unresolved decisions to the user, then passes the agreed plan to `executor`. `planner` only for independent planning fronts that run in parallel. Probes and reproductions go to `executor`. |
| Pull request review (reading or judging the diff, findings, review text, verdict) | The main agent reviews inline. `reviwer` only when several reviews run in parallel (or the user asks). Never `utility`, which may only list the queue and fetch PR metadata. The main agent previews the review and posts only with the user's authorization. |

For a full Spec Kit feature, the usual path is `specify` → `clarify` → `plan`
(all by the main agent, or `planner` for parallel fronts), then `tasks`, then `analyze` when the spec, plan, and tasks
need a consistency check. Once they agree, the Executor runs `implement` and
`qa-run`. A small change does not need every stage.

### Why delegate

Keeping every change in the Executor and Utility separates deciding from
doing: the main agent's conversation holds the analysis and decisions, and
each specialist works in a fresh context and returns only the result.
Delegation has a fixed cost (a new system prompt and task context), so the
main agent still does small read-only lookups itself.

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
report them to the main agent, and continue on its own independent front once the main agent
authorizes it; it never dispatches another agent.

The main agent decides how many fronts to run and may launch several Executor instances
directly, but only when a front has no dependency or blocker on another and the
fronts do not write to the same files. The main agent integrates the fronts in the plan's
order through the Executor and verifies their combined result before the usual
shipping. Contracts or shared files that are still undefined stay serial:
settle them in one front first, then fan out, and escalate a conflict instead
of guessing. This adds no permission: every subagent still returns to the main agent, and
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
   lists candidates with links and a one-line summary each. The main agent
   decides whether any is a duplicate.
3. The Utility agent drafts the commit message and pull request title and
   body under the project's rules (for example `unslop`, the `AI usage:`
   line, `fixes:`/`related to:`). The main agent approves or edits the text.
4. With the approved text and the user's authorization, the Utility agent
   runs the defined checks, commits, pushes, opens the pull request, and
   follows CI, reporting results and summarising any failing log.
5. The Utility agent stops and returns on a rebase conflict, a failing check,
   or anything off the script. Fixes go to the Executor.

### Escalation

1. If the Executor fails the same task twice with a concrete verification
   failure, or the fix would change the agreed design, the main agent replans
   from the failed checks (or calls the Planner when the replanning splits into
   parallel fronts) and hands the revised approach back to the Executor. Agent
   models are fixed per chain, so escalation moves the reasoning, not the
   implementation, to the stronger model.
2. If the Planner (or the main agent) is stuck on a hard problem, try a
   higher reasoning variant if the current model has one. If already at the
   highest variant, report the blocker before considering a model change.

In the `hybrid` chain the first step moves the reasoning to Opus, the
stronger model of the chain, while implementation stays on GPT-6.1 Terra. For
the second step, Planner and Reviewer escalate from Opus `high` to `xhigh`, the
main agent from Opus `high` to `xhigh`, and Executor
from Terra `medium` to `high`. Utility has no escalation. A
subagent is escalated by passing `model` on that one call, for example
`claude-agent/opus#xhigh`; the plugin keeps it because its provider is in the
chain.

## Models

Subagents run on the provider of the main agent that launched them; under
`hybrid`, on one of its two providers per role (Anthropic or OpenAI).

| Role | `claude` chain (Anthropic) | `codex` chain (OpenAI) | `OpenCode` chain (OpenCode Go) | `hybrid` chain (Anthropic and OpenAI) | Escalation |
|---|---|---|---|---|---|
| Main agent | Opus 5.5, `high` | GPT-6.2 Sol, `medium` | GLM-5.3, `high` | Opus 5.5, `high` | Opus: `xhigh`; Sol: `high`; OpenCode: GLM-5.4 `max` |
| Planner | Opus 5.5, `high` | GPT-6.2 Sol, `high` | GLM-5.4, `high` | Opus 5.5, `high` | Opus/Sol: `xhigh`; GLM: `max` |
| Reviewer | Opus 5.5, `high` | GPT-6.2 Sol, `high` | GLM-5.4, `high` | Opus 5.5, `high` | Opus/Sol: `xhigh`; GLM: `max` |
| Executor | Sonnet 5.5, `medium` | GPT-6.1 Terra, `medium` | MiniMax M4, `medium` | GPT-6.1 Terra, `medium` | Planner diagnoses; Executor retries |
| Utility | Haiku (`claude-agent/haiku#low` alias), `low` | GPT-6 Luna, `low` | GLM-5.3 Flash, `low` | GPT-6 Luna, `low` | none |

These tiers match roles, not guaranteed model quality across providers.

Under `hybrid` the Planner and Reviewer already run on the chain's strongest
model; only their reasoning variant can go higher.

On 2026-12-04 Main moved from `high` to `medium` because it only routed and
judged reports. On 2026-12-11 it moved back to `high` under `claude` and
`hybrid` because it now also plans, reviews and handles dotfiles and Bazzite
work itself. The main agent is the
longest session, so its input is resent most often on the most expensive
model. If the Team weekly limit stays a bottleneck, weaken the main agent or the
Planner before the Executor, because a weaker Executor causes more rework.

## Configuration

Model IDs depend on the harness, so the role definitions above stay
harness-neutral and each harness maps them:

| Role | OpenCode (`config/opencode/agents/`) | Claude Code (`ai/agents/`) |
|---|---|---|
| Claude | `claude.md`, selectable `mode: primary`, `claude-agent/opus#high`, may call subagents | `claude.md`, `model: opus`, `effort: high`; start a session with `claude --agent claude` |
| Codex | `codex.md`, `mode: primary`, `openai/gpt-6.2-sol#medium`, `color: "#74C7EC"`, may call subagents; its subagents run on OpenAI | not configured: Claude Code runs only Anthropic models |
| OpenCode | `opencode.md`, `name: OpenCode`, `mode: primary`, `opencode-go/glm-5.3#high`, `color: "#F5C2E7"`, may call subagents; its subagents run on OpenCode Go | not configured |
| Hybrid | `hybrid.md`, `mode: primary`, `default_agent: hybrid` in `config/opencode/opencode.json`, `claude-agent/opus#high`, `color: "#A6E3A1"`, may call subagents; its subagents run on Anthropic or OpenAI per role | not configured: Claude Code runs only Anthropic models, where `hybrid` would be the same as `claude` |
| Planner | `planner.md`, `mode: subagent`, `claude-agent/opus#high`, subagents denied | `planner.md`, `model: opus`, `effort: high` |
| Reviewer | `reviwer.md`, `mode: subagent`, `claude-agent/opus#high`; default deny, so MCP and Code Mode tools are blocked; edits and subagents denied; shell limited to read-only `git`/`gh pr` commands (others ask) | `reviwer.md`, `model: opus`, `effort: high`, tools `Read, Grep, Glob, Bash` (Bash read-only by prompt only) |
| Executor | `executor.md`, `mode: subagent`, `claude-agent/sonnet#medium`, subagents denied | `executor.md`, `model: sonnet`, `effort: medium` |
| Utility | `utility.md`, `mode: subagent`, `claude-agent/haiku#low`, subagents denied | `utility.md`, `model: haiku`, `effort: low` |

The shared subagent files hold the `claude` chain. For all four chains, the
plugin
`config/opencode/plugins/provider_chain` (loaded from
`~/.config/opencode/plugins/provider_chain`) sets the `subagent` call's
`model` from the chain mapping unless the caller supplied a model from a
provider of that chain (`claude-agent` or `openai` under `hybrid`).
Unmapped subagents keep a configured in-chain model or use
the main agent's model. The guard refuses requests outside the chain's exact
provider IDs: `claude-agent`, `openai`, or `opencode-go` for the
single-provider chains, and `claude-agent` plus `openai` for `hybrid`.
Without the plugin the shared subagent files still use `claude-agent`;
do not use the Codex, OpenCode or Hybrid chain without the active plugin.

In OpenCode, `claude-agent` is the provider backed by the Claude Team seat.
The V2 agent selector displays IDs, not a separate label. The explicit
case-sensitive ID `OpenCode` keeps that spelling in `/agents` alongside
`claude`, `codex` and `hybrid`. The four subagents are
`mode: subagent`, so they run only when the main agent launches them through
the `subagent` tool, and each denies launching further subagents: routing
stays with the main agent. The main agents' no-implementation rule, and its
dotfiles and Bazzite exception, are in their prompt; their edit permission
stays open, so the rule is behavioural. The
built-in `explore` subagent has its shell denied in `opencode.json` except
read-only `git status/log/show/diff` and `ls`, so it cannot reach a mutating
command through it. The main-agent body is byte-identical in
`config/opencode/agents/{claude,codex,opencode,hybrid}.md` and
`ai/agents/claude.md`; change them together. `opencode.json` disables both
the built-in `build` and its former custom replacement `main`. `hybrid` is
the default for sessions that have not selected an agent; changing the default
does not replace the agent stored on an existing session. The built-in `plan`
agent is hidden (`hidden: true`), not disabled.

In Claude Code, a plain session keeps the default model from
`~/.claude/settings.json` and follows the main-agent rules behaviourally through
`ai/AGENTS.md`; `claude --agent claude` runs the session on the main agent's
prompt and model. Use `@planner`, `@reviwer`, `@executor` and `@utility` for delegated
work. Claude Code subagents cannot launch subagents, which matches the rule
that only the main agent delegates. The OpenCode and Claude Code prompts are duplicated
because the two frontmatter formats are incompatible; change both together.
Codex CLI (the separate OpenAI tool, not the `codex` OpenCode agent) is not
configured with these agents; it follows the same sequence within one session.

## Fallback and alternatives

Keep work code on approved providers.

When a provider or quota is unavailable, stop and report, in every chain. There
is no automatic fallback and no automatic chain change (the 2026-12-09
`hybrid` Executor fallback was removed on 2026-12-10).

Only with the user's approval, start a new session on another main agent and
its matching provider. Verify access and quota before relying on that chain.
In an existing OpenCode session, agent and model are separate selections:
changing the agent alone can leave a model that the guard will reject. There
is no replacement by `general`; PR review is done by the main agent, or by the
reviewer of the selected chain for parallel reviews. In Codex CLI, these agent definitions remain
unconfigured; follow the existing single-session Codex workflow instead.

- Avoid Claude through OpenCode Zen (`opencode/claude-*`) and the `anthropic`
  provider: they are billed per token while the Team seat already covers it,
  and the provider guard blocks them.
- The OpenCode chain maps planner and reviwer to
  `opencode-go/glm-5.4#high`, executor to
  `opencode-go/minimax-m4#medium`, and utility to
  `opencode-go/glm-5.3-flash#low`; none of them needs the **Global** region
  setting. The [Go privacy table](https://opencode.ai/docs/go#privacy) lists
  the retention per Go model. Neither retention nor region settings replace
  company approval for the provider or model.
- The hybrid chain maps planner and reviwer to `claude-agent/opus#high`,
  executor to `openai/gpt-6.1-terra#medium`, and utility
  to `openai/gpt-6-luna#low`. It is valid for work projects (user's decision,
  2026-12-09), on the condition that work code stays on a company-approved
  provider: both `claude-agent` and `openai` have to be approved for that
  code before it is used there. No approval is recorded here.

## Pilot

The OpenCode primary uses text-only GLM-5.3 `high` for this pilot. Select
`opencode-go/glm-5.4#high` explicitly for image/PDF inputs or
`opencode-go/glm-5.4#max` for escalation; neither switch is automatic.

1. With approval for live inference, run each chain on three representative requests: a simple question, a
   bounded utility task, and a feature that needs planning and execution.
   Check that it never edits code itself, picks the right agent, passes the
   verbatim request, avoids needless delegation, reports only checks that
   ran, and that its subagents run on its provider.
2. Track Team quota for a week with Opus as the default session. If it runs
   out, trial the Planner at `medium` on the same requests and keep it only if
   analysis and handoff quality hold.
3. Confirm whether company policy allows the Team seat on personal projects;
   if not, use another chain for personal sessions only with approval.
