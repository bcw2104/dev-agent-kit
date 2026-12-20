---
name: frontend-vanilla
description: 빌드 없는 바닐라 JS(HTML + `<script type="module">`, 프레임워크·번들러·런타임 의존성 없음, 타입은 JSDoc + `// @ts-check` 선택). 추천: 화면이 적은 도구·대시보드, 빌드 체인 없이 오래 유지하고 싶을 때.
---

# Frontend Vanilla

`frontend-common`의 규칙을 빌드 없이 구현하는 방법이다. 같은 제목 절끼리 함께 읽는다. `frontend-common`이 Vite·TypeScript·MSW·Vitest·TanStack Query를 전제한 곳은 이 스킬의 같은 제목 절이 대신하고, 아래에 적지 않은 `frontend-common` 규칙(폴더 역할, 의존 방향, 응답 타입 모양, CSRF 재시도, 401·403 처리, 페이지 번호 변환, 중복 요청 정책, 스타일·네이밍)은 그대로 따른다. `.ts(x)`는 `.js`로 읽는다.

## 기본 결정값
| 항목 | 기본값 |
|---|---|
| 프론트 | HTML + ES modules, 프레임워크·번들러·라우터 라이브러리 없음. 화면 전환은 페이지별 HTML 또는 `location.hash` 라우터(`app/router.js`) |
| 타입 | 선택: `// @ts-check` + JSDoc. 응답 타입은 `shared/api/types.js`의 `@typedef`(`frontend-common` 'API 클라이언트·인증·에러'의 모양 그대로). `tsc` 빌드는 두지 않는다 |
| 상태·폼 | 모듈 단위 스토어(`shared/lib/store.js`), 네이티브 폼 + 작은 검증 함수 (Zod 없음) |
| 스타일 | 일반 CSS 파일 + CSS 변수 디자인 토큰 (CSS Modules 없음) |
| 테스트 | `node --test`(순수 모듈), DOM이 필요한 확인은 qa의 Playwright e2e. 의존성 0 |
| 개발 서버 | `frontend/dev-server.js`(`node:http`): 정적 파일 + `/api` 프록시. Vite proxy를 대신한다 |

추가 라이브러리(jsdom, ESLint, TypeScript 등)는 근거를 ADR에 적고 CEO 승인 뒤 devDependency로만 넣는다.

## 명령어
`frontend/package.json`은 `"type": "module"`과 `scripts`만 갖고 의존성이 없다.
```bash
cd frontend && npm run dev        # node dev-server.js: 정적 서빙 + /api → 백엔드 (BACKEND_URL, mock 꺼짐)
cd frontend && npm run dev:mock   # node dev-server.js --mock: /api를 src/mocks/handlers.js로 응답
cd frontend && npm run build      # 빌드 없음. 문법 검사만: for f in $(find src -name '*.js'); do node --check "$f" || exit 1; done
cd frontend && npm run lint       # 기본 도구 없음(build의 문법 검사로 갈음). ESLint는 ADR로 도입
cd frontend && npm test           # node --test "src/**/*.test.js"
cd frontend && npm run preview    # NODE_ENV=production node dev-server.js: mock 없이 src/ 그대로 서빙
```

## 골격
- fe-feature (0-3):
  - `frontend/index.html`(진입점 `<script type="module" src="/src/main.js">`), `package.json`, `dev-server.js`, `.env.example`(`BACKEND_URL`, `PORT`)
  - `src/main.js`: `me` 로드 → 라우터 시작. `src/app/router.js`: 해시 경로 → 화면 함수 매핑, 화면 교체 시 이전 화면의 정리 함수 호출("컴포넌트")
  - `src/shared/api/http.js`("서버 상태·API 호출"), `types.js`, `src/shared/lib/store.js`, `submitLock.js`, `query.js`. `frontend-common`의 `shared/hooks/`는 `shared/lib/`가 대신한다
  - `shared/styles/global.css` 빈 파일을 `index.html`에 `<link>`한다(이후 fe-design-system 소유)
  - mock: `src/mocks/handlers.js`가 `{ 'GET /api/auth/me': (req) => ({ status, body }) }` 객체를 export하고 `dev-server.js --mock`과 테스트가 함께 쓴다. MSW·Service Worker는 쓰지 않는다
  - 백엔드가 정적 파일을 서빙하는 구성(예: 의존성 없는 Node 백엔드)이면 ADR로 `dev-server.js` 대신 백엔드가 `frontend/`를 서빙하게 할 수 있다. 어느 쪽이든 같은 출처다
- fe-reviewer (0-4): `src/test/fetch-stub.js`(handlers로 응답하는 가짜 `fetch`, 호출 기록), `npm test`가 도는지 확인. `vitest.config.ts`·`src/test/setup.ts`는 없다

## 컴포넌트
- 컴포넌트 = DOM 노드를 만들어 돌려주는 함수다: `export function PostCard(post, { onSelect }) { ...; return el; }`. 파일은 `PascalCase.js`.
- 정리가 필요한 화면(구독, 타이머, `window` 리스너)은 `{ el, destroy }`를 돌려주고, 라우터·부모가 교체 시 `destroy()`를 부른다. 리스너는 `AbortController`의 `signal`로 달아 `destroy`에서 한 번에 뗀다.
- 마크업이 큰 정적 조각은 `index.html`의 `<template>`을 `content.cloneNode(true)`로 복제한다.
- 사용자·서버 데이터는 `textContent`·`setAttribute`·`element.value`로만 넣는다. 문자열 HTML 조립은 상수 마크업에만.
- Web Components(`customElements.define`)는 여러 화면에서 쓰는 독립 위젯이고 수명 관리가 필요할 때만, 근거를 주석에 적는다.
- 화면 lazy loading은 라우터에서 `await import('./features/{x}/...')`.
- 전역 변수를 만들지 않는다(모든 파일이 모듈). `window.*`에 붙이지 않는다.

## 상태·폼
| 종류 | 도구 |
|---|---|
| 전역 클라이언트 상태 (테마, 사이드바) | `shared/lib/store.js`: `createStore(initial)` → `{ get, set(patch), subscribe(fn) → unsubscribe }` |
| 서버 상태 | `shared/lib/query.js` 캐시("서버 상태·API 호출"). 스토어에 복사하지 않는다 |
| 폼 상태와 검증 | 네이티브 `<form novalidate>` + `features/{x}/validate.js`의 순수 함수 `(values) → { field: message }` |
| 지역 UI 상태 | 컴포넌트 함수 안의 지역 변수 |

- 폼 값은 `new FormData(form)`으로 읽는다. 네이티브 속성(`required`, `type`, `maxlength`, `autocomplete`)은 접근성·입력 보조용으로 달고, 메시지는 검증 함수가 화면 기획서 문구로 만든다(`frontend-common` '상태·폼'의 Zod 스키마 하나 규칙은 검증 함수 하나로 바꿔 읽는다).
- 필드 에러 표시는 공통 함수 `showFieldErrors(form, errors)` 하나: 필드 옆 메시지 `textContent`, `aria-invalid="true"`, `aria-describedby`. 서버 `fieldErrors`도 `[{field, reason}]`을 같은 함수로 넘긴다.
- 파생 값은 렌더할 때 계산한다. 구독 콜백에서 필요한 부분만 다시 그린다.

## 서버 상태·API 호출
- `shared/api/http.js`의 `fetch` 래퍼 하나가 axios 인스턴스를 대신한다: `/api` 접두사, `credentials: 'same-origin'`, JSON 본문, 상태를 바꾸는 요청에 `document.cookie`의 `XSRF-TOKEN`을 `X-XSRF-TOKEN` 헤더로, `ApiResponse` 풀어 `data` 반환, `ApiError(status, code, message, fieldErrors)` 변환(본문 형식이 다르면 `HTTP_{status}`, `fetch`가 던지면 `NETWORK_ERROR`), 403 `CSRF_INVALID` 1회 재시도, 401 이동 규칙은 `frontend-common` 그대로.
- 도메인 API 함수는 `features/{x}/api.js`. 컴포넌트가 `fetch`를 직접 부르지 않는다.
- 캐시: `shared/lib/query.js`의 `query(key, fn)`(키 문자열 → `{ data, promise, at }` Map, 진행 중이면 같은 Promise 반환)과 `invalidate(prefix)`(해당 키 삭제 + 구독자에게 알림). 키는 `'post:list:' + JSON.stringify(params)`처럼 도메인 접두사로 만든다.
- 쓰기 성공 뒤 관련 접두사를 `invalidate`한다. 로그인·로그아웃 뒤에는 `clearAll()`로 이전 사용자 캐시를 모두 지우고 `me`를 다시 부른다.
- 검색 취소는 `AbortController`: 새 요청 전에 이전 컨트롤러를 `abort()`하고 `signal`을 `http.get(url, { signal })`에 넘긴다. `AbortError`는 화면 에러로 띄우지 않는다.

## 중복 요청 방지
`frontend-common` 정책을 동기 잠금으로 구현한다. 바닐라는 `disabled`가 즉시 반영되지만, Enter 제출·프로그램 호출도 막아야 하므로 잠금이 기준이다:
```js
// shared/lib/submitLock.js
export function createSubmitLock() {
  let pending = null;
  return (run) => pending ?? (pending = Promise.resolve().then(run).finally(() => { pending = null; }));
}
// 사용
const withLock = createSubmitLock();
form.addEventListener('submit', (e) => {
  e.preventDefault();
  withLock(async () => {
    setLoading(submitButton, true);              // disabled + aria-busy + 로딩 표시 (shared/ui Button)
    try { await createPost(values(form)); location.replace('#/posts'); }
    finally { setLoading(submitButton, false); }
  });
}, { signal });
```
- 진행 중이면 같은 Promise를 돌려준다(두 번째 요청은 나가지 않는다). 토글 버튼도 같은 잠금을 쓴다.
- 완료 후 이동은 `location.replace`(해시 라우터면 `location.replace('#/path')`).

## 테스트
- 도구: `node:test` + `node:assert/strict`. 위치는 대상 옆 `*.test.js`. DOM이 없는 순수 모듈(`http.js`, `query.js`, `submitLock.js`, `validate.js`, `shared/lib/date.js`)을 테스트한다. `frontend-common` '테스트'의 Vitest·Testing Library·jsdom·MSW 항목은 이것으로 바꿔 읽는다.
- `http.js`는 `fetch`를 인자(또는 `globalThis.fetch` 교체)로 받아 `src/test/fetch-stub.js`로 검증한다: 403 `CSRF_INVALID` 뒤 `me` 1회 후 재시도 1회, 형식이 다른 오류 본문 → `HTTP_{status}`, `me`·로그인 401에서 이동 함수가 불리지 않음.
- 중복 요청: `withLock` 대상 함수를 같은 틱에 두 번 부르고(`withLock(run); withLock(run);`) 스텁 호출이 1번인지 본다. 잠금을 빼면 실패하는지 한 번 확인한다.
- 화면 동작(클릭, 포커스, 필드 에러 표시, 접근 가능한 이름)은 jsdom 대신 qa의 Playwright e2e로 넘긴다. fe-reviewer는 리포트에 넘긴 시나리오 목록을 적는다.
- 날짜 표시는 `Z` 시각이 로컬 시간 문자열로 바뀌는지 `TZ=Asia/Seoul node --test`로 확인한다.

## 리뷰 점검
- Blocker: `innerHTML`·`insertAdjacentHTML`·`outerHTML`에 사용자·서버 데이터, `href`·`src`에 검증 없는 사용자 URL(`javascript:`), 데이터를 바꾸는 요청에 잠금 없음, 토큰을 `localStorage`·`sessionStorage`에 저장
- Major: 컴포넌트에서 `fetch` 직접 호출, 화면 교체 후에도 남는 이벤트 리스너·구독·타이머(`destroy` 없음), 전역 변수·`window.*` 오염, 서버 데이터를 스토어에 복사, 루프 안에서 레이아웃 읽기·쓰기 반복(`offsetHeight` 읽고 `style` 쓰기, 강제 동기 레이아웃)
- Minor: 매번 전체 다시 그리기(필요한 노드만 갱신 가능할 때), `DocumentFragment` 없이 노드를 하나씩 붙이는 긴 목록
- 슬롭 (`docs/rules/review.md` "슬롭 점검"의 이 스택 모습, Major): `shared/lib`를 두고 기능마다 만든 상태 관리·라우터·이벤트 버스, 플랫폼 기능(`<dialog>`, `fetch`, `URLSearchParams`, `Intl`, `FormData`)으로 되는 일을 감싼 유틸, `shared/`에 있는 컴포넌트·헬퍼의 재구현, 쓰지 않는 export

## 배포
- `frontend/Dockerfile`(infra): 빌드 단계 없이 `index.html`·`src/`·`shared/styles` 등 정적 파일을 정적 서버 이미지(예: `nginx:alpine`)로 서빙한다. `src/mocks/`, `src/test/`, `*.test.js`, `dev-server.js`는 복사하지 않는다(`.dockerignore`). 해시 라우터라 없는 경로 → `index.html` 폴백은 필요 없다. 백엔드가 정적 파일을 서빙하는 ADR이면 `frontend/Dockerfile` 없이 백엔드 이미지에 넣는다.
- 캐시 헤더(CSP·캐시·압축)는 infra가 리버스 프록시에서 정한다: `index.html`은 `no-cache`, JS·CSS는 짧은 캐시 또는 재검증. 배포마다 바뀌는 파일은 `index.html`에서 `?v={커밋 해시}` 쿼리 버전으로 부른다(모듈 내부 `import`는 상대 경로라 재검증 캐시에 맡긴다).
- 프로덕션에는 `--mock`과 mock 환경변수를 쓰지 않는다. mock 코드가 이미지에 들어가지 않아야 한다.
- CI 명령: `cd frontend && npm run build && npm test` (의존성이 없어 `npm ci`가 필요 없다).
