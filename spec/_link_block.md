- 링크 주소는 `https://jjoljjol.github.io/dualcard/c.html` 로 **고정**한다. 편집기와 앱이 같은 주소를 쓴다(로컬 미리보기에서 연 링크도 배포본을 연다).
- `c`(회사 대표색)는 값이 기본색 `#2f6bff`과 다를 때만 넣는다. 같은 값을 싣지 않아 QR 페이로드를 아낀다.
- 축약 프로필에서도 `c`는 남긴다. 디자인 값이지 개인정보가 아니다.

- 빈 필드는 JSON에서 빼서 길이를 줄인다.
- `c.html`은 프래그먼트를 디코딩해 **실제 명함(91×55mm) 앞면**으로 그리고, 버튼으로 뒷면 QR을 보여 준다. 모양은 `docs/card.css`·`docs/card-render.js` 한 벌을 `docs/index.html`과 같이 쓴다(`spec/card-design-spec.md`). 사용자 데이터는 `textContent`로만 넣어 스크립트 주입을 막고, URL은 `http(s)://`만 링크로 만든다.
- 디코딩 실패(링크 잘림 등) 시에는 오류 안내와 재발급 요청 문구를 보여준다.
