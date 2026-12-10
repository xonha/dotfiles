// provider_chain: one provider chain per main agent.
//
// `claude` runs its subagents on Anthropic (`claude-agent`), `codex` on
// OpenAI, and `OpenCode` on OpenCode Go. `hybrid` mixes Anthropic and OpenAI:
// `planner` and `reviwer` run on Anthropic, everything else on OpenAI. The
// subagent IDs are the same; the model follows the main agent that launched
// them. See README.md and specs/006-provider-per-main-agent/.
//
// Mechanism A: `tool.execute.before` rewrites the `model` input of the
// `subagent` tool, so the child session is created on the chain's model and
// its first request is already correct. A resolve guard refuses any request
// that would leave the chain's providers.
//
// A provider or quota failure is not handled here: the main agent stops and
// reports it.

type Chain = "anthropic" | "openai" | "opencode-go" | "hybrid"

const CHAIN_OF_MAIN: Record<string, Chain> = {
  claude: "anthropic",
  codex: "openai",
  OpenCode: "opencode-go",
  hybrid: "hybrid",
}
const PROVIDERS: Record<Chain, string[]> = {
  anthropic: ["claude-agent"],
  openai: ["openai"],
  "opencode-go": ["opencode-go"],
  hybrid: ["claude-agent", "openai"],
}
const MAP: Record<Chain, Record<string, string>> = {
  anthropic: {
    planner: "claude-agent/opus#high",
    reviwer: "claude-agent/opus#high",
    executor: "claude-agent/sonnet#medium",
    utility: "claude-agent/haiku#low",
    bazzite: "claude-agent/sonnet#medium",
    dotfiles: "claude-agent/sonnet#medium",
  },
  openai: {
    planner: "openai/gpt-6.2-sol#high",
    reviwer: "openai/gpt-6.2-sol#high",
    executor: "openai/gpt-6.1-terra#medium",
    utility: "openai/gpt-6-luna#low",
    bazzite: "openai/gpt-6.1-terra#medium",
    dotfiles: "openai/gpt-6.1-terra#medium",
  },
  "opencode-go": {
    planner: "opencode-go/glm-5.4#high",
    reviwer: "opencode-go/glm-5.4#high",
    executor: "opencode-go/minimax-m4#medium",
    utility: "opencode-go/glm-5.3-flash#low",
    bazzite: "opencode-go/minimax-m4#medium",
    dotfiles: "opencode-go/glm-5.4#high",
  },
  // Anthropic for the roles that need the stronger models, OpenAI (the same
  // models as `openai`) for the rest. Valid for work projects too; company
  // approval of each provider is still the user's call.
  hybrid: {
    planner: "claude-agent/opus#high",
    reviwer: "claude-agent/opus#high",
    executor: "openai/gpt-6.1-terra#medium",
    utility: "openai/gpt-6-luna#low",
    bazzite: "openai/gpt-6.1-terra#medium",
    dotfiles: "openai/gpt-6.1-terra#medium",
  },
}

type Main = { agent: string; chain: Chain }

const providerOf = (model: string) => model.split("/")[0]
const format = (m: { providerID: string; id: string; variant?: string }) =>
  `${m.providerID}/${m.id}${m.variant && m.variant !== "none" ? `#${m.variant}` : ""}`
const parse = (model: string) => {
  const [providerID, rest = ""] = model.split("/")
  const [id, variant] = rest.split("#")
  return variant ? { providerID, id, variant } : { providerID, id }
}
export default {
  id: "provider_chain",
  async setup(ctx: any) {
    const opts = ctx?.options ?? {}
    const chainOfMain: Record<string, Chain> = { ...CHAIN_OF_MAIN, ...(opts.chainOfMain ?? {}) }
    const providers: Record<Chain, string[]> = { ...PROVIDERS, ...(opts.providers ?? {}) }
    const map: Record<Chain, Record<string, string>> = {
      anthropic: { ...MAP.anthropic, ...(opts.map?.anthropic ?? {}) },
      openai: { ...MAP.openai, ...(opts.map?.openai ?? {}) },
      "opencode-go": { ...MAP["opencode-go"], ...(opts.map?.["opencode-go"] ?? {}) },
      hybrid: { ...MAP.hybrid, ...(opts.map?.hybrid ?? {}) },
    }
    const rewrite = opts.rewrite !== false
    const cache = new Map<string, Main | null>()
    const log = (level: "info" | "error", message: string) =>
      (level === "error" ? console.error : console.info)(`provider_chain: ${message}`)

    // The chain a session runs in. A root session follows its own current
    // agent (the user can switch primary agents mid-session), so it is never
    // cached; a child's first successful lookup is cached until plugin reload.
    const mainOf = async (sessionID: string, agent?: string): Promise<Main | null> => {
      if (agent && chainOfMain[agent]) return { agent, chain: chainOfMain[agent] }
      const hit = cache.get(sessionID)
      if (hit !== undefined) return hit
      let found: Main | null = null
      let id: string | undefined = sessionID
      let cacheable = false
      for (let depth = 0; id && depth < 16; depth++) {
        const s: any = await ctx.session.get({ sessionID: id }).catch(() => undefined)
        if (!s) break
        if (depth === 0 && !s.parentID) {
          // Root session: its current agent decides; a non-main agent
          // (main, plan) is outside every chain.
          const current = agent ?? s.agent
          if (current && chainOfMain[current]) found = { agent: current, chain: chainOfMain[current] }
          break
        }
        if (depth === 0) cacheable = true
        if (s.agent && chainOfMain[s.agent]) {
          found = { agent: s.agent, chain: chainOfMain[s.agent] }
          break
        }
        id = s.parentID
      }
      if (found && cacheable) cache.set(sessionID, found)
      return found
    }

    const modelOfAgent = async (agentID: string): Promise<string | undefined> => {
      const a: any = await ctx.agent.get({ agentID }).catch(() => undefined)
      return a?.model ? format(a.model) : undefined
    }

    log(
      "info",
      `loaded; ${Object.entries(map)
        .map(([c, m]) => `${c}: ${Object.entries(m).map(([k, v]) => `${k}=${v}`).join(", ")}`)
        .join(" | ")}; rewrite=${rewrite}`,
    )

    if (rewrite) {
      await ctx.tool.hook("execute.before", async (e: any) => {
        if (e?.tool !== "subagent" || !e.input) return
        const main = await mainOf(e.sessionID, typeof e.agent === "string" ? e.agent : undefined)
        if (!main) {
          log("info", `no main agent for session ${e.sessionID}`)
          return
        }
        const input = e.input
        const requested: string | undefined = typeof input.model === "string" && input.model ? input.model : undefined
        const inChain = (model: string) => providers[main.chain].includes(providerOf(model))
        const mapped = map[main.chain][input.agent]

        let target: string | undefined
        if (mapped) {
          target = requested && inChain(requested) ? undefined : mapped
        } else if (requested && inChain(requested)) {
          target = undefined
        } else {
          // Keep configured in-chain models. Hybrid's unmapped subagents
          // run on OpenAI regardless of its primary model.
          const configured = await modelOfAgent(String(input.agent))
          if (!configured || !inChain(configured)) {
            target = main.agent === "hybrid" && main.chain === "hybrid"
              ? "openai/gpt-6.1-terra#medium"
              : await modelOfAgent(main.agent)
          }
        }
        if (!target) return
        if (requested) log("info", `replaced ${requested} with ${target} for ${input.agent} (${main.chain})`)
        input.model = target
      })
    }

    // Guard: refuse a request outside the chain's providers.
    await ctx.session.hook("experimental.model.resolve", async (e: any) => {
      if (e.kind === "title") return
      const main = await mainOf(e.sessionID, typeof e.agent === "string" ? e.agent : undefined)
      if (!main) return
      if (providers[main.chain].includes(e.model.providerID)) return
      throw new Error(
        `provider_chain: ${e.agent} in the ${main.chain} chain resolved to ${format(e.model)}; refusing to send it`,
      )
    })

    // Titles: no model call outside the chain; use a plain fallback instead.
    await ctx.session.hook("title", async (e: any) => {
      const main = await mainOf(e.sessionID, typeof e.agent === "string" ? e.agent : undefined)
      if (!main || providers[main.chain].includes(e.model.providerID)) return
      const first = JSON.stringify(e.messages ?? "").match(/"text":"([^"]{1,60})/)?.[1]
      e.result = first ?? "Session"
      log("error", `title for ${e.sessionID} would use ${format(e.model)}; set a fallback title instead`)
    })
  },
}
