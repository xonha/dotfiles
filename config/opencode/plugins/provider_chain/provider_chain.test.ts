import assert from "node:assert/strict"
import { test } from "node:test"
import plugin from "./index.ts"

const routes = {
  claude: {
    planner: "claude-agent/opus#high",
    reviwer: "claude-agent/opus#high",
    executor: "claude-agent/sonnet#medium",
    utility: "claude-agent/haiku#low",
    bazzite: "claude-agent/sonnet#medium",
    dotfiles: "claude-agent/sonnet#medium",
  },
  codex: {
    planner: "openai/gpt-6.2-sol#high",
    reviwer: "openai/gpt-6.2-sol#high",
    executor: "openai/gpt-6.1-terra#medium",
    utility: "openai/gpt-6-luna#low",
    bazzite: "openai/gpt-6.1-terra#medium",
    dotfiles: "openai/gpt-6.1-terra#medium",
  },
  OpenCode: {
    planner: "opencode-go/glm-5.4#high",
    reviwer: "opencode-go/glm-5.4#high",
    executor: "opencode-go/minimax-m4#medium",
    utility: "opencode-go/glm-5.3-flash#low",
    bazzite: "opencode-go/minimax-m4#medium",
    dotfiles: "opencode-go/glm-5.4#high",
  },
  hybrid: {
    planner: "claude-agent/opus#high",
    reviwer: "claude-agent/opus#high",
    executor: "openai/gpt-6.1-terra#medium",
    utility: "openai/gpt-6-luna#low",
    bazzite: "openai/gpt-6.1-terra#medium",
    dotfiles: "openai/gpt-6.1-terra#medium",
  },
}

// The model each main agent runs on, as `ctx.agent.get` would report it.
const mainModels: Record<string, string> = {
  OpenCode: "opencode-go/glm-5.3#high",
  hybrid: "claude-agent/opus#medium",
}

async function fixture(options = {}) {
  const root = { agent: "OpenCode" }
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

test("all six routes per chain keep their models and variants", async () => {
  const { rewrite, resolve } = await fixture()
  for (const [agent, mapping] of Object.entries(routes)) {
    for (const [role, model] of Object.entries(mapping)) {
      assert.equal(await rewrite(agent, role), model)
      await resolve(agent, model.split("/")[0])
    }
  }
})

test("OpenCode keeps an explicit Go model, rewrites other providers and blocks them at resolve", async () => {
  const { rewrite, resolve } = await fixture()
  // Differs from the planner route, so keeping it proves the explicit model won.
  const explicit = "opencode-go/minimax-m4#medium"
  const mainModel = "opencode-go/glm-5.3#high"
  assert.equal(await rewrite("OpenCode", "planner", explicit), explicit)
  assert.equal(await rewrite("OpenCode", "general", "opencode-go/glm-5.4#high"), "opencode-go/glm-5.4#high")
  assert.equal(await rewrite("OpenCode", "general", "openai/example"), mainModel)
  for (const provider of ["opencode", "openai", "claude-agent", "anthropic", "opencode-go-other"]) {
    assert.equal(await rewrite("OpenCode", "utility", `${provider}/test`), routes.OpenCode.utility)
    await assert.rejects(resolve("OpenCode", provider), /opencode-go chain resolved to .*refusing to send it/)
  }
})

test("hybrid keeps a model from either of its providers and blocks every other one", async () => {
  const { rewrite, resolve } = await fixture()
  // Each differs from that role's route, so keeping it proves the explicit model won.
  assert.equal(await rewrite("hybrid", "planner", "claude-agent/opus#xhigh"), "claude-agent/opus#xhigh")
  assert.equal(await rewrite("hybrid", "executor", "openai/gpt-6.2-sol#high"), "openai/gpt-6.2-sol#high")
  assert.equal(await rewrite("hybrid", "general", "claude-agent/sonnet#medium"), "claude-agent/sonnet#medium")
  // OpenCode Go is in no hybrid chain and neither are the look-alike providers.
  for (const provider of ["opencode-go", "opencode", "anthropic", "openai-other"]) {
    assert.equal(await rewrite("hybrid", "planner", `${provider}/test`), routes.hybrid.planner)
    assert.equal(await rewrite("hybrid", "dotfiles", `${provider}/test`), routes.hybrid.dotfiles)
    assert.equal(await rewrite("hybrid", "general", `${provider}/test`), "openai/gpt-6.1-terra#medium")
    await assert.rejects(resolve("hybrid", provider), /hybrid chain resolved to .*refusing to send it/)
  }
  for (const provider of ["claude-agent", "openai"]) await resolve("hybrid", provider)
})

test("unmapped hybrid subagents run on OpenAI even with an Opus primary", async () => {
  const { rewrite } = await fixture()
  for (const role of ["general", "explore"]) {
    assert.equal(await rewrite("hybrid", role), "openai/gpt-6.1-terra#medium")
  }
})

test("hybrid runs the other four roles on the same OpenAI models as codex", async () => {
  for (const role of ["executor", "utility", "bazzite", "dotfiles"]) {
    assert.equal(routes.hybrid[role as keyof typeof routes.hybrid], routes.codex[role as keyof typeof routes.codex])
  }
})

test("hybrid keeps main, planner and reviwer on Anthropic and guards its children", async () => {
  const { root, rewrite, resolve } = await fixture()
  root.agent = "hybrid"
  assert.equal((await rewrite("hybrid", "planner"))?.split("/")[0], "claude-agent")
  assert.equal((await rewrite("hybrid", "reviwer"))?.split("/")[0], "claude-agent")
  assert.equal(mainModels.hybrid.split("/")[0], "claude-agent")
  for (const role of ["executor", "utility", "bazzite", "dotfiles"]) {
    assert.equal((await rewrite("hybrid", role))?.split("/")[0], "openai")
  }
  // A child launched under hybrid is guarded by the hybrid chain, found by
  // walking up to the root session's agent.
  await resolve("utility", "claude-agent", "child")
  await resolve("utility", "openai", "child")
  await assert.rejects(resolve("utility", "opencode-go", "child"), /refusing to send it/)
})

test("root follows the current primary; an already-bound child keeps its chain", async () => {
  const { root, rewrite, resolve } = await fixture()
  assert.equal(await rewrite(undefined, "utility"), routes.OpenCode.utility)
  await resolve("utility", "opencode-go", "child")

  for (const agent of ["codex", "claude", "OpenCode", "hybrid"] as const) {
    // The hook agent takes priority even before the stored root agent changes.
    assert.equal(await rewrite(agent, "utility"), routes[agent].utility)
    root.agent = agent
    assert.equal(await rewrite(undefined, "utility"), routes[agent].utility)
    await resolve(agent, routes[agent].utility.split("/")[0])
  }
  root.agent = "main"
  assert.equal(await rewrite(undefined, "utility"), undefined)
  await resolve("main", "openai")
  await resolve("utility", "opencode-go", "child")
  await assert.rejects(resolve("utility", "openai", "child"), /refusing to send it/)
})

test("rewrite can be disabled without disabling the Go guard", async () => {
  const { hooks, resolve } = await fixture({ rewrite: false })
  assert.equal(hooks.has("execute.before"), false)
  await assert.rejects(resolve("OpenCode", "opencode"), /refusing to send it/)
})

test("Go titles use a plain fallback rather than an external provider", async () => {
  const { hooks } = await fixture()
  const event = {
    sessionID: "root", agent: "OpenCode", model: { providerID: "opencode", id: "test" },
    messages: [{ text: "No inference" }], result: undefined,
  }
  await hooks.get("title")!(event)
  assert.equal(event.result, "No inference")
})
