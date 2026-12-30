# 릴리스 노트 (Play 콘솔 「새로운 기능」에 붙여넣는 문구)

> 상태: **초안**. Play 콘솔의 출시 노트 한 칸은 500자 이내다. 아래 코드 블록을 그대로
> 붙여넣는다. 과장·보장 표현을 쓰지 않는다(`spec/store-listing.md` 와 같은 규칙).
> 앱 버전은 `app/pubspec.yaml` 의 `version`(이름+build)이다.

## 0.1.2+3 (versionCode 3) — 2026-12-30

도플리 14일 비공개 테스트 2차 업데이트(버전 범프 + 결함 1건 수정).

변경:
- 공유 화면 「이메일 서명」 탭의 QR 미리보기가 `Image.network`(api.qrserver.com)로 QR을 불러와, INTERNET 권한이 없는 릴리스 빌드에서 항상 실패(=QR 미리보기 대신 오류 문구)하던 문제를 「QR 링크」 탭과 같은 `qr_flutter` 로컬 렌더(`QrImageView`)로 바꿨다. 링크가 QR 최대 한도(2331바이트)를 넘는 드문 경우만 안내 문구로 대신한다. 서명 HTML에 들어가는 QR 이미지(`api.qrserver.com`)는 그대로다. INTERNET 권한은 추가하지 않았다.
- 서명 탭 안내문을 오프라인 미리보기 기준으로 다듬고, `docs/privacy.html` 의 앱 미리보기 문장(ko·en)을 실동작에 맞게 고쳤다(네트워크로 이미지를 불러오지 않음).
- `app/pubspec.yaml` version 0.1.1+2 → 0.1.2+3 (versionCode 3).
- `app/test/signature_qr_preview_test.dart`: 서명 탭이 로컬 QrImageView(112px·오류정정 M)를 쓰고 `Image`(네트워크 이미지)가 없는지, 링크가 너무 길 때 안내 문구가 나오는지 회귀 테스트 2개.

### 한국어 (ko-KR)

```
0.1.2 업데이트
· 이메일 서명 탭의 QR 미리보기가 인터넷 연결 없이도 표시되도록 수정했습니다.
· 안정성을 개선했습니다.
```

### English (en-US)

```
0.1.2 update
- Fixed the QR preview in the email signature tab so it appears without an internet connection.
- Stability improvements.
```

## 0.1.1+2 (versionCode 2) — 2026-12-25

첫 공개(0.1.0+1) 뒤 첫 업데이트. 도플리 14일 비공개 테스트의 「앱당 최소 2회 업데이트」 조건을 위한 1차분이다.

변경:
- Android 15·16(API 35·36)에서 화면이 시스템 내비게이션 바 뒤까지 그려지는 edge-to-edge 환경에 맞춰, 명함 목록·공유(QR 링크·이메일 서명)·편집·디자인·백업 화면의 스크롤 목록 아래 여백에 내비게이션 바 인셋을 더했다.
- 공유 화면 「이메일 서명」 탭 안내가 없는 탭 이름(「웹카드」)을 가리키던 것을 실제 탭 이름(「QR 링크」)으로 고쳤다.

### 한국어 (ko-KR)

```
• Android 15·16 기기에서 화면 아래 목록과 버튼이 시스템 내비게이션 바에 가리지 않도록 아래 여백을 보정했습니다.
• 공유 화면 안내 문구가 실제 탭 이름(「QR 링크」)과 맞도록 고쳤습니다.
```

## 0.1.0+1 (versionCode 1) — 2026-12-20 제출 · 2026-12-21 출시

- 첫 출시(Alpha → 비공개 테스트). 명함 목록·편집·디자인·공유(QR·이메일 서명·vCard)·JSON 백업.
