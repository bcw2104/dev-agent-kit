---
name: backend-node
description: Node.js 22 LTS 백엔드(표준 라이브러리만: `node:http`, `node:fs/promises`, `node:test`, ES modules, 빌드 없음, 의존성 0) 규칙. 추천: 외부 의존성 없이 가볍게 돌아가는 로컬 도구·작은 서비스, 빌드 없이 바로 실행하고 싶을 때.
---

# Node.js 백엔드 규칙

기준 버전은 프로젝트 ADR과 `backend/package.json`의 `engines`에 고정한 값이다. 이 문서와 프로젝트 `docs/rules/stack.md`·ADR이 다르면 프로젝트 쪽이 우선한다. 프로젝트 전용 규칙 스킬이 있으면(`docs/rules/stack.md`에 적힘) 함께 불러온다. 프레임워크가 없으므로 다른 백엔드에서 프레임워크가 해 주던 일(라우팅, 본문 파싱, 쿠키, CSRF, 에러 변환)은 `backend/src/http/`·`common/`에 한 번만 손으로 만들고 모두 그것을 쓴다.

## 기본 결정값
| 항목 | 기본값 |
|---|---|
| 런타임 | **Node.js 22 LTS** (`engines: { "node": ">=22.9" }`, `.nvmrc`), ES modules(`"type": "module"`), 빌드·트랜스파일 없음 |
| 프레임워크 | 없음. `node:http` + 손으로 만든 라우터 |
| 의존성 | `dependencies`·`devDependencies` 모두 0. 추가는 근거(표준 라이브러리로 안 되는 이유)를 ADR에 적고 CEO 승인 |
| 타입 | 선택: 파일 맨 위 `// @ts-check` + JSDoc `@typedef`·`@param`. 에디터 검사만 하고 `tsc` 빌드를 두지 않는다 |
| 데이터 접근·마이그레이션 | 'DB 연결'의 DB 행 (지금은 `db-none`만: 파일 저장소 + 스키마 버전 변환 함수) |
| 시간 | 모두 UTC. 코드는 `Date`/epoch ms, 저장·응답은 `toISOString()`(`Z`로 끝남) |
| 인증 | 서버 세션(HttpOnly 쿠키 + 서버 메모리 세션 Map) 또는 ADR로 정한 방식. 비밀번호 해시 `crypto.scrypt`. 127.0.0.1 전용 1인 도구는 ADR로 "인증 없음 + Host 검사"를 고를 수 있다 |
| CSRF | 더블 서브밋: 쿠키 `XSRF-TOKEN` + 헤더 `X-XSRF-TOKEN` |
| 테스트 | `node:test` + `node:assert/strict`, 실제 HTTP 서버(임시 포트)에 `fetch` |

DB 엔진·저장 형식은 `{{DB}}` '기본 결정값'을 따른다.

## 명령어
모두 `cd backend`에서 실행한다. `npm install`할 것이 없다(의존성 0). 스크립트는 `package.json` `scripts`에 같은 이름으로 둔다.
```bash
npm run check     # 빌드·정적 검사: for f in $(find src test -name '*.js'); do node --check "$f" || exit 1; done
node --test test/smoke.test.js                    # SmokeTest
npm test          # 전체 테스트: node --test "test/**/*.test.js"
node --test --test-name-pattern='{이름}' test/{파일}.test.js   # 특정 테스트
npm start         # 로컬 기동: node --env-file-if-exists=../.env src/server.js
npm run migrate   # 마이그레이션 적용: node src/migrate.js (데이터 폴더의 파일을 최신 스키마로)
npm ls --all      # 의존성 목록 (기본은 비어 있다: "의존성 없음")
```

## DB 연결
아래 표에는 이 프로젝트가 고른 DB 행만 남는다. 이 백엔드는 지금 `db-none`만 지원한다. 다른 DB가 필요하면 드라이버 의존성이 생기므로 이 스킬에 그 DB 행을 먼저 추가(ADR + CEO 승인)한 뒤 조합한다.

| DB | 드라이버 | 마이그레이션 | 연결 설정 | 시간 타입 매핑 | 테스트 환경 | 세션 저장 |
|---|---|---|---|---|---|---|
| `db-none` | 없음. `node:fs/promises`로 읽고 쓰는 `common/store.js` 하나 | `migrations/{NNNN}_{desc}.js`의 순수 함수 `up(data)`. 파일의 `schemaVersion`보다 큰 번호만 순서대로 적용 | 데이터 폴더 `DATA_DIR`(`.env`, 기본 `./data`). 기동 시 한 번 읽어 메모리에 올린다 | ISO 8601 문자열(`Z`)로 저장, 읽을 때 그대로 둔다(비교는 `Date.parse`) | `fs.mkdtemp`로 만든 임시 `DATA_DIR`. 컨테이너 없음 | 메모리 `Map`(세션 ID 해시 → 사용자·만료). 파일에 저장하지 않는다(재시작하면 다시 로그인) |

## 폴더 구조와 소유
```
backend/
├── package.json, .nvmrc, jsconfig.json(타입 검사를 켤 때), .gitignore
├── migrations/                 # {NNNN}_{desc}.js
├── src/
│   ├── server.js               # 진입점: 설정 읽기 → 저장소 열기 → createServer().listen
│   ├── app.js                  # createApp(deps): 라우트 등록, 요청 처리 함수 반환 (테스트가 import)
│   ├── migrate.js              # 마이그레이션 적용 진입점
│   ├── http/                   # router, body(크기 제한·JSON), cookies, csrf, session, static, routes/{domain}.js
│   ├── common/                 # config, store, time, api-response, errors, logger, ids(crypto)
│   └── domain/{domain}/        # service.js(규칙·상태 변경), repo.js(저장소 접근·메모리 인덱스), errors.js
└── test/                       # helpers.js(서버 기동·임시 폴더), smoke.test.js, {domain}.test.js
```
| 영역 | 소유자 |
|---|---|
| `package.json`, `.nvmrc`, `jsconfig.json`, 백엔드 `.gitignore` | be-api |
| `src/server.js`, `app.js`, `migrate.js`, `http/`, `common/` (`common/store.js` 포함) | be-api |
| `migrations/` | dba |
| `src/domain/{domain}/` | be-domain |
| `test/` | be-reviewer |
| `backend/Dockerfile`, `.dockerignore` | infra |

- 의존 방향: `http/routes/` → `domain/*/service.js` → `repo.js` → `common/`. `common/`은 도메인을 import하지 않는다. 도메인끼리 import하지 않고, 여러 도메인 조합은 라우트 핸들러가 아니라 `domain/{조합 이름}/service.js` 한 곳에서 한다.
- be-domain은 `common/`, `http/`를 읽기만 한다. 바꿔야 하면 be-api에게 요청한다.

## 골격
0단계에 담당별로 한 번 만든다.
- **be-api**
  - `npm init -y` 후 `"type": "module"`, `"private": true`, `engines`, `scripts`('명령어')를 넣는다. 의존성을 추가하지 않는다
  - 설정: `common/config.js`가 `process.env`를 한 번 읽어 검증한 객체를 export한다(키 이름은 `.env.example` 그대로: `PORT`, `HOST`, `DATA_DIR`, `COOKIE_SECURE`). 다른 곳에서 `process.env`를 읽지 않는다
  - 공통 코드: `common/api-response.js`(`ok`, `fail`, `page`), `common/errors.js`(`ErrorCode`, `BusinessError`), `common/time.js`(`nowIso()`), `common/logger.js`(JSON 한 줄), `common/store.js`('DB 연결'), `http/router.js`, `http/body.js`(크기 제한 기본 1MB), `http/cookies.js`, `http/csrf.js`, `http/session.js`, `http/static.js`(정적 파일을 서빙할 때만)
  - 보안 기본 설정: 세션·CSRF·`requireUser`("검증·보안·로깅"). CORS 헤더를 내지 않는다. 기본 바인딩 `127.0.0.1`(컨테이너에서만 `HOST=0.0.0.0`)
  - 헬스체크 `GET /api/health` (공개, `ok({ status: 'UP' })`)
  - `src/server.js`는 `if (process.argv[1] === fileURLToPath(import.meta.url))`일 때만 listen한다. 테스트는 `createApp`을 import해 임시 포트로 띄운다
  - `process.on('unhandledRejection')`·`uncaughtException`에서 로그를 남기고 종료한다(조용히 계속 돌지 않는다). `SIGTERM`에 `server.close()` 후 대기 중인 저장소 쓰기를 마치고 종료
  - 완료 기준: `npm run check` 통과, `node -e "import('./src/app.js')"` 성공. 기동은 리포트에 "미검증"
- **dba**: 세션을 메모리에 두므로 세션 테이블이 없다. `docs/db/_project.md`에 데이터 파일 목록·`schemaVersion` 0·저장 형식을 기록하고 `migrations/`를 빈 폴더(`.gitkeep`)로 만든다
- **be-reviewer**: `test/helpers.js`(임시 `DATA_DIR` + `listen(0)` + `baseUrl` + 쿠키·CSRF 헬퍼 + 정리), 보안 기본 테스트, `test/smoke.test.js` ("테스트"). 완료 기준 `npm test` 통과

## 레이어 책임
| 레이어 | 하는 일 | 하지 않는 일 |
|---|---|---|
| `http/routes/{domain}.js` | 경로 등록, 본문 검증, 서비스 호출, `ok()`로 응답 | 비즈니스 규칙, 저장소 직접 접근 |
| `domain/{domain}/service.js` | 규칙, 상태 전이, 쓰기 묶음(한 번의 `store.update`) | `req`·`res` 다루기, 다른 도메인 import |
| `domain/{domain}/repo.js` | 저장소 읽기·쓰기, 메모리 인덱스(`Map`) 유지 | 비즈니스 판단 |
| `common/store.js` | 파일 읽기·원자적 쓰기·쓰기 직렬화·마이그레이션 적용 | 도메인 지식 |

- 핸들러는 `async (ctx) => value`다. 라우터가 반환값을 `ok(value)`로 감싸고 던진 예외를 에러 응답으로 바꾼다. 핸들러가 `res.writeHead`를 직접 부르지 않는다(SSE·파일 다운로드 같은 스트림만 예외, 근거를 주석에).
- 응답에는 저장소 객체를 그대로 넣지 않고 응답용 객체로 골라 담는다(내부 필드·비밀번호 해시 노출 방지).
- 같은 로직이 3번 반복되면 공통화한다. 2번까지는 중복을 허용한다.

## 공통 응답·예외
`frontend-common`과 같은 형식이다. JSDoc으로 정의한다.
```js
/** @typedef {Object} FieldError @property {string} field @property {string} reason */
/** @typedef {Object} ErrorBody @property {string} code @property {string} message @property {FieldError[]} fieldErrors */
/** @template T @typedef {Object} ApiResponse @property {boolean} success @property {T | null} data @property {ErrorBody | null} error */
// PageResponse: { content, page(0부터), size, totalElements, totalPages }, CursorPageResponse: { content, nextCursor(null이면 마지막) }
export const ok = (data) => ({ success: true, data: data ?? null, error: null });
export const fail = (code, message, fieldErrors = []) => ({ success: false, data: null, error: { code, message, fieldErrors } });
```
- JSON 필드는 camelCase로 저장하고 그대로 내보낸다(변환 계층 없음).
- 에러 코드: `common/errors.js`의 `ErrorCode` 객체(`{ status, code, message }`, `Object.freeze`). 공통 `INVALID_INPUT`, `UNAUTHORIZED`, `FORBIDDEN`, `CSRF_INVALID`, `NOT_FOUND`, `CONFLICT`, `PAYLOAD_TOO_LARGE`, `INTERNAL_ERROR`, 도메인은 `domain/{domain}/errors.js`의 `{DOMAIN}_{NNN}`. **코드와 HTTP 상태는 `docs/api/{feature}.yaml`에 정의된 것만 쓴다.**
- 예외는 `new BusinessError(code, fieldErrors?)` 하나로 통일한다. 라우터의 에러 처리 한 곳이 바꾼다: `BusinessError` → 그 상태, 본문 JSON 파싱 실패 → 400 `INVALID_INPUT`, 크기 초과 → 413, 경로 없음 → 404, 메서드 없음 → 405, 그 외 → 500 `INTERNAL_ERROR`(메시지·스택을 응답에 넣지 않고 로그에만).
- 모든 API 경로는 `/api/` 아래, 응답 헤더 `Content-Type: application/json; charset=utf-8`, `Cache-Control: no-store`, `X-Content-Type-Options: nosniff`.
- 시각: 응답·저장 모두 `new Date(...).toISOString()`. 요청 시각은 오프셋이 있는 문자열만 받고(`/Z$|[+-]\d\d:\d\d$/`) UTC로 바꿔 저장한다. `toLocaleString`·`getHours` 등 로컬 시간 API를 서버에서 쓰지 않는다.
- `try/catch`로 예외를 삼키지 않는다. 잡았으면 로그를 남기고 `BusinessError`로 바꾸거나 다시 던진다.

## 조회·DB 접근
- 저장소는 `common/store.js`의 인스턴스 하나다. 기동 시 파일을 읽어 메모리에 두고, 조회는 메모리에서 한다(요청마다 파일을 읽지 않는다).
- 자주 찾는 키(ID, 소유자, 유니크 값)는 `repo.js`가 `Map` 인덱스로 유지한다. 쓰기 경로에서 인덱스를 함께 갱신한다.
- 목록 API는 항상 페이징한다(`PageResponse` 또는 `CursorPageResponse`). 정렬 키는 허용 목록에서만 고른다.
- 인가: 조회·변경 함수가 `ownerId`를 인자로 받아 거른다(가져온 뒤 핸들러에서 비교하지 않는다).
- 금지: 저장소 배열을 밖으로 넘겨 호출자가 직접 수정하기(복사본 또는 응답 객체만 넘긴다), 요청 경로에서 `fs.*Sync`.

## 엔티티·모델
- 모델은 클래스가 아니라 평범한 객체 + JSDoc `@typedef`다. 형태는 `docs/db/{feature}.md`(dba)와 정확히 맞춘다.
- ID는 `crypto.randomUUID()`. 공통 필드 `createdAt`, `updatedAt`(ISO `Z`)은 `common/time.js`의 `nowIso()`로 서비스가 넣는다.
- 금액은 정수 최소 단위(원·센트)로 저장한다. 소수 금액을 `number`로 계산하지 않는다.
- enum 성격 값은 문자열 + `Object.freeze({ ... })` 상수.
- 상태 전이는 `service.js`의 함수 한 곳에서만 한다.

## 마이그레이션
- 담당 dba. 위치 `backend/migrations/`, 파일 이름 `{NNNN}_{description}.js`(작성 직전 가장 큰 번호 + 1, description은 영문 snake_case).
- 파일은 `export const version = N; export function up(data) { ...; return data; }`. 입출력이 순수한 함수이고 파일 I/O를 하지 않는다(저장소가 한다).
- 적용: `npm run migrate`(배포 전). 서버 기동 시 파일 `schemaVersion`이 코드의 최신 번호보다 낮으면 기동을 거부한다(자동 적용하지 않는다).
- 롤백: 적용 전 저장소가 `{파일}.v{이전 번호}.bak`을 남긴다. 되돌리기는 백업 파일 복원이고 `docs/db/{feature}.md`에 적는다. `down`은 쓰지 않는다.
- 저장 형식 규칙은 `{{DB}}` 'DDL 규칙'.

## 트랜잭션·동시성
- 단일 프로세스·단일 스레드 전제다. 한 번의 쓰기 = `store.update((data) => { ... })` 한 번이고, 콜백 안에서는 `await`하지 않는다(동기 콜백 안에서 읽고-판단하고-쓰기가 끊기지 않는다). 저장소가 같은 파일의 쓰기를 프로미스 큐로 직렬화한다(`{{DB}}` '동시성·잠금').
- 경합 지점(차감, 중복 생성, 상태 전이, 카운트)은 `await` 경계를 찾는다: `const x = repo.get(); await somethingAsync(); repo.save(x)`는 사이에 다른 요청이 끼어든다. 판단과 쓰기를 같은 `store.update` 콜백에 넣는다.
- 중복 생성: `update` 콜백 안에서 유니크 인덱스(`Map`)를 확인하고 있으면 409 `CONFLICT`.
- 되돌릴 수 없는 외부 호출: `Idempotency-Key`를 저장소에 키 → 결과로 기록하고 같은 키는 저장된 결과를 돌려준다. 외부 호출은 `update` 콜백 밖에서 한다.
- 외부 HTTP: 전역 `fetch` + `AbortSignal.timeout(ms)`로 타임아웃을 명시한다. 재시도는 멱등한 요청에만.
- 프로세스를 2개 이상 띄우면 이 규칙이 깨진다. 그런 요구가 나오면 "결정 필요"로 올린다.
- 리포트에 `경합 지점 | 깨지는 상황 | 대응 방식` 표를 적는다.

## 성능
- 요청 경로에서 동기 I/O·무거운 CPU 연산을 하지 않는다(이벤트 루프가 모든 요청을 막는다). 큰 계산은 `node:worker_threads`, scrypt는 비동기판(`crypto.scrypt` 프로미스화)만.
- 목록 조회는 메모리 인덱스를 쓴다. 요청마다 전체 배열 `filter`·`sort`가 데이터 수천 건을 넘으면 인덱스를 추가한다.
- 저장소 쓰기는 요청마다 전체 파일을 다시 쓴다. 쓰기가 잦으면 저장소가 짧은 간격으로 묶어 쓴다(데이터 크기 상한은 `{{DB}}` '기본 결정값').
- 응답 본문이 큰 목록은 페이징으로 줄인다. 본문 수신은 상한을 넘는 순간 끊는다.

## 검증·보안·로깅
- 입력 검증: `http/body.js`가 크기 제한(기본 1MB, 넘으면 413)과 `Content-Type: application/json` 확인 후 파싱한다. 필드 검증은 라우트마다 작은 검증 함수(`common/validate.js`의 `requireString(field, {max})` 등)로 하고 실패는 400 `INVALID_INPUT` + `fieldErrors`. 알 수 없는 필드는 무시하고 아는 필드만 골라 담는다(객체 병합에 요청 본문을 통째로 넣지 않는다: `__proto__`·`constructor` 오염).
- 인증(서버 세션 기본): 세션 ID `crypto.randomBytes(32).toString('base64url')`, 메모리 Map에는 `sha256` 해시로 저장, 만료는 슬라이딩. 쿠키 `HttpOnly; SameSite=Lax; Path=/`, `Secure`는 `COOKIE_SECURE`(로컬 http에서만 끔). 비밀번호는 `crypto.scrypt`(salt 16바이트, `N=2**15, r=8, p=1, maxmem=64MB`) 결과를 `scrypt$N$salt$hash`로 저장, 비교는 `crypto.timingSafeEqual`.
- CSRF: `XSRF-TOKEN` 쿠키(JS가 읽을 수 있음, `Path=/`)와 `X-XSRF-TOKEN` 헤더가 같아야 POST·PUT·PATCH·DELETE를 처리한다. 비교는 길이가 다를 수 있으므로 양쪽을 `sha256`으로 바꾼 뒤 `timingSafeEqual`. 실패 403 `CSRF_INVALID`, 미인증 401 `UNAUTHORIZED`. 토큰은 로그인·로그아웃 때 새로 발급하고 `GET /api/auth/me`가 내려준다(비로그인이면 `data: null`로 200).
- 인가: 라우트 등록 시 `{ auth: 'user' }`가 기본이고 공개 경로(`/api/health`, 로그인·가입, `/api/auth/me`)만 `{ auth: 'public' }`로 명시한다.
- 로그인 순서 (라우트·세션·CSRF는 be-api, 계정 조회·해시 검증은 be-domain `domain/user/service.js`): 계정 조회·해시 검증(실패는 401, "없음"과 "틀림"을 구분하지 않음) → 기존 세션 삭제 후 새 세션 ID 발급 → 쿠키 설정 → `XSRF-TOKEN` 재발급. 로그아웃: 세션 삭제, 쿠키 만료, 토큰 재발급.
- "인증 없음"을 고른 로컬 도구: `127.0.0.1`에만 바인딩하고 `Host` 헤더가 `localhost`·`127.0.0.1`(+포트)가 아니면 403(DNS 리바인딩 방지). CSRF 검사는 그대로 둔다.
- 정적 파일·파일 경로 라우트: `path.resolve(root, decodeURIComponent(rel))`가 `root + path.sep`으로 시작하는지 확인한다(경로 탈출 방지). 디렉터리 목록을 내지 않는다.
- 비밀값은 `config.js`로만 읽고 코드·저장 파일·로그·응답에 남기지 않는다. `.env`는 커밋하지 않는다.
- 로깅: `common/logger.js`(JSON 한 줄, `ts`는 ISO `Z`). `console.log` 직접 금지. 비밀번호·토큰·세션 ID·쿠키·개인정보는 남기지 않는다.

## 테스트
- 도구: `node:test`(`describe`·`it`·`before`·`after`) + `node:assert/strict`. 위치 `backend/test/`, 파일 `*.test.js`. 테스트 의존성도 추가하지 않는다.
- 통합 테스트가 기본이다: `helpers.js`가 `fs.mkdtemp`로 임시 `DATA_DIR`를 만들고 `createApp`으로 서버를 `listen(0, '127.0.0.1')`에 띄워 전역 `fetch`로 부른다. `after`에서 `server.close()`와 `fs.rm(dir, { recursive: true })`. 테스트 파일끼리 데이터 폴더를 공유하지 않는다.
- 외부 HTTP는 서비스에 주입한 가짜 클라이언트로 바꾼다(전역 `fetch`를 덮어쓰지 않는다). 시간은 `createApp({ now })`로 주입하거나 `mock.timers`.
- 계층별: 도메인 규칙·경계값은 `service.js` 단위 테스트, API는 요청 검증·응답 형식·명세의 에러 코드와 상태, 응답 시각이 `Z`로 끝나는지.
- **SmokeTest**(`test/smoke.test.js`, 0단계): 빈 임시 폴더로 기동 → 마이그레이션 전체 적용 후 `schemaVersion`이 최신 → `GET /api/health` 200.
- 보안 기본 테스트: 토큰 없이 POST → 403 `CSRF_INVALID`, `GET /api/auth/me`로 쿠키를 받은 뒤 토큰을 담은 미인증 POST → 401, 둘 다 ApiResponse 형식. 1MB 넘는 본문 → 413, `../` 경로 → 404, 다른 사용자 데이터 접근 거부.
- 동시성: 경합 지점마다 `await Promise.all(Array.from({ length: 20 }, () => fetch(...)))`로 동시에 보내고 최종 상태(음수 없음, 1건만 생성)와 파일 내용(다시 읽어 JSON 파싱 성공)을 검증한다.
- 멱등성 키 API는 같은 키로 두 번 보내 한 번만 처리되는지 본다.
- 테스트 이름은 한글 허용: `it('재고가 부족하면 주문을 거부한다')`.

## 리뷰 점검
심각도는 `docs/rules/review.md`를 따르고, 이 스택에서는 다음을 본다.
- **Blocker**
  - `await` 경계를 넘는 읽고-판단하고-쓰기, `store.update` 콜백 안 `await`
  - 정적·파일 라우트의 경로 탈출 검사 없음, 본문 크기 제한 없음
  - 요청 본문을 `Object.assign`·스프레드·재귀 병합으로 저장 객체에 통째로 합침(프로토타입 오염)
  - 비밀번호를 해시 없이 또는 빠른 해시(`sha256`)로 저장, 토큰·세션 비교에 `===`
  - 소유자 조건 없는 조회·변경, 민감정보 로깅·응답 노출
  - 응답 시각이 `Z`로 끝나지 않음, 금액을 소수 `number`로 계산
- **Major**
  - 처리되지 않는 프로미스(`await`·`.catch` 없는 호출), `unhandledRejection` 처리 없음
  - 요청 경로의 `fs.*Sync`·무거운 동기 연산
  - 핸들러가 `res`를 직접 쓰거나 예외를 삼킴, 명세에 없는 에러 코드·상태
  - 외부 `fetch`에 타임아웃 없음, `process.env` 직접 읽기, `console.log`
  - 근거·승인 없는 의존성 추가
- **슬롭** (`docs/rules/review.md` "슬롭 점검"의 이 스택 모습, Major): 구현이 하나뿐인 클래스 계층·팩토리, 공통 에러·응답 처리를 두고 핸들러마다 만든 `try/catch`·응답 형식, 표준 기능(`node:crypto`, 전역 `fetch`, `structuredClone`, `URL`)으로 되는 일에 만든 유틸·추가한 의존성, 쓰지 않는 export

## 배포
- `backend/Dockerfile`: `FROM node:22-slim`(다이제스트 고정은 ADR), `ENV TZ=UTC NODE_ENV=production HOST=0.0.0.0`, `package.json`·`src/`·`migrations/`만 복사(빌드·`npm ci` 단계 없음), 앱 파일은 root 소유 + `USER node`, `DATA_DIR`은 볼륨, `HEALTHCHECK`로 `/api/health`, `CMD ["node", "src/server.js"]`.
- CI 명령: `cd backend && npm run check && npm test` (Docker 불필요).
- 배포 순서: 데이터 폴더 백업 → `npm run migrate` → 앱 교체 → `GET /api/health` 확인. 실패하면 이전 이미지와 `.bak` 파일로 되돌린다.
- 테스트·E2E 데이터 정리는 테스트가 만든 업무 데이터만 지운다. `schemaVersion`과 `.bak` 파일은 건드리지 않는다.

## 완료 기준
- **구현 담당 (be-api, be-domain)** — 테스트 코드는 쓰지 않는다
  - [ ] `cd backend && npm run check` 통과
  - [ ] 저장 형식·마이그레이션을 바꿨으면 `node --test test/smoke.test.js` 통과
  - [ ] 리뷰 반려로 재작업했으면 리뷰에 적힌 실패 테스트를 `node --test --test-name-pattern='...'`로 통과 확인 (테스트 코드는 고치지 않는다)
  - [ ] 의존성 0 유지 (`npm ls --all`), 요청 경로에 동기 I/O 없음
  - [ ] 쓰기 기능의 레이스 컨디션 검토 완료 (경합 지점과 대응 방식, 또는 해당 없음과 이유)
  - [ ] 새 ErrorCode·API가 있으면 변경 내역에 명시
- **리뷰어 (be-reviewer)**
  - [ ] `npm test` 전체 통과 (기존 테스트 포함)
  - [ ] 경합 지점마다 동시성 테스트
  - [ ] 커버한 인수 조건 번호 기록
- **be-api 골격 (0-3)**: `npm run check` 통과, `node -e "import('./src/app.js')"` 성공. 실제 기동과 CSRF 흐름 확인은 0-6에서 PM이 한다
- **dba 설계 모드**
  - [ ] `node --test test/smoke.test.js`로 빈 폴더에 전체 마이그레이션이 오류 없이 적용됨을 확인하고, `docs/db/{feature}.md`의 형식과 마이그레이션 결과가 맞는지 리포트에 적는다
