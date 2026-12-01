#!/usr/bin/env node
// Bifrost 2.0 — leitura do produto para o bf-autocompile (silent-fail)
'use strict';

const path = require('path');
const { readJsonSafe, projectDir, frameworkHome } = require('./config');

function carregaProduto(dir) {
  const cfg = readJsonSafe(path.join(dir, 'bifrost.json'));
  return cfg ? { dir, cfg } : null;
}

module.exports = { carregaProduto, projectDir, frameworkHome };
