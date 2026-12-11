# Agent Roles and Model Tiers

All software development, personal and work, runs through the main agent
**Claude** (`claude`) and four subagents: **Planner** (`planner`),
**Reviewer** (`reviwer`, spelled that way), **Executor** (`executor`) and
**Utility** (`utility`), all in Claude Code. The main agent is the session the
user talks to; it plans and reviews inline by default and calls Planner and
Reviewer only for parallel work. Subagents never call each other, so every
handoff goes through the main agent. Changes to this dotfiles repository and
operations on the Bazzite host are done by the main agent itself, following
the `dotfiles` and `bazzite` skills. The main agent's prompt
(`ai/agents/claude.md`) carries the routing rules; `ai/AGENTS.md` keeps only
what every coding agent needs. This document explains them and records the
model assignments.

## History

- 2026-12-03 to 2026-12-10: the workflow grew from an Orchestrator into a
  main agent plus subagents, with several main agents in OpenCode (`codex` on
  OpenAI, `OpenCode` and `hybrid` on OpenCode Go) and a `provider_chain`
  plugin that ran each main agent's subagents on its own provider. Short-lived
  `dotfiles` and `bazzite` subagents were folded back into the main agent.
- 2026-12-11: the main agent plans and reviews inline, makes small changes
  itself and ships; Planner and Reviewer are called only for parallel work.
  The fixed context of every session was cut (routing rules moved out of
  `ai/AGENTS.md`, user-invoked skills marked `disable-model-invocation`, unused
  plugins, connectors, artifacts, the `claude-api` skill and the Explore/Plan
  and `general-purpose`/fork agents turned off in `ai/settings.json`).
- 2026-12-11: Codex and the OpenCode multi-agent setup were retired; Claude
  Code is the only agent harness. The `codex` agent, the OpenCode agent
  copies, the `provider_chain` plugin and specs 004 and 006 were removed (they
  remain in git history). OpenCode stays installed as a plain tool (`o`),
  with `ai/AGENTS.md` and `opencode.json` but no custom agents.

## Roles

| Display name | Agent ID | Kind | Owns |
|---|---|---|---|
| Claude | `claude` | The main agent (primary) | Talks to the user, answers straightforward questions, plans and reviews inline, routes work, settles scope, shows previews of outward-facing actions, and holds the user's authorizations. Makes small changes itself (at most two files, no new design, only short checks) and ships, previewing commits and pull requests. Dotfiles changes and Bazzite host operations are always its own, at any size, per the `dotfiles` and `bazzite` skills. |
| Planner | `planner` | Subagent | For parallel planning fronts only (the main agent plans inline otherwise). Requirements, architecture, difficult diagnosis, cross-artifact analysis, and Spec Kit planning phases: `constitution`, `specify`, `clarify`, `plan`, `analyze`. Writes only planning documents (`spec.md`, `plan.md`, `tasks.md`); never implements. May propose parallel fronts and their dependency order. |
| Reviewer | `reviwer` | Subagent | For parallel reviews only (the main agent reviews inline otherwise). Read-only substantive review of pull requests: reads the diff, classifies findings, drafts the review text, gives the verdict, including PR-review skills and `staff-review-run`. Never posts, approves, merges, or edits; returns a preview to the main agent. |
| Executor | `executor` | Subagent | Turns an agreed plan into tasks, implements changes above the main agent's small-change threshold, runs probes and reproductions, and verifies acceptance criteria: `tasks`, `implement`, `checklist`, `qa-run`. May recommend independent fronts and work its own once the main agent authorizes. Returns its branch, checks and a draft commit message and pull request text for the main agent to ship; never commits or publishes. |
| Utility | `utility` | Subagent | Bounded tasks whose output is too long for the main context: broad searches, long or failing CI logs, summaries, mechanical edits across many files, `tldr-generate`, `agent-context-update`, `taskstoissues`. Installs of built artifacts and cleanup when the main agent authorizes them. No longer ships. |

The subagents return results to the main agent, which decides the next step. The user
can also address a subagent directly. Delegation never expands authorization:
a subagent can prepare a commit, issue, or release text, but any external action
still needs the same authorization as a direct request. The main agent's small-change
threshold, and its dotfiles and Bazzite scope, live in its prompt, not in a permission, so its edit tools stay open.

## Routing

| Request | Route |
|---|---|
| Straightforward question or status check | Answer in the main agent when the answer is at hand or takes a few small, read-only reads. |
| Change to this dotfiles repository, or Bazzite host operation | The main agent itself, per the `dotfiles` and `bazzite` skills; commits and pushes this repository itself, straight to `main`, when the user asks. Mutating or destructive host actions need the user's authorization. |
| Lookup whose output would be long (several branches or repositories, Lab or device state, long log, big diff other than a PR diff), summary, or mechanical edit across many files, including during an investigation | `utility`. The main agent keeps only small, targeted reads. |
| Shipping: commit, push, pull request, CI check | The main agent, with the user's authorization; see Shipping. A long failing CI log goes to `utility`. |
| Small change with its context already in the main session (at most two files, no new design, only short checks) | The main agent itself. |
| Larger implementation with agreed requirements | `executor` directly; skip planning unless a material gap appears. |
| New feature with open requirements, architectural change, or difficult bug | The main agent plans inline, brings unresolved decisions to the user, then passes the agreed plan to `executor`. `planner` only for independent planning fronts that run in parallel. Probes and reproductions go to `executor`. |
| Pull request review (reading or judging the diff, findings, review text, verdict) | The main agent reviews inline. `reviwer` only when several reviews run in parallel (or the user asks). Never `utility`, which may only list the queue and fetch PR metadata. The main agent previews the review and posts only with the user's authorization. |

For a full Spec Kit feature, the usual path is `specify` → `clarify` → `plan`
(all by the main agent, or `planner` for parallel fronts), then `tasks`, then `analyze` when the spec, plan, and tasks
need a consistency check. Once they agree, the Executor runs `implement` and
`qa-run`. A small change does not need every stage.

### Why delegate

Delegation does not reduce the token count; it moves tokens. Every subagent
starts cold: its system prompt, tool definitions, instruction files
(`AGENTS.md`, the project's `CLAUDE.md`) and skill list cost tens of
thousands of input tokens before it does any work, and it rereads files the
main agent already read. Meanwhile the main agent's own context is mostly
served from the prompt cache on each turn. Delegation pays off in two cases:

- **Bulk work on a cheaper model.** A change that reads many files, runs
  builds and test suites, or iterates on failures costs less on Sonnet
  (Executor) or Haiku (Utility) than on Opus, even after the cold start.
- **Long output kept out of the main context.** A 50k-token log digested by
  Utility is not reread by the main agent on every later turn.

Below that, the main agent works inline: small read-only lookups, small
changes whose context it already holds (at most two files, no new design,
only short checks), and the shipping commands. Resuming an existing subagent
session with `SendMessage` avoids a second
cold start when its work continues.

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

The main agent ships, since the commands are few and it holds the context:

1. The Executor (or the main agent, for a small change) finishes with the
   branch, worktree, diff summary, checks run with results, and a draft
   commit message and pull request title and body under the project's rules
   (for example `unslop`, the `AI usage:` line, `fixes:`/`related to:`). The
   Executor never commits, pushes, or opens pull requests.
2. The main agent checks for duplicate pull requests and issues with a
   targeted `gh` search; a broad sweep across repositories goes to `utility`.
3. The main agent finalizes the text and shows the user a preview.
4. With the user's authorization it runs the defined checks, commits, pushes,
   opens the pull request, and checks CI.
5. A long failing CI log goes to `utility` to digest; the fix goes back to
   the Executor (resuming its session when possible), or the main agent makes
   it when it is small. On a rebase conflict or anything off the script, the
   main agent stops and asks.

### Escalation

1. If the Executor fails the same task twice with a concrete verification
   failure, or the fix would change the agreed design, the main agent replans
   from the failed checks (or calls the Planner when the replanning splits into
   parallel fronts) and hands the revised approach back to the Executor.
   Escalation moves the reasoning, not the implementation, to the stronger
   model.
2. If the Planner (or the main agent) is stuck on a hard problem, raise the
   effort (`/effort high`, then `xhigh`) before considering a model change.

Utility has no escalation.

## Models

| Role | Model | Escalation |
|---|---|---|
| Main agent | Opus 5.5, `medium` | `high`, then `xhigh` |
| Planner | Opus 5.5, `high` | `xhigh` |
| Reviewer | Opus 5.5, `high` | `xhigh` |
| Executor | Sonnet 5.5, `medium` | Planner diagnoses; Executor retries |
| Utility | Haiku, `low` | none |

The main agent stays at `medium` because `high` spends thinking tokens on
every turn, simple ones included; raise it per session for heavy planning or
review. It is the longest session, so its input is resent most often on the
most expensive model. If the weekly limit stays a bottleneck, weaken the main
agent or the Planner before the Executor, because a weaker Executor causes
more rework.

## Configuration

The role files live in `ai/agents/` (linked through `~/.claude`):

| Role | File | Settings |
|---|---|---|
| Claude | `claude.md` | `model: opus`, `effort: medium`; default for every session |
| Planner | `planner.md` | `model: opus`, `effort: high` |
| Reviewer | `reviwer.md` | `model: opus`, `effort: high`, tools `Read, Grep, Glob, Bash` (Bash read-only by prompt only) |
| Executor | `executor.md` | `model: sonnet`, `effort: medium` |
| Utility | `utility.md` | `model: haiku`, `effort: low` |

`"agent": "claude"` in `ai/settings.json` (linked as `~/.claude/settings.json`)
starts every session on the main agent's prompt, model and effort, like
`claude --agent claude`; `--agent <name>` overrides it for one session. Use
`@planner`, `@reviwer`, `@executor` and `@utility` for delegated work. Claude
Code subagents cannot launch subagents, which matches the rule that only the
main agent delegates. The small-change threshold and the dotfiles and Bazzite
scope live in the main agent's prompt, not in a permission, so its edit tools
stay open. `permissions.deny` blocks `Agent(general-purpose)` and
`Agent(fork)`, and `CLAUDE_CODE_DISABLE_EXPLORE_PLAN_AGENTS` removes the
built-in Explore and Plan agents, so delegation goes through the four roles.

## Fallback

Keep work code on approved providers. When the quota or provider is
unavailable, stop and report; there is no automatic fallback, and no role runs
in a built-in general agent instead.
