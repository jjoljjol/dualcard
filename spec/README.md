# 스펙

| 문서 | 내용 |
|---|---|
| [card-design-spec.md](card-design-spec.md) | 명함(91×55mm)·회사 CI·QR 카드와 값의 정본 |
| [signature-spec.md](signature-spec.md) | 이메일 서명 HTML·QR·복사 방식 |
| [webcard-spec.md](webcard-spec.md) | 공개 웹 명함 링크·QR·vCard |
| [release-notes.md](release-notes.md) | 버전별 Play 콘솔 「새로운 기능」 문구 |

## 값이 어긋나지 않았는지 확인

```bash
node scripts/card-identity.mjs   # JSON ↔ docs/card.css ↔ docs/index.html 상수, 서명 골든 생성
cd app && flutter analyze --no-fatal-infos && flutter test   # JSON ↔ 앱 상수, 서명 골든 비교
```

값의 정본은 `docs/card-identity.json` 이다. 이 파일만 고치고 웹·앱·CSS를 맞춘다.
