# Agent Roles and Model Tiers

All software development, personal and work, runs through a main agent and
four subagents: **Planner** (`planner`), **Reviewer** (`reviwer`, spelled that
way), **Executor** (`executor`) and **Utility** (`utility`). The main agent
plans and reviews inline by default and calls Planner and Reviewer only for
parallel work. Two main agents share one
prompt: **Claude** (`claude`, the default) and **Codex** (`codex`). The main
agent is the
session the user talks to and calls each
subagent directly. Subagents never call each other, so every handoff goes
through the main agent. Changes to this dotfiles repository and operations on
the Bazzite host are done by the main agent itself, following the `dotfiles`
and `bazzite` skills. The main agent's prompt (`ai/agents/claude.md` and its OpenCode copies)
carries the routing rules; `ai/AGENTS.md` keeps only what every coding agent
needs. This document explains them and records the model assignments.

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
Later on 2026-12-11 the `OpenCode` and `hybrid` main agents were removed,
together with their `opencode-go` and `hybrid` chains in the `provider_chain`
plugin. OpenCode's default agent went back to `claude`.
Later on 2026-12-11 the routing was changed to save tokens. Delegating had
been treated as a saving, but every subagent starts cold and pays its system
prompt, tool definitions, instruction files and skill list before doing any
work, so a small delegated change cost more than doing it inline. The main
agent now makes small changes itself (at most two files, no new design, only
short checks) and ships itself: the Executor returns a draft commit and pull
request text, and the main agent commits, pushes, opens the pull request and
checks CI with the user's authorization. Utility no longer ships; it keeps
long output (broad searches, failing CI logs) out of the main context. The
main agent moved to Opus 5.5 `medium` under `claude`, raised per session for
heavy planning or review.
The same day the fixed context loaded into every session and every subagent
was cut. The routing rules left `ai/AGENTS.md`, which every subagent loads,
for the main agent's prompt, and Claude Code starts every session as the
main agent through `"agent": "claude"` in `ai/settings.json`. The Slack app
development skills (`block-kit`, `create-slack-app`, `deploy-slack-app`,
`test-slack-app`, `slack-cli`, `slack-api`, `slack-docs`) and all `speckit-*`
skills got `disable-model-invocation: true`: their descriptions no longer
enter the context, and they run only when the user types `/name` (an agent
asked to run a Spec Kit phase reads the `SKILL.md` directly). The links to
Omarchy's `omarchy-make-*`, `omarchy-contribute` and
`omarchy-diagnose-crash` skills were removed from `ai/skills`; the `omarchy`
skill stays. Claude Code also turned off the claude.ai connectors
(`disableClaudeAiConnectors`), the built-in `cc-plugin-easel` plugin, and
Claude in Chrome by default.

## Roles

| Display name | Agent ID | Kind | Owns |
|---|---|---|---|
| Claude | `claude` | The main agent (primary) | Talks to the user, answers straightforward questions, plans and reviews inline, routes work, settles scope, shows previews of outward-facing actions, and holds the user's authorizations. Makes small changes itself (at most two files, no new design, only short checks) and ships, previewing commits and pull requests. Dotfiles changes and Bazzite host operations are always its own, at any size, per the `dotfiles` and `bazzite` skills. |
| Codex | `codex` | The main agent (primary) | Same role and prompt as Claude on GPT-6.2 Sol, with its subagents on OpenAI; used when the Claude quota runs out or for a second opinion. |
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
session (Claude Code `SendMessage`, the OpenCode task id) avoids a second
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
   parallel fronts) and hands the revised approach back to the Executor. Agent
   models are fixed per chain, so escalation moves the reasoning, not the
   implementation, to the stronger model.
2. If the Planner (or the main agent) is stuck on a hard problem, try a
   higher reasoning variant if the current model has one. If already at the
   highest variant, report the blocker before considering a model change.

A subagent is escalated by passing `model` on that one call, for example
`claude-agent/opus#xhigh`; the plugin keeps it because its provider is in the
chain. Utility has no escalation.

## Models

Subagents run on the provider of the main agent that launched them.

| Role | `claude` chain (Anthropic) | `codex` chain (OpenAI) | Escalation |
|---|---|---|---|
| Main agent | Opus 5.5, `medium` | GPT-6.2 Sol, `medium` | `high`, then `xhigh` |
| Planner | Opus 5.5, `high` | GPT-6.2 Sol, `high` | `xhigh` |
| Reviewer | Opus 5.5, `high` | GPT-6.2 Sol, `high` | `xhigh` |
| Executor | Sonnet 5.5, `medium` | GPT-6.1 Terra, `medium` | Planner diagnoses; Executor retries |
| Utility | Haiku (`claude-agent/haiku#low` alias), `low` | GPT-6 Luna, `low` | none |

These tiers match roles, not guaranteed model quality across providers.

On 2026-12-04 Main moved from `high` to `medium` because it only routed and
judged reports. On 2026-12-11 it moved back to `high` under `claude` because it now also plans, reviews and handles dotfiles and Bazzite
work itself, and later that day to `medium` again: `high` spends thinking (output) tokens on every turn, simple ones included, so it is raised per session (`/effort high` in Claude Code, the `#high` variant in OpenCode) for heavy planning or review. The main agent is the
longest session, so its input is resent most often on the most expensive
model. If the Team weekly limit stays a bottleneck, weaken the main agent or the
Planner before the Executor, because a weaker Executor causes more rework.

## Configuration

Model IDs depend on the harness, so the role definitions above stay
harness-neutral and each harness maps them:

| Role | OpenCode (`config/opencode/agents/`) | Claude Code (`ai/agents/`) |
|---|---|---|
| Claude | `claude.md`, `mode: primary`, `default_agent: claude` in `config/opencode/opencode.json`, `claude-agent/opus#medium`, may call subagents | `claude.md`, `model: opus`, `effort: medium`; start a session with `claude --agent claude` |
| Codex | `codex.md`, `mode: primary`, `openai/gpt-6.2-sol#medium`, `color: "#74C7EC"`, may call subagents; its subagents run on OpenAI | not configured: Claude Code runs only Anthropic models |
| Planner | `planner.md`, `mode: subagent`, `claude-agent/opus#high`, subagents denied | `planner.md`, `model: opus`, `effort: high` |
| Reviewer | `reviwer.md`, `mode: subagent`, `claude-agent/opus#high`; default deny, so MCP and Code Mode tools are blocked; edits and subagents denied; shell limited to read-only `git`/`gh pr` commands (others ask) | `reviwer.md`, `model: opus`, `effort: high`, tools `Read, Grep, Glob, Bash` (Bash read-only by prompt only) |
| Executor | `executor.md`, `mode: subagent`, `claude-agent/sonnet#medium`, subagents denied | `executor.md`, `model: sonnet`, `effort: medium` |
| Utility | `utility.md`, `mode: subagent`, `claude-agent/haiku#low`, subagents denied | `utility.md`, `model: haiku`, `effort: low` |

The shared subagent files hold the `claude` chain. For both chains, the
plugin
`config/opencode/plugins/provider_chain` (loaded from
`~/.config/opencode/plugins/provider_chain`) sets the `subagent` call's
`model` from the chain mapping unless the caller supplied a model from a
provider of that chain.
Unmapped subagents keep a configured in-chain model or use
the main agent's model. The guard refuses requests outside the chain's exact
provider IDs: `claude-agent` or `openai`.
Without the plugin the shared subagent files still use `claude-agent`;
do not use the Codex chain without the active plugin.

In OpenCode, `claude-agent` is the provider backed by the Claude Team seat.
The V2 agent selector displays IDs, not a separate label. The four subagents are
`mode: subagent`, so they run only when the main agent launches them through
the `subagent` tool, and each denies launching further subagents: routing
stays with the main agent. The main agents' small-change threshold, and their
dotfiles and Bazzite scope, are in their prompt; their edit permission
stays open, so the rule is behavioural. The
built-in `explore` subagent has its shell denied in `opencode.json` except
read-only `git status/log/show/diff` and `ls`, so it cannot reach a mutating
command through it. The main-agent body is byte-identical in
`config/opencode/agents/{claude,codex}.md` and
`ai/agents/claude.md`; change them together. `opencode.json` disables both
the built-in `build` and its former custom replacement `main`. `claude` is
the default for sessions that have not selected an agent; changing the default
does not replace the agent stored on an existing session. The built-in `plan`
agent is hidden (`hidden: true`), not disabled.

In Claude Code, `"agent": "claude"` in `ai/settings.json` (linked as
`~/.claude/settings.json`) starts every session on the main agent's prompt,
model and effort, like `claude --agent claude`; `--agent <name>` overrides it
for one session. Use `@planner`, `@reviwer`, `@executor` and `@utility` for delegated
work. Claude Code subagents cannot launch subagents, which matches the rule
that only the main agent delegates. The OpenCode and Claude Code prompts are duplicated
because the two frontmatter formats are incompatible; change both together.
Codex CLI (the separate OpenAI tool, not the `codex` OpenCode agent) is not
configured with these agents; it follows the same sequence within one session.

## Fallback and alternatives

Keep work code on approved providers.

When a provider or quota is unavailable, stop and report, in every chain. There
is no automatic fallback and no automatic chain change.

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

## Pilot

1. With approval for live inference, run each chain on three representative requests: a simple question, a
   bounded utility task, and a feature that needs planning and execution.
   Check that it edits only within the small-change threshold, picks the right agent, passes the
   verbatim request, avoids needless delegation, reports only checks that
   ran, and that its subagents run on its provider.
2. Track Team quota for a week with Opus as the default session. If it runs
   out, trial the Planner at `medium` on the same requests and keep it only if
   analysis and handoff quality hold.
3. Confirm whether company policy allows the Team seat on personal projects;
   if not, use another chain for personal sessions only with approval.
