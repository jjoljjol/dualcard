import 'package:dualcard/core/card_profile.dart';
import 'package:dualcard/core/vcard_builder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final sample = CardProfile(
    id: 'p1',
    fields: const <String, String>{
      'name': '홍길동',
      'org': '(주)예시테크',
      'title': '제품팀 리더',
      'email': 'gildong@example.com',
      'phone': '010-0000-0000',
      'website': 'https://example.com',
      'intro': '제품을 만듭니다.',
    },
  );

  test('vCard 3.0 + CRLF + N 필드', () {
    final vcf = buildVCard(sample);
    expect(vcf.startsWith('BEGIN:VCARD\r\n'), isTrue);
    expect(vcf.contains('VERSION:3.0\r\n'), isTrue);
    expect(vcf.contains('N:홍;길동;;;\r\n'), isTrue);
    expect(vcf.contains('FN:홍길동\r\n'), isTrue);
    expect(vcf.endsWith('END:VCARD\r\n'), isTrue);
    expect(vcf.contains('\n\n'), isFalse);
  });

  test('사진(PHOTO)은 넣지 않는다', () {
    expect(buildVCard(sample).contains('PHOTO'), isFalse);
  });

  test('줄바꿈은 CRLF 만 쓴다', () {
    final vcf = buildVCard(sample);
    expect(RegExp(r'(?<!\r)\n').hasMatch(vcf), isFalse);
  });

  test('파일 이름은 \'이름.vcf\' 이다', () {
    expect(vCardFileName(sample), '홍길동.vcf');
  });

  test('파일 이름에서 위험 문자를 지운다', () {
    final risky = CardProfile(
      id: 'r',
      fields: const <String, String>{'name': '../a/b:c*?"<>|홍\n길동'},
    );
    final name = vCardFileName(risky);
    expect(name, 'abc홍길동.vcf');
    for (final String bad in <String>['/', '\\', ':', '*', '?', '"', '<', '>', '|', '\n']) {
      expect(name.contains(bad), isFalse);
    }
    expect(name.startsWith('.'), isFalse);
  });

  test('이름이 없으면 dualcard.vcf 로 대체한다', () {
    final noName = CardProfile(id: 'n', fields: const <String, String>{});
    expect(vCardFileName(noName), 'dualcard.vcf');
    final onlyBad = CardProfile(
      id: 'b',
      fields: const <String, String>{'name': '///'},
    );
    expect(vCardFileName(onlyBad), 'dualcard.vcf');
  });

  test('값 안의 특수문자를 이스케이프한다', () {
    final tricky = CardProfile(
      id: 't',
      fields: const <String, String>{'name': '홍길동', 'intro': 'a,b;c\\d\ne'},
    );
    final vcf = buildVCard(tricky);
    expect(vcf.contains(r'NOTE:a\,b\;c\\d\ne'), isTrue);
  });

  test('빈 선택 필드는 줄을 만들지 않는다', () {
    final minimal = CardProfile(
      id: 'm',
      fields: const <String, String>{'name': '홍길동'},
    );
    final vcf = buildVCard(minimal);
    expect(vcf.contains('ORG:'), isFalse);
    expect(vcf.contains('TITLE:'), isFalse);
    expect(vcf.contains('EMAIL'), isFalse);
    expect(vcf.contains('TEL'), isFalse);
  });

  test('이름이 한 글자면 성만 채운다', () {
    expect(splitKoreanName('홍').family, '홍');
    expect(splitKoreanName('홍').given, '');
    expect(splitKoreanName('홍 길동').family, '홍');
    expect(splitKoreanName('홍 길동').given, '길동');
  });
}
