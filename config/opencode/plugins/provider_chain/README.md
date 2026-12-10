# provider_chain

OpenCode server plugin that gives each main agent its own provider chain:
`claude` runs its subagents on Anthropic (`claude-agent`), `codex` on OpenAI
(`openai`), `OpenCode` on OpenCode Go (`opencode-go`), and `hybrid` on a mix
of Anthropic and OpenCode Go.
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
   `hybrid`, where the fallback remains `opencode-go/glm-5.4#high`.
2. **Guard.** An `experimental.model.resolve` hook throws
   `provider_chain: <agent> in the <chain> chain resolved to <model>; refusing
   to send it` when a request would leave the chain's providers. Only
   `claude-agent` counts as Anthropic (`anthropic` and `opencode/claude-*` are
   blocked); only `openai` counts as OpenAI, and only `opencode-go` counts
   as OpenCode Go (`opencode` is Zen and is blocked). The `hybrid` chain
   accepts `claude-agent` and `opencode-go` and blocks everything else.
   Sessions outside all four chains (for example the built-in `plan`) are not
   guarded.
3. **Titles.** A `title` hook never lets a title request leave the chain: it
   sets a plain fallback title instead. In practice titles already stay on the
   session's provider (see P4).

| Subagent | `claude` chain | `codex` chain | `OpenCode` chain | `hybrid` chain |
|---|---|---|---|---|
| `planner` | `claude-agent/opus#high` | `openai/gpt-6.2-sol#high` | `opencode-go/glm-5.4#high` | `claude-agent/opus#high` |
| `reviwer` | `claude-agent/opus#high` | `openai/gpt-6.2-sol#high` | `opencode-go/glm-5.4#high` | `claude-agent/opus#high` |
| `executor` | `claude-agent/sonnet#medium` | `openai/gpt-6.1-terra#medium` | `opencode-go/minimax-m4#medium` | `opencode-go/glm-5.3#high` |
| `utility` | `claude-agent/haiku#low` | `openai/gpt-6-luna#low` | `opencode-go/glm-5.3-flash#low` | `opencode-go/glm-5.3-flash#low` |
| `bazzite` | `claude-agent/sonnet#medium` | `openai/gpt-6.1-terra#medium` | `opencode-go/minimax-m4#medium` | `opencode-go/minimax-m4#medium` |
| `dotfiles` | `claude-agent/opus#medium` | `openai/gpt-6.2-sol#medium` | `opencode-go/glm-5.4#high` | `opencode-go/glm-5.4#high` |

If a Go model is unavailable, stop and report; do not change privacy settings
or switch chains automatically. The one automatic exception is the
`hybrid` Executor's quota fallback below.

## Quota fallback (2026-12-09)

Under `hybrid`, when an `executor` child's OpenCode Go request fails with
`provider.go-limit`, the plugin continues **that same child** once on
`claude-agent/sonnet#medium`:

1. records `fallback/<child>` in plugin storage (`{at, from, to, limitName,
   parent, eventID}`) plus a dated key `fallback-day/<YYYY-MM-DD>/<child>`;
2. switches the child's model (`session.switchModel`);
3. posts a synthetic notice to the main session (deterministic ID,
   `resume: false`): the Executor continues in the same child on Sonnet, its
   earlier work is kept, wait for the next background-result, do not relaunch;
4. prompts the child (deterministic ID) to continue where it stopped, check
   the files before changing anything and not redo finished steps.

It fires only when **all** hold: error type `provider.go-limit`; the session
has a `parentID`; its agent is in the fallback map (only `executor`); its
chain is `hybrid`; its current model's provider is `opencode-go`; the target's
provider is in the `hybrid` chain; no `fallback/<child>` record exists; and
fewer than 5 fallbacks ran today (local day). `provider.rate-limit`,
`go-access`, `quota` and any text match do nothing. With the daily limit
reached it does not switch; the notice tells the main agent to stop and
report.

- **Mechanism.** The `subagent` tool always runs in the background, so its
  `tool.execute.after` and the `retry` hook never see the child's quota
  failure. The plugin subscribes to `session.execution.failed` with an
  `AbortController` and returns a cleanup that aborts it. Setup runs up to 3
  times per instance, so all three may react: the record, keys and message
  IDs are deterministic, and OpenCode returns the original item for a
  repeated message ID.
- **Resume.** A `subagent` call that resumes a child with a `fallback/<child>`
  record keeps its fallback model instead of the Go route (an explicit
  `claude-agent` model is still kept).
- **Sticky.** After a go-limit, new `executor` launches under `hybrid` go
  straight to Sonnet until the error's `retryAfterMs` (or a `resetsAt` in its
  body) and never longer than 24 hours (`fallback-sticky/hybrid/executor`).
  An explicit Go model is replaced too; an explicit `claude-agent` model is kept.
- **Plan B (prompt).** If no notice arrives, the main agent resumes the same
  Executor once with `model: "claude-agent/sonnet#medium"` and tells the
  user (rule in the main-agent prompts and `ai/docs/agent_roles.md`).
- **Directories.** It applies everywhere by default: `hybrid` already sends
  work to Anthropic through the main agent, Planner and Reviewer.

Options: `fallback` (map `role -> model`, replaces the default
`{ executor: "claude-agent/sonnet#medium" }`; `false` turns the fallback off
and leaves the guard), `fallbackDailyLimit` (default 5),
`fallbackDisabledDirectories` (directories, matched with their
subdirectories against the session's location; empty by default),
`fallbackFrom` (source provider, default `opencode-go`) and `fallbackChain`
(default `hybrid`). The last two exist for the stub probe.

Inspect or clear the records through the plugin storage API; they are not in
the repository.

## Hybrid chain (2026-12-09)

`hybrid` is the OpenCode default and the one chain with two providers. Its
main agent runs on `claude-agent/opus#medium`. `planner` and `reviwer` run on
Anthropic, because those roles call for the stronger coding models; `executor`
runs on GLM-5.3 `high`, `dotfiles` on GLM-5.4, `utility` on GLM-5.3 Flash
and `bazzite` on MiniMax M4, all through OpenCode Go. It is OpenCode only:
Claude Code runs Anthropic models alone, where `hybrid` would equal `claude`,
so it has no `hybrid` agent.

- **Explicit models.** A `model` passed on a subagent call is kept when its
  provider is `claude-agent` or `opencode-go`; any other provider is replaced
  by the mapped model and refused by the guard if it still reaches a request.
- **Escalation.** The main agent can select Opus `high`, then `xhigh`.
  For subagents, pass the `model` on that one call:
  `claude-agent/opus#xhigh` for `planner` and `reviwer`,
  `opencode-go/glm-5.4#max` for `executor` and `dotfiles`.
  `utility` and `bazzite` have no escalation.
- **Work projects.** The chain is valid for work projects too (user's
  decision, 2026-12-09). Work code must stay on a company-approved provider,
  so both `claude-agent` and `opencode-go` must be approved for that code;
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
quota fallback options are listed under "Quota fallback".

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
must show `claude-agent` and the other four `opencode-go`.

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

## Fallback probe (2026-12-09, OpenCode 2.5.0)

No real provider: an isolated `HOME`, `env -i`, a scratch project outside any
repository and an OpenAI-compatible stub on `127.0.0.1` with three models (a
main agent that launches `executor`, a "Go" model that answers HTTP 402 with a
`GoUsageLimitError` body and `"limitName":"weekly"`, and a fallback that
answers text). The plugin ran from this directory with `chainOfMain`,
`providers`, `map`, `fallback` and `fallbackFrom` pointed at the stubs.

- **Status.** 402 (`QuotaExceeded`) with `GoUsageLimitError` in the body
  becomes `provider.go-limit` with `status: 402` and no `retryAfterMs`. It
  was not retried (one request to the Go stub).
- **Child events: seen.** The plugin received the child's
  `session.execution.failed` (`provider.go-limit`), preceded by
  `session.step.failed`. The child session carried `parentID`, `agent` and
  `model`.
- **Second background-result: yes.** After the switch and the continue
  prompt, the child ran on the fallback model and the main session received
  a second `<background-result ... state="completed">`.
- **Order.** The main session's next turn held the error
  `<background-result state="error">` first and the plugin's notice right
  after it, in the same request. Then came the completed result.
- **Sticky.** A second `executor` launch after the go-limit went straight to
  the fallback model with no request to the Go stub.

## End-to-end checks

The checks that ran used only the `codex` and `claude` chains and covered
four of the six subagents; the entries marked **not run** are still open.

- `codex`, four subagents: planner and reviwer `openai/gpt-6.2-sol#high`,
  executor `openai/gpt-6.1-terra#medium`, utility `openai/gpt-6-luna#low`.
- `claude`, four subagents: planner and reviwer `claude-agent/opus#high`,
  executor `claude-agent/sonnet#medium`, utility `claude-agent/haiku#low`.
- `bazzite` and `dotfiles`: **not run** end-to-end yet. Expected in `codex`:
  bazzite `openai/gpt-6.1-terra#medium`, dotfiles `openai/gpt-6.2-sol#medium`;
  in `claude`: bazzite `claude-agent/sonnet#medium`, dotfiles
  `claude-agent/opus#medium`.
- `OpenCode` chain: **not run** end-to-end yet. Expected, all on
  `opencode-go`: planner and reviwer `glm-5.4#high`, executor
  `minimax-m4#medium`, utility `glm-5.3-flash#low`, bazzite
  `minimax-m4#medium`, dotfiles `glm-5.4#high`.
- `hybrid` chain: **not run** end-to-end yet. Expected, mixing both
  providers: planner and reviwer `claude-agent/opus#high`; executor
  `opencode-go/glm-5.3#high`, utility `opencode-go/glm-5.3-flash#low`,
  bazzite `opencode-go/minimax-m4#medium`, dotfiles `opencode-go/glm-5.4#high`.
  The fallback probe above covered only the `executor` quota fallback, against
  stub models in place of the real providers, so it does not count as an
  end-to-end check of this chain.
- `codex` asking for `claude-agent/haiku#low`: replaced, child on Luna `low`.
- Rewrite disabled in `codex`: the guard error above.
- Plugin link removed: the `claude` chain unchanged.
