---
name: mobile-ios
description: Swift 6 + SwiftUI, Xcode(XcodeGen 프로젝트 정의), Swift Package Manager, Swift Testing·XCTest + XCUITest. 추천: iPhone·iPad 사용자를 대상으로 하고 플랫폼 기능(위젯, 푸시, 건강·지도 등)을 깊게 쓸 때 맞다.
---

# Mobile iOS

모바일 에이전트(mobile-feature, mobile-reviewer)가 iOS 작업 때 Skill 도구로 불러온다. 백엔드 계약(`docs/api/*.yaml`, `_common.yaml`)은 웹과 같고, 이 스킬은 그것을 iOS로 소비하는 방법이다.

## 기본 결정값
| 항목 | 기본값 |
|---|---|
| 언어·UI | Swift 6 (언어 모드 6, strict concurrency complete), SwiftUI, Observation(`@Observable`) |
| 최소 OS | iOS 17 (iPhone·iPad). 0단계에서 확인해 확정한다 |
| 빌드 | Xcode, 프로젝트 정의는 XcodeGen `project.yml` (`.xcodeproj`는 생성물이라 커밋하지 않는다), 의존성은 Swift Package Manager |
| 네트워크 | `URLSession` + async/await, `Codable`. 서드파티 네트워크 라이브러리는 쓰지 않는다 |
| 린트 | `swift-format` (Xcode 동봉). SwiftLint는 0단계에서 고르면 쓴다 |
| 테스트 | 단위: Swift Testing(`import Testing`), UI: XCUITest(XCTest) |

Xcode·XcodeGen 버전과 시뮬레이터 기종은 0단계에서 최신 안정판으로 정해 `docs/rules/stack.md`에 적는다. 앱 이름(`{App}`), 번들 ID, 시뮬레이터 이름(`{시뮬레이터}`)도 같이 적는다.

## 명령어
```bash
cd mobile/ios && xcodegen generate                       # project.yml → {App}.xcodeproj (project.yml을 고친 뒤 매번)
cd mobile/ios && xcodebuild -project {App}.xcodeproj -scheme {App} \
  -destination 'platform=iOS Simulator,name={시뮬레이터}' build          # 빌드 (경고 포함 확인)
cd mobile/ios && xcrun swift-format lint --recursive --strict App Core Features Tests
cd mobile/ios && xcodebuild ... -only-testing:{App}Tests test           # 단위 테스트
cd mobile/ios && xcodebuild ... -only-testing:{App}UITests test         # UI 테스트
cd mobile/ios && xcodebuild ... test                                    # 전체 테스트
xcrun simctl list devices available                                     # 시뮬레이터 목록
xcrun simctl boot '{시뮬레이터}' && open -a Simulator                     # 시뮬레이터 실행 (PM이 띄운다)
```
- `...`은 위 빌드 명령의 `-project`·`-scheme`·`-destination`과 같다. 결과 확인이 필요하면 `-resultBundlePath build/Test.xcresult`를 붙인다.
- macOS·Xcode가 없는 환경에서는 빌드·테스트를 할 수 없다. 대신 실행하지 말고 "차단됨"(풀리는 조건: macOS + Xcode)으로 반환한다.

## 폴더 구조와 소유
```
mobile/ios/
├── project.yml, .swift-format, .gitignore    # 타깃: {App}, {App}Tests, {App}UITests
├── Config/                 # Debug.xcconfig, Release.xcconfig (API_BASE_URL 등), Info.plist, Debug 전용 ATS 예외
├── App/                    # @main 진입점, 루트 내비게이션, 세션 상태(SessionStore)
├── Core/
│   ├── Network/            # APIClient, ApiResponse·ErrorBody·FieldError·PageResponse, ApiError, CSRF·쿠키 처리
│   ├── Storage/            # Keychain 래퍼, 설정 저장
│   ├── UI/                 # 공통 컴포넌트, 디자인 토큰(색·글꼴·간격), SubmitLock
│   └── Mock/               # 개발용 API mock (MockURLProtocol, 명세 기준 응답 JSON). Debug에서만 컴파일
├── Features/{Domain}/      # {Screen}View, {Screen}Model(@Observable), {Domain}API (도메인 폴더, 기능 이름 폴더 아님)
└── Tests/
    ├── Unit/               # Swift Testing
    ├── UI/                 # XCUITest
    └── Support/            # 테스트 전용 스텁·헬퍼
```
| 영역 | 소유자 |
|---|---|
| `project.yml`, `Config/`, `.swift-format`, `.gitignore`, `App/`, `Core/`, `Features/` | mobile-feature |
| `Tests/`, `project.yml`의 테스트 타깃 의존성(테스트 전용 패키지) | mobile-reviewer (`project.yml`의 그 부분만 직접 고친다) |
| `.github/workflows/`의 iOS 빌드, 서명 secrets | infra (`docs/rules/ownership.md`) |

## 골격
- mobile-feature (0단계)
  - `project.yml`로 앱·단위 테스트·UI 테스트 타깃을 정의하고 `xcodegen generate`로 만든다. `SWIFT_VERSION: 6`, `SWIFT_STRICT_CONCURRENCY: complete`, 배포 대상 = 최소 OS
  - 환경별 설정: `API_BASE_URL`을 xcconfig에 두고 Info.plist로 노출해 `Bundle.main`에서 읽는다. Debug는 `http://localhost:{백엔드 포트}`(시뮬레이터는 Mac의 localhost에 붙는다, 포트는 infra 리포트), Release는 HTTPS 운영 주소
  - ATS: Debug Info.plist에만 `NSAllowsLocalNetworking` 예외를 둔다. Release에 ATS 예외를 두지 않는다
  - `Core/Network`: "API 호출·인증"의 APIClient·공통 타입·에러 변환, `Core/UI/SubmitLock`, 앱 시작 시 `me` 호출과 `SessionStore`
  - `Core/Mock`: 실행 인수 `-api-mock`이면 `URLSessionConfiguration.protocolClasses`에 `MockURLProtocol`을 넣는다 (`#if DEBUG` 안에서만)
  - 완료 기준: 빌드·린트 통과, 시뮬레이터에서 빈 루트 화면 실행
- mobile-reviewer (0단계): `Tests/Support`의 `StubURLProtocol`(요청 기록·응답 지정), UI 테스트 실행 헬퍼(`-api-mock`·시나리오 인수), 동작 확인용 단위·UI 테스트 각 1개

## 화면·컴포넌트
- 화면 = `{Screen}View`(그리기만) + `{Screen}Model`(`@MainActor @Observable`, 상태와 동작). View에서 API를 직접 부르지 않는다
- 공통 컴포넌트·디자인 토큰은 `Core/UI`에 두고 화면은 그것을 조합한다. 색·글꼴은 토큰과 Dynamic Type 글꼴 스타일만 쓴다 (고정 pt 글꼴 금지)
- 내비게이션: `NavigationStack(path:)` + 값 기반 `navigationDestination`. 라우트는 `Hashable` enum 하나로 모은다
- 상태별 UI(로딩, 빈 상태, 에러, 권한 없음, 처리 중)를 화면 기획서대로 모두 만든다. 빈·에러 상태는 `ContentUnavailableView`를 우선 쓴다
- 접근성: 아이콘만 있는 버튼에 `accessibilityLabel`, 장식 이미지는 `accessibilityHidden(true)`, 터치 영역 44pt 이상, Dynamic Type 최대 크기에서 잘리지 않게 한다. 글자가 없는 요소는 `accessibilityIdentifier`를 붙여 UI 테스트가 찾게 한다
- 화면 문구는 `Localizable.xcstrings`에 둔다

## 상태·데이터
- 화면 상태는 Model의 프로퍼티로 두고 `enum LoadState<T> { idle, loading, loaded(T), failed(ApiError) }`로 표현한다
- 비동기 작업은 View의 `.task {}`로 시작해 화면이 사라지면 자동 취소되게 한다. 분리된 `Task.detached`를 쓰지 않는다
- 폼 검증은 Model에서 PRD 검증 규칙대로 하고, 서버 400의 `fieldErrors`를 필드별 에러로 표시한다
- 앱 생명주기: `scenePhase`가 `.active`로 돌아오면 `me`를 다시 불러 세션을 확인한다. 입력 중인 폼 값은 `@SceneStorage`로 복원한다 (민감 값 제외)
- 로컬 저장: 설정값은 `UserDefaults`, 민감정보는 "저장·보안". 오프라인 캐시는 명세에 있을 때만 만든다
- 시각: 응답 시각(`Z`로 끝나는 UTC)은 `Date`로 디코딩하고 화면에서 `Date.FormatStyle`로 로컬 시간 표시한다

## API 호출·인증
웹의 같은 출처 쿠키 모델은 그대로 적용되지 않는다. 기본은 **세션 쿠키 + CSRF 헤더**를 앱이 직접 다룬다. 토큰 인증 등 다른 방식은 ADR로 정하고 be-api가 지원해야 하므로 "결정 필요"로 올린다.
- `APIClient` 하나만 만든다. `URLSessionConfiguration.default`에 `httpCookieStorage = .shared`, `httpShouldSetCookies = true`. 주소는 `API_BASE_URL` + 명세 경로(`/api/...`)
- CSRF: 상태를 바꾸는 요청(POST·PUT·PATCH·DELETE)에 `HTTPCookieStorage.shared.cookies(for: baseURL)`의 `XSRF-TOKEN` 값을 `X-XSRF-TOKEN` 헤더로 붙인다
- 앱 시작·로그인·로그아웃 뒤 `GET /api/auth/me`를 부른다 (비로그인이면 `data: null`, 이 요청이 `XSRF-TOKEN` 쿠키도 받는다)
- 공통 타입은 `_common.yaml`과 같은 이름으로 만든다:
  ```swift
  struct ApiResponse<T: Decodable>: Decodable { let success: Bool; let data: T?; let error: ErrorBody? }
  struct ErrorBody: Decodable { let code: String; let message: String; let fieldErrors: [FieldError] }
  struct FieldError: Decodable { let field: String; let reason: String }
  struct ApiError: Error { let status: Int; let code: String; let message: String?; let fieldErrors: [FieldError] }
  ```
- 날짜 디코딩: `JSONDecoder.dateDecodingStrategy = .custom`로 `ISO8601DateFormatter`(소수 초 있음·없음 둘 다)를 시도한다. 기본 `.iso8601`은 소수 초를 못 읽는다
- 에러 변환: 본문에 `error`가 있으면 `ApiError(status, code, message, fieldErrors)`, 본문 형식이 다르면 `ApiError(status, "HTTP_\(status)")`, `URLError`(연결 실패·타임아웃)면 `ApiError(0, "NETWORK_ERROR")`. 취소(`CancellationError`, `URLError.cancelled`)는 에러로 표시하지 않는다
- 403 `CSRF_INVALID`: `me`를 다시 불러 토큰을 받고 **1회만** 재시도한다 (재시도 여부를 인자로 넘겨 반복을 막는다). 그 밖의 403은 권한 없음 안내
- 401: `SessionStore`를 비로그인으로 바꾸고 로그인 화면으로 보낸다. 단 `me`·로그인 요청의 401은 이동하지 않는다
- 개발 환경에서 백엔드가 `Secure` 쿠키를 주면 `http://localhost`로는 쿠키가 다시 실리지 않는다. 그러면 직접 우회하지 말고 "결정 필요"(백엔드 dev 프로필의 쿠키 설정 또는 로컬 HTTPS)로 올린다
- 요청·응답 타입 이름은 명세 스키마 이름과 같게 하고, 페이지 번호 변환(화면 1부터, API 0부터)은 `{Domain}API`에서만 한다

## 중복 요청 방지
- Model의 동작 함수는 `@MainActor`에서 동기적으로 잠금을 확인·설정한 뒤 `Task`를 시작한다. 같은 메인 액터 위라 연타의 두 번째 호출은 잠금에서 걸린다:
  ```swift
  func submit() { guard lock.begin() else { return }; Task { defer { lock.end() }; await send() } }
  ```
  잠금은 `Core/UI/SubmitLock`을 쓰고, 버튼은 `.disabled(lock.isLocked)` + `ProgressView`로 처리 중을 보여 준다. `.disabled`만으로는 막지 않는다
- 키보드 제출(`.onSubmit`)도 같은 `submit()`을 거친다
- 멱등하지 않은 요청은 자동 재시도하지 않는다. 명세에 `Idempotency-Key`가 있으면 사용자 의도 1번당 `UUID().uuidString` 하나를 만들고, 네트워크 오류 재전송에는 같은 키를, 성공 뒤에만 새 키를 쓴다
- 토글은 진행 중 추가 탭을 무시한다. 검색 입력은 `.task(id: query)` 안에서 `try await Task.sleep(for: .milliseconds(300))` 뒤 요청한다 (입력이 바뀌면 앞 작업이 취소된다)
- 생성·결제 완료 뒤에는 `path`에서 폼 화면을 빼고 결과 화면으로 바꿔 뒤로 가기로 폼에 돌아오지 않게 한다. 409는 안내 뒤 다시 조회한다

## 저장·보안
- 세션 쿠키는 `HTTPCookieStorage`(앱 샌드박스)에 둔다. 토큰·비밀번호 등 그 밖의 민감정보는 Keychain(`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`)에만 저장한다. `UserDefaults`·파일·`@AppStorage`에 저장하지 않는다
- 코드·xcconfig·Info.plist에 비밀값(API 키, 서명 정보)을 넣지 않는다. 앱 번들은 풀어 볼 수 있다
- 로그: `Logger`(os)를 쓰고 쿠키·헤더·요청 본문·개인정보는 남기지 않는다. 동적 값은 기본 private 표시를 유지한다
- 전송 보안: Release는 HTTPS만 쓴다. 인증서 고정(pinning)은 ADR로 정했을 때만 한다
- 화면 캡처·앱 전환 화면에 민감정보가 보이면 안 되는 화면은 화면 기획서·PRD에 있을 때 가린다

## 테스트
mobile-reviewer가 테스트를 쓴다.
- API mock: 개발용 mock은 mobile-feature가 `Core/Mock`의 `MockURLProtocol`과 명세 응답 형식의 JSON(시각은 `Z`)으로 만들고 실행 인수 `-api-mock`일 때만 켠다 (4단계 백엔드가 없을 때, `#if DEBUG`). 단위 테스트는 `StubURLProtocol`, UI 테스트는 이 mock을 시나리오 인수로 쓴다
- 단위(`Tests/Unit`, Swift Testing): Model·APIClient·변환 로직. `@Test`, `#expect`, `@MainActor` 테스트. API는 `StubURLProtocol`을 넣은 `URLSession`으로 대체하고 응답은 명세 형식(시각은 `Z`)을 따른다
- APIClient: 에러 변환 3가지, 403 `CSRF_INVALID` 뒤 `me` 1회 후 1회만 재시도, `me`·로그인 401에서 로그인 이동이 없는지, 상태 변경 요청에 `X-XSRF-TOKEN`이 붙는지
- **중복 요청**: Model의 `submit()`을 사이에 `await` 없이 두 번 부른 뒤 작업 완료를 기다리고, `StubURLProtocol`에 기록된 요청이 1번인지 본다. 잠금을 빼면 테스트가 실패하는지 한 번 확인한다
- UI(`Tests/UI`, XCUITest): 인수 조건을 화면 흐름으로 옮긴다. 테스트 이름에 번호를 넣는다(`test_AC01_주문_취소`). 앱은 `launchArguments = ["-api-mock", "-mock-scenario", "<이름>"]`로 띄워 `Core/Mock` 응답을 쓴다
  - 요소는 접근성 라벨(`app.buttons["저장"]`)로 찾고, 글자가 없으면 `accessibilityIdentifier`로 찾는다. 시간 대기는 `waitForExistence(timeout:)`로 한다 (`sleep` 금지)
  - 접근성 점검: `app.performAccessibilityAudit()`를 주요 화면마다 한 번 실행한다
- 날짜 표시: `Z`로 끝나는 시각이 로컬 시간으로 표시되는지 `TimeZone`을 고정해 확인한다

## 리뷰 점검
- Blocker: 토큰·쿠키·개인정보를 `UserDefaults`·평문 파일·로그에 저장, Release의 ATS 예외, 코드·설정의 비밀값, 데이터를 바꾸는 요청의 중복 방지 누락(`.disabled`만 있음), 네트워크·사용자 입력 경로의 강제 언래핑(`!`, `try!`), `#if DEBUG` 밖의 mock 코드
- Major: 메인 액터 밖에서 UI 상태 변경, 메인 액터에서 막히는 작업(동기 I/O, `DispatchSemaphore` 대기), 클로저·`Task`의 강한 참조 순환(`self` 캡처), `@unchecked Sendable`·`nonisolated(unsafe)`로 동시성 경고 숨기기, View에서 직접 API 호출, 취소를 에러로 표시, 접근성 라벨 누락, 고정 pt 글꼴
- Minor: 큰 View 분리, 이름, 중복
- 슬롭 (`docs/rules/review.md` "슬롭 점검"의 이 스택 모습, Major): 테스트 대체가 필요 없는데 구현이 하나뿐인 `protocol`, 공통 View·스타일의 재구현, 에러를 무시하는 `do/catch`·`try?`, 필드만 옮기는 변환 타입, 쓰지 않는 View·extension

## 배포
- 서명 인증서·프로비저닝 프로필·App Store Connect API 키는 저장소에 두지 않는다. 로컬 개발은 Xcode 자동 서명, CI 서명 정보는 infra가 GitHub secrets로 관리한다
- CI 빌드(infra, `workflow_dispatch`만): `xcodegen generate` → `xcodebuild -configuration Release archive` → `-exportArchive -exportOptionsPlist`. macOS 러너는 무료 사용량을 빨리 쓰므로 실행 전 비용을 확인한다
- 내부 테스트 배포는 TestFlight. Apple Developer Program은 유료(연회비)라 가입·갱신은 `docs/templates/cost-approval.md`로 CEO 승인을 받는다
- 배포 빌드에 mock(`Core/Mock`), Debug ATS 예외, 개발 주소가 들어가지 않는지 mobile-feature가 Release 빌드 설정으로 확인한다

## 완료 기준
구현 담당 (mobile-feature) — 테스트 코드는 쓰지 않는다
- [ ] 빌드 성공(경고 없음), `swift-format lint` 에러 0
- [ ] 화면 기획서의 모든 화면·상태 구현, View에서 직접 API 호출 없음
- [ ] 데이터를 바꾸는 요청의 중복 요청 방지 완료
- [ ] mock 사용 여부 명시, 연동 확인을 했으면 결과
- [ ] 리뷰 반려로 재작업했으면 리뷰에 적힌 실패 테스트를 `-only-testing:`으로 실행해 통과 확인

리뷰어 (mobile-reviewer)
- [ ] 전체 테스트(단위 + UI) 통과 (기존 테스트 포함)
- [ ] mobile-feature 리포트의 중복 요청 방지 목록마다 테스트
- [ ] UI 테스트로 커버한 인수 조건 번호 기록
