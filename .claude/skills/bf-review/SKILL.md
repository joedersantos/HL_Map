---
name: bf-review
description: Segunda opinião sob demanda do bf-revisor (somente leitura). Modo rapido por padrao; completo confere SPEC x codigo.
user-invocable: true
argument-hint: "[rapido|completo]"
allowed-tools: Read, Glob, Grep, Agent
---

# /bf-review `[rapido|completo]`

1. Chame o agente **bf-revisor** com o modo pedido (padrão `rapido`) e o escopo: o produto, ou os arquivos que o usuário citar.
2. Repasse os achados no chat, do mais grave ao menos, cada um com `arquivo:linha`. Não corrija nada nesta skill: se o usuário quiser a correção, siga com `/bf-build`.
3. Resuma: quantos CRITICAL/HIGH (bloqueiam o portão real), quantos MEDIUM/LOW, e o que o revisor não conseguiu verificar.
