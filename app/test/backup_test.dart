import 'package:dualcard/core/backup.dart';
import 'package:dualcard/core/card_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final main = CardProfile(
    id: 'p1',
    fields: const <String, String>{
      'label': '본캐 (회사)',
      'name': '홍길동',
      'org': '(주)예시테크',
      'email': 'gildong@example.com',
    },
  );
  final side = CardProfile(
    id: 'p2',
    fields: const <String, String>{'label': '부캐 (인디)', 'name': '이샘플'},
  );

  test('내보내기와 가져오기가 왕복한다', () {
    final json = exportBackupJson(
      <CardProfile>[main, side],
      activeId: 'p2',
      now: DateTime.utc(2026, 12, 12),
    );
    expect(json.contains('"app": "dualcard"'), isTrue);

    final restored = importBackupJson(json);
    expect(restored.profiles.length, 2);
    expect(restored.activeId, 'p2');
    expect(restored.profiles.first.name, '홍길동');
    expect(restored.profiles.first.org, '(주)예시테크');
    expect(restored.profiles.last.label, '부캐 (인디)');
  });

  test('profiles 덮개 없는 배열도 받는다', () {
    final restored = importBackupJson('[{"name":"이샘플","label":"부캐"}]');
    expect(restored.profiles.length, 1);
    expect(restored.profiles.single.name, '이샘플');
    expect(restored.profiles.single.id, isNotEmpty);
  });

  test('읽을 수 없는 입력은 FormatException', () {
    expect(() => importBackupJson(''), throwsFormatException);
    expect(() => importBackupJson('{'), throwsFormatException);
    expect(() => importBackupJson('{"profiles":[]}'), throwsFormatException);
    expect(() => importBackupJson('{"profiles":"x"}'), throwsFormatException);
  });

  test('더 새 백업 버전은 거부한다', () {
    expect(
      () => importBackupJson(
        '{"app":"dualcard","version":99,"profiles":[{"name":"홍길동"}]}',
      ),
      throwsFormatException,
    );
  });
}
