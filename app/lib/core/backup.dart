import 'dart:convert';

import 'card_profile.dart';

/// 백업 JSON 형식 이름과 버전. v0 동기화는 이 파일을 손으로 옮기는 방식뿐이다.
const String backupAppId = 'dualcard';
const int backupVersion = 1;

/// 명함 목록 → 백업 JSON.
///
/// [now]는 테스트에서 고정 시각을 넣기 위한 값이다.
String exportBackupJson(
  List<CardProfile> profiles, {
  String? activeId,
  DateTime? now,
}) {
  final map = <String, Object?>{
    'app': backupAppId,
    'version': backupVersion,
    'exportedAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
    if (activeId != null && activeId.isNotEmpty) 'activeId': activeId,
    'profiles': profiles.map((CardProfile p) => p.toJson()).toList(),
  };
  return const JsonEncoder.withIndent('  ').convert(map);
}

/// 백업 JSON → 명함 목록.
///
/// `{"profiles": [...]}` 덮개와 명함 배열만 있는 형태를 모두 받는다.
/// 읽을 수 없으면 [FormatException]을 던진다. 던지는 문구는 사용자에게 그대로 보여준다.
({List<CardProfile> profiles, String? activeId}) importBackupJson(String raw) {
  final text = raw.trim();
  if (text.isEmpty) {
    throw const FormatException('가져올 JSON이 비어 있습니다.');
  }

  final Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException {
    throw const FormatException('JSON 형식이 아닙니다. 내보낸 내용을 그대로 붙여넣었는지 확인하세요.');
  }

  Object? list = decoded;
  String? activeId;
  if (decoded is Map<String, dynamic>) {
    final version = decoded['version'];
    if (version is num && version > backupVersion) {
      throw FormatException('이 백업은 더 새 버전(v$version)입니다. 앱을 업데이트한 뒤 가져오세요.');
    }
    activeId = decoded['activeId'] is String
        ? decoded['activeId'] as String
        : null;
    list = decoded['profiles'];
  }

  if (list is! List) {
    throw const FormatException('명함 목록(profiles)이 없습니다.');
  }

  final stamp = DateTime.now().microsecondsSinceEpoch;
  final profiles = <CardProfile>[];
  for (var index = 0; index < list.length; index++) {
    final item = list[index];
    if (item is! Map) {
      throw FormatException('${index + 1}번째 명함 형식이 잘못되었습니다.');
    }
    final json = <String, dynamic>{
      for (final MapEntry<Object?, Object?> entry in item.entries)
        if (entry.key is String) entry.key as String: entry.value,
    };
    final profile = CardProfile.fromJson(json);
    profiles.add(
      profile.id.isEmpty
          ? CardProfile(id: 'restored-$stamp-$index', fields: profile.toJson())
          : profile,
    );
  }

  if (profiles.isEmpty) {
    throw const FormatException('가져올 명함이 없습니다.');
  }
  return (profiles: profiles, activeId: activeId);
}
