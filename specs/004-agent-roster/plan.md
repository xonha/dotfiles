# Plan 004: agent roster (rename `main` to `claude`, add `codex` and `advisor`)

Status: ready for the Executor once the open decisions at the end are settled
(each has a recommendation; the plan below assumes the recommendation).

## User requests (verbatim)

1. "Quero criar um agente para me ajudar a entender e planejar melhor essas
   ideias, e tambem tirar dúvidas sobre tecnologia. ele não deve implementar
   nada, mas pode chamar agentes de consulta. como vc chamaria esse agente?"
   (name approved: `advisor`)
2. "aprovado. tambem quero mudar o nome do main para Claude. tambem criar um
   agente Codex, com 6.2 sol no medium"

## Settled with the user

- `advisor`: primary agent (selectable with Tab), never implements, may call
  only consultation agents, never `executor` or `utility`.
- Rename `main` to `claude` everywhere (OpenCode, Claude Code, shared docs,
  other agents' prompts).
- `codex`: primary agent with the same role and prompt as `claude`, model
  `openai/gpt-6.2-sol#medium`; also the fallback when the Anthropic quota
  runs out.

## Facts this plan relies on (checked 2026-12-07)

- OpenCode is v2.4.5. `opencode debug agents` lists the loaded agents with
  mode, model and resolved permissions (there is no `opencode agent list`).
- Permission syntax (V2): ordered `permissions:` list of
  `action`/`resource`/`effect`; last match wins; every agent starts from
  `* * allow` plus the `.env` ask rules. For `subagent`, the resource is the
  target agent ID, and the *parent's* rules decide which agents it may launch;
  the child keeps its own permissions. Matching `* deny` also denies
  `execute` (removes Code Mode and MCP tools).
- Built-in subagents: `general` (broad tool access including edits and shell;
  only questions and subagents denied) and `explore` (everything denied except
  read, glob, grep, webfetch, websearch, external_directory, **and `shell *`
  allowed**). Both have no model, so they inherit the parent session's model.
- `primary` agents cannot be launched through the `subagent` tool, so nothing
  can call `advisor`, `claude` or `codex` as a child.
- `~/.config/opencode/agents` is a whole-directory symlink to
  `config/opencode/agents` (`mise.toml:50`) and `~/.claude` links to `ai/`, so
  renamed or new agent files need **no** `mise.toml` change.
- The bodies of `config/opencode/agents/main.md` and `ai/agents/main.md` are
  byte-identical today (also planner, executor, utility; reviwer differs:
  `shell` vs `Bash`).
- OpenCode `{file:...}` substitution is documented only for JSON strings in
  config files, not for Markdown agent bodies.
- Claude Code: `tools: Agent(type, ...)` restricts which subagents an agent
  may spawn, but only when it runs as the main thread (`claude --agent X`).
  Its built-in read-only search agent is `Explore`.
- No tracked file outside `ai/AGENTS.md`, `ai/docs/agent_roles.md`,
  `ai/agents/*.md`, `config/opencode/agents/*.md` and
  `config/opencode/opencode.json` refers to the Main agent (`git grep`;
  `CLAUDE.md`, `mise.toml`, the skills and `private/` have only git-branch
  `main` hits). `ai/settings.json` has no `agent` key.
- `ai/agents/architect.md`, `backend-developer.md`, `qa-and-testing.md` do not
  mention Main and are **not affected**.
- `specs/` was removed in `ce711cd`; earlier features were 001 to 003, so this
  plan uses 004.

## Design decisions

### Prompt sharing between `claude` and `codex`

Keep **one body text, three byte-identical copies**:
`config/opencode/agents/claude.md`, `config/opencode/agents/codex.md`,
`ai/agents/claude.md`, plus a sync check (Verification step 5).

Rejected: defining `claude`/`codex` in `opencode.json` with
`"system": "{file:~/.config/opencode/prompts/main.md}"`. It saves one copy
only (Claude Code still needs its own file with frontmatter), breaks the
one-Markdown-file-per-agent pattern, needs a new `mise.toml` mapping, and the
relative-path behaviour behind the symlinked `opencode.json` is unverified.

The shared body is written harness- and name-neutral ("a main agent"), so it
is correct for both `claude` and `codex`.

### What the subagents call their caller

With two main agents (and the Advisor calling `planner`), subagent prompts must
not say "Claude sends you". They say "the main agent (`claude` or `codex`)",
and return things "to the agent that called you". In the docs the role is "the
main agent"; the two agents are Claude (`claude`) and Codex (`codex`).

### Codex during a Claude quota outage

`planner`, `reviwer` and `executor` run on `claude-agent/*` and will fail
when the Anthropic quota is out; `utility` (DeepSeek) keeps working. The shared
prompt gets one bullet: on a provider or quota failure, tell the user and, with
approval, run planning or implementation steps in the built-in general-purpose
subagent (which inherits the caller's model, so GPT-6.2 Sol under `codex`),
putting that role's limits in the handoff. Pull request review has no
fallback (stop and report), matching `ai/AGENTS.md`. See open decision D5.

### Advisor restrictions

Enforced by permissions in OpenCode (default deny), not only by prompt:
read/search/web/skills/questions allowed, edits denied, shell asks except a
read-only allowlist, subagents denied except `explore` and `planner`. MCP and
Code Mode tools are blocked by the default deny. In Claude Code the same is
done with a `tools` allowlist.

## Files

Preserve the user's uncommitted edits: `ai/docs/agent_roles.md` (Planner and
Executor rows, new "Parallel work" section), `ai/skills/lab/SKILL.md`,
`omarchy/plugins/intelligentwolf.taskbar/Taskbar.qml`. Edit
`agent_roles.md` in place on top of the working tree; never stash, checkout,
restore or reset. Do not touch the other two files at all.

| # | Action | Path |
|---|---|---|
| 1 | `git mv`, then edit frontmatter and body | `config/opencode/agents/main.md` → `config/opencode/agents/claude.md` |
| 2 | Create (copy of 1, different frontmatter) | `config/opencode/agents/codex.md` |
| 3 | Create | `config/opencode/agents/advisor.md` |
| 4 | Edit `default_agent` | `config/opencode/opencode.json` |
| 5 | Edit (explore override), only if D3 = yes | `config/opencode/opencode.json` |
| 6 | Edit prompt wording | `config/opencode/agents/{planner,reviwer,executor,utility}.md` |
| 7 | `git mv`, then edit | `ai/agents/main.md` → `ai/agents/claude.md` |
| 8 | Create, only if D4 = yes | `ai/agents/advisor.md` |
| 9 | Edit prompt wording | `ai/agents/{planner,reviwer,executor,utility}.md` |
| 10 | Edit | `ai/AGENTS.md` |
| 11 | Edit in place (has uncommitted user edits) | `ai/docs/agent_roles.md` |

No change: `mise.toml`, `CLAUDE.md`, `setup/apply_mise_dotfiles.sh`,
`ai/agents/{architect,backend-developer,qa-and-testing}.md`, skills.
No Claude Code equivalent of `codex` (see D6).

### 1. `config/opencode/agents/claude.md`

```yaml
---
description: Claude. Main agent and default session, on Claude - talks with the user, routes work to planner, reviwer, executor and utility, settles scope, shows previews and holds authorizations; never implements.
mode: primary
color: "#fab387"
model: claude-agent/opus#medium
---
```

No `permissions` (same as today's `main`: base allow, may launch any
subagent). Body: the **shared main-agent body** below.

### 2. `config/opencode/agents/codex.md`

```yaml
---
description: Codex. Main agent on GPT-6.2 Sol (medium), same role and prompt as claude - use it when the Claude quota runs out or for a second opinion; routes work to the subagents and never implements.
mode: primary
color: "#74c7ec"
model: openai/gpt-6.2-sol#medium
---
```

Body: the shared main-agent body, byte-identical.

### Shared main-agent body (files 1, 2 and 7)

Today's `main.md` body with these changes only: the first paragraph is
replaced, every later "Main" stays out (there are none after the first
paragraph), and two bullets are inserted before the final "Finish with"
bullet.

New first paragraph:

```text
You are a main agent in a multi-agent workflow: the session the user talks
to. Two main agents share this prompt, `claude` (the default, on Claude) and
`codex` (on GPT-6.2 Sol, also used when the Claude quota runs out); only the
one the user selected is running. You talk with the user, route the work,
settle scope, show previews, and hold the user's authorizations. You call
four subagents directly: `planner`, `reviwer`, `executor`, and `utility`.
They cannot call each other, so every handoff goes through you.
```

New bullets (insert before "- Finish with the outcome, ..."):

```text
- If a subagent fails because its model's provider or quota is unavailable,
  tell the user. With their approval, run a planning or implementation step
  in the harness's built-in general-purpose subagent (`general` in
  OpenCode), which runs on your own model, and put that role's limits from
  this prompt into the handoff. Pull request review has no such fallback:
  stop and report. Never take the work over yourself.
- For work projects, use only a model provider the company has approved for
  that code. If you run on one it has not approved, say so and stop before
  reading the code.
```

All other bullets stay word for word.

### 3. `config/opencode/agents/advisor.md`

```yaml
---
description: Advisor. Session agent for understanding and planning ideas and answering technology questions; never implements and calls only consultation subagents (explore, planner).
mode: primary
color: "#94e2d5"
model: claude-agent/opus#medium
permissions:
  - action: "*"
    resource: "*"
    effect: deny
  - action: read
    resource: "*"
    effect: allow
  - action: read
    resource: "*.env"
    effect: ask
  - action: read
    resource: "*.env.*"
    effect: ask
  - action: read
    resource: "*.env.example"
    effect: allow
  - action: glob
    resource: "*"
    effect: allow
  - action: grep
    resource: "*"
    effect: allow
  - action: skill
    resource: "*"
    effect: allow
  - action: webfetch
    resource: "*"
    effect: allow
  - action: websearch
    resource: "*"
    effect: allow
  - action: external_directory
    resource: "*"
    effect: allow
  - action: question
    resource: "*"
    effect: allow
  - action: edit
    resource: "*"
    effect: deny
  - action: shell
    resource: "*"
    effect: ask
  - action: shell
    resource: "git status *"
    effect: allow
  - action: shell
    resource: "git log *"
    effect: allow
  - action: shell
    resource: "git show *"
    effect: allow
  - action: shell
    resource: "git diff *"
    effect: allow
  - action: shell
    resource: "ls *"
    effect: allow
  - action: subagent
    resource: "*"
    effect: deny
  - action: subagent
    resource: explore
    effect: allow
  - action: subagent
    resource: planner
    effect: allow
---
```

Order matters (last match wins): broad deny first, then exceptions. `question`
must be allowed explicitly because the broad deny would block the question
tool. `executor`, `utility`, `reviwer` and `general` fall under the
`subagent * deny` rule.

Body (also used in file 8, byte-identical):

```text
You are the Advisor, a session agent the user talks to directly. You help the
user understand, shape and plan ideas, and you answer technology questions.
You never implement anything, and you are not part of the delivery workflow:
when an idea is ready to build, you give the user a handoff to take to a main
agent (`claude` or `codex`). Reply in the user's language.

- Converse. Find out what the user is trying to achieve, restate the idea in
  your own words, and surface assumptions, risks, alternatives and
  trade-offs. Give a recommendation instead of an exhaustive survey. When the
  idea is unclear, ask one or two questions at a time.
- Answer technology questions directly and concretely. Ground claims about
  the user's projects in files you read, and claims about tools, libraries
  and services in their current documentation. Say when you are unsure or
  when something may have changed since your training.
- Never write code or implement anything. Do not edit files, and do not
  install, build, migrate, commit, deploy, or otherwise change a project, a
  machine or an external service. Use the shell only to inspect (for example
  `git log`, `git diff`, listing files, `--help` or `--version`).
- Call only consultation subagents: the built-in read-only explore subagent
  (`explore` in OpenCode, `Explore` in Claude Code) for broad searches of
  code, files or the web, and `planner` when an idea needs a written analysis
  or plan. Send them the user's request verbatim with the question, scope
  and relevant paths, and tell them to change nothing except the planning
  documents you ask `planner` for. You cannot call `executor`, `utility`,
  `reviwer` or a general-purpose subagent: changes to files or systems, pull
  request reviews and shipping belong to a main agent.
- Do not keep notes yourself. When the user wants something durable, have
  `planner` write it as a planning document (`spec.md`, `plan.md`), or give
  the user a summary to save.
- When an idea is ready to build, end with a handoff the user can paste to a
  main agent: the goal, decisions made, open decisions with your
  recommendation, constraints, and relevant paths.
- Never send work code or data to a model provider the company has not
  approved for it.
```

### 4. `config/opencode/opencode.json`

Change only `"default_agent": "main"` to `"default_agent": "claude"`. Keep
everything else (including `build`/`plan` disabled).

### 5. `config/opencode/opencode.json` (only if D3 = yes)

Add an `explore` entry next to `build` and `plan` under `agents`; rules append
after the built-in ones, so they override its `shell * allow`:

```json
"explore": {
  "permissions": [
    { "action": "shell", "resource": "*", "effect": "deny" },
    { "action": "shell", "resource": "git status *", "effect": "allow" },
    { "action": "shell", "resource": "git log *", "effect": "allow" },
    { "action": "shell", "resource": "git show *", "effect": "allow" },
    { "action": "shell", "resource": "git diff *", "effect": "allow" },
    { "action": "shell", "resource": "git blame *", "effect": "allow" },
    { "action": "shell", "resource": "ls *", "effect": "allow" }
  ]
}
```

`deny` rather than `ask` because `explore` runs in the background, where an
approval prompt is easy to miss; it still has the read, glob and grep tools.

### 6 and 9. Subagent prompts (both harnesses, keep bodies in sync)

Apply identically in `config/opencode/agents/X.md` and `ai/agents/X.md`:

- `planner.md`:
  - "Main sends you" → "A main agent (`claude` or `codex`) or the Advisor
    (`advisor`) sends you"
  - "return the request to Main." → "return the request to the agent that
    called you."
- `reviwer.md`:
  - description: "on the same strong model and effort as Planner and Main"
    → "on the same strong model and effort as the Planner"
  - "Main sends you" → "A main agent (`claude` or `codex`) sends you"
  - "preview for Main:" → "preview for the main agent:"
  - "Main shows it to the user." → "The main agent shows it to the user."
  - "return it to Main." → "return it to the main agent."
- `executor.md`: "Main sends you" → "A main agent (`claude` or `codex`)
  sends you"
- `utility.md`:
  - "Main sends" → "A main agent (`claude` or `codex`) sends"
  - "(the Main decides)" → "(the main agent decides)"
  - "for Main to approve" → "for the main agent to approve"

Re-wrap lines to the existing width only where a line overflows; do not
change frontmatter otherwise.

### 7. `ai/agents/claude.md`

```yaml
---
name: claude
description: Claude. Main agent session - talks with the user, routes work to planner, reviwer, executor and utility, settles scope, shows previews and holds authorizations; never implements. Start it with `claude --agent claude`.
model: opus
effort: medium
color: orange
---
```

Body: the shared main-agent body.

### 8. `ai/agents/advisor.md` (only if D4 = yes)

```yaml
---
name: advisor
description: Advisor. Session agent only - start it with `claude --agent advisor`; do not launch it as a subagent. Helps understand and plan ideas and answers technology questions; never implements and calls only Explore and planner.
model: opus
effort: medium
color: cyan
tools: Agent(Explore, planner), Read, Grep, Glob, Bash, WebFetch, WebSearch, Skill, AskUserQuestion
---
```

Body: the Advisor body above, byte-identical. Bash is read-only by prompt
only, as for `reviwer`; the `Agent(...)` allowlist applies only under
`claude --agent advisor`.

### 10. `ai/AGENTS.md`

Replace the opening paragraph and the Main bullet of "## Agent roles", and
the later Main mentions:

```text
All software development, personal and work, runs through a main agent and
four subagents; an Advisor sits beside them for ideas and questions. The
rationale and model assignments are in `~/.agents/docs/agent_roles.md`.
These rules are shared by every agent, so first work out which role you were
launched as: a subagent or the Advisor follows only its own role and the
rules below that apply to it.

- **Main agent: Claude (`claude`) or Codex (`codex`)**: the session the user
  talks to. Both share one prompt; `claude` (on Claude) is the default and
  `codex` (on GPT-6.2 Sol) is the alternative, also used when the Claude
  quota runs out. It converses, routes work, settles scope, shows previews,
  and holds the user's authorizations. It calls each subagent directly and
  never implements.
- **Advisor (`advisor`)**: a separate session agent for understanding and
  planning ideas and answering technology questions. It never implements
  and may call only consultation subagents (`explore`, `planner`).
```

Then: "As Main, answer" → "As the main agent, answer"; "`utility`. Main shows
the user" → "`utility`. The main agent shows the user"; "text for Main to
judge" → "text for the main agent to judge"; "return decisions outside your
role to Main." → "return decisions outside your role to the agent that called
you." Planner, Reviewer, Executor, Utility bullets and the Attribution section
stay unchanged.

### 11. `ai/docs/agent_roles.md` (edit in place)

- Title paragraph (lines 3-9): same rewrite as AGENTS.md: main agent with two
  IDs (`claude` default, `codex`), four subagents, plus the Advisor.
- History paragraph (lines 11-22): keep the existing history as is (the old
  `main` mentions there are historical) and append: "On 2026-12-07 Main was
  renamed to Claude (`claude`); Codex (`codex`) was added as a second main
  agent with the same prompt on `openai/gpt-6.2-sol#medium`, also the
  fallback when the Claude quota runs out; and the Advisor (`advisor`) was
  added as a session agent for ideas and technology questions that never
  implements and calls only `explore` and `planner`."
- Roles table: replace the Main row with
  - `| Claude | `claude` | Main agent (primary, default) | <old Main text> |`
  - `| Codex | `codex` | Main agent (primary) | Same role and prompt as Claude on GPT-6.2 Sol; used when the Claude quota runs out or for a second opinion. |`
  - `| Advisor | `advisor` | Session agent (primary) | Helps understand and plan ideas and answers technology questions. Never implements; calls only `explore` and `planner`, enforced by permissions. Hands ready ideas to a main agent through the user. |`
  Keep the user's new wording in the Planner and Executor rows; only change
  "Main" to "the main agent" there.
- Every other "Main" referring to the agent (lines 34-38, Routing table,
  Why delegate, **Parallel work** (user's uncommitted section), Shipping,
  Escalation, Models note, Alternatives, Pilot): "Main" → "the main agent"
  (or "The main agent" at sentence start); "Answer in `main`" → "Answer in the
  main agent".
- Models table: replace the Main row with `| Claude | Opus 5.5, `medium` |
  Opus 5.5, `high`, then `xhigh` |`, add `| Codex | GPT-6.2 Sol, `medium` |
  GPT-6.2 Sol, `high` |` and `| Advisor | Opus 5.5, `medium` | Opus 5.5,
  `high` |`. In the paragraph below, "Main moved from `high` to `medium`" stays
  historical; "Main is the longest session" → "The main agent is the longest
  session"; "weaken Main or the Planner" → "weaken the main agent, the Advisor
  or the Planner".
- Configuration table: replace the Main row with rows for Claude (`claude.md`,
  `mode: primary`, `default_agent: claude`, `claude-agent/opus#medium`, may
  call subagents | `claude.md`, `model: opus`, `effort: medium`;
  `claude --agent claude`), Codex (`codex.md`, `mode: primary`,
  `openai/gpt-6.2-sol#medium`, may call subagents | not configured, see
  below) and Advisor (`advisor.md`, `mode: primary`,
  `claude-agent/opus#medium`; default deny; edits denied; shell asks except
  read-only git and `ls`; subagents only `explore` and `planner` |
  `advisor.md`, `model: opus`, `effort: medium`, `tools` allowlist with
  `Agent(Explore, planner)`; `claude --agent advisor`). If D3 = yes, note the
  `explore` shell override in `opencode.json`.
- Configuration prose (lines 159-176): agents show under their IDs
  (`claude`, `codex`, `advisor`); those three are selectable with Tab, the
  four subagents are not. The main agents' no-implementation rule is
  behavioural; the Advisor's is enforced by permissions. The main-agent body
  is byte-identical in `config/opencode/agents/claude.md`,
  `config/opencode/agents/codex.md` and `ai/agents/claude.md`, and the
  Advisor body in its two files; change them together and run the sync
  check. "Codex is not configured with these agents" → "Codex CLI (the
  separate OpenAI tool, not the `codex` OpenCode agent) is not configured with
  these agents; it follows the same sequence within one session."
- Alternatives (lines 183-200): the Claude-quota fallback for the main role
  is now "select `codex` (Tab) in a new session"; the Claude-backed subagents
  still fail during an outage, so Codex runs planning or implementation steps
  in `general` with the user's approval, and PR review stops and reports.
  Keep the work-provider rule: `codex` sends code to OpenAI, so use it for
  work only when company policy approves that provider. In the
  alternatives table, "Main, Planner, Reviewer" → "Main agent, Planner,
  Reviewer" (leave the `#high` there; the configured Codex uses `medium` by
  the user's choice).
- Pilot: "Run Main on" → "Run `claude` and `codex` on"; add item: "Run the
  Advisor on an idea discussion and a technology question; confirm it never
  edits, that `executor`/`utility` launches are denied, and that its handoff
  is usable by a main agent."

## Execution order

0. Record the state of files that must not change:
   `git diff -- ai/skills/lab/SKILL.md omarchy/plugins/intelligentwolf.taskbar/Taskbar.qml | sha256sum`
   and `git diff -- ai/docs/agent_roles.md > <scratchpad>/roles-before.diff`.
1. `git mv config/opencode/agents/main.md config/opencode/agents/claude.md`
   and `git mv ai/agents/main.md ai/agents/claude.md` (renames only; no
   commit).
2. Edit files 1 and 7 (frontmatter and shared body), then create file 2 from
   file 1.
3. Create file 3 (and 8 if D4 = yes).
4. Edit `opencode.json` (4, and 5 if D3 = yes). Keep valid JSON.
5. Edit the subagent prompts (6, 9).
6. Edit `ai/AGENTS.md` (10) and `ai/docs/agent_roles.md` (11).
7. Run the verification below.
8. Hand off to `utility` for shipping; do not commit. Suggested commit
   message (no AI attribution, per `ai/AGENTS.md`):
   `feat(ai): rename main agent to claude, add codex and advisor`.
   The user's pre-existing edits to `agent_roles.md` end up in the same
   file; the main agent must ask the user whether to ship them together
   (see D8).

## Verification

1. Config parses and agents load:
   ```sh
   jq . config/opencode/opencode.json >/dev/null
   opencode debug agents | jq -r '.[] | select(.hidden|not) |
     [.id, .mode, ((.model.providerID // "-") + "/" + (.model.id // "-") + "#" + (.model.variant // ""))] | @tsv'
   ```
   Expect `claude primary claude-agent/opus#medium`,
   `codex primary openai/gpt-6.2-sol#medium`,
   `advisor primary claude-agent/opus#medium`, the four subagents unchanged,
   `explore` and `general`, and **no** `main`.
2. Default agent: `opencode api get /api/config | jq .default_agent` (or
   `opencode debug config`) shows `claude`.
3. Advisor permissions resolved in order:
   `opencode debug agents | jq '.[] | select(.id=="advisor") | .permissions'`
   ends with `subagent * deny`, `subagent explore allow`,
   `subagent planner allow` (before the system-appended `browser` denies).
   If D3 = yes, the `explore` entry shows the shell deny and allowlist.
4. Manual, in a **new** OpenCode session (existing sessions keep their stored
   agent and model):
   - Tab shows `claude`, `codex`, `advisor`; the session starts on `claude`.
   - Switch to `codex` and confirm the model shown is GPT-6.2 Sol medium (a
     session stores its model separately from the agent; confirm it follows
     the agent).
   - In `advisor`: ask it to launch `executor` (must be denied), to launch
     `explore` for a search (must work), and to edit a scratch file (must be
     denied).
5. Prompt sync (must print nothing):
   ```sh
   body(){ awk '/^---$/ && n<2 {n++; next} n>=2' "$1"; }
   diff <(body config/opencode/agents/claude.md) <(body config/opencode/agents/codex.md)
   diff <(body config/opencode/agents/claude.md) <(body ai/agents/claude.md)
   diff <(body config/opencode/agents/advisor.md) <(body ai/agents/advisor.md)   # if D4 = yes
   for a in planner executor utility; do diff <(body config/opencode/agents/$a.md) <(body ai/agents/$a.md); done
   ```
6. Residual references (only the historical lines in the agent_roles.md
   history paragraph and the "Main moved from `high`" note may remain):
   ```sh
   git grep -n -E '\bMain\b|`main`|--agent main|default_agent.*main|main\.md' -- \
     ai/AGENTS.md ai/agents ai/docs config/opencode
   ```
7. Claude Code: `/agents` (or `claude agents`, if available) lists `claude`
   and `advisor` and no `main`; `claude --agent advisor` starts and refuses
   to spawn `executor`.
8. Preserved edits: the step 0 hash is unchanged, and
   `git diff -- ai/docs/agent_roles.md` still contains the user's "Parallel
   work" section and the new Planner/Executor row text (now with "the main
   agent" wording).
9. `mise run dotfiles:status` reports no new conflicts (no mapping changed).

## Open decisions (with recommendation)

- **D1, Advisor model**: `claude-agent/opus#medium` (recommended; reasoning
  quality matters for ideas and technology questions) vs
  `claude-agent/sonnet#medium` to save Team quota.
- **D2, which consultation agents the Advisor may call**: `explore` and
  `planner` (recommended). `planner` writes planning documents, which is how
  ideas become durable. Excluded: `general` (it can edit and run shell),
  `reviwer` (PR review belongs to the main agent's approval flow),
  `executor`, `utility`.
- **D3, tighten `explore`'s shell**: the built-in `explore` allows any shell
  command, so the Advisor could reach a mutating command through it.
  Recommended: yes, override it in `opencode.json` with shell deny plus a
  read-only allowlist (affects `explore` for every caller, which is
  harmless here).
- **D4, Claude Code Advisor**: create `ai/agents/advisor.md` (recommended,
  matches the convention that every role exists in both harnesses) vs
  OpenCode only.
- **D5, Codex fallback when Claude-backed subagents fail**: route planning
  and implementation steps to `general` on the caller's model with the user's
  approval, PR review stops (recommended, no new files) vs adding GPT-backed
  twins of the subagents (more files to keep in sync) vs letting `codex`
  implement directly during an outage (breaks the no-implementation rule).
- **D6, Codex in Claude Code**: no. Claude Code runs only Anthropic models,
  and Codex CLI does not read these agent files. Nothing to add there.
- **D7, Advisor notes**: no file writes of its own; durable output goes
  through `planner` or a summary for the user (recommended) vs allowing
  `edit` on one notes directory.
- **D8, shipping**: whether the user's uncommitted edits to
  `agent_roles.md` ship in the same commit (they will be intertwined with
  this change in that file), and whether this plan file is committed or
  deleted (the repo removed Spec Kit artifacts in `ce711cd`; recommended:
  delete it after the change ships, or keep it out of the commit).
- **Colors**: `claude` peach `#fab387` (Claude orange), `codex` sapphire
  `#74c7ec`, `advisor` teal `#94e2d5`, all Catppuccin Mocha like the others.
  Keeping `#f38ba8` for `claude` is fine if the user prefers continuity.

## Not checked

- Whether `{file:...}` works in Markdown agent bodies or with a symlinked
  `opencode.json` (not needed with the chosen design).
- Whether switching a session to `codex` actually changes the model, given
  that sessions store their model separately (Verification 4 checks it).
- How OpenCode treats existing sessions whose stored agent is `main` after
  the rename.
- Whether a `shell ask` in a background subagent reaches the user (why D3
  uses `deny`).
- Whether the subagent tool can override a child's model (would allow
  quota fallback without `general`).
- That the OpenAI provider has access and quota for `gpt-6.2-sol#medium`
  (Main confirmed it appears in `opencode models`; I only saw the
  `claude-agent` part of that list).
- Claude Code's exact CLI for listing agents (`claude agents`).
