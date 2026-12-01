#!/usr/bin/env node
// Bifrost — hook PostToolUse (Write|Edit|MultiEdit em .mq5/.mqh): compila o arquivo de entrada afetado
// e devolve o resultado ao modelo (feedback rápido; NÃO substitui o gate). Silent-fail: nunca trava a sessão.
'use strict';

const fs = require('fs');
const path = require('path');
const { spawnSync } = require('child_process');
const { carregaProduto, projectDir, frameworkHome } = require('./lib/produto');
const { readTextSafe } = require('./lib/config');

const PASTAS_ENTRADA = ['Experts', 'Indicators', 'Scripts', 'Tests', 'Libraries', ''];
const TIMEOUT_MS = 100000;

function listaMq5(base, sub) {
  const dir = path.join(base, sub);
  try {
    return fs.readdirSync(dir, { withFileTypes: true })
      .flatMap(d => d.isDirectory() ? (sub === '' ? [] : listaMq5(base, path.join(sub, d.name))) : (/\.mq5$/i.test(d.name) ? [path.join(sub, d.name)] : []));
  } catch (e) { return []; }
}

// Arquivo de entrada a compilar: o próprio .mq5, ou um .mq5 do produto que inclua o .mqh (mesmo nome de arquivo).
function arquivoDeEntrada(dir, arquivoAbs) {
  if (/\.mq5$/i.test(arquivoAbs)) return arquivoAbs;
  const alvo = path.basename(arquivoAbs).toLowerCase();
  const candidatos = [];
  for (const sub of PASTAS_ENTRADA) for (const r of listaMq5(dir, sub)) if (!candidatos.includes(r)) candidatos.push(r);
  candidatos.sort((a, b) => (/^tests[\\/]/i.test(a) ? 1 : 0) - (/^tests[\\/]/i.test(b) ? 1 : 0) || a.localeCompare(b));
  for (const c of candidatos) {
    const t = readTextSafe(path.join(dir, c));
    if (t === null) continue;
    for (const m of t.matchAll(/^\s*#include\s*[<"]([^>"]+)[>"]/gm)) {
      if (path.basename(m[1].replace(/\\/g, '/')).toLowerCase() === alvo) return path.join(dir, c);
    }
  }
  return null;
}

function compila(dir, entrada) {
  const tools = path.join(frameworkHome(), 'tools', 'bf-compile.ps1');
  if (!fs.existsSync(tools)) return { ok: false, texto: `bf-compile.ps1 não encontrado em ${tools} (defina BIFROST_HOME)` };
  const r = spawnSync('powershell.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', tools, '-File', entrada, '-Produto', dir],
    { encoding: 'utf8', timeout: TIMEOUT_MS, windowsHide: true });
  if (r.error && r.error.code === 'ETIMEDOUT') return { ok: false, texto: `bf-compile excedeu ${TIMEOUT_MS / 1000}s` };
  const saida = `${r.stdout || ''}${r.stderr || ''}`.trim().split(/\r?\n/).slice(0, 14).join('\n');
  return { ok: r.status === 0, texto: saida || `bf-compile sem saída (exit ${r.status})`, exit: r.status };
}

function trata(input, dir) {
  const p = carregaProduto(dir);
  if (!p || !p.cfg) return null;
  if (p.cfg.autocompile === false) return null;
  const ti = (input && input.tool_input) || {};
  if (!['Write', 'Edit', 'MultiEdit'].includes(String(input && input.tool_name))) return null;
  if (!ti.file_path || !/\.(mq5|mqh)$/i.test(ti.file_path)) return null;
  const abs = path.resolve(dir, ti.file_path);
  const rel = path.relative(dir, abs);
  if (rel.startsWith('..') || /^include[\\/]bifrost[\\/]/i.test(rel)) return null;
  const entrada = arquivoDeEntrada(dir, abs);
  if (!entrada) return `BIFROST autocompile: nenhum .mq5 do produto inclui ${path.basename(abs)}; nada compilado (o bf-test compila tudo).`;
  const r = compila(dir, entrada);
  return `BIFROST autocompile (${path.relative(dir, entrada)}): ${r.ok ? 'compilou sem erros' : 'FALHOU'}.\n${r.texto}\n` +
    (r.ok ? '' : 'Corrija os erros antes de seguir; o veredito oficial é o do bf-test.');
}

if (require.main === module) {
  let txt = '';
  process.stdin.on('data', c => { txt += c; });
  process.stdin.on('end', () => {
    try {
      const input = JSON.parse(txt);
      const msg = trata(input, projectDir());
      if (msg) process.stdout.write(JSON.stringify({ hookSpecificOutput: { hookEventName: 'PostToolUse', additionalContext: msg } }));
    } catch (e) { /* silent-fail */ }
    process.exit(0);
  });
  process.stdin.on('error', () => process.exit(0));
}

module.exports = { arquivoDeEntrada, trata };
