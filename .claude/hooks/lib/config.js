#!/usr/bin/env node
// Bifrost — leitura segura de arquivos do produto (silent-fail: devolve null em qualquer anomalia)
'use strict';

const fs = require('fs');
const path = require('path');

const MAX_BYTES = 256 * 1024;

function readTextSafe(file) {
  try {
    const st = fs.lstatSync(file);
    if (!st.isFile() || st.size > MAX_BYTES) return null;
    return fs.readFileSync(file, 'utf8').replace(/^﻿/, '');
  } catch (e) {
    return null;
  }
}

function readJsonSafe(file) {
  const t = readTextSafe(file);
  if (t === null) return null;
  try { return JSON.parse(t); } catch (e) { return null; }
}

function projectDir() {
  return process.env.CLAUDE_PROJECT_DIR || process.cwd();
}

// Onde está o framework instalado (para avisar versão desatualizada). BIFROST_HOME tem precedência.
function frameworkHome() {
  if (process.env.BIFROST_HOME) return process.env.BIFROST_HOME;
  return path.join('C:', path.sep, 'git', 'Bifrost_MQL');
}

module.exports = { readTextSafe, readJsonSafe, projectDir, frameworkHome, MAX_BYTES };
