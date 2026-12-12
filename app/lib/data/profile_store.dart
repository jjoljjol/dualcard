import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/card_profile.dart';

/// 앱이 들고 있는 명함 묶음. 서버·계정 없이 기기 안에만 있는다.
class ProfileLibrary {
  ProfileLibrary({required List<CardProfile> profiles, String? activeId})
    : profiles = List<CardProfile>.unmodifiable(
        profiles.isEmpty ? _fallback() : profiles,
      ),
      _activeId = activeId ?? '';

  final List<CardProfile> profiles;
  final String _activeId;

  /// 현재 선택된 명함. 없으면 첫 장.
  CardProfile get active {
    for (final CardProfile profile in profiles) {
      if (profile.id == _activeId) return profile;
    }
    return profiles.first;
  }

  String get activeId => active.id;

  bool get canDelete => profiles.length > 1;

  ProfileLibrary copyWith({List<CardProfile>? profiles, String? activeId}) =>
      ProfileLibrary(
        profiles: profiles ?? this.profiles,
        activeId: activeId ?? _activeId,
      );

  /// 첫 실행에 보여줄 예시. 레포가 Public이므로 가상 인물만 쓴다.
  static List<CardProfile> samples() => <CardProfile>[
    CardProfile(
      id: 'sample-main',
      fields: <String, String>{
        'label': '본캐 (회사)',
        'name': '홍길동',
        'org': '(주)예시테크',
        'title': '제품팀 리더',
        'email': 'gildong@example.com',
        'phone': '010-0000-0000',
        'website': 'https://example.com',
        'intro': '제품을 만듭니다.',
      },
    ),
    CardProfile(
      id: 'sample-side',
      fields: <String, String>{
        'label': '부캐 (인디)',
        'name': '이샘플',
        'org': '샘플 스튜디오',
        'title': '메이커',
        'email': 'sample@example.org',
        'phone': '010-0000-0001',
        'website': 'https://example.org',
        'intro': '작은 앱을 만듭니다.',
      },
    ),
  ];

  static List<CardProfile> _fallback() => samples();

  Map<String, Object?> toJson() => <String, Object?>{
    'profiles': profiles.map((CardProfile p) => p.toJson()).toList(),
    'activeId': _activeId,
  };

  static ProfileLibrary? tryParse(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final list = decoded['profiles'];
      if (list is! List || list.isEmpty) return null;
      final profiles = <CardProfile>[];
      for (final item in list) {
        if (item is! Map) continue;
        final json = <String, dynamic>{
          for (final MapEntry<Object?, Object?> entry in item.entries)
            if (entry.key is String) entry.key as String: entry.value,
        };
        profiles.add(CardProfile.fromJson(json));
      }
      if (profiles.isEmpty) return null;
      return ProfileLibrary(
        profiles: profiles,
        activeId: decoded['activeId'] is String
            ? decoded['activeId'] as String
            : null,
      );
    } on FormatException {
      return null;
    }
  }
}

/// 명함 보관소. 구현을 바꿔 테스트에서 메모리 저장소를 쓸 수 있다.
abstract class ProfileStore {
  Future<ProfileLibrary> load();
  Future<void> save(ProfileLibrary library);
}

/// 기기 안 저장(localStorage에 해당). `docs/index.html`과 같은 키·같은 JSON 모양을 쓴다.
class SharedPreferencesProfileStore implements ProfileStore {
  static const String storageKey = 'dualcard.profiles.v1';

  @override
  Future<ProfileLibrary> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.trim().isEmpty) {
      return ProfileLibrary(profiles: ProfileLibrary.samples());
    }
    return ProfileLibrary.tryParse(raw) ??
        ProfileLibrary(profiles: ProfileLibrary.samples());
  }

  @override
  Future<void> save(ProfileLibrary library) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(library.toJson()));
  }
}

/// 테스트·미리보기용.
class InMemoryProfileStore implements ProfileStore {
  InMemoryProfileStore([ProfileLibrary? initial])
    : _library = initial ?? ProfileLibrary(profiles: ProfileLibrary.samples());

  ProfileLibrary _library;

  ProfileLibrary get library => _library;

  @override
  Future<ProfileLibrary> load() async => _library;

  @override
  Future<void> save(ProfileLibrary library) async => _library = library;
}
