# provider_chain

OpenCode server plugin that gives each main agent its own provider chain:
`claude` runs its subagents on Anthropic (`claude-agent`), `codex` on OpenAI.
The subagent IDs stay `planner`, `reviwer`, `executor`, `utility`, `bazzite`, `dotfiles`; only the
model depends on the main agent that launched them. Design and decisions:
`specs/006-provider-per-main-agent/plan.md`; model table:
`ai/docs/agent_roles.md`.

## What it does

1. **Rewrite (mechanism A).** A `tool.execute.before` hook on the `subagent`
   tool sets the call's `model` input from the mapping below, so the child
   session is created on the right model and its first request is already
   correct. The chain comes from the calling agent (`claude` or `codex`), or,
   for any other caller, from walking `parentID` up to the main agent. A
   `model` the caller passed on purpose is kept when it belongs to the chain,
   and replaced when it does not. Subagents outside the mapping (`general`,
   `explore`) keep a configured in-chain model, otherwise run on the main
   agent's own model (`codex`: `openai/gpt-6.2-sol#medium`).
2. **Guard.** An `experimental.model.resolve` hook throws
   `provider_chain: <agent> in the <chain> chain resolved to <model>; refusing
   to send it` when a request would leave the chain's provider. Only
   `claude-agent` counts as Anthropic (`anthropic` and `opencode/claude-*` are
   blocked); only `openai` counts as OpenAI. Sessions with no `claude`/`codex`
   ancestor (for example the built-in `plan`) are not guarded.
3. **Titles.** A `title` hook never lets a title request leave the chain: it
   sets a plain fallback title instead. In practice titles already stay on the
   session's provider (see P4).

| Subagent | `claude` chain | `codex` chain |
|---|---|---|
| `planner` | `claude-agent/opus#high` | `openai/gpt-6.2-sol#high` |
| `reviwer` | `claude-agent/opus#high` | `openai/gpt-6.2-sol#high` |
| `executor` | `claude-agent/sonnet#medium` | `openai/gpt-6.1-terra#medium` |
| `utility` | `claude-agent/haiku#low` | `openai/gpt-6-luna#low` |
| `bazzite` | `claude-agent/sonnet#medium` | `openai/gpt-6.1-terra#medium` |
| `dotfiles` | `claude-agent/opus#medium` | `openai/gpt-6.2-sol#medium` |

`dotfiles` is a subagent like the others (it was a primary agent in the
`anthropic` chain until 2026-12-08). The
`main` agent (the replacement for the built-in `build`, which is disabled) is
not in any chain: the plugin neither rewrites nor guards it or its subagents.

## Session switches (fix, 2026-12-08)

The chain used to be cached per session on the first lookup, and the resolve
guard did not pass the request's agent, so a root session that switched from
`claude` to `codex` stayed `anthropic` and every request failed with
`provider_chain: codex in the anthropic chain resolved to openai/...`. Now a
root session follows its current agent (`e.agent` in the rewrite, resolve and
title hooks) and is never cached; a root session on a non-main agent (`main`,
`plan`) has no chain. Only child sessions are cached, bound to the chain they
were created in.

Options (`opencode.json` object form) override `chainOfMain`, `providers`,
`map`, and `rewrite: false` (disables the rewrite, leaves the guard).

Without the plugin the `claude` chain still runs on Anthropic, because the
agent files hold the Claude models; the `codex` chain would not.

## Install

`mise.toml` maps `~/.config/opencode/plugins/provider_chain` to this directory;
OpenCode auto-loads directory plugins from `~/.config/opencode/plugins/` and
hot-reloads them. No `node_modules` are needed (no imports).

## Check

```bash
opencode plugin list | grep provider_chain
opencode run --agent codex --auto "Call planner, reviwer, executor, utility, bazzite and dotfiles, one at a time, each with the task: reply with the word ok and change nothing. Do not pass a model."
opencode session export <child> | jq -r '.messages[] | select(.type=="assistant") | "\(.model.providerID)/\(.model.id)#\(.model.variant)"'
```

Repeat with `--agent claude`. Every child line must stay on the chain's
provider with the mapped variant.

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

## End-to-end checks

- `codex`, four subagents: planner and reviwer `openai/gpt-6.2-sol#high`,
  executor `openai/gpt-6.1-terra#medium`, utility `openai/gpt-6-luna#low`.
- `claude`, four subagents: planner and reviwer `claude-agent/opus#high`,
  executor `claude-agent/sonnet#medium`, utility `claude-agent/haiku#low`.
- `codex` asking for `claude-agent/haiku#low`: replaced, child on Luna `low`.
- Rewrite disabled in `codex`: the guard error above.
- Plugin link removed: the `claude` chain unchanged.
