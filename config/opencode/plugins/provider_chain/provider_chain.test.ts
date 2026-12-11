import assert from "node:assert/strict"
import { test } from "node:test"
import plugin from "./index.ts"

const routes = {
  claude: {
    planner: "claude-agent/opus#high",
    reviwer: "claude-agent/opus#high",
    executor: "claude-agent/sonnet#medium",
    utility: "claude-agent/haiku#low",
  },
  codex: {
    planner: "openai/gpt-6.2-sol#high",
    reviwer: "openai/gpt-6.2-sol#high",
    executor: "openai/gpt-6.1-terra#medium",
    utility: "openai/gpt-6-luna#low",
  },
}

// The model each main agent runs on, as `ctx.agent.get` would report it.
const mainModels: Record<string, string> = {
  claude: "claude-agent/opus#medium",
  codex: "openai/gpt-6.2-sol#medium",
}

async function fixture(options = {}) {
  const root = { agent: "codex" }
  const sessions = new Map([
    ["root", root],
    ["child", { agent: "utility", parentID: "root" }],
  ])
  const hooks = new Map<string, (event: object) => Promise<void>>()
  const register = (name: string, callback: (event: object) => Promise<void>) => hooks.set(name, callback)
  await plugin.setup({
    options,
    tool: { hook: register },
    session: { hook: register, get: async ({ sessionID }: { sessionID: string }) => sessions.get(sessionID) },
    agent: {
      get: async ({ agentID }: { agentID: string }) => {
        const model = mainModels[agentID]
        if (!model) return undefined
        const [providerID, rest] = model.split("/")
        const [id, variant] = rest.split("#")
        return { model: { providerID, id, variant } }
      },
    },
  })
  return {
    root,
    hooks,
    async rewrite(agent: string | undefined, subagent: string, model?: string) {
      const input = { agent: subagent, model }
      await hooks.get("execute.before")!({ tool: "subagent", sessionID: "root", agent, input })
      return input.model
    },
    resolve(agent: string, providerID: string, sessionID = "root") {
      return hooks.get("experimental.model.resolve")!({
        sessionID, agent, kind: "primary", model: { providerID, id: "test" },
      })
    },
  }
}

test("all four routes per chain keep their models and variants", async () => {
  const { rewrite, resolve } = await fixture()
  for (const [agent, mapping] of Object.entries(routes)) {
    for (const [role, model] of Object.entries(mapping)) {
      assert.equal(await rewrite(agent, role), model)
      await resolve(agent, model.split("/")[0])
    }
  }
})

test("codex keeps an explicit OpenAI model, rewrites other providers and blocks them at resolve", async () => {
  const { rewrite, resolve } = await fixture()
  // Differs from the planner route, so keeping it proves the explicit model won.
  const explicit = "openai/gpt-6.1-terra#medium"
  assert.equal(await rewrite("codex", "planner", explicit), explicit)
  assert.equal(await rewrite("codex", "general", "openai/gpt-6.2-sol#high"), "openai/gpt-6.2-sol#high")
  assert.equal(await rewrite("codex", "general", "claude-agent/example"), mainModels.codex)
  for (const provider of ["opencode", "opencode-go", "claude-agent", "anthropic", "openai-other"]) {
    assert.equal(await rewrite("codex", "utility", `${provider}/test`), routes.codex.utility)
    await assert.rejects(resolve("codex", provider), /openai chain resolved to .*refusing to send it/)
  }
})

test("claude blocks every provider but claude-agent", async () => {
  const { rewrite, resolve } = await fixture()
  assert.equal(await rewrite("claude", "general", "openai/example"), mainModels.claude)
  for (const provider of ["opencode", "opencode-go", "openai", "anthropic"]) {
    assert.equal(await rewrite("claude", "planner", `${provider}/test`), routes.claude.planner)
    await assert.rejects(resolve("claude", provider), /anthropic chain resolved to .*refusing to send it/)
  }
})

test("removed main agents are outside every chain", async () => {
  const { root, rewrite } = await fixture()
  for (const agent of ["OpenCode", "hybrid"]) {
    root.agent = agent
    assert.equal(await rewrite(agent, "utility", "opencode-go/test"), "opencode-go/test")
  }
})

test("root follows the current primary; an already-bound child keeps its chain", async () => {
  const { root, rewrite, resolve } = await fixture()
  assert.equal(await rewrite(undefined, "utility"), routes.codex.utility)
  await resolve("utility", "openai", "child")

  for (const agent of ["claude", "codex"] as const) {
    // The hook agent takes priority even before the stored root agent changes.
    assert.equal(await rewrite(agent, "utility"), routes[agent].utility)
    root.agent = agent
    assert.equal(await rewrite(undefined, "utility"), routes[agent].utility)
    await resolve(agent, routes[agent].utility.split("/")[0])
  }
  root.agent = "main"
  assert.equal(await rewrite(undefined, "utility"), undefined)
  await resolve("main", "claude-agent")
  await resolve("utility", "openai", "child")
  await assert.rejects(resolve("utility", "claude-agent", "child"), /refusing to send it/)
})

test("rewrite can be disabled without disabling the guard", async () => {
  const { hooks, resolve } = await fixture({ rewrite: false })
  assert.equal(hooks.has("execute.before"), false)
  await assert.rejects(resolve("codex", "opencode"), /refusing to send it/)
})

test("titles use a plain fallback rather than a provider outside the chain", async () => {
  const { hooks } = await fixture()
  const event = {
    sessionID: "root", agent: "codex", model: { providerID: "opencode", id: "test" },
    messages: [{ text: "No inference" }], result: undefined,
  }
  await hooks.get("title")!(event)
  assert.equal(event.result, "No inference")
})
