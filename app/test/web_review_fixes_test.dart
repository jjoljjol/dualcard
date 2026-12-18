import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// DualCard 웹(docs/) 리뷰 결함 1~6 회귀 테스트.
///
/// 웹의 실제 동작은 `scripts/web-review-fixes.test.mjs` 와 배포 후 브라우저 검증이 보고,
/// 이 파일은 `flutter test` 안에서도 결함별 연결·문구·가드가 남아 있는지 확인한다.
void main() {
  late String indexHtml;
  late String designJs;

  setUpAll(() {
    indexHtml = File('../docs/index.html').readAsStringSync();
    designJs = File('../docs/design.js').readAsStringSync();
  });

  test('결함 1: 프로필 전환·필드 수정이 디자인 캔버스를 즉시 다시 그린다', () {
    expect(indexHtml, contains('function notifyDesign()'));
    expect(
      RegExp(r'function renderAll\(\)\{[^}\n]*notifyDesign\(\)').hasMatch(indexHtml),
      isTrue,
    );
    expect(indexHtml, contains('renderOutputs(); notifyDesign();'));
    expect(designJs, contains('window.DualCardDesign = { refresh: refresh };'));
    final int refreshAt = designJs.indexOf('function refresh()');
    expect(refreshAt, greaterThan(-1));
    final String refreshBody = designJs.substring(refreshAt, refreshAt + 240);
    expect(refreshBody, contains('syncFromProfile();'));
    expect(refreshBody, contains('render();'));
  });

  test('결함 2: 프로필 삭제는 window.confirm 없이 인앱 확인 UI 를 쓴다', () {
    expect(indexHtml.contains('window.confirm('), isFalse);
    expect(indexHtml, contains('id="deleteConfirm"'));
    expect(indexHtml, contains('id="deleteConfirmYes"'));
    expect(indexHtml, contains('>삭제 확인</button>'));
    expect(indexHtml, contains('id="deleteConfirmNo"'));
    expect(indexHtml, contains('>취소</button>'));
    expect(indexHtml, contains('프로필이 하나뿐이라 삭제할 수 없어요'));
  });

  test('결함 3: 이메일 서명에 서명 QR 이미지 포함 토글이 있고 안내문과 맞다', () {
    expect(
      RegExp(r'id="sigIncludeQr"[^>]*checked[^>]*>\s*서명 QR 이미지 포함').hasMatch(indexHtml),
      isTrue,
    );
    expect(indexHtml, contains('includeQr: includeSignatureQr'));
    expect(indexHtml, contains('외부 전송을 피하려면 위 「서명 QR 이미지 포함」을 끄세요'));
    expect(indexHtml, contains('buildSignature(p, options)'));
    expect(indexHtml, contains('var includeQr = !options || options.includeQr !== false;'));
  });

  test('결함 4: 이름이 비면 경고를 보여 주고 링크·QR·서명·내보내기를 막는다', () {
    expect(indexHtml, contains('id="nameRequired"'));
    expect(indexHtml, contains('>이름을 입력해 주세요</p>'));
    expect(indexHtml, contains('function hasName(p)'));
    expect(indexHtml, contains('setOutputButtonsEnabled(named)'));
    expect(indexHtml, contains('if(!hasName(p)) return \'\';'));
    expect(designJs, contains("if (!hasName(p)) issues.push('이름을 입력해 주세요')"));
    expect(designJs, contains('ui.png.disabled = !named;'));
    expect(designJs, contains('ui.pdf.disabled = !named;'));
  });

  test('결함 5: 긴 직함은 두 줄로 나눠 소속이 사라지지 않는다', () {
    expect(designJs, contains('function drawRoleBlock('));
    expect(designJs, contains("lines.push({ value: title, size: ft.size, label: '직함' })"));
    expect(designJs, contains("lines.push({ value: org, size: fo.size, label: '소속' })"));
    expect(
      designJs.contains("var role = [p.title, p.org].filter(Boolean).join(' · ')"),
      isFalse,
    );
  });

  test('결함 6: 웹사이트 https:// 자동 보완과 PNG 저장 버튼 면 표기', () {
    expect(indexHtml, contains('function normalizeUrl(v)'));
    expect(indexHtml, contains('function autoPrefixWebsite(input)'));
    expect(indexHtml, contains('function commitWebsiteInput()'));
    expect(designJs, contains('앞면 PNG 저장'));
    expect(designJs, contains("'뒷면' : '앞면') + ' PNG 저장'"));
  });
}
