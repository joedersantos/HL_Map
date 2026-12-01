---
name: bf-ready
description: Portão de um EA para demo ou conta real (bf-ready.ps1, baseline, revisor, tag local). Só EA.
user-invocable: true
argument-hint: "demo | real [versão]"
allowed-tools: Read, Bash, Agent, AskUserQuestion
---

# /bf-ready `demo|real`

Só EA (indicador fica no protótipo). `<ferr>` = caminho das ferramentas. O veredito é o JSON de `Evidence/ready/`.

**demo**
1. `powershell -NoProfile -ExecutionPolicy Bypass -File "<ferr>\bf-ready.ps1" -Produto . -Estagio demo`.
2. `BASELINE_PENDENTE`: mostre as métricas e pergunte ao usuário se grava a baseline. Só com o **"sim"**: repita com `-SoFalhas -ConfirmarBaseline`. Nunca grave sem o "sim".

**real**
1. `... -Estagio real -Versao x.y.z`. Itens FAIL: mostre, corrija com o usuário e rode `-SoFalhas` (reexecuta só o que falhou).
2. Com os mecânicos em PASS, chame o agente **bf-revisor** em modo **completo**: produto inteiro no 1º go-live; depois só o `git diff` desde a última tag em conta real e as áreas de risco que ele toca. Achados no chat.
3. CRITICAL/HIGH bloqueiam: registre `-Revisor FAIL -Nota "..."`, corrija e reaudite. Sem eles: `-Revisor PASS -Nota "..."` (cria a tag local; push é do usuário). MEDIUM/LOW: uma linha de pendência na SPEC, se o usuário quiser.

Nunca declare "pronto" sem exit 0 do `bf-ready`.
