#!/usr/bin/env node
// Bifrost 2.0 — SessionStart: produto, tipo, estágio e caminho das ferramentas. Silent-fail.
const fs = require('fs'), path = require('path');
try {
  const dir = process.env.CLAUDE_PROJECT_DIR || process.cwd();
  const c = JSON.parse(fs.readFileSync(path.join(dir, 'bifrost.json'), 'utf8').replace(/^\uFEFF/, '')), p = c.product || {};
  const ferr = path.join(process.env.BIFROST_HOME || 'C:\\git\\Bifrost_MQL', 'tools');
  console.log(`[BIFROST-SESSION-ACTIVE] ${p.name} (${p.type}), estágio ${c.estagio || 'prototipo'}. Ferramentas: ${ferr}. Fonte: SPEC.md.`);
} catch (e) { /* sem produto Bifrost: silêncio */ }
