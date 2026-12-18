#!/usr/bin/env node
/* 리뷰 결함 1~6 회귀 테스트 (웹 docs/).
 *
 * 실행: node --test scripts/web-review-fixes.test.mjs
 *
 * docs/index.html 의 인라인 스크립트를 Node 로 불러와 핵심 함수를 직접 검증하고,
 * UI 연결(이벤트·버튼·문구)은 docs/index.html·docs/design.js 소스를 검사한다.
 * 실제 브라우저 동작은 배포 후 Playwright 로 별도 확인한다.
 */
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, writeFileSync, unlinkSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { tmpdir } from 'node:os';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const require = createRequire(import.meta.url);
const read = (path) => readFileSync(join(root, path), 'utf8');

const indexHtml = read('docs/index.html');
const designJs = read('docs/design.js');
const fixture = JSON.parse(read('spec/fixtures/signature-sample.json'));
const golden = read('spec/fixtures/signature-sample.html').trimEnd();

/* index.html 의 인라인 core 를 그대로 불러온다 (scripts/card-identity.mjs 와 같은 방식). */
globalThis.DualCardCard = require(join(root, 'docs/card-render.js'));
const inlineScripts = [...indexHtml.matchAll(/<script>([\s\S]*?)<\/script>/g)].map((m) => m[1]);
const corePath = join(tmpdir(), `dualcard-review-core-${process.pid}.cjs`);
writeFileSync(corePath, inlineScripts[inlineScripts.length - 1]);
let core;
try {
  core = require(corePath);
} finally {
  unlinkSync(corePath);
}

test('기본 서명(QR 포함)은 기존 골든과 같다', () => {
  assert.equal(core.buildSignature(fixture), golden);
});

test('결함 1: 프로필 전환·필드 수정이 디자인 캔버스를 즉시 다시 그린다', () => {
  assert.match(indexHtml, /function notifyDesign\(\)/);
  assert.match(indexHtml, /function renderAll\(\)\{[^}\n]*notifyDesign\(\)/);
  assert.match(indexHtml, /renderOutputs\(\); notifyDesign\(\);/);
  assert.match(designJs, /window\.DualCardDesign\s*=\s*\{\s*refresh:\s*refresh\s*\}/);
  assert.match(designJs, /function refresh\(\)\s*\{[\s\S]*?syncFromProfile\(\);[\s\S]*?render\(\);/);
});

test('결함 2: 프로필 삭제는 window.confirm 없이 인앱 확인 UI 를 쓴다', () => {
  assert.doesNotMatch(indexHtml, /window\.confirm\s*\(/);
  assert.match(indexHtml, /id="deleteConfirm"/);
  assert.match(indexHtml, /id="deleteConfirmYes"[^>]*>삭제 확인</);
  assert.match(indexHtml, /id="deleteConfirmNo"[^>]*>취소</);
  assert.ok(indexHtml.includes('프로필이 하나뿐이라 삭제할 수 없어요'));
});

test('결함 3: 서명 QR 이미지 포함 토글을 끄면 외부 QR 태그 없이 링크만 남는다', () => {
  assert.match(indexHtml, /id="sigIncludeQr"[^>]*checked[^>]*>\s*서명 QR 이미지 포함/);
  assert.match(indexHtml, /includeQr:\s*includeSignatureQr/);
  assert.ok(indexHtml.includes('외부 전송을 피하려면 위 「서명 QR 이미지 포함」을 끄세요'));

  const withQr = core.buildSignature(fixture);
  const withoutQr = core.buildSignature(fixture, { includeQr: false });
  assert.match(withQr, /api\.qrserver\.com\/v1\/create-qr-code\//);
  assert.doesNotMatch(withoutQr, /qrserver/i);
  assert.doesNotMatch(withoutQr, /alt="웹 명함 QR 코드"/);
  assert.ok(withoutQr.includes('웹 명함</a>'));
  assert.ok(withoutQr.includes(core.webcardUrl(fixture, false)));
  assert.ok(withoutQr.length < withQr.length);
});

test('결함 4: 이름이 비어 있거나 공백만 있으면 링크·QR·서명·연락처 파일을 만들지 않는다', () => {
  for (const p of [{ name: '' }, { name: '   ' }, {}, { title: '리더' }]) {
    assert.equal(core.hasName(p), false);
    assert.equal(core.webcardUrl(p, false), '');
    assert.equal(core.buildSignature(p), '');
    assert.equal(core.buildPlainSignature(p), '');
    assert.equal(core.buildVCard(p), '');
  }
  assert.equal(core.hasName({ name: '홍길동' }), true);
  assert.ok(core.webcardUrl({ name: '홍길동' }, false).startsWith(core.WEBCARD_BASE + '#'));

  assert.ok(indexHtml.includes('id="nameRequired"'));
  assert.ok(indexHtml.includes('>이름을 입력해 주세요</p>'));
  assert.match(indexHtml, /function hasName\(p\)/);
  assert.match(indexHtml, /setOutputButtonsEnabled\(named\)/);
  assert.match(indexHtml, /if\(!hasName\(p\)\)/);
  assert.match(designJs, /if \(!hasName\(p\)\) issues\.push\('이름을 입력해 주세요'\)/);
  assert.match(designJs, /function exportPng\(\)\s*\{[\s\S]*?if \(!hasName\(p\)\)/);
  assert.match(designJs, /function exportPdf\(\)\s*\{[\s\S]*?if \(!hasName\(p\)\)/);
});

test('결함 5: 긴 직함은 두 줄로 나눠 소속이 사라지지 않는다', () => {
  assert.match(designJs, /function drawRoleBlock\(/);
  assert.ok(designJs.includes("lines.push({ value: title, size: ft.size, label: '직함' })"));
  assert.ok(designJs.includes("lines.push({ value: org, size: fo.size, label: '소속' })"));
  assert.doesNotMatch(designJs, /var role = \[p\.title, p\.org\]\.filter\(Boolean\)\.join\(' · '\)/);
});

test('결함 6: 웹사이트 https:// 자동 보완과 PNG 저장 버튼 면 표기', () => {
  assert.equal(core.normalizeUrl('example.com'), 'https://example.com');
  assert.equal(core.normalizeUrl('  www.example.com/a?b=1  '), 'https://www.example.com/a?b=1');
  assert.equal(core.normalizeUrl('http://example.com'), 'http://example.com');
  assert.equal(core.normalizeUrl('https://example.com'), 'https://example.com');
  assert.equal(core.normalizeUrl(''), '');

  const p = { ...fixture, website: core.normalizeUrl('example.com') };
  assert.ok(core.buildSignature(p).includes('https://example.com'));

  assert.match(indexHtml, /function normalizeUrl\(v\)/);
  assert.match(indexHtml, /function autoPrefixWebsite\(input\)/);
  assert.match(indexHtml, /function commitWebsiteInput\(\)/);
  assert.ok(designJs.includes('앞면 PNG 저장'));
  assert.ok(designJs.includes("'뒷면' : '앞면') + ' PNG 저장'"));
});
