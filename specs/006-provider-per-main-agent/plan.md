# Plan 006: one provider per main agent

Status: ready for the Executor. Phase 0 is a decision gate between mechanism A
(plugin rewrites the subagent call) and mechanism B (prompt rule plus a plugin
guard). Plan 005 (`specs/005-utility-free-pool/`) is obsolete by user decision.

## User request (verbatim, PT-BR)

"quero revisar as regras de classificacao de agentes e modelos.

queria usar os modelos somente da antropic para o agente Claude e somente da
OpenAI no agente Codex"

Follow-up: "nao podemos manter somente 1 de cada? (planner/reviwer) e só trocar
o modelo dependendo do agente que chama?", then "segue assim."

## Settled with the user

1. Keep **one** set of subagents (`planner`, `reviwer`, `executor`, `utility`).
   A subagent's model depends on the main agent that launched it: Anthropic
   under `claude`, OpenAI under `codex`. Neither chain mixes providers.
2. Mapping:

   | Subagent | `claude` chain (Anthropic) | `codex` chain (OpenAI) |
   |---|---|---|
   | `planner` | `claude-agent/opus#high` | `openai/gpt-6.2-sol#high` |
   | `reviwer` | `claude-agent/opus#high` | `openai/gpt-6.2-sol#high` |
   | `executor` | `claude-agent/sonnet#medium` | `openai/gpt-6.1-terra#medium` |
   | `utility` | `claude-agent/haiku#low` (Haiku, replaces Big Pickle) | `openai/gpt-6-luna#low` |

3. Fallback when the Claude quota runs out: switch the **whole chain** by
   opening a `codex` session. The rule that runs planning or implementation
   steps in `general` is dropped. PR review has no fallback beyond the
   reviewer of the chain in use.
4. Plan 005 is discarded: delete `specs/005-utility-free-pool/` (untracked,
   so the deletion cannot be undone with git; the main agent confirms with the
   user before the Executor runs it) and rewrite the Big Pickle/DeepSeek
   history and pilot in `ai/docs/agent_roles.md`.

## Facts this plan relies on (checked 2026-12-08)

- OpenCode v2.4.5 (`/usr/bin/opencode` wraps `/usr/lib/opencode/opencode`).
- `opencode debug agents` shows each agent's model as
  `{ providerID, id, variant }`, for example `codex` →
  `{ providerID: "openai", id: "gpt-6.2-sol", variant: "medium" }`.
- `opencode models` lists `claude-agent/{opus,sonnet,haiku,fable}` aliases
  plus dated IDs (including `claude-agent/claude-haiku-4-5-20251001`), and
  `openai/gpt-6.2-sol`, `openai/gpt-6.1-terra`, `openai/gpt-6-luna`. Which
  Haiku the `haiku` alias resolves to, and which effort variants each model
  exposes, are **not** verified (probe P5).
- **The `subagent` tool takes a `model` input.** Its schema in the binary:
  `model: "NEVER set this unless the user explicitly asks for a particular
  model or variant. ... written as "providerID/modelID", or
  "providerID/modelID#variant" to include a variant."` It also takes
  `agent`, `description`, `prompt` and an optional `sessionID` (resume).
- **`tool.execute.before` can replace tool input.** Docs: "Inspect or replace
  tool input before execution" (https://opencode.ai/docs/build/plugins/server/,
  Hooks > Tools). In the binary the event is
  `{ tool, info, codemode, sessionID, agent, messageID, id, input }`, and the
  hook result is copied back (`t.tool = n.tool, t.input = n.input`). So the
  hook sees the **calling** session and its **agent** (`claude`/`codex`)
  before the child session exists. The built-in subagent tool registers its
  own `execute.before` hook that only deletes an empty `model`/`sessionID`.
  Hook order between it and a user plugin is not verified (P1).
- `experimental.model.resolve` cannot cross providers ("A model from another
  provider fails as unavailable"). It receives `{ sessionID, agent, kind,
  model: { providerID, id, variant? } }`. Whether a throw from it blocks the
  request is not verified (P3).
- `ctx.session.switchModel({ sessionID, model })` changes the model for
  **subsequent** requests. It is not needed under mechanism A.
- Session hooks `title`, `compaction`, `generate` run before those auxiliary
  requests; `title` and `compaction` accept `event.result` to skip the model
  call. `ctx.experimental.generate.text({ model, prompt })` calls any model
  without a session.
- `ctx.session.get({ sessionID })` returns `Session.Info`; the binary's
  session record includes `parentID` and `agent` (exact field names: P2).
- Plugin loading (from plan 005, unverified there as P5):
  `~/.config/opencode/plugins/` is a real, untracked directory that
  auto-loads `rtk.ts` and `herdr-agent-state.js`; `mise.toml:48-51` maps
  `opencode.json` and the `agents` directory but not `plugins/`. V2 reads a
  default export `{ id, setup }`; `import type` from `@opencode/plugin` is
  erased by Bun, so no `node_modules` are needed.
- `config/opencode/opencode.json:4` sets the global `"model":
  "claude-agent/sonnet"`. Which model title, compaction and `explore` use in a
  `codex` session is not verified (P4).
- The main-agent prompt body is byte-identical (sha256 `3d636c65…`) in
  `config/opencode/agents/claude.md`, `config/opencode/agents/codex.md` and
  `ai/agents/claude.md`. Lines 62-67 hold the `general` fallback paragraph.
- Claude Code (`ai/agents/*.md`) is Anthropic-only already; `ai/agents/utility.md`
  is `model: haiku`, `effort: low`. Claude Code has no `codex` agent, so the
  Claude Code side needs only the shared prompt text change.
- Obsolete references: `config/opencode/agents/utility.md:5`
  (`opencode/big-pickle`) and `ai/docs/agent_roles.md` lines 12-28 (history),
  132-133 ("Agent models are fixed"), 139-146 (models table), 159-166
  (configuration table), 192-231 (alternatives and fallback), 233-259 (pilot,
  including the DeepSeek/Big Pickle subsection at 246-259).
  `specs/004-agent-roster/plan.md:89` mentions DeepSeek; it is a historical
  plan and stays as is.

## Design

### Mechanism A (preferred): rewrite the subagent call

A server plugin hooks `tool.execute.before`. When `event.tool` is the
subagent tool (`"subagent"`; P1 confirms the ID, the binary calls it `yD`):

1. Determine the chain from the caller: `chain = chainOf(event.agent)`, where
   `claude` → `anthropic`, `codex` → `openai`. If `event.agent` is neither
   (a built-in primary such as `plan`, or a subagent that somehow launches
   one), walk up with `ctx.session.get` through `parentID` until a session
   whose agent is `claude` or `codex` is found; if none, leave the input
   unchanged and log `provider_chain: no main agent for session <id>`.
2. Pick the target: `target = MAP[chain][event.input.agent]`.
   - For the four mapped subagents, set `event.input.model` to the mapping
     string (for example `"openai/gpt-6.2-sol#high"`).
   - If the caller already passed a `model` whose provider belongs to the
     chain (the user asked for a specific model), keep it. If it belongs to
     the other provider, replace it with the mapping and log
     `provider_chain: replaced <model> with <target> for <agent> (<chain>)`.
   - For any other subagent (`general`, `explore`, future ones), read its
     configured model with `ctx.agent.get({ agentID })`. If its provider
     already belongs to the chain, leave it. Otherwise set `model` to the
     caller's own current model (the main agent's model, from
     `ctx.session.get` of the caller or the agent definition). See D2.
3. Resumed children (`input.sessionID` set): apply the same rule. P1 checks
   that `model` on a resumed call takes effect; if it does not, the guard
   below catches it.

Because the model is in the tool input, OpenCode creates the child session on
the right model, so the **first** request is already on the chain's provider.
No `switchModel` race.

The Claude chain also stays correct without the plugin, because the agent
frontmatter holds the Claude mapping (`utility.md` moves to
`claude-agent/haiku#low`). The plugin still enforces it, so a stray
`model: "openai/..."` from `claude` is replaced.

### Guard (both mechanisms): refuse a cross-provider request

`experimental.model.resolve` (unscoped, every `kind`): compute the session's
chain (walk `parentID` to the root main agent, cache per `sessionID` in
memory). If `event.model.providerID` is not in the chain's providers
(`anthropic` chain: `claude-agent`; `openai` chain: `openai`; see D3), then:

- if `kind` is `title`: do nothing here; the `title` hook handles it;
- otherwise throw
  `provider_chain: <agent> in a <chain> chain resolved to <provider/model>; refusing to send it`.
  P3 confirms the throw blocks the request and surfaces in the parent's tool
  result. If a throw is swallowed, log at ERROR instead and record that the
  guard only detects.

This makes "never a non-OpenAI request from a `codex` chain" a hard failure
instead of a silent leak, and covers paths that bypass the subagent tool.

### Side requests in a `codex` chain

- **Title:** `title` hook. If the session's chain is `openai` and
  `event.model.providerID !== "openai"`, set `event.result` from
  `ctx.experimental.generate.text({ model: { providerID: "openai", id:
  "gpt-6-luna" }, prompt })`, built from `event.messages` and `event.system`.
  Symmetric for the `anthropic` chain only if P4 shows a title there going to
  a non-Anthropic model (not expected: the global model is
  `claude-agent/sonnet`).
- **Compaction and generate:** P4 records which model they use. If they use
  the session's model, nothing is needed. If they use the global model, the
  guard throws for them in a `codex` chain; then implement the same
  `event.result` pattern for `compaction` (summary from
  `generate.text` on the session's own OpenAI model), or record it as an open
  limitation if the result shape cannot be produced.
- **Global `model`:** keep `"claude-agent/sonnet"` in `opencode.json`; it is
  the default for sessions with no agent model. Do not add a `small_model`
  key unless P4 shows V2 honours one and it is chain-aware.

### File layout and wiring

| Path (repo) | Change |
|---|---|
| `config/opencode/plugins/provider_chain/index.ts` | New. Default export `{ id: "provider_chain", setup }`, only `import type` from `@opencode/plugin`. Holds `MAP`, `CHAIN_OF_MAIN = { claude: "anthropic", codex: "openai" }`, `PROVIDERS = { anthropic: ["claude-agent"], openai: ["openai"] }`, merged with `ctx.options` |
| `config/opencode/plugins/provider_chain/README.md` | New. What it does, the mapping, how to check it (commands from Verification), probe results |
| `mise.toml` (`[dotfiles]`, after line 51) | `"~/.config/opencode/plugins/provider_chain" = "config/opencode/plugins/provider_chain"` |
| `config/opencode/agents/utility.md` | `model: claude-agent/haiku#low` (variant per P5) |
| `config/opencode/agents/{claude,codex}.md`, `ai/agents/claude.md` | Shared prompt body change (below), kept byte-identical. Optionally adjust the `codex.md`/`claude.md` `description` to say the subagents follow its provider |
| `ai/AGENTS.md` | One sentence in the main-agent bullet (below) |
| `ai/docs/agent_roles.md` | History, tables, fallback, pilot (below) |
| `specs/005-utility-free-pool/` | Delete, after the user confirms |

Naming follows the dotfiles skill (snake_case for new files). Load through
auto-load like `rtk.ts`; add no `plugins` entry unless P0 shows directory
plugins do not auto-load, in which case use the object form
`{ "package": "/home/henrique/.config/opencode/plugins/provider_chain" }` in
`config/opencode/opencode.json` and check it loads once.

### Shared main-agent prompt (all three copies)

Replace lines 62-67 ("If a subagent fails because its model's provider or
quota is unavailable … Never take the work over yourself.") with, under
mechanism A:

> - Your subagents run on your own provider: Anthropic when you are `claude`,
>   OpenAI when you are `codex`. In OpenCode the `provider_chain` plugin sets
>   their model; do not pass `model` to a subagent call unless the user asks
>   for a specific model from your provider.
> - If a subagent fails because its provider or quota is unavailable, tell the
>   user and stop. The fallback is to switch the whole chain: with their
>   approval, the user continues in a new session on the other main agent
>   (`codex` or `claude`). Never run the role in `general` and never take the
>   work over yourself.

Under mechanism B, the first bullet instead carries the table and the rule:

> - Your subagents run on your own provider. When you are `codex`, pass
>   `model` on every subagent call: `planner` and `reviwer`
>   `openai/gpt-6.2-sol#high`, `executor` `openai/gpt-6.1-terra#medium`,
>   `utility` `openai/gpt-6-luna#low`. When you are `claude`, never pass
>   `model` unless the user asks for a specific Anthropic model. The user has
>   asked for this standing rule, so it overrides the tool's "never set
>   model" note.

Also update the opening paragraph's "`codex` (on GPT-6.2 Sol, also used when
the Claude quota runs out)" only if needed to stay accurate; it still is.
The work-provider bullet (lines 68-70) stays.

### `ai/AGENTS.md`

In the "Main agent" bullet (lines 41-46), after "also used when the Claude
quota runs out.", add: "The subagents run on the main agent's provider:
Anthropic under `claude`, OpenAI under `codex`, so switching the main agent
switches the whole chain."

### `ai/docs/agent_roles.md`

- **History (12-28):** keep the dated roster history. Replace the Utility
  free-model sentences with one sentence: "Utility ran on free OpenCode Zen
  models (DeepSeek V4.1 Flash Free, then Big Pickle) from 2026-12-05 until
  2026-12-08." Add: "On 2026-12-08 each main agent got its own provider
  chain: under `claude` every subagent runs on Anthropic, Utility on Haiku;
  under `codex` every subagent runs on OpenAI. One set of subagent IDs; the
  `provider_chain` plugin picks the model from the calling main agent." (D1
  covers dropping the history sentence entirely.)
- **Roles table (35):** Codex row: "Same role and prompt as Claude on GPT-6.2
  Sol, with its subagents on OpenAI; used when the Claude quota runs out or
  for a second opinion."
- **Escalation (132-133):** "Agent models are fixed per chain, so escalation
  moves the reasoning, not the implementation, to the stronger model."
- **Models (139-146):** one table with columns Role | `claude` chain |
  `codex` chain | Escalation, rows from the mapping; Utility: Haiku `low` /
  GPT-6 Luna `low`. Drop the Big Pickle row text and "Sonnet 5.5 on Claude
  only if returning to the Team seat".
- **Configuration (159-180):** Utility row OpenCode column
  `claude-agent/haiku#low`. Add a paragraph: the agent files hold the Claude
  chain; `config/opencode/plugins/provider_chain` rewrites the `model` of
  every subagent call from `codex` to the OpenAI mapping (or, under B, the
  prompt rule plus the guard), and refuses any request outside the chain's
  provider.
- **Alternatives and fallback (192-231):** rename the section "Fallback and
  alternatives". The ChatGPT profile is now the configured `codex` chain, so
  drop that column from "not configured" and keep only OpenCode Go as an
  unconfigured alternative. Rewrite the fallback: when the Claude quota runs
  out, start a new `codex` session; its whole chain runs on OpenAI. No
  `general` fallback; PR review uses the reviewer of the chain in use and
  otherwise stops. Keep: verify the `openai` provider has access and quota;
  `codex` sends code to OpenAI, so for work use it only when company policy
  approves that provider. Remove the Big Pickle/DeepSeek, data-retention and
  "Big Pickle was approved for work" sentences and the Utility manual
  override.
- **Pilot (233-259):** keep items 1-3 (item 1 already covers both main
  agents; add "and that its subagents run on its provider"). Delete the
  "DeepSeek Utility pilot" subsection.

## Phase 0: probes and decision gate (Executor)

Run locally (dotfiles work stays on this machine). Throwaway probe plugins go
in the session scratchpad and are symlinked into
`~/.config/opencode/plugins/` only while probing; remove them afterwards and
commit nothing from this phase. Run `opencode reload` (or restart the
service) after adding or removing a plugin. Record every result, including
probes that could not run, in the README "Probe results".

- **P0, loading.** Symlink a trivial directory plugin
  `{ id: "probe_dir", setup(ctx) { console.info("probe_dir loaded") } }` into
  `~/.config/opencode/plugins/probe_dir/`. Confirm it loads exactly once
  (`opencode plugin list` and the server log under the path from
  `opencode debug paths`).
- **P1, gate: tool input rewrite.** Probe plugin with `tool.execute.before`
  that logs `{ tool, agent, sessionID, input }` and, when `agent === "codex"`
  and `tool === "subagent"`, sets `input.model = "openai/gpt-6-luna#low"`.
  Run `opencode run --agent codex --auto "Call the utility subagent with the
  task: reply with the word ok. Do not pass a model."`. Then find the child
  session (`opencode session export <parent>` lists the tool result's
  `sessionID`) and `opencode session export <child>`; read the model and
  variant of **every** assistant message, the first one included.
  Pass: all child messages are `openai/gpt-6-luna` with variant `low`, and the
  log shows `tool: "subagent"`, `agent: "codex"`. Also check: (a) a resumed
  call (`sessionID` set) with a different `model` changes the child's model;
  (b) a call from Code Mode (`codemode: true`) passes through the hook;
  (c) the hook runs after the built-in one, so an explicit `model` is not
  deleted.
- **P2, session fields.** In the same probe, log `ctx.session.get` of the
  child and the parent: confirm the field names for parent ID and agent.
- **P3, guard throw.** Probe `experimental.model.resolve` that throws
  `provider_chain: test` for agent `utility` in a test run. Confirm the
  request is not sent (no `http.request` for it) and the error reaches the
  parent's subagent tool result.
- **P4, side requests.** Probe that logs `experimental.model.resolve` for
  every `kind` with `(sessionID, agent, kind, model)`. In a `codex` session
  that launches `utility` and `explore`, record the model for `title`,
  `compaction` (force with `ctx.session.compact` or a long session), and the
  `explore` child. This decides whether the `title`/`compaction` handling is
  needed and what D2 resolves to.
- **P5, models and variants.** `opencode run -m <model> "reply ok"` for each
  mapping entry (`claude-agent/opus#high`, `claude-agent/sonnet#medium`,
  `claude-agent/haiku#low`, `openai/gpt-6.2-sol#high`,
  `openai/gpt-6.1-terra#medium`, `openai/gpt-6-luna#low`), then
  `opencode session export` to confirm the variant was kept and which model
  `claude-agent/haiku` resolved to. If `haiku` is not Haiku 5.5, see D4. If a
  variant is rejected, use the model without it and note it.

**Gate:** P1 passes → mechanism A. P1 fails (input change ignored, model not
honoured on the first request, or the hook cannot see the caller's agent) →
mechanism B: the plugin keeps only the guard and the side-request handling,
and the prompt carries the mapping (text above). Either way, P3 decides
whether the guard blocks or only logs. Report the gate result to the main
agent before Task 3.

## Tasks

1. Load the `dotfiles` skill; check `git status`. Run P0-P5 and record them.
2. Gate: choose A or B from P1; note the P3 and P4 consequences.
3. Write `config/opencode/plugins/provider_chain/index.ts`: under A the
   `tool.execute.before` rewrite plus the guard and side-request hooks; under
   B the guard and side-request hooks only. Log one line at setup with the
   mapping.
4. Write its `README.md` (purpose, mapping, how to verify, probe results).
5. Add the `mise.toml` mapping; run `mise run dotfiles`; confirm the link
   `~/.config/opencode/plugins/provider_chain ->
   ~/Dotfiles/config/opencode/plugins/provider_chain`. Do not touch `rtk.ts`
   or `herdr-agent-state.js`.
6. Set `config/opencode/agents/utility.md` to `claude-agent/haiku#low` (P5).
7. Update the shared prompt body in the three files (A or B text); confirm
   the three bodies hash the same.
8. Update `ai/AGENTS.md` and `ai/docs/agent_roles.md` as above.
9. After the main agent confirms with the user, delete
   `specs/005-utility-free-pool/`.
10. Run Verification. Hand off to `utility` for shipping (for example
    `feat(opencode): run each main agent's subagents on its own provider`,
    no AI attribution).

## Acceptance criteria

1. A subagent launched from `claude` sends no request to a non-Anthropic
   provider, for every request kind, the first included.
2. A subagent launched from `codex` sends no request to a non-OpenAI provider,
   for every request kind, the first included. Titles in a `codex` chain
   are produced by an OpenAI model (or by the plugin from one).
3. The subagent IDs stay `planner`, `reviwer`, `executor`, `utility`; no
   per-provider copies exist.
4. Models per chain match the mapping table, including variants (or the P5
   substitute, documented).
5. A request outside the chain's provider fails with a `provider_chain:`
   error (or, if P3 shows a throw is swallowed, is logged at ERROR and the
   limitation is documented).
6. If the plugin is not loaded, the `claude` chain still runs entirely on
   Anthropic (agent frontmatter), and under mechanism B the `codex` chain
   still follows the prompt rule.
7. The three main-agent prompt bodies are byte-identical, contain no
   `general` fallback, and describe the chain switch.
8. `ai/AGENTS.md` and `ai/docs/agent_roles.md` describe the per-chain models
   and the fallback; outside the single dated history sentence (D1), no
   tracked file outside `specs/` mentions Big Pickle, the free pool,
   `utility-pool`, the DeepSeek pilot, or the Utility manual override.
9. `specs/005-utility-free-pool/` is gone (after confirmation).
10. `git status` shows only the intended files; the plugin has no
    `node_modules`.

## Verification

- `opencode debug agents | jq -r '.[] | "\(.id) \(.model.providerID)/\(.model.id)#\(.model.variant)"'`:
  `utility` shows `claude-agent/haiku#low`; the others are unchanged.
- Server log shows the `provider_chain` setup line once.
- Criterion 2: `opencode run --agent codex --auto "Call planner, reviwer,
  executor and utility, one at a time, each with the task: reply with the
  word ok and change nothing."` Export the parent and each child with
  `opencode session export <id>` and list the model of every assistant
  message, for example
  `opencode session export <child> | jq -r '.. | objects | select(.role? == "assistant") | "\(.model.providerID // .providerID)/\(.model.id // .modelID)#\(.model.variant // "")"'`
  (adjust the path to the export's real shape). Every line is `openai/…`
  with the mapped variant.
- Criterion 1: the same with `--agent claude`; every line is
  `claude-agent/…`.
- Titles: check the session titles exist and, from the P4 probe log or the
  plugin's log line, that the `codex` title came from OpenAI.
- Criterion 5: in a `codex` run, ask the main agent to call `utility` with
  `model: claude-agent/haiku` (explicitly requested); under A it is replaced
  (log line) and the child is on Luna; then simulate a bypass with a
  temporary option that disables the rewrite and confirm the guard error.
  Restore the option.
- Criterion 6: move the plugin link aside, `opencode reload`, run the
  `claude` check again; restore the link.
- Criterion 7: `for f in config/opencode/agents/claude.md
  config/opencode/agents/codex.md ai/agents/claude.md; do awk 'f>=2{print}
  /^---$/{f++}' $f | sha256sum; done` prints one hash three times;
  `grep -n general` on them finds no fallback sentence.
- Criterion 8: `grep -rniE 'big.?pickle|deepseek-v4.1-flash-free|utility-pool|free tier|manual override' ai config`
  returns only the one history sentence.
- Report each check with its real output; mark anything not run as not run.

## Open decisions

- **D1, history sentence.** Keep one dated sentence recording the free-model
  Utility period (recommended: the file is the record of model decisions),
  or remove every mention.
- **D2, other subagents under `codex`.** `general`, `explore` and any future
  subagent are outside the mapping. Recommended: if their configured model is
  outside the chain's provider, run them on the caller's own model (for
  `codex`, `openai/gpt-6.2-sol#medium`). Alternative: map `explore` to the
  chain's Utility model (Luna `low` / Haiku `low`), which is cheaper.
- **D3, which providers count as Anthropic.** Recommended: only
  `claude-agent` (the Team seat). `anthropic` and `opencode/claude-*` are
  billed per token and `agent_roles.md` already says to avoid them; the guard
  would block them.
- **D4, Haiku version.** If `claude-agent/haiku` does not resolve to Haiku
  5.5 and no 5.5 ID is listed, use the alias anyway (recommended; it tracks
  the newest Haiku the seat offers) or pin the dated ID.
- **D5, deleting plan 005.** It is untracked, so deletion is permanent. The
  main agent confirms with the user before Task 9.
- **D6, `explore` shell permissions.** Unchanged by this plan; noted only
  because `explore` may now run on OpenAI under `codex`.
