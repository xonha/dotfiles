// provider_chain: one provider chain per main agent.
//
// `claude` runs its subagents on Anthropic (`claude-agent`), `codex` on
// OpenAI, and `OpenCode` on OpenCode Go. `hybrid` mixes the two: `planner`
// and `reviwer` run on Anthropic, everything else on OpenCode Go. The
// subagent IDs are the same; the model follows the main agent that launched
// them. See README.md and specs/006-provider-per-main-agent/.
//
// Mechanism A: `tool.execute.before` rewrites the `model` input of the
// `subagent` tool, so the child session is created on the chain's model and
// its first request is already correct. A resolve guard refuses any request
// that would leave the chain's providers.
//
// Quota fallback: under `hybrid`, when an `executor` child fails with
// `provider.go-limit`, the same child continues once on
// `claude-agent/sonnet#medium` and the main session gets a notice. See
// README.md, "Quota fallback".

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
  hybrid: ["claude-agent", "opencode-go"],
}
const MAP: Record<Chain, Record<string, string>> = {
  anthropic: {
    planner: "claude-agent/opus#high",
    reviwer: "claude-agent/opus#high",
    executor: "claude-agent/sonnet#medium",
    utility: "claude-agent/haiku#low",
    bazzite: "claude-agent/sonnet#medium",
    dotfiles: "claude-agent/opus#medium",
  },
  openai: {
    planner: "openai/gpt-6.2-sol#high",
    reviwer: "openai/gpt-6.2-sol#high",
    executor: "openai/gpt-6.1-terra#medium",
    utility: "openai/gpt-6-luna#low",
    bazzite: "openai/gpt-6.1-terra#medium",
    dotfiles: "openai/gpt-6.2-sol#medium",
  },
  "opencode-go": {
    planner: "opencode-go/glm-5.4#high",
    reviwer: "opencode-go/glm-5.4#high",
    executor: "opencode-go/minimax-m4#medium",
    utility: "opencode-go/glm-5.3-flash#low",
    bazzite: "opencode-go/minimax-m4#medium",
    dotfiles: "opencode-go/glm-5.4#high",
  },
  // Anthropic for the roles that need the stronger coding models, OpenCode Go
  // for the rest. Valid for work projects too; company approval of each
  // provider is still the user's call.
  hybrid: {
    planner: "claude-agent/opus#high",
    reviwer: "claude-agent/opus#high",
    executor: "opencode-go/glm-5.4#high",
    utility: "opencode-go/glm-5.3-flash#low",
    bazzite: "opencode-go/minimax-m4#medium",
    dotfiles: "opencode-go/glm-5.4#high",
  },
}

// Quota fallback (2026-12-09): the role it covers and where it sends it.
const FALLBACK: Record<string, string> = { executor: "claude-agent/sonnet#medium" }
const FALLBACK_CHAIN: Chain = "hybrid"
const FALLBACK_FROM = "opencode-go"
const FALLBACK_DAILY_LIMIT = 5
const STICKY_MAX_MS = 24 * 60 * 60 * 1000

type Main = { agent: string; chain: Chain }

const providerOf = (model: string) => model.split("/")[0]
const format = (m: { providerID: string; id: string; variant?: string }) =>
  `${m.providerID}/${m.id}${m.variant && m.variant !== "none" ? `#${m.variant}` : ""}`
const parse = (model: string) => {
  const [providerID, rest = ""] = model.split("/")
  const [id, variant] = rest.split("#")
  return variant ? { providerID, id, variant } : { providerID, id }
}
// Local calendar day, used in the dated keys that count fallbacks per day.
const dayOf = (ms: number) => {
  const d = new Date(ms)
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`
}
const safe = (id: string) => id.replace(/[^A-Za-z0-9_]/g, "")
// When the Go limit resets, from the error's retryAfterMs or a `resetsAt` in
// its body; capped at 24 hours either way.
const stickyUntil = (error: any, now: number) => {
  let until: number | undefined
  if (typeof error?.retryAfterMs === "number") until = now + error.retryAfterMs
  const raw = /"resetsAt"\s*:\s*"?([^",}]+)/.exec(error?.response?.body ?? "")?.[1]
  if (until === undefined && raw) {
    const n = Number(raw)
    const at = Number.isFinite(n) ? (n < 1e12 ? n * 1000 : n) : Date.parse(raw)
    if (Number.isFinite(at)) until = at
  }
  return Math.min(until !== undefined && until > now ? until : now + STICKY_MAX_MS, now + STICKY_MAX_MS)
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
    // `fallback: false` turns the quota fallback off and leaves the guard.
    const fallback: Record<string, string> =
      opts.fallback === false ? {} : opts.fallback && typeof opts.fallback === "object" ? { ...opts.fallback } : { ...FALLBACK }
    const fallbackChain: Chain = opts.fallbackChain ?? FALLBACK_CHAIN
    const fallbackFrom: string = opts.fallbackFrom ?? FALLBACK_FROM
    const dailyLimit: number = typeof opts.fallbackDailyLimit === "number" ? opts.fallbackDailyLimit : FALLBACK_DAILY_LIMIT
    const offIn: string[] = Array.isArray(opts.fallbackDisabledDirectories) ? opts.fallbackDisabledDirectories : []
    const now: () => number = typeof opts.now === "function" ? opts.now : Date.now
    const fallbackOffIn = (directory?: string) =>
      !!directory && offIn.some((d) => directory === d || directory.startsWith(d.endsWith("/") ? d : `${d}/`))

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
        .join(" | ")}; rewrite=${rewrite}; fallback=${
        Object.entries(fallback).map(([k, v]) => `${k}=${v}`).join(", ") || "off"
      }`,
    )

    // The fallback model a launch or resume of `role` should keep, if any:
    // the child's own fallback when it already switched (resume), otherwise
    // the role's sticky fallback after a recent go-limit (new launches).
    const fallbackFor = async (main: Main, role: string, input: any, sessionID: string) => {
      const target = fallback[role]
      if (!target || main.chain !== fallbackChain || !ctx.storage) return undefined
      if (typeof input.sessionID === "string" && input.sessionID) {
        const record: any = await ctx.storage.get(`fallback/${input.sessionID}`).catch(() => undefined)
        return record?.to
      }
      const sticky: any = await ctx.storage.get(`fallback-sticky/${fallbackChain}/${role}`).catch(() => undefined)
      if (!sticky || !(sticky.until > now())) return undefined
      if (offIn.length) {
        const s: any = await ctx.session.get({ sessionID }).catch(() => undefined)
        if (fallbackOffIn(s?.location?.directory ?? ctx.location?.directory)) return undefined
      }
      return target
    }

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

        // A child that already fell back stays there on resume, and new
        // launches go straight to the fallback while the Go limit lasts. An
        // explicit in-chain model from another provider is still kept.
        const kept = await fallbackFor(main, String(input.agent), input, e.sessionID)
        if (kept && !(requested && inChain(requested) && providerOf(requested) !== fallbackFrom)) {
          if (requested !== kept) log("info", `kept fallback ${kept} for ${input.agent} (${main.chain})`)
          input.model = kept
          return
        }

        let target: string | undefined
        if (mapped) {
          target = requested && inChain(requested) ? undefined : mapped
        } else if (requested && inChain(requested)) {
          target = undefined
        } else {
          // Keep configured in-chain models. Hybrid's unmapped subagents
          // retain their Go fallback regardless of its primary model.
          const configured = await modelOfAgent(String(input.agent))
          if (!configured || !inChain(configured)) {
            target = main.agent === "hybrid" && main.chain === "hybrid"
              ? "opencode-go/glm-5.4#high"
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

    // Quota fallback. The subagent tool always runs in the background, so
    // its after-hook never sees the child's failure; the child's own
    // `session.execution.failed` event does. Setup can run several times
    // per instance, so every write and message is idempotent: one record
    // per child and deterministic message IDs.
    const onFailed = async (ev: any) => {
      const error = ev?.data?.error
      const childID: string | undefined = ev?.data?.sessionID
      if (error?.type !== "provider.go-limit" || !childID) return
      const child: any = await ctx.session.get({ sessionID: childID }).catch(() => undefined)
      if (!child?.parentID) return
      const target = fallback[child.agent]
      if (!target) return
      const main = await mainOf(childID)
      if (!main || main.chain !== fallbackChain) return
      if (child.model?.providerID !== fallbackFrom) return
      if (!providers[fallbackChain].includes(providerOf(target))) return
      if (fallbackOffIn(ev.location?.directory ?? child.location?.directory ?? ctx.location?.directory)) return
      const key = `fallback/${childID}`
      if (await ctx.storage.get(key)) return

      const at = typeof ev.created === "number" ? ev.created : now()
      const limitName = /"limitName"\s*:\s*"([^"]+)"/.exec(error.response?.body ?? "")?.[1]
      const from = format(child.model)
      const day = dayOf(at)
      const used = await countDay(day)
      const noticeID = `msg_pcfallback_notice_${safe(childID)}`

      if (used >= dailyLimit) {
        log("error", `${child.agent} ${childID} hit provider.go-limit; daily fallback limit ${dailyLimit} reached, not switching`)
        await ctx.session.synthetic({
          sessionID: child.parentID,
          id: noticeID,
          description: `provider_chain: ${child.agent} hit the Go limit; no fallback left today`,
          text:
            `provider_chain: the ${child.agent} child ${childID} hit the OpenCode Go ${limitName ? `${limitName} ` : ""}usage limit ` +
            `(provider.go-limit). The automatic fallback already ran ${used} times today (limit ${dailyLimit}), so it was not switched. ` +
            `Stop and report to the user; do not relaunch it, resume it on another model or change chains without their approval.`,
          resume: false,
        })
        return
      }

      await ctx.storage.set(key, { at, from, to: target, limitName: limitName ?? null, parent: child.parentID, eventID: ev.id ?? null })
      await ctx.storage.set(`fallback-day/${day}/${childID}`, { at })
      await ctx.storage.set(`fallback-sticky/${fallbackChain}/${child.agent}`, { until: stickyUntil(error, at), from: childID })
      log("info", `${child.agent} ${childID} hit provider.go-limit on ${from}; continuing on ${target}`)

      await ctx.session.switchModel({ sessionID: childID, model: parse(target) })
      await ctx.session.synthetic({
        sessionID: child.parentID,
        id: noticeID,
        description: `provider_chain: ${child.agent} continues on ${target}`,
        text:
          `provider_chain: the ${child.agent} child ${childID} hit the OpenCode Go ${limitName ? `${limitName} ` : ""}usage limit ` +
          `(provider.go-limit) on ${from}. It continues in the same child session on ${target}; its earlier work is kept. ` +
          `Wait for its next background-result and do not relaunch or resume it. Tell the user about the switch.`,
        resume: false,
      })
      await ctx.session.prompt({
        sessionID: childID,
        id: `msg_pcfallback_continue_${safe(childID)}`,
        text:
          `Your previous request failed because the OpenCode Go usage limit was reached; this session now runs on ${target}. ` +
          `Continue the task from where you stopped. Check the current state of the files before changing anything, ` +
          `and do not redo steps that are already complete.`,
      })
    }

    const countDay = async (day: string) => {
      let count = 0
      let after: string | undefined
      for (let page = 0; page < 100; page++) {
        const result: any = await ctx.storage.scan({ prefix: `fallback-day/${day}/`, after, limit: 100 })
        count += result?.entries?.length ?? 0
        if (!result?.next) break
        after = result.next
      }
      return count
    }

    if (Object.keys(fallback).length && ctx.event?.subscribe && ctx.storage) {
      const controller = new AbortController()
      void (async () => {
        try {
          for await (const ev of ctx.event.subscribe({ types: ["session.execution.failed"], signal: controller.signal })) {
            await onFailed(ev).catch((err: any) => log("error", `fallback failed for ${ev?.data?.sessionID}: ${err?.message ?? err}`))
          }
        } catch (err: any) {
          if (!controller.signal.aborted) log("error", `event stream ended: ${err?.message ?? err}`)
        }
      })()
      return () => controller.abort()
    }
  },
}
