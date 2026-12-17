#!/usr/bin/env node
/* 카드·서명 값 검사 + 서명 골든 파일 생성.
 *
 * 1) docs/card-identity.json 과 docs/card.css 의 색 값이 같은지 본다.
 * 2) 같은 JSON 과 docs/index.html 의 서명 상수(QR 크기·주소·예산)가 같은지 본다.
 * 3) docs/index.html 의 서명 빌더로 spec/fixtures/signature-sample.html 을 다시 만든다.
 *
 * 앱 상수(app/lib/core/card_identity.dart)와의 일치는 app/test/card_identity_test.dart 가 본다.
 *
 * 사용: node scripts/card-identity.mjs
 */
import { readFileSync, writeFileSync, unlinkSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { tmpdir } from 'node:os';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const require = createRequire(import.meta.url);
const read = (path) => readFileSync(join(root, path), 'utf8');

const identity = JSON.parse(read('docs/card-identity.json'));
const css = read('docs/card.css');
const indexHtml = read('docs/index.html');
const problems = [];

function cssValue(name) {
  const match = css.match(new RegExp('--' + name.replace(/^--/, '') + ':\\s*([^;]+);'));
  return match ? match[1].trim() : null;
}

function webConst(name) {
  const match = indexHtml.match(new RegExp('var ' + name + ' = ([^;]+);'));
  if (!match) return null;
  return match[1].trim().replace(/^'|'$/g, '');
}

function check(label, actual, expected) {
  if (actual !== expected) {
    problems.push(`${label}: ${JSON.stringify(actual)} ≠ ${JSON.stringify(expected)}`);
  }
}

const colorPairs = [
  ['--ci-ink', identity.brand.ink],
  ['--ci-muted', identity.brand.muted],
  ['--ci-line', identity.brand.line],
  ['--ci-paper', identity.brand.paper],
  ['--ci-surface', identity.brand.surface],
  ['--ci-accent', identity.brand.accent],
  ['--ci-accent-dark', identity.brand.accentDark],
  ['--ci-night', identity.brand.night],
];
for (const [name, expected] of colorPairs) {
  check(`docs/card.css ${name}`, cssValue(name), expected);
}

check('index.html WEBCARD_BASE', webConst('WEBCARD_BASE'), identity.webcard.baseUrl);
check('index.html QR_BUDGET', Number(webConst('QR_BUDGET')), identity.webcard.qrBudgetBytes);
check('index.html SIGNATURE_BUDGET', Number(webConst('SIGNATURE_BUDGET')), identity.signature.budgetBytes);
check('index.html QR_ENDPOINT', webConst('QR_ENDPOINT'), identity.signature.qrEndpoint);
check('index.html QR_IMAGE_PX', Number(webConst('QR_IMAGE_PX')), identity.signature.qrImagePx);
check('index.html QR_DISPLAY_PX', Number(webConst('QR_DISPLAY_PX')), identity.signature.qrDisplayPx);
check('index.html QR_ECC', webConst('QR_ECC'), identity.signature.qrErrorCorrection);
check('index.html QR_QUIET_ZONE', Number(webConst('QR_QUIET_ZONE')), identity.signature.qrQuietZone);
check('index.html SIGNATURE_ACCENT_BAR_PX', Number(webConst('SIGNATURE_ACCENT_BAR_PX')), identity.signature.accentBarPx);
check('index.html DEFAULT_ACCENT', webConst('DEFAULT_ACCENT'), identity.brand.accent);

if (problems.length) {
  console.error('값이 어긋났습니다. docs/card-identity.json 을 정본으로 맞추세요.\n- ' + problems.join('\n- '));
  process.exit(1);
}

/* 서명 골든: index.html 의 인라인 빌더를 그대로 불러 쓴다. */
globalThis.DualCardCard = require(join(root, 'docs/card-render.js'));

const inlineScripts = [...indexHtml.matchAll(/<script>([\s\S]*?)<\/script>/g)].map((m) => m[1]);
if (!inlineScripts.length) {
  console.error('docs/index.html 에서 인라인 서명 빌더를 찾지 못했습니다.');
  process.exit(1);
}
const corePath = join(tmpdir(), `dualcard-signature-core-${process.pid}.cjs`);
writeFileSync(corePath, inlineScripts[inlineScripts.length - 1]);
let core;
try {
  core = require(corePath);
} finally {
  unlinkSync(corePath);
}

const sample = JSON.parse(read('spec/fixtures/signature-sample.json'));
const html = core.buildSignature(sample);
writeFileSync(join(root, 'spec/fixtures/signature-sample.html'), html + '\n');

console.log('확인: 값 일치 · 서명 골든 생성 spec/fixtures/signature-sample.html (' +
  Buffer.byteLength(html, 'utf8') + ' bytes)');
