import 'package:dualcard/core/card_profile.dart';
import 'package:dualcard/core/profile_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final sample = CardProfile(
    id: 'p1',
    fields: const <String, String>{
      'label': '본캐 (회사)',
      'name': '홍길동',
      'org': '(주)예시테크',
      'title': '제품팀 리더',
      'email': 'gildong@example.com',
      'phone': '010-0000-0000',
      'website': 'https://example.com',
      'intro': '제품을 만듭니다.',
    },
  );

  test('프래그먼트는 base64url이고 패딩이 없다', () {
    final fragment = encodeProfileFragment(sample);
    expect(RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(fragment), isTrue);
    expect(fragment.contains('='), isFalse);
  });

  test('한글 프로필이 왕복한다', () {
    final decoded = decodeProfileFragment(encodeProfileFragment(sample));
    expect(decoded['name'], '홍길동');
    expect(decoded['org'], '(주)예시테크');
    expect(decoded['intro'], '제품을 만듭니다.');
  });

  test('빈 필드는 JSON에서 뺀다', () {
    final decoded = decodeProfileFragment(encodeProfileFragment(sample));
    expect(decoded.containsKey('sns'), isFalse);
    expect(decoded.containsKey('englishName'), isFalse);
    expect(decoded.containsKey('logoUrl'), isFalse);
  });

  test('링크는 c.html# 형식이고 쿼리가 없다', () {
    final url = webcardUrlFor(sample);
    expect(url.startsWith('$webcardBaseUrl#'), isTrue);
    expect(url.contains('?'), isFalse);
    expect(decodeProfileFragment(url)['phone'], '010-0000-0000');
  });

  test('샘플 링크가 QR 목표 300바이트 이하다', () {
    expect(utf8Length(webcardUrlFor(sample)), lessThanOrEqualTo(qrBudgetBytes));
    expect(
      utf8Length(webcardUrlFor(sample, abbreviated: true)),
      lessThanOrEqualTo(qrBudgetBytes),
    );
  });

  test('축약 프로필은 소개·SNS·웹사이트·영문이름·로고를 뺀다', () {
    final full = CardProfile(
      id: 'p2',
      fields: const <String, String>{
        'name': '홍길동',
        'englishName': 'Gildong Hong',
        'org': '(주)예시테크',
        'title': '제품팀 리더',
        'email': 'gildong@example.com',
        'phone': '010-0000-0000',
        'website': 'https://example.com/very/long/path',
        'intro': '아주 긴 소개 문장입니다. 반드시 빠져야 합니다.',
        'sns': 'https://example.com/@gildong',
        'logoUrl': 'https://example.com/logo.png',
      },
    );
    final shortened = decodeProfileFragment(
      encodeProfileFragment(full, abbreviated: true),
    );
    expect(shortened['name'], '홍길동');
    expect(shortened['org'], '(주)예시테크');
    expect(shortened['title'], '제품팀 리더');
    expect(shortened.containsKey('intro'), isFalse);
    expect(shortened.containsKey('sns'), isFalse);
    expect(shortened.containsKey('website'), isFalse);
    expect(shortened.containsKey('logoUrl'), isFalse);
    expect(shortened.containsKey('englishName'), isFalse);
    expect(
      utf8Length(webcardUrlFor(full)),
      greaterThan(utf8Length(webcardUrlFor(full, abbreviated: true))),
    );
  });

  test('로고는 링크에 작은 미리보기만 싣고 원본 이미지는 싣지 않는다', () {
    final withLogo = CardProfile(
      id: 'p3',
      fields: const <String, String>{
        'name': '홍길동',
        'org': '(주)예시테크',
        'logoImage': 'data:image/jpeg;base64,AAAA',
        'logoThumb': 'data:image/jpeg;base64,BBBB',
      },
    );
    final full = decodeProfileFragment(encodeProfileFragment(withLogo));
    expect(full['logoThumb'], 'data:image/jpeg;base64,BBBB');
    expect(full.containsKey('logoImage'), isFalse);

    final shortened = decodeProfileFragment(
      encodeProfileFragment(withLogo, abbreviated: true),
    );
    expect(shortened.containsKey('logoThumb'), isFalse);

    // 원본 이미지가 링크 길이에 더해지지 않는다.
    final withoutLogo = CardProfile(
      id: 'p4',
      fields: const <String, String>{'name': '홍길동', 'org': '(주)예시테크'},
    );
    expect(
      utf8Length(webcardUrlFor(withLogo, abbreviated: true)),
      utf8Length(webcardUrlFor(withoutLogo, abbreviated: true)),
    );
  });

  test('읽을 수 없는 링크는 FormatException', () {
    expect(() => decodeProfileFragment(''), throwsFormatException);
    expect(() => decodeProfileFragment('   '), throwsFormatException);
    expect(() => decodeProfileFragment('%%%'), throwsFormatException);
  });
}
