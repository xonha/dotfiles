# provider_chain

OpenCode server plugin that gives each main agent its own provider chain:
`claude` runs its subagents on Anthropic (`claude-agent`), `codex` on OpenAI
(`openai`), `OpenCode` on OpenCode Go (`opencode-go`), and `hybrid` on a mix
of Anthropic and OpenAI.
The subagent IDs stay `planner`, `reviwer`, `executor`, `utility`, `bazzite`, `dotfiles`; only the
model depends on the main agent that launched them. Design and decisions:
`specs/006-provider-per-main-agent/plan.md`; model table:
`ai/docs/agent_roles.md`.

## What it does

1. **Rewrite (mechanism A).** A `tool.execute.before` hook on the `subagent`
   tool sets the call's `model` input from the mapping below, so the child
   session is created on the right model and its first request is already
   correct. The chain comes from the calling agent (`claude`, `codex`,
   `OpenCode`, or `hybrid`), or from walking `parentID` up to the main
   agent. A `model` the caller passed on purpose is kept when it belongs to
   the chain (either provider, for `hybrid`), and replaced when it does not.
   Subagents outside the mapping (`general`,
   `explore`) keep a configured in-chain model, otherwise run on the main
   agent's own model (`codex`: `openai/gpt-6.2-sol#medium`), except under
   `hybrid`, where they run on `openai/gpt-6.1-terra#medium`.
2. **Guard.** An `experimental.model.resolve` hook throws
   `provider_chain: <agent> in the <chain> chain resolved to <model>; refusing
   to send it` when a request would leave the chain's providers. Only
   `claude-agent` counts as Anthropic (`anthropic` and `opencode/claude-*` are
   blocked); only `openai` counts as OpenAI, and only `opencode-go` counts
   as OpenCode Go (`opencode` is Zen and is blocked). The `hybrid` chain
   accepts `claude-agent` and `openai` and blocks everything else.
   Sessions outside all four chains (for example the built-in `plan`) are not
   guarded.
3. **Titles.** A `title` hook never lets a title request leave the chain: it
   sets a plain fallback title instead. In practice titles already stay on the
   session's provider (see P4).

| Subagent | `claude` chain | `codex` chain | `OpenCode` chain | `hybrid` chain |
|---|---|---|---|---|
| `planner` | `claude-agent/opus#high` | `openai/gpt-6.2-sol#high` | `opencode-go/glm-5.4#high` | `claude-agent/opus#high` |
| `reviwer` | `claude-agent/opus#high` | `openai/gpt-6.2-sol#high` | `opencode-go/glm-5.4#high` | `claude-agent/opus#high` |
| `executor` | `claude-agent/sonnet#medium` | `openai/gpt-6.1-terra#medium` | `opencode-go/minimax-m4#medium` | `openai/gpt-6.1-terra#medium` |
| `utility` | `claude-agent/haiku#low` | `openai/gpt-6-luna#low` | `opencode-go/glm-5.3-flash#low` | `openai/gpt-6-luna#low` |
| `bazzite` | `claude-agent/sonnet#medium` | `openai/gpt-6.1-terra#medium` | `opencode-go/minimax-m4#medium` | `openai/gpt-6.1-terra#medium` |
| `dotfiles` | `claude-agent/sonnet#medium` | `openai/gpt-6.1-terra#medium` | `opencode-go/glm-5.4#high` | `openai/gpt-6.1-terra#medium` |

If a model's provider or quota is unavailable, stop and report; do not change
privacy settings or switch chains automatically. There is no automatic quota
fallback (removed 2026-12-10, see below).

## Hybrid chain (2026-12-09, OpenAI since 2026-12-10)

`hybrid` is the OpenCode default and the one chain with two providers. Its
main agent runs on `claude-agent/opus#medium`. `planner` and `reviwer` run on
Anthropic (Opus `high`); `executor`, `dotfiles` and `bazzite` run on
`openai/gpt-6.1-terra#medium` and `utility` on `openai/gpt-6-luna#low`, the
same models as the `codex` chain. Until 2026-12-10 those four roles ran on
OpenCode Go (GLM and MiniMax), with a quota fallback for the Executor; the
fallback went away with them, so a provider or quota failure now follows the
general rule: stop and report. It is OpenCode only: Claude Code runs
Anthropic models alone, where `hybrid` would equal `claude`, so it has no
`hybrid` agent.

- **Explicit models.** A `model` passed on a subagent call is kept when its
  provider is `claude-agent` or `openai`; any other provider is replaced
  by the mapped model and refused by the guard if it still reaches a request.
- **Escalation.** The main agent can select Opus `high`, then `xhigh`.
  For subagents, pass the `model` on that one call:
  `claude-agent/opus#xhigh` for `planner` and `reviwer`,
  `openai/gpt-6.1-terra#high` for `executor`, `dotfiles` and `bazzite`.
  `utility` has no escalation.
- **Work projects.** The chain is valid for work projects too (user's
  decision, 2026-12-09). Work code must stay on a company-approved provider,
  so both `claude-agent` and `openai` must be approved for that code;
  this document does not record any such approval.

`dotfiles` is a subagent like the others (it was a primary agent in the
`anthropic` chain until 2026-12-08). The built-in `build` and its former custom
replacement `main` are both disabled; `claude` remains selectable.

## Session switches (fix, 2026-12-08)

The chain used to be cached per session on the first lookup, and the resolve
guard did not pass the request's agent, so a root session that switched from
`claude` to `codex` stayed `anthropic` and every request failed with
`provider_chain: codex in the anthropic chain resolved to openai/...`. Now a
root session follows its current agent (`e.agent` in the rewrite, resolve and
title hooks) and is never cached; a root session on an agent outside the four
chains (for example `plan`) has no chain. A child's first successful lookup
is cached for the lifetime of the plugin instance. This cache is not
persisted across reloads.

Options (`opencode.json` object form) override `chainOfMain`, `providers`,
`map`, and `rewrite: false` (disables the rewrite, leaves the guard); the
old quota-fallback options (`fallback*`) no longer exist.

`OpenCode` uses the same switch behavior. OpenCode V2 stores agent and model
separately: if a session keeps its old model after an agent switch, the guard
refuses it rather than silently switching providers. Only switch chains with
user approval; for work code, the destination provider must also be approved.

Without the plugin the shared subagent files still use `claude-agent`.
Do not use the `codex`, `OpenCode` or `hybrid` chain without the active
plugin.

## Install

`mise.toml` maps `~/.config/opencode/plugins/provider_chain` to this directory;
OpenCode auto-loads directory plugins from `~/.config/opencode/plugins/` and
hot-reloads them. No `node_modules` are needed (no imports).

## Check

The hook fixture does not call models or access credentials:

```bash
node --test config/opencode/plugins/provider_chain/provider_chain.test.ts
```

For discovery without inference:

```bash
opencode debug agents
opencode plugin list | grep provider_chain
```

The following check sends inference requests. Run only with approval, in a
clean scratch project with no work code and with quota available:

```bash
opencode run --agent codex --auto "Call planner, reviwer, executor, utility, bazzite and dotfiles, one at a time, each with the task: reply with the word ok and change nothing. Do not pass a model."
opencode session export <child> | jq -r '.messages[] | select(.type=="assistant") | "\(.model.providerID)/\(.model.id)#\(.model.variant)"'
```

Repeat with `--agent claude`, `--agent OpenCode` or `--agent hybrid` only if
approved for every provider that chain uses. Every child line must stay on the
chain's providers with the mapped variant; under `hybrid`, planner and reviwer
must show `claude-agent` and the other four `openai`.

Note: `console.*` output from plugins does not reach the OpenCode log file, so
the setup line (`provider_chain: loaded; ...`) cannot be grepped there.

## Probe results (2026-12-08, OpenCode 2.4.5)

- **P0, loading: passed.** A directory plugin symlinked into
  `~/.config/opencode/plugins/` loads automatically and shows once in
  `opencode plugin list`. The log has three `loading plugin` lines for one
  directory in a burst (a reload artifact); the setup function also ran three
  times per CLI run. The plugin is stateless apart from a cache, so this is
  harmless. "Loads exactly once" was **not** confirmed.
- **P1, tool input rewrite (gate): passed, mechanism A chosen.** The hook sees
  `tool: "subagent"`, the caller's `agent` (`codex`/`claude`) and `sessionID`.
  Setting `input.model = "openai/gpt-6-luna#low"` made the child's first and
  only request `openai/gpt-6-luna` variant `low` (it was `opencode/big-pickle`
  in its file). (a) A resumed call with a `model` took effect (child resolved
  `gpt-6.2-sol#low`). (c) An explicit `model` from the caller is visible to
  the hook, so the built-in hook does not drop it. (b) Code Mode
  (`codemode: true`): **not run**; every call seen had `codemode: false`.
- **P2, session fields: passed.** `ctx.session.get` returns `agent` and, for a
  child, `parentID` and `model`.
- **P3, guard throw: passed.** A probe that threw from
  `experimental.model.resolve` for the `executor` agent stopped its request
  (no response) and the parent's subagent tool result carried the error text.
  The same happened with the plugin's own guard when the rewrite was disabled
  (`provider_chain: utility in an openai chain resolved to
  claude-agent/haiku#low; refusing to send it`). The probe also failed its own
  session once because it was scoped to `executor`.
- **P4, side requests: partly run.** Titles: in `codex` the title request
  resolves to `openai/gpt-6-luna` (variant `none`), in `claude` to
  `claude-agent/haiku#low`; both stay on the chain. Compaction (forced with
  `ctx.session.compact`): resolves to the session's own model
  (`openai/gpt-6.2-sol#medium`). `explore` and `general` child models:
  **not run**, because the `codex` prompt refuses to call them; their model in
  `opencode debug agents` is empty, so the plugin sets it explicitly.
- **P5, models and variants: passed.** All six mapped `model#variant` strings
  ran and kept their variant in the exported session. `claude-agent/haiku`
  reports itself as Claude Haiku 5.5 (self-reported by the model; the model
  list shows only the alias and a dated 4.5 ID).

## Quota fallback (removed 2026-12-10)

The 2026-12-09 `hybrid` Executor quota fallback (`provider.go-limit` on
OpenCode Go, continuing the same child on `claude-agent/sonnet#medium`, with
sticky window, daily limit and the `fallback*` options) existed only for
hybrid's OpenCode Go roles. When those roles moved to OpenAI it was removed
from the plugin, the tests and the main-agent prompts.

## End-to-end checks

The checks that ran used only the `codex` and `claude` chains and covered
four of the six subagents; the entries marked **not run** are still open.

- `codex`, four subagents: planner and reviwer `openai/gpt-6.2-sol#high`,
  executor `openai/gpt-6.1-terra#medium`, utility `openai/gpt-6-luna#low`.
- `claude`, four subagents: planner and reviwer `claude-agent/opus#high`,
  executor `claude-agent/sonnet#medium`, utility `claude-agent/haiku#low`.
- `bazzite` and `dotfiles`: **not run** end-to-end yet. Expected in `codex`:
  bazzite `openai/gpt-6.1-terra#medium`, dotfiles `openai/gpt-6.1-terra#medium`;
  in `claude`: bazzite `claude-agent/sonnet#medium`, dotfiles
  `claude-agent/sonnet#medium`.
- `OpenCode` chain: **not run** end-to-end yet. Expected, all on
  `opencode-go`: planner and reviwer `glm-5.4#high`, executor
  `minimax-m4#medium`, utility `glm-5.3-flash#low`, bazzite
  `minimax-m4#medium`, dotfiles `glm-5.4#high`.
- `hybrid` chain: **not run** end-to-end yet. Expected, mixing both
  providers: planner and reviwer `claude-agent/opus#high`; executor, bazzite
  and dotfiles `openai/gpt-6.1-terra#medium`, utility `openai/gpt-6-luna#low`.
- `codex` asking for `claude-agent/haiku#low`: replaced, child on Luna `low`.
- Rewrite disabled in `codex`: the guard error above.
- Plugin link removed: the `claude` chain unchanged.
