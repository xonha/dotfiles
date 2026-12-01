# Níveis de modelo para desenvolvimento com Spec Kit

Divisão de modelos por papel no fluxo do Spec Kit, usando a assinatura Claude
Team (trabalho), a assinatura ChatGPT pessoal (provider `openai` no OpenCode)
e o OpenCode Go.

## Papéis

| Papel | Fases do Spec Kit |
|---|---|
| Planejador | `constitution`, `specify`, `clarify`, `plan`, `analyze`, `staff-review-run`, decisões de arquitetura e bugs difíceis |
| Executor | `tasks`, `implement`, `checklist`, `qa-run` |
| Utilitário | `tldr-generate`, `agent-context-update`, `taskstoissues`, `ship-run`, commits, buscas e edições simples |

## Famílias da OpenAI

Pelo preço de referência (models.dev, por 1M tokens de entrada/saída), as
famílias equivalem a:

| Família | Modelo mais novo | Preço | Equivalente Anthropic |
|---|---|---|---|
| Astra | `gpt-6.2-astra` | $8 / $40 | Fable (topo, gasta cota rápido) |
| Sol | `gpt-6.2-sol` | $2 / $10 | entre Sonnet e Opus |
| Terra | `gpt-6.1-terra` | $1 / $5 | Sonnet barato |
| Luna | `gpt-6-luna` | $0,10 / $0,50 | Haiku |

As variantes `-fast` são o mesmo modelo com prioridade de velocidade e gastam
mais cota. Evitar GPT-5.x (mais antigos e mais caros) e as `-healthcare`.

## Trabalho (Claude Team)

| Papel | Principal | Escalada |
|---|---|---|
| Planejador | `anthropic/claude-opus-5-5:high` | `anthropic/claude-opus-5-5:xhigh` |
| Executor | `anthropic/claude-sonnet-5-5:medium` | Opus |
| Utilitário | `anthropic/claude-haiku-5-5:low` | Sonnet |

Com o OpenCode Go, o executor e o utilitário podem ir para
`opencode-go/glm-5.3` e `opencode-go/deepseek-v4.1-flash`, se a política da
empresa permitir. A assinatura ChatGPT pessoal não entra em código de trabalho.

## Projetos pessoais (ChatGPT)

| Papel | Principal | Escalada |
|---|---|---|
| Planejador | `openai/gpt-6.2-sol:high` | `openai/gpt-6.2-sol:xhigh`, depois `gpt-6.2-astra:high` |
| Executor | `openai/gpt-6.1-terra:medium` | `openai/gpt-6.2-sol:medium` |
| Utilitário | `openai/gpt-6-luna:low` | `openai/gpt-6.1-terra:low` |

Assim os projetos pessoais não usam o assento da empresa. Com o Go, o executor
e o utilitário podem ir para a franquia dele (`glm-5.3`,
`deepseek-v4.1-flash`) e a cota do ChatGPT fica para o planejamento.

## Escalada

- Executor errou a mesma task duas vezes → modelo de escalada do executor.
- Travou de novo ou virou decisão de arquitetura → planejador.
- Planejador sem saída em problema difícil → mesma sessão em `xhigh`.
  Trocar só o thinking preserva melhor o cache do que trocar de modelo.

## Fluxo

1. Sessão de planejamento com o planejador: `specify` → `clarify` → `plan` → `analyze`.
2. Sessão nova de execução com o executor: `tasks` → `implement` → `qa-run`.
   Separar as sessões evita trocar de modelo no meio do caminho, o que perde o
   cache de prompt.
3. Tarefas utilitárias com o modelo utilitário.
4. Review final com o planejador.

Para conversas gerais (dúvidas, configuração), o executor em medium basta.

## OpenCode Go

Quando assinar, os modelos recomendados são:

| Papel | Modelo | Alternativa |
|---|---|---|
| Planejador | `opencode-go/kimi-k3.1-pro` ou `opencode-go/glm-5.3` em high | — |
| Executor | `opencode-go/glm-5.3` | `opencode-go/kimi-k2.7-code` |
| Utilitário | `opencode-go/deepseek-v4.1-flash` | `opencode-go/glm-5.3-flash` |

## Evitar

- Claude pelo OpenCode Zen (`opencode/claude-*`): é cobrado por token, e o mesmo
  modelo já está incluído no assento Team.
- Modelos com `training: true` na API do Go (`*-contributor`, gratuitos stealth)
  e modelos sem retenção zero (`zdr: false`) para código de trabalho.
- `claude-fable-5-2` e `gpt-6.2-astra` no dia a dia: custam o dobro do
  planejador e esgotam a cota.
- Claude 4.x, GPT-5.x e aliases com data (`*-2025xxxx`): versões antigas ou
  duplicadas.
- `xhigh`/`max` como padrão: só na escalada. Thinking alto em tarefas
  mecânicas gasta tokens de saída sem ganho.

## Custo e thinking

O preço por token não muda com o nível de thinking, mas o raciocínio é cobrado
como token de saída: thinking alto gasta mais por tarefa. Em sessões de
agente, a entrada reenviada a cada passo costuma pesar mais que a saída, então
um modelo maior com thinking baixo continua mais caro que um menor.

## Pendências

- Comparar `gpt-6.1-terra`, `glm-5.3`, `kimi-k2.7-code` e `claude-sonnet-5-5`
  no mesmo `implement` antes de fixar o executor.
- Medir quanto o plano ChatGPT aguenta de `implement` antes de bater o limite.
- Confirmar se a política da empresa permite enviar código de trabalho ao
  OpenCode Go e usar o assento Team em projetos pessoais.
- Conferir o preço e a franquia dos planos Go e Go Plus.

A lista de modelos do Go está em `https://opencode.ai/zen/go/v1/models`
(campos `go.monthly_usage`, `go.training` e `go.zdr`).
