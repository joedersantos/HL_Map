# Bifrost 2.0 — regras centrais

1. Sucesso de compilação, teste ou backtest só com o JSON da ferramenta (`verdict` em `Evidence/`). Nunca "de cabeça".
2. A SPEC é a fonte. Dúvida → pergunte (até 4, múltipla escolha). Não invente regra.
3. Matemática pura em classe testável; o oráculo do teste vem do exemplo numérico da SPEC, nunca do código testado.
4. EA = composição de peças da biblioteca sobre o núcleo; as travas de risco têm a palavra final. Não edite `Include/Bifrost/`.
5. Mudou matemática ou risco: uma linha em `Decisões` da SPEC. Resto: commit.
6. Português; termos de mercado em inglês.
