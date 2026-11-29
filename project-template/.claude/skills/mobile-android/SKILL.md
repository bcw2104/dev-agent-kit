---
name: mobile-android
description: Kotlin + Jetpack Compose, Gradle(Kotlin DSL, version catalog), Retrofit·OkHttp + kotlinx.serialization, Hilt, JUnit + Compose UI Test·Espresso. 추천: Android 사용자를 대상으로 하고 다양한 기기(화면 크기, 제조사, OS 버전)에 대응해야 할 때 맞다.
---

# Mobile Android

모바일 에이전트(mobile-feature, mobile-reviewer)가 Android 작업 때 Skill 도구로 불러온다. 백엔드 계약(`docs/api/*.yaml`, `_common.yaml`)은 웹과 같고, 이 스킬은 그것을 Android로 소비하는 방법이다.

## 기본 결정값
| 항목 | 기본값 |
|---|---|
| 언어·UI | Kotlin, Jetpack Compose(Material 3), Navigation Compose(타입 안전 라우트) |
| 최소 OS | `minSdk 26` (Android 8.0), `targetSdk`·`compileSdk`는 최신 안정 API. 0단계에서 확인해 확정한다 |
| 빌드 | Gradle Kotlin DSL(`*.gradle.kts`), version catalog(`gradle/libs.versions.toml`), Gradle wrapper. 모듈은 `:app` 하나로 시작한다 (모듈 분리는 결정 필요) |
| 구조 | ViewModel + `StateFlow`, Hilt(DI), Coroutines |
| 네트워크 | Retrofit + OkHttp + kotlinx.serialization (컨버터는 Retrofit 공식 kotlinx-serialization) |
| 저장 | DataStore, 민감정보는 Android Keystore 키로 암호화 |
| 린트 | Android Lint. ktlint·detekt는 0단계에서 고르면 쓴다 |
| 테스트 | 단위: JUnit4 + kotlinx-coroutines-test + OkHttp MockWebServer, UI: Compose UI Test(+ Espresso), Hilt 테스트 |

AGP·Kotlin·라이브러리 버전과 에뮬레이터 AVD는 0단계에서 최신 안정판으로 정해 `docs/rules/stack.md`에 적는다. 패키지 이름(`{pkg}`, 예: `com.example.app`)과 AVD 이름(`{AVD}`)도 같이 적는다.

## 명령어
```bash
cd mobile/android && ./gradlew assembleDebug                 # 빌드
cd mobile/android && ./gradlew lintDebug                     # 정적 검사 (결과: app/build/reports/lint-results-debug.html)
cd mobile/android && ./gradlew testDebugUnitTest             # 단위 테스트 (JVM)
cd mobile/android && ./gradlew connectedDebugAndroidTest     # UI 테스트 (실행 중인 에뮬레이터·기기 필요)
cd mobile/android && ./gradlew assembleDebug -PapiMock=true  # mock 모드 빌드 (백엔드 없이)
cd mobile/android && ./gradlew :app:dependencies --configuration debugRuntimeClasspath
emulator -list-avds && adb devices                           # AVD·연결 기기 목록
emulator -avd {AVD} -no-snapshot-save &                      # 에뮬레이터 실행 (PM이 띄운다)
cd mobile/android && ./gradlew installDebug                  # 에뮬레이터에 설치
```
- Android SDK(`ANDROID_HOME`)·JDK가 없으면 빌드·테스트를 할 수 없다. UI 테스트는 에뮬레이터·기기가 있어야 한다. 없으면 대신 실행하지 말고 "차단됨"(풀리는 조건 명시)으로 반환한다.

## 폴더 구조와 소유
```
mobile/android/
├── settings.gradle.kts, build.gradle.kts, gradle.properties, gradle/libs.versions.toml, gradlew, gradle/wrapper/, .gitignore
└── app/
    ├── build.gradle.kts, proguard-rules.pro
    └── src/
        ├── main/
        │   ├── AndroidManifest.xml, res/
        │   └── java/{pkg}/
        │       ├── app/            # Application(@HiltAndroidApp), MainActivity, NavHost, 세션 상태(SessionRepository)
        │       ├── core/network/   # Retrofit·OkHttp 구성, ApiResponse·ErrorBody·FieldError·PageResponse, ApiError, 쿠키·CSRF
        │       ├── core/storage/   # DataStore, Keystore 암호화
        │       ├── core/ui/        # 테마(디자인 토큰), 공통 컴포저블, SubmitLock
        │       └── feature/{domain}/  # {Screen}Screen, {Screen}ViewModel, {Domain}Api (도메인 폴더, 기능 이름 폴더 아님)
        ├── debug/                  # 개발용 mock(MockApiInterceptor, assets/mock/*.json), cleartext 허용 network_security_config
        ├── test/java/{pkg}/        # 단위 테스트
        └── androidTest/java/{pkg}/ # UI 테스트, HiltTestRunner, 테스트용 Hilt 모듈
```
| 영역 | 소유자 |
|---|---|
| 루트 Gradle 파일·wrapper·version catalog, `app/build.gradle.kts`, `proguard-rules.pro`, `src/main/`, `src/debug/` | mobile-feature |
| `src/test/`, `src/androidTest/`, version catalog·`app/build.gradle.kts`의 테스트 의존성(`testImplementation`·`androidTestImplementation`)과 `testInstrumentationRunner` | mobile-reviewer (그 부분만 직접 고친다) |
| `.github/workflows/`의 Android 빌드, 서명 secrets | infra (`docs/rules/ownership.md`) |

## 골격
- mobile-feature (0단계)
  - Gradle 파일을 직접 쓴다 (Android Studio 마법사를 쓰지 않는다). wrapper는 `gradle wrapper --gradle-version <버전>`으로 만들고, 로컬에 Gradle이 없으면 "요청 사항"에 `[PM] Gradle 설치`로 넘긴다
  - 환경별 설정: `buildFeatures { buildConfig = true }`, `buildConfigField("String", "API_BASE_URL", ...)`를 빌드 타입마다 둔다. debug는 `http://10.0.2.2:{백엔드 포트}/`(에뮬레이터에서 호스트 PC의 localhost, 포트는 infra 리포트), release는 HTTPS 운영 주소. `-PapiMock=true`면 `API_MOCK=true`
  - cleartext: `src/debug/res/xml/network_security_config.xml`에서 `10.0.2.2`·`localhost`만 허용하고 debug 매니페스트에서 연결한다. main에는 cleartext 허용을 두지 않는다
  - `core/network`: "API 호출·인증"의 클라이언트·공통 타입·에러 변환, 기본 주소는 Hilt `@ApiBaseUrl` 바인딩으로 제공 (UI 테스트가 바꿀 수 있게), `core/ui/SubmitLock`, 앱 시작 시 `me` 호출
  - `src/debug/`: `API_MOCK`이면 OkHttp에 `MockApiInterceptor`를 넣어 `assets/mock/`의 명세 기준 응답을 준다
  - 완료 기준: `assembleDebug`·`lintDebug` 통과, 에뮬레이터에서 빈 루트 화면 실행
- mobile-reviewer (0단계): 테스트 의존성, `HiltTestRunner`, MockWebServer 기반 테스트 헬퍼와 `@ApiBaseUrl`을 MockWebServer 주소로 바꾸는 `@TestInstallIn` 모듈, `MainDispatcherRule`, 동작 확인용 단위·UI 테스트 각 1개

## 화면·컴포넌트
- 화면 = `{Screen}Screen`(상태를 받아 그리기만, stateless 컴포저블) + `{Screen}ViewModel`(상태와 동작). 컴포저블에서 API·Repository를 직접 부르지 않는다
- 공통 컴포저블·테마(색·글꼴·간격 토큰)는 `core/ui`에 두고 화면은 그것을 조합한다. 색·글꼴은 `MaterialTheme` 토큰만 쓰고 글자 크기는 `sp`
- 내비게이션: Navigation Compose의 `@Serializable` 라우트. 화면에 `NavController`를 넘기지 않고 `onXxx` 콜백으로 받는다
- 상태별 UI(로딩, 빈 상태, 에러, 권한 없음, 처리 중)를 화면 기획서대로 모두 만든다
- 접근성: 아이콘·이미지에 `contentDescription`(장식은 `null`), 터치 영역 48dp 이상, 큰 글꼴 배율에서 잘리지 않게 한다. 글자가 없는 요소는 `Modifier.testTag`를 붙여 UI 테스트가 찾게 한다
- 화면 문구는 `res/values/strings.xml`에 둔다

## 상태·데이터
- ViewModel은 `StateFlow<{Screen}UiState>` 하나를 노출하고, 화면은 `collectAsStateWithLifecycle()`로 받는다. 일회성 이벤트(이동, 스낵바)는 상태 필드로 두고 처리 뒤 소비한다
- 비동기 작업은 `viewModelScope`에서 한다. `GlobalScope`·`runBlocking`을 쓰지 않는다. I/O는 `Dispatchers.IO`를 주입받아 쓴다
- 폼 검증은 ViewModel에서 PRD 검증 규칙대로 하고, 서버 400의 `fieldErrors`를 필드별 에러로 표시한다
- 생명주기: 입력 중인 폼 값은 `SavedStateHandle`에 두어 프로세스 종료·회전에서 복원한다 (민감 값 제외). 앱이 다시 앞으로 오면(`Lifecycle.Event.ON_START`) `me`로 세션을 확인한다
- 로컬 저장: 설정값은 DataStore, 민감정보는 "저장·보안". 오프라인 캐시는 명세에 있을 때만 만든다
- 시각: 응답 시각(`Z`로 끝나는 UTC)은 `java.time.Instant`로 디코딩(직접 만든 `KSerializer`)하고 화면에서 `ZoneId.systemDefault()`로 바꿔 표시한다

## API 호출·인증
웹의 같은 출처 쿠키 모델은 그대로 적용되지 않는다. 기본은 **세션 쿠키 + CSRF 헤더**를 앱이 직접 다룬다. 토큰 인증 등 다른 방식은 ADR로 정하고 be-api가 지원해야 하므로 "결정 필요"로 올린다.
- `OkHttpClient`·`Retrofit`은 `core/network`에서 하나씩만 만든다. 주소는 `@ApiBaseUrl` + 명세 경로(`api/...`)
- 쿠키: `PersistentCookieJar`(OkHttp `CookieJar` 구현)가 쿠키를 메모리와 암호화한 DataStore에 저장해 앱을 다시 켜도 세션이 남는다. 로그아웃 때 비운다
- CSRF: `CsrfInterceptor`가 상태를 바꾸는 요청(POST·PUT·PATCH·DELETE)에 쿠키 저장소의 `XSRF-TOKEN` 값을 `X-XSRF-TOKEN` 헤더로 붙인다
- 앱 시작·로그인·로그아웃 뒤 `GET /api/auth/me`를 부른다 (비로그인이면 `data: null`, 이 요청이 `XSRF-TOKEN` 쿠키도 받는다)
- 공통 타입은 `_common.yaml`과 같은 이름으로 만든다:
  ```kotlin
  @Serializable data class ApiResponse<T>(val success: Boolean, val data: T? = null, val error: ErrorBody? = null)
  @Serializable data class ErrorBody(val code: String, val message: String, val fieldErrors: List<FieldError> = emptyList())
  @Serializable data class FieldError(val field: String, val reason: String)
  class ApiError(val status: Int, val code: String, override val message: String? = null, val fieldErrors: List<FieldError> = emptyList()) : Exception(message)
  ```
- `Json { ignoreUnknownKeys = true }`로 명세에 필드가 추가돼도 깨지지 않게 한다
- 에러 변환(`apiCall { }` 래퍼 하나에서): 본문에 `error`가 있으면 `ApiError(status, code, message, fieldErrors)`, 본문 형식이 다르면 `ApiError(status, "HTTP_$status")`, `IOException`(연결 실패·타임아웃)이면 `ApiError(0, "NETWORK_ERROR")`. `CancellationException`은 잡지 말고 다시 던진다
- 403 `CSRF_INVALID`: `apiCall`이 `me`를 다시 불러 토큰을 받고 **1회만** 재시도한다 (재시도 여부를 인자로 넘겨 반복을 막는다). 그 밖의 403은 권한 없음 안내
- 401: `SessionRepository`의 상태를 비로그인으로 바꾸고, 루트 NavHost가 그것을 보고 로그인 화면으로 보낸다. 단 `me`·로그인 요청의 401은 이동하지 않는다
- 개발 환경에서 백엔드가 `Secure` 쿠키를 주면 `http://10.0.2.2`로는 쿠키가 다시 실리지 않는다. 그러면 직접 우회하지 말고 "결정 필요"(백엔드 dev 프로필의 쿠키 설정 또는 로컬 HTTPS)로 올린다
- 요청·응답 타입 이름은 명세 스키마 이름과 같게 하고, 페이지 번호 변환(화면 1부터, API 0부터)은 `{Domain}Api`를 감싼 Repository에서만 한다

## 중복 요청 방지
- ViewModel의 동작 함수는 메인 스레드에서 동기적으로 잠금을 확인·설정한 뒤 코루틴을 시작한다. `onClick`과 같은 스레드라 연타의 두 번째 호출은 잠금에서 걸린다:
  ```kotlin
  fun submit() { if (!lock.tryLock()) return; viewModelScope.launch { try { send() } finally { lock.unlock() } } }
  ```
  잠금은 `core/ui/SubmitLock`(`AtomicBoolean.compareAndSet`)을 쓰고, 버튼은 `enabled = !state.submitting` + 진행 표시로 처리 중을 보여 준다. `enabled`만으로는 막지 않는다 (상태 반영은 다음 recomposition 뒤다)
- 키보드 제출(`KeyboardActions(onDone)`)도 같은 `submit()`을 거친다
- 멱등하지 않은 요청은 앱에서 자동 재시도하지 않는다. OkHttp 기본 `retryOnConnectionFailure(true)`는 연결 실패 때 요청을 다시 보낼 수 있으므로 서버의 멱등성 키·유니크 제약이 최종 방어다. 명세에 `Idempotency-Key`가 있으면 사용자 의도 1번당 `UUID.randomUUID()` 하나를 만들어 ViewModel에 두고, 네트워크 오류 재전송에는 같은 키를, 성공 뒤에만 새 키를 쓴다
- 토글은 진행 중 추가 탭을 무시한다. 검색 입력은 `snapshotFlow`/`StateFlow`에 `debounce(300)` + `collectLatest`로 앞 요청을 취소한다
- 생성·결제 완료 뒤에는 `navigate(결과) { popUpTo(폼) { inclusive = true } }`로 폼을 스택에서 빼 뒤로 가기로 돌아오지 않게 한다. 409는 안내 뒤 다시 조회한다

## 저장·보안
- 세션 쿠키·토큰 등 민감정보는 Android Keystore의 AES-GCM 키로 암호화해 DataStore에 저장한다. 평문 `SharedPreferences`·DataStore·파일에 저장하지 않는다. `EncryptedSharedPreferences`(security-crypto)는 지원 중단 예고돼 새 코드에 쓰지 않는다
- `android:allowBackup="false"`(또는 `dataExtractionRules`로 민감 저장소 제외)
- 코드·`gradle.properties`·`BuildConfig`·리소스에 비밀값(API 키, 서명 정보)을 넣지 않는다. APK는 풀어 볼 수 있다
- 로그: release에서 `HttpLoggingInterceptor`를 넣지 않고, debug에서도 `Cookie`·`Set-Cookie`·`X-XSRF-TOKEN`은 `redactHeader`로 가린다. 개인정보를 `Log`에 남기지 않는다
- 전송 보안: release는 HTTPS만 쓴다. 인증서 고정(pinning)은 ADR로 정했을 때만 한다
- 매니페스트: 외부에 열 필요 없는 컴포넌트는 `android:exported="false"`. 민감 화면의 캡처 방지(`FLAG_SECURE`)는 화면 기획서·PRD에 있을 때 한다

## 테스트
mobile-reviewer가 테스트를 쓴다.
- API mock: 개발용 mock은 mobile-feature가 `src/debug/`의 `MockApiInterceptor`와 `assets/mock/*.json`(명세 응답 형식, 시각은 `Z`)으로 만들고 `-PapiMock=true` 빌드에서만 켠다 (4단계 백엔드가 없을 때). 테스트는 이것 대신 MockWebServer를 쓴다
- 단위(`src/test`): ViewModel·Repository·`apiCall`. `runTest` + `MainDispatcherRule`(`StandardTestDispatcher`를 Main으로). API는 MockWebServer로 대체하고 응답은 명세 형식(시각은 `Z`)을 따른다
- 네트워크 계층: 에러 변환 3가지, 403 `CSRF_INVALID` 뒤 `me` 1회 후 1회만 재시도, `me`·로그인 401에서 로그인 이동이 없는지, 상태 변경 요청에 `X-XSRF-TOKEN`이 붙는지 (`server.takeRequest()`로 헤더 확인)
- **중복 요청**: ViewModel의 `submit()`을 사이에 `advanceUntilIdle()` 없이 두 번 부른 뒤 진행시키고 `server.requestCount`가 1인지 본다. 잠금을 빼면 테스트가 실패하는지 한 번 확인한다
- UI(`src/androidTest`, Compose UI Test): 인수 조건을 화면 흐름으로 옮긴다. 테스트 이름에 번호를 넣는다(`ac01_주문_취소`). `@HiltAndroidTest` + `createAndroidComposeRule<MainActivity>()`, API는 `@TestInstallIn` 모듈로 MockWebServer에 붙인다
  - 요소는 `onNodeWithText`·`onNodeWithContentDescription`으로 찾고, 글자가 없으면 `onNodeWithTag`. 대기는 `waitUntil { }`로 한다 (`Thread.sleep` 금지)
  - 접근성 점검: 주요 화면에서 `enableAccessibilityChecks()`(Espresso accessibility)를 켜거나 의미 트리(`onNode(hasContentDescription(...))`)로 확인한다
- 날짜 표시: `Z`로 끝나는 시각이 로컬 시간으로 표시되는지 기본 시간대를 고정해 확인한다

## 리뷰 점검
- Blocker: 토큰·쿠키·개인정보를 평문 `SharedPreferences`·DataStore·로그에 저장, main 매니페스트의 cleartext 허용, 코드·설정의 비밀값, 데이터를 바꾸는 요청의 중복 방지 누락(`enabled`만 있음), release 빌드에서 직렬화 클래스가 R8로 깨짐(`proguard-rules.pro` 누락 — `assembleRelease`로 확인), `src/main`에 들어간 mock 코드
- Major: 메인 스레드의 네트워크·디스크 작업, ViewModel·싱글턴이 `Context`·`Activity`를 들고 있음(`ApplicationContext`만 허용), 생명주기를 모르는 수집(`collectAsState`, `repeatOnLifecycle` 없는 `lifecycleScope.launch` 수집), `CancellationException` 삼키기, 컴포저블에서 직접 API 호출, `contentDescription` 누락, 고정 `dp` 글자 크기
- Minor: 큰 컴포저블 분리, 이름, 중복
- 슬롭 (`docs/rules/review.md` "슬롭 점검"의 이 스택 모습, Major): 테스트 대체가 필요 없는데 구현이 하나뿐인 `interface`+`Impl`, 필드만 옮기는 매퍼 계층, `core/ui`에 있는 컴포저블의 재구현, 호출마다 감싼 `runCatching`으로 에러를 흘려보냄, 쓰지 않는 컴포저블·리소스

## 배포
- 업로드 키스토어(`*.jks`)와 비밀번호는 저장소에 두지 않는다. `signingConfigs`는 환경변수에서 읽고, CI 서명 정보는 infra가 GitHub secrets로 관리한다. 배포 서명은 Play App Signing을 쓴다
- CI 빌드(infra, `workflow_dispatch`만): `./gradlew bundleRelease`(AAB) → Play Console 내부 테스트 트랙 업로드(서비스 계정 키는 secrets)
- 내부 테스트 배포는 Google Play 내부 테스트. Google Play 개발자 계정은 유료(등록비)라 가입은 `docs/templates/cost-approval.md`로 CEO 승인을 받는다
- 배포 빌드에 `src/debug/`의 mock·cleartext 설정, 개발 주소가 들어가지 않는지, `isMinifyEnabled = true`에서 앱이 동작하는지 mobile-feature가 확인한다

## 완료 기준
구현 담당 (mobile-feature) — 테스트 코드는 쓰지 않는다
- [ ] `assembleDebug` 성공, `lintDebug` 에러 0
- [ ] 화면 기획서의 모든 화면·상태 구현, 컴포저블에서 직접 API 호출 없음
- [ ] 데이터를 바꾸는 요청의 중복 요청 방지 완료
- [ ] mock 사용 여부 명시, 연동 확인을 했으면 결과
- [ ] 리뷰 반려로 재작업했으면 리뷰에 적힌 실패 테스트를 단위는 `testDebugUnitTest --tests <클래스>`, UI는 `connectedDebugAndroidTest -Pandroid.testInstrumentationRunnerArguments.class=<클래스>`로 실행해 통과 확인

리뷰어 (mobile-reviewer)
- [ ] `testDebugUnitTest`·`connectedDebugAndroidTest` 전체 통과 (기존 테스트 포함)
- [ ] mobile-feature 리포트의 중복 요청 방지 목록마다 테스트
- [ ] UI 테스트로 커버한 인수 조건 번호 기록
