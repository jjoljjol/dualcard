import 'dart:convert';

import 'package:dualcard/core/backup.dart';
import 'package:dualcard/core/card_profile.dart';
import 'package:dualcard/data/profile_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final withLogo = CardProfile(
    id: 'p-logo',
    fields: const <String, String>{
      'label': '본캐 (회사)',
      'name': '홍길동',
      'org': '(주)예시테크',
      'logoImage': 'data:image/jpeg;base64,AAAA',
      'logoThumb': 'data:image/png;base64,BBBB',
    },
  );

  test('기기 저장 JSON을 다시 읽어도 로고가 남는다', () {
    final raw = jsonEncode(
      ProfileLibrary(
        profiles: <CardProfile>[withLogo],
        activeId: 'p-logo',
      ).toJson(),
    );
    final restored = ProfileLibrary.tryParse(raw);
    expect(restored, isNotNull);
    expect(restored!.active.logoImage, 'data:image/jpeg;base64,AAAA');
    expect(restored.active.logoThumb, 'data:image/png;base64,BBBB');
    expect(restored.active.hasLogo, isTrue);
  });

  test('백업 JSON 내보내기·가져오기에서도 로고가 남는다', () {
    final json = exportBackupJson(<CardProfile>[withLogo], activeId: 'p-logo');
    final imported = importBackupJson(json);
    expect(imported.profiles.single.logoImage, 'data:image/jpeg;base64,AAAA');
    expect(imported.profiles.single.logoThumb, 'data:image/png;base64,BBBB');
  });

  test('로고가 없는 명함은 그대로 동작한다', () {
    final plain = CardProfile(
      id: 'p-plain',
      fields: const <String, String>{'name': '이샘플', 'intro': '작은 앱을 만듭니다.'},
    );
    expect(plain.hasLogo, isFalse);
    final restored = importBackupJson(exportBackupJson(<CardProfile>[plain]));
    expect(restored.profiles.single.name, '이샘플');
    expect(restored.profiles.single.logoImage, isEmpty);
  });
}
