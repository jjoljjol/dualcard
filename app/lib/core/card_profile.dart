/// 명함 한 장의 데이터.
///
/// 필드 이름은 `spec/signature-spec.md` §5(이름·영문이름·소속·직함·이메일·전화·
/// 웹사이트·한 줄 소개·SNS·로고)와 `docs/index.html`의 프로필 JSON을 그대로 따른다.
/// 값은 Map에 담는다. 편집 폼·웹카드 프래그먼트·백업 JSON이 같은 필드 목록을 쓰기 때문이다.
class CardProfile {
  CardProfile({
    required this.id,
    Map<String, String> fields = const <String, String>{},
  }) : _fields = <String, String>{
         for (final entry in fields.entries)
           if (entry.value.trim().isNotEmpty) entry.key: entry.value.trim(),
       };

  /// 편집 가능한 필드 순서. 폼과 백업 JSON이 이 순서를 쓴다.
  static const List<String> fieldNames = <String>[
    'label',
    'name',
    'englishName',
    'org',
    'title',
    'email',
    'phone',
    'website',
    'intro',
    'sns',
    'logoUrl',
    'brandColor',
  ];

  final String id;
  final Map<String, String> _fields;

  String value(String field) => _fields[field] ?? '';

  CardProfile withField(String field, String value) {
    final next = Map<String, String>.from(_fields);
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      next.remove(field);
    } else {
      next[field] = trimmed;
    }
    return CardProfile(id: id, fields: next);
  }

  /// 프로필 구분. 예: `본캐 (회사)`, `부캐 (인디)`.
  String get label => value('label');
  String get name => value('name');
  String get englishName => value('englishName');
  String get org => value('org');
  String get title => value('title');
  String get email => value('email');
  String get phone => value('phone');
  String get website => value('website');
  String get intro => value('intro');
  String get sns => value('sns');
  String get logoUrl => value('logoUrl');

  /// 회사 대표색(CI). 6자리 16진수. 비어 있으면 기본 CI 색을 쓴다.
  String get brandColor => value('brandColor');

  /// 이름은 명함의 필수 조건이다(spec §5).
  bool get hasName => name.isNotEmpty;

  /// 목록·탭에 보여줄 이름.
  String get displayName {
    if (name.isNotEmpty) return name;
    if (label.isNotEmpty) return label;
    return '이름 없는 명함';
  }

  /// 소속 · 직함 한 줄. 비어 있는 값은 뺀다.
  String get roleLine =>
      <String>[title, org].where((String v) => v.isNotEmpty).join(' · ');

  Map<String, String> toJson() => <String, String>{'id': id, ..._fields};

  factory CardProfile.fromJson(Map<String, dynamic> json) {
    final fields = <String, String>{};
    for (final String key in fieldNames) {
      final Object? raw = json[key];
      if (raw is String && raw.trim().isNotEmpty) fields[key] = raw.trim();
    }
    final Object? rawId = json['id'];
    final String id = rawId is String && rawId.trim().isNotEmpty
        ? rawId.trim()
        : '';
    return CardProfile(id: id, fields: fields);
  }
}
