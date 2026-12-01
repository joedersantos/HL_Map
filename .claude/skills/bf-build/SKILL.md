---
name: bf-build
description: Constrói o produto a partir do SPEC.md - código, testes de matemática pura, bf-test e conferência no terminal portable.
user-invocable: true
argument-hint: "[ajuste em texto livre]"
allowed-tools: Read, Glob, Grep, Edit, Write, Bash, AskUserQuestion
---

# /bf-build

`<ferr>` = caminho das ferramentas da linha de sessão. Padrões: `.claude/standards/MQL5.md` (e `ROBO.md` em EA); leia só o que a tarefa exige.

1. **Plano no chat**: 3 a 6 passos curtos, sem esperar aprovação. Pare só se a SPEC for ambígua (até 4 perguntas, múltipla escolha).
2. **Código**: matemática pura numa classe testável (`.mqh`); o `.mq5` só liga. Não edite `Include/Bifrost/`. EA: monte **peça a peça** na mesma sessão, na ordem da tabela de composição.
3. **Testes** em `Tests/<Nome>Tests.mq5` (molde `Test_Skeleton.mq5`): oráculo = exemplo numérico da SPEC, escrito antes de olhar a saída; borda, parâmetro inválido, barra 0 não altera o resultado.
4. **Verifique**: `powershell -NoProfile -ExecutionPolicy Bypass -File "<ferr>\bf-test.ps1" -Produto .`. Só vale o `verdict` do JSON em `Evidence/test/`. FAIL: corrija e repita. Nunca diga "passou" sem o JSON.
5. `bf-sync.ps1` liga o produto ao terminal portable. **Indicador**: script `Tests/Visual<Nome>.mq5` que anexa o indicador (`ChartIndicatorAdd`) e grava `ChartScreenShot`, rodado por `bf-run-script`; confira a imagem contra os Critérios de aceite. **EA**: crie `Tester/presets/<cenario>.ini` (molde `templates/tester`), registre `backtest.defaultScenario` no `bifrost.json` e rode `bf-backtest.ps1 -Scenario <cenario>` (cenário curto).
6. Mostre o que o `bf-test` e a conferência disseram e o que ficou pendente. Ajustes depois: fale no chat, rode o `bf-test`, faça commit. Mudou matemática ou risco: uma linha em `Decisões` da SPEC.
