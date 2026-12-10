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
    dotfiles: "claude-agent/opus#medium",
  },
  codex: {
    planner: "openai/gpt-6.2-sol#high",
    reviwer: "openai/gpt-6.2-sol#high",
    executor: "openai/gpt-6.1-terra#medium",
    utility: "openai/gpt-6-luna#low",
    bazzite: "openai/gpt-6.1-terra#medium",
    dotfiles: "openai/gpt-6.2-sol#medium",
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
    executor: "opencode-go/glm-5.3#high",
    utility: "opencode-go/glm-5.3-flash#low",
    bazzite: "opencode-go/minimax-m4#medium",
    dotfiles: "opencode-go/glm-5.4#high",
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
  assert.equal(await rewrite("hybrid", "executor", "opencode-go/glm-5.4#max"), "opencode-go/glm-5.4#max")
  assert.equal(await rewrite("hybrid", "general", "claude-agent/sonnet#medium"), "claude-agent/sonnet#medium")
  // OpenAI is in no hybrid chain and neither are the look-alike providers.
  for (const provider of ["openai", "opencode", "anthropic", "opencode-go-other"]) {
    assert.equal(await rewrite("hybrid", "planner", `${provider}/test`), routes.hybrid.planner)
    assert.equal(await rewrite("hybrid", "dotfiles", `${provider}/test`), routes.hybrid.dotfiles)
    assert.equal(await rewrite("hybrid", "general", `${provider}/test`), "opencode-go/glm-5.4#high")
    await assert.rejects(resolve("hybrid", provider), /hybrid chain resolved to .*refusing to send it/)
  }
  for (const provider of ["claude-agent", "opencode-go"]) await resolve("hybrid", provider)
})

test("unmapped hybrid subagents keep the Go fallback even with an Opus primary", async () => {
  const { rewrite } = await fixture()
  for (const role of ["general", "explore"]) {
    assert.equal(await rewrite("hybrid", role), "opencode-go/glm-5.4#high")
  }
})

test("hybrid routes each role to its own provider and guards its children", async () => {
  const { root, rewrite, resolve } = await fixture()
  root.agent = "hybrid"
  assert.equal((await rewrite("hybrid", "planner"))?.split("/")[0], "claude-agent")
  assert.equal((await rewrite("hybrid", "reviwer"))?.split("/")[0], "claude-agent")
  for (const role of ["executor", "utility", "bazzite", "dotfiles"]) {
    assert.equal((await rewrite("hybrid", role))?.split("/")[0], "opencode-go")
  }
  // A child launched under hybrid is guarded by the hybrid chain, found by
  // walking up to the root session's agent.
  await resolve("utility", "claude-agent", "child")
  await resolve("utility", "opencode-go", "child")
  await assert.rejects(resolve("utility", "openai", "child"), /refusing to send it/)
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

// Quota fallback. One shared world (sessions, storage, recorded calls) so
// several setups can run against it, as OpenCode runs setup up to 3 times.
function world(rootAgent = "hybrid") {
  const sessions = new Map<string, any>([
    ["root", { id: "root", agent: rootAgent, location: { directory: "/work/project" } }],
    ["child", { id: "child", agent: "executor", parentID: "root", model: { providerID: "opencode-go", id: "glm-5.3", variant: "high" } }],
  ])
  const store = new Map<string, any>()
  const calls: { switchModel: any[]; synthetic: any[]; prompt: any[] } = { switchModel: [], synthetic: [], prompt: [] }
  const streams: { push(ev: object): void; aborted: () => boolean }[] = []
  const storage = {
    get: async (key: string) => store.get(key),
    set: async (key: string, value: any) => void store.set(key, structuredClone(value)),
    remove: async (key: string) => void store.delete(key),
    scan: async ({ prefix }: { prefix: string }) => ({
      entries: [...store].filter(([k]) => k.startsWith(prefix)).map(([key, value]) => ({ key, value })),
    }),
  }
  const subscribe = ({ types, signal }: { types?: string[]; signal?: AbortSignal }) => {
    const queue: any[] = []
    let wake: (() => void) | undefined
    const stream = {
      push(ev: any) { if (!types || types.includes(ev.type)) { queue.push(ev); wake?.() } },
      aborted: () => !!signal?.aborted,
    }
    streams.push(stream)
    signal?.addEventListener("abort", () => wake?.())
    return {
      async *[Symbol.asyncIterator]() {
        while (!signal?.aborted) {
          if (queue.length) yield queue.shift()
          else await new Promise<void>((r) => (wake = r))
        }
      },
    }
  }
  async function setup(options: object = {}) {
    const hooks = new Map<string, (event: object) => Promise<void>>()
    const register = (name: string, callback: (event: object) => Promise<void>) => hooks.set(name, callback)
    const cleanup = await plugin.setup({
      options: { now: () => 1_000, ...options },
      location: { directory: "/work/project" },
      storage,
      event: { subscribe },
      tool: { hook: register },
      agent: { get: async () => undefined },
      session: {
        hook: register,
        get: async ({ sessionID }: { sessionID: string }) => sessions.get(sessionID),
        switchModel: async (input: any) => {
          calls.switchModel.push(input)
          sessions.get(input.sessionID).model = input.model
        },
        synthetic: async (input: any) => void calls.synthetic.push(input),
        prompt: async (input: any) => void calls.prompt.push(input),
      },
    })
    return {
      hooks,
      cleanup: cleanup as (() => void) | undefined,
      async launch(subagent: string, extra: object = {}) {
        const input: any = { agent: subagent, ...extra }
        await hooks.get("execute.before")!({ tool: "subagent", sessionID: "root", agent: rootAgent, input })
        return input.model
      },
    }
  }
  const settle = async () => { for (let i = 0; i < 50; i++) await new Promise((r) => setImmediate(r)) }
  const failed = (error: object = { type: "provider.go-limit", message: "limit", status: 402, response: { body: '{"limitName":"weekly"}' } }, sessionID = "child", id = "evt_1") =>
    ({ id, created: 1_000, type: "session.execution.failed", data: { sessionID, error } })
  const emit = async (ev: object) => { for (const s of streams) if (!s.aborted()) s.push(ev); await settle() }
  const keys = (prefix: string) => [...store.keys()].filter((k) => k.startsWith(prefix))
  return { sessions, store, calls, setup, emit, failed, keys, streams }
}

test("fallback: go-limit switches the executor child, notifies the main session and continues it", async () => {
  const w = world()
  await w.setup()
  await w.emit(w.failed())
  assert.deepEqual(w.calls.switchModel, [{ sessionID: "child", model: { providerID: "claude-agent", id: "sonnet", variant: "medium" } }])
  assert.equal(w.calls.synthetic.length, 1)
  const notice = w.calls.synthetic[0]
  assert.equal(notice.sessionID, "root")
  assert.equal(notice.resume, false)
  assert.match(notice.id, /^msg_/)
  assert.match(notice.text, /weekly usage limit.*same child session on claude-agent\/sonnet#medium.*do not relaunch/s)
  assert.equal(w.calls.prompt.length, 1)
  assert.equal(w.calls.prompt[0].sessionID, "child")
  assert.match(w.calls.prompt[0].id, /^msg_/)
  assert.match(w.calls.prompt[0].text, /Continue the task.*Check the current state of the files.*do not redo/s)
  assert.deepEqual(w.store.get("fallback/child"), {
    at: 1_000, from: "opencode-go/glm-5.3#high", to: "claude-agent/sonnet#medium", limitName: "weekly", parent: "root", eventID: "evt_1",
  })
})

test("fallback: repeated events and three setups give the same IDs and one record", async () => {
  const w = world()
  await Promise.all([w.setup(), w.setup(), w.setup()])
  await w.emit(w.failed())
  await w.emit(w.failed())
  assert.ok(w.calls.synthetic.length >= 1)
  assert.equal(new Set(w.calls.synthetic.map((c) => c.id)).size, 1)
  assert.equal(new Set(w.calls.prompt.map((c) => c.id)).size, 1)
  assert.deepEqual(w.keys("fallback/"), ["fallback/child"])
  assert.equal(w.keys("fallback-day/").length, 1)
})

test("fallback: a second go-limit for the same child does nothing", async () => {
  const w = world()
  await w.setup()
  await w.emit(w.failed())
  // Even if the child were back on Go, the record stops a second switch.
  w.sessions.get("child").model = { providerID: "opencode-go", id: "glm-5.4", variant: "high" }
  await w.emit(w.failed(undefined, "child", "evt_2"))
  assert.equal(w.calls.switchModel.length, 1)
  assert.equal(w.calls.synthetic.length, 1)
  assert.equal(w.calls.prompt.length, 1)
  assert.equal(w.store.get("fallback/child").eventID, "evt_1")
})

test("fallback: other error types do nothing", async () => {
  const w = world()
  await w.setup()
  for (const type of ["provider.rate-limit", "provider.go-access", "provider.quota", "provider.free-limit", "unknown"]) {
    await w.emit(w.failed({ type, message: "OpenCode Go weekly usage limit reached", response: { body: "GoUsageLimitError" } }))
  }
  assert.deepEqual(w.calls, { switchModel: [], synthetic: [], prompt: [] })
  assert.equal(w.store.size, 0)
})

test("fallback: other roles do nothing", async () => {
  const w = world()
  await w.setup()
  for (const role of ["dotfiles", "utility", "bazzite", "planner", "reviwer", "general"]) {
    w.sessions.get("child").agent = role
    await w.emit(w.failed())
  }
  assert.equal(w.calls.switchModel.length + w.calls.synthetic.length + w.calls.prompt.length, 0)
})

test("fallback: other chains do nothing", async () => {
  for (const main of ["OpenCode", "claude", "codex", "plan"]) {
    const w = world(main)
    await w.setup()
    await w.emit(w.failed())
    assert.equal(w.calls.switchModel.length + w.calls.synthetic.length + w.calls.prompt.length, 0, main)
  }
})

test("fallback: a root session does nothing", async () => {
  const w = world()
  w.sessions.get("root").model = { providerID: "opencode-go", id: "glm-5.4" }
  w.sessions.get("root").agent = "executor"
  await w.setup()
  await w.emit(w.failed(undefined, "root"))
  assert.equal(w.calls.switchModel.length + w.calls.synthetic.length + w.calls.prompt.length, 0)
})

test("fallback: a child already on claude-agent does nothing", async () => {
  const w = world()
  w.sessions.get("child").model = { providerID: "claude-agent", id: "sonnet", variant: "medium" }
  await w.setup()
  await w.emit(w.failed())
  assert.equal(w.calls.switchModel.length + w.calls.synthetic.length + w.calls.prompt.length, 0)
})

test("fallback: resume and sticky keep the fallback in execute.before", async () => {
  const w = world()
  const p = await w.setup()
  // Before any go-limit, the executor route is Go.
  assert.equal(await p.launch("executor"), routes.hybrid.executor)
  await w.emit(w.failed())
  // Resuming the switched child keeps Sonnet instead of the Go route.
  assert.equal(await p.launch("executor", { sessionID: "child" }), "claude-agent/sonnet#medium")
  assert.equal(await p.launch("executor", { sessionID: "child", model: "opencode-go/glm-5.4#max" }), "claude-agent/sonnet#medium")
  // Sticky: a new executor goes straight to Sonnet, even when Go was asked for.
  assert.equal(await p.launch("executor"), "claude-agent/sonnet#medium")
  assert.equal(await p.launch("executor", { model: "opencode-go/glm-5.4#max" }), "claude-agent/sonnet#medium")
  // An explicit Anthropic model is still kept, and other roles are untouched.
  assert.equal(await p.launch("executor", { model: "claude-agent/opus#high" }), "claude-agent/opus#high")
  assert.equal(await p.launch("dotfiles"), routes.hybrid.dotfiles)
  // Resuming a child that never fell back follows the normal route.
  assert.equal(await p.launch("executor", { sessionID: "other" }), routes.hybrid.executor)
  // Sticky lasts at most 24 hours.
  assert.equal(w.store.get("fallback-sticky/hybrid/executor").until, 1_000 + 24 * 60 * 60 * 1000)
  const later = await w.setup({ now: () => 1_000 + 24 * 60 * 60 * 1000 + 1 })
  assert.equal(await later.launch("executor"), routes.hybrid.executor)
})

test("fallback: sticky follows retryAfterMs when the error has one", async () => {
  const w = world()
  await w.setup()
  await w.emit(w.failed({ type: "provider.go-limit", message: "limit", retryAfterMs: 60_000 }))
  assert.equal(w.store.get("fallback-sticky/hybrid/executor").until, 61_000)
})

test("fallback: the daily limit stops the switch and asks to stop and report", async () => {
  const w = world()
  await w.setup({ fallbackDailyLimit: 2 })
  for (const id of ["c1", "c2", "c3"]) {
    w.sessions.set(id, { id, agent: "executor", parentID: "root", model: { providerID: "opencode-go", id: "glm-5.4", variant: "high" } })
    await w.emit(w.failed(undefined, id, `evt_${id}`))
  }
  assert.deepEqual(w.calls.switchModel.map((c) => c.sessionID), ["c1", "c2"])
  assert.deepEqual(w.calls.prompt.map((c) => c.sessionID), ["c1", "c2"])
  assert.equal(w.calls.synthetic.length, 3)
  assert.match(w.calls.synthetic[2].text, /Stop and report/)
  assert.equal(w.store.has("fallback/c3"), false)
  // A new day starts a new count.
  const next = await w.setup({ fallbackDailyLimit: 2, now: () => 1_000 + 2 * 24 * 60 * 60 * 1000 })
  void next
  w.sessions.set("c4", { id: "c4", agent: "executor", parentID: "root", model: { providerID: "opencode-go", id: "glm-5.4" } })
  await w.emit({ ...w.failed(undefined, "c4", "evt_c4"), created: 1_000 + 2 * 24 * 60 * 60 * 1000 })
  assert.equal(w.calls.switchModel.at(-1).sessionID, "c4")
})

test("fallback: fallback:false turns it off and keeps the guard", async () => {
  const w = world()
  const p = await w.setup({ fallback: false })
  assert.equal(w.streams.length, 0)
  await w.emit(w.failed())
  assert.equal(w.calls.switchModel.length + w.calls.synthetic.length + w.calls.prompt.length, 0)
  await assert.rejects(p.hooks.get("experimental.model.resolve")!({
    sessionID: "root", agent: "hybrid", kind: "primary", model: { providerID: "openai", id: "test" },
  }), /refusing to send it/)
})

test("fallback: a disabled directory does nothing", async () => {
  const w = world()
  await w.setup({ fallbackDisabledDirectories: ["/work"] })
  await w.emit({ ...w.failed(), location: { directory: "/work/project" } })
  assert.equal(w.calls.switchModel.length, 0)
  const other = world()
  await other.setup({ fallbackDisabledDirectories: ["/work/proj"] })
  await other.emit({ ...other.failed(), location: { directory: "/work/project" } })
  assert.equal(other.calls.switchModel.length, 1)
})

test("fallback: cleanup aborts the event stream", async () => {
  const w = world()
  const p = await w.setup()
  assert.equal(typeof p.cleanup, "function")
  p.cleanup!()
  await w.emit(w.failed())
  assert.equal(w.streams[0].aborted(), true)
  assert.equal(w.calls.switchModel.length, 0)
})

test("fallback: the guard accepts the fallback target", async () => {
  const w = world()
  const p = await w.setup()
  await w.emit(w.failed())
  await p.hooks.get("experimental.model.resolve")!({
    sessionID: "child", agent: "executor", kind: "primary", model: { providerID: "claude-agent", id: "sonnet", variant: "medium" },
  })
})
