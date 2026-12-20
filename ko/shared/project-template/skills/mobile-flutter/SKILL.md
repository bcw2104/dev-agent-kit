---
name: mobile-flutter
description: Flutter + Dart로 Android·iOS를 한 코드베이스로, Riverpod, go_router, dio + cookie_jar, flutter_secure_storage, flutter_test·integration_test. 추천: 혼자나 작은 팀이 Android·iOS를 함께 내야 하고, 기능 대부분이 플랫폼과 무관한 로직(목록·처리·로컬 저장)일 때 맞다.
---

# Mobile Flutter

모바일 에이전트(mobile-feature, mobile-reviewer)가 Flutter 작업 때 Skill 도구로 불러온다. 백엔드 계약(`docs/api/*.yaml`, `_common.yaml`)은 웹과 같고, 이 스킬은 그것을 Flutter로 소비하는 방법이다. Android·iOS를 한 프로젝트로 만들므로 플랫폼은 `flutter` 하나로 지정한다.

## 기본 결정값
| 항목 | 기본값 |
|---|---|
| 언어·UI | Dart, Flutter(Material 3). 최신 안정판(2026-11 기준 Flutter 3.50, 0단계에서 `flutter --version`으로 확정) |
| 최소 OS | Android `minSdk`는 Flutter 기본값 이상, iOS는 Flutter가 지원하는 최소 버전 이상. 0단계에서 쓰는 플러그인 요구치와 맞춰 확정한다 |
| 빌드 | Flutter CLI, `pubspec.yaml`, `pubspec.lock` 커밋. 플랫폼 폴더(`android/`, `ios/`)는 `flutter create`가 만든 것을 쓴다 |
| 구조 | Riverpod 3(`flutter_riverpod`, 코드 생성 없이 `Notifier`·`AsyncNotifier`), go_router |
| 네트워크 | dio + `dio_cookie_manager` + `cookie_jar` |
| 저장 | 설정값 `shared_preferences`, 민감정보 `flutter_secure_storage`, 로컬 DB가 필요하면 `sqflite`(결정 필요) |
| 린트 | `flutter_lints`(`analysis_options.yaml`), `flutter analyze` |
| 테스트 | 단위·위젯: `flutter_test`, 통합(UI): SDK의 `integration_test`, mock: `mocktail` |

패키지 버전은 0단계에서 `flutter pub add`로 받은 최신 안정판을 `docs/rules/stack.md`에 적는다 (`flutter pub outdated`로 확인). 앱 ID(`{appId}`, 예: `com.example.app`), Android AVD 이름(`{AVD}`), iOS 시뮬레이터 이름(`{SIM}`)도 같이 적는다.

## 명령어
```bash
cd mobile/flutter && flutter pub get                                   # 의존성 받기
cd mobile/flutter && flutter analyze                                   # 정적 검사
cd mobile/flutter && dart format --output=none --set-exit-if-changed . # 포맷 검사
cd mobile/flutter && flutter test                                      # 단위·위젯 테스트 (기기 불필요)
cd mobile/flutter && flutter test integration_test -d {기기 ID}         # 통합 테스트 (에뮬레이터·시뮬레이터·기기 필요)
cd mobile/flutter && flutter run -d {기기 ID} --dart-define=API_MOCK=true  # mock 모드 실행 (백엔드 없이)
cd mobile/flutter && flutter build apk --debug                         # Android 빌드
cd mobile/flutter && flutter build ios --debug --no-codesign           # iOS 빌드 (macOS + Xcode 필요)
cd mobile/flutter && flutter pub deps --style=compact                  # 의존성 목록
flutter devices && flutter emulators                                   # 연결 기기·에뮬레이터 목록
flutter emulators --launch {AVD} && open -a Simulator                  # 에뮬레이터·시뮬레이터 실행 (PM이 띄운다)
```
- Flutter SDK가 없으면 아무것도 할 수 없다. Android는 Android SDK·JDK, iOS는 macOS·Xcode(필요하면 CocoaPods)가 있어야 한다. `flutter doctor`로 확인하고, 없으면 대신 실행하지 말고 "차단됨"(풀리는 조건 명시)으로 반환한다.

## 폴더 구조와 소유
```
mobile/flutter/
├── pubspec.yaml, pubspec.lock, analysis_options.yaml, .gitignore
├── android/                      # flutter create 결과. app/src/debug/에 cleartext 허용 설정
├── ios/                          # flutter create 결과. Runner/Info.plist, Debug 전용 ATS 예외
├── lib/
│   ├── main.dart                 # ProviderScope + App
│   ├── app/                      # App 위젯, 라우터(go_router), 세션 상태(sessionProvider)
│   ├── core/network/             # Dio 구성, ApiResponse·ErrorBody·FieldError·PageResponse, ApiError, 쿠키·CSRF, Env
│   ├── core/storage/             # secure storage, 쿠키 저장소 어댑터, 설정값
│   ├── core/ui/                  # 테마(디자인 토큰), 공통 위젯, SubmitLock
│   └── feature/{domain}/         # {screen}_screen.dart, {screen}_controller.dart, {domain}_api.dart (도메인 폴더)
├── assets/mock/                  # 개발용 mock 응답(*.json). API_MOCK일 때만 읽는다
├── test/                         # 단위·위젯 테스트, 테스트 헬퍼
└── integration_test/             # 통합(UI) 테스트
```
| 영역 | 소유자 |
|---|---|
| `pubspec.yaml`(`dev_dependencies` 제외), `analysis_options.yaml`, `android/`, `ios/`, `lib/`, `assets/` | mobile-feature |
| `test/`, `integration_test/`, `pubspec.yaml`의 `dev_dependencies` | mobile-reviewer (그 부분만 직접 고친다) |
| `.github/workflows/`의 모바일 빌드, 서명 secrets | infra (`docs/rules/ownership.md`) |

## 골격
- mobile-feature (0단계)
  - `flutter create --org {조직 도메인 역순} --platforms android,ios --project-name {이름} mobile/flutter`로 만든다. 예제 카운터 코드는 지운다
  - 환경별 설정: `lib/core/network/env.dart`에서 `String.fromEnvironment('API_BASE_URL')`, `bool.fromEnvironment('API_MOCK')`로 읽는다. 기본 주소는 Android 에뮬레이터 `http://10.0.2.2:{백엔드 포트}/`, iOS 시뮬레이터 `http://localhost:{백엔드 포트}/`(포트는 infra 리포트), release는 `--dart-define`으로 넣는 HTTPS 운영 주소
  - cleartext: Android는 `android/app/src/debug/`의 매니페스트와 `network_security_config.xml`에서 `10.0.2.2`·`localhost`만 허용한다. iOS는 Debug 구성에서만 `NSAppTransportSecurity`의 `NSAllowsLocalNetworking`을 켠다. main·Release에는 cleartext 허용을 두지 않는다
  - `core/network`: "API 호출·인증"의 클라이언트·공통 타입·에러 변환, `Dio`는 Provider(`dioProvider`)로 제공해 테스트가 바꿀 수 있게 한다. `core/ui/SubmitLock`, 앱 시작 시 `me` 호출
  - mock: `API_MOCK`이면 Dio에 `MockInterceptor`를 넣어 `assets/mock/`의 명세 기준 응답을 준다. release 빌드에서는 `kReleaseMode`면 넣지 않는다
  - 백엔드가 없는 앱(기기 안에서만 동작)이면 네트워크 계층·mock을 만들지 않고, 그 결정을 ADR로 남긴다
  - 완료 기준: `flutter analyze` 에러 0, `flutter build apk --debug` 성공, macOS면 `flutter build ios --debug --no-codesign` 성공, 에뮬레이터에서 빈 루트 화면 실행
- mobile-reviewer (0단계): `dev_dependencies`(`mocktail`, `integration_test`), 가짜 `HttpClientAdapter` 기반 테스트 헬퍼와 `dioProvider`를 덮어쓰는 `ProviderContainer`·`ProviderScope(overrides:)` 헬퍼, 동작 확인용 단위·위젯·통합 테스트 각 1개

## 화면·컴포넌트
- 화면 = `{Screen}Screen`(상태를 받아 그리기만, `ConsumerWidget`) + `{Screen}Controller`(`Notifier`/`AsyncNotifier`, 상태와 동작). 위젯에서 API·Repository를 직접 부르지 않는다
- 공통 위젯·테마(색·글꼴·간격 토큰)는 `core/ui`에 두고 화면은 그것을 조합한다. 색·글꼴은 `Theme.of(context)`의 `colorScheme`·`textTheme`만 쓴다. 하드코딩 `Color(0x..)`·`TextStyle(fontSize:)`는 테마 정의 안에서만
- 내비게이션: go_router의 경로 상수를 `app/router.dart` 한 곳에 둔다. 화면은 `context.go`/`push`를 직접 부르지 않고 `onXxx` 콜백으로 받는다 (라우터 쪽에서 연결)
- 상태별 UI(로딩, 빈 상태, 에러, 권한 없음, 처리 중)를 화면 기획서대로 모두 만든다. `AsyncValue.when`의 세 갈래를 모두 그린다
- 접근성: 아이콘·이미지에 `Semantics(label:)`·`semanticLabel`(장식은 `ExcludeSemantics`), 터치 영역 48dp 이상, 큰 글꼴 배율(`MediaQuery.textScaler` 2.0)에서 잘리지 않게 한다. 테스트가 찾을 요소에 `Key('...')`를 붙인다
- 화면 문구는 `flutter_localizations` + `lib/l10n/*.arb`(gen-l10n)에 둔다. 한 언어만 내도 문구를 코드에 흩지 않는다

## 상태·데이터
- Controller는 화면 상태 하나(불변 클래스, `copyWith`)를 노출하고, 화면은 `ref.watch`로 받는다. 일회성 이벤트(이동, 스낵바)는 `ref.listen`으로 처리한다
- 비동기는 `async`/`await`. `await` 뒤에는 `ref.mounted`(위젯은 `context.mounted`)를 확인하고 상태를 바꾼다. 무거운 계산(이미지 처리, 대량 파싱)은 `Isolate.run`/`compute`로 메인 isolate 밖에서 한다
- 폼 검증은 Controller에서 PRD 검증 규칙대로 하고, 서버 400의 `fieldErrors`를 필드별 에러로 표시한다
- 생명주기: `AppLifecycleListener`로 앱이 다시 앞으로 오면(`onResume`) `me`로 세션을 확인한다. 입력 중인 폼 값은 위젯이 다시 만들어져도 남게 Controller에 둔다 (민감 값 제외)
- 기기 기능(갤러리, 카메라, 위치 등 플러그인)은 `feature/{domain}/`의 Repository에서만 부르고, 권한 거부·"일부만 허용" 상태를 화면 상태로 올린다
- 로컬 저장: 설정값은 `shared_preferences`, 민감정보는 "저장·보안". 오프라인 캐시·로컬 DB는 명세나 ADR에 있을 때만 만든다. `sqflite`를 쓰면 스키마 버전과 `onUpgrade` 마이그레이션을 함께 둔다
- 시각: 응답 시각(`Z`로 끝나는 UTC)은 `DateTime.parse`(UTC로 읽힌다)로 받고 화면에서 `.toLocal()`로 바꿔 표시한다

## API 호출·인증
웹의 같은 출처 쿠키 모델은 그대로 적용되지 않는다. 기본은 **세션 쿠키 + CSRF 헤더**를 앱이 직접 다룬다. 토큰 인증 등 다른 방식은 ADR로 정하고 be-api가 지원해야 하므로 "결정 필요"로 올린다. 백엔드가 없는 앱이면 해당 없음(골격의 ADR).
- `Dio`는 `core/network`에서 하나만 만든다(`dioProvider`). `BaseOptions(baseUrl: Env.apiBaseUrl)` + 명세 경로(`api/...`)
- 쿠키: `PersistCookieJar(storage: SecureCookieStorage())` — `cookie_jar`의 `Storage`를 `flutter_secure_storage`로 구현해 앱을 다시 켜도 세션이 남게 한다. 기본 `FileStorage`(평문 파일)는 쓰지 않는다. 로그아웃 때 `deleteAll()`
- CSRF: `CsrfInterceptor`가 상태를 바꾸는 요청(POST·PUT·PATCH·DELETE)에 쿠키 저장소의 `XSRF-TOKEN` 값을 `X-XSRF-TOKEN` 헤더로 붙인다
- 앱 시작·로그인·로그아웃 뒤 `GET /api/auth/me`를 부른다 (비로그인이면 `data: null`, 이 요청이 `XSRF-TOKEN` 쿠키도 받는다)
- 공통 타입은 `_common.yaml`과 같은 이름으로 만든다 (직렬화는 손으로 쓴 `fromJson`, 코드 생성은 결정 필요):
  ```dart
  class ApiResponse<T> { final bool success; final T? data; final ErrorBody? error; ... }
  class ErrorBody { final String code; final String message; final List<FieldError> fieldErrors; ... }
  class FieldError { final String field; final String reason; ... }
  class ApiError implements Exception { final int status; final String code; final String? message; final List<FieldError> fieldErrors; ... }
  ```
- `fromJson`은 모르는 키를 무시하고, 없는 선택 필드는 기본값으로 둬 명세에 필드가 추가돼도 깨지지 않게 한다
- 에러 변환(`apiCall(() => ...)` 래퍼 하나에서): 본문에 `error`가 있으면 `ApiError(status, code, message, fieldErrors)`, 본문 형식이 다르면 `ApiError(status, 'HTTP_$status')`, `DioExceptionType.connectionError`·타임아웃이면 `ApiError(0, 'NETWORK_ERROR')`. 취소(`DioExceptionType.cancel`)는 에러 화면으로 바꾸지 않는다
- 403 `CSRF_INVALID`: `apiCall`이 `me`를 다시 불러 토큰을 받고 **1회만** 재시도한다 (재시도 여부를 인자로 넘겨 반복을 막는다). 그 밖의 403은 권한 없음 안내
- 401: `sessionProvider`를 비로그인으로 바꾸고, go_router의 `redirect`(+ `refreshListenable`)가 로그인 화면으로 보낸다. 단 `me`·로그인 요청의 401은 이동하지 않는다
- 개발 환경에서 백엔드가 `Secure` 쿠키를 주면 `http://`로는 쿠키가 다시 실리지 않는다. 그러면 직접 우회하지 말고 "결정 필요"(백엔드 dev 프로필의 쿠키 설정 또는 로컬 HTTPS)로 올린다
- 요청·응답 타입 이름은 명세 스키마 이름과 같게 하고, 페이지 번호 변환(화면 1부터, API 0부터)은 `{Domain}Api`를 감싼 Repository에서만 한다

## 중복 요청 방지
- Dart는 한 isolate에서 이벤트를 차례로 처리하므로, Controller의 동작 함수가 첫 `await` 전에 잠금을 확인·설정하면 연타의 두 번째 호출은 잠금에서 걸린다:
  ```dart
  Future<void> submit() async { if (!_lock.tryLock()) return; state = state.copyWith(submitting: true); try { await _send(); } finally { _lock.unlock(); if (ref.mounted) state = state.copyWith(submitting: false); } }
  ```
  잠금은 `core/ui/SubmitLock`(bool 하나)을 쓰고, 버튼은 `onPressed: state.submitting ? null : controller.submit` + 진행 표시로 처리 중을 보여 준다. 버튼 비활성화만으로는 막지 않는다 (다음 프레임에 반영된다)
- 키보드 제출(`onSubmitted`)도 같은 `submit()`을 거친다
- 멱등하지 않은 요청은 앱에서 자동 재시도하지 않는다 (재시도 인터셉터를 붙이지 않는다). 서버의 멱등성 키·유니크 제약이 최종 방어다. 명세에 `Idempotency-Key`가 있으면 사용자 의도 1번당 UUID 하나를 만들어 Controller에 두고, 네트워크 오류 재전송에는 같은 키를, 성공 뒤에만 새 키를 쓴다
- 토글은 진행 중 추가 탭을 무시한다. 검색 입력은 `Timer` 300ms 디바운스 + 앞 요청의 `CancelToken.cancel()`로 앞 요청을 취소한다
- 생성·결제 완료 뒤에는 `context.go(결과)`로 폼을 스택에서 빼 뒤로 가기로 돌아오지 않게 한다. 409는 안내 뒤 다시 조회한다

## 저장·보안
- 세션 쿠키·토큰 등 민감정보는 `flutter_secure_storage`(Android Keystore 기반 암호화, iOS Keychain)에만 저장한다. `shared_preferences`·평문 파일·`sqflite`에 저장하지 않는다
- Android: `android:allowBackup="false"`(또는 `dataExtractionRules`로 민감 저장소 제외). iOS Keychain 항목은 `KeychainAccessibility.first_unlock_this_device` 등 기기 밖으로 옮겨지지 않는 접근성을 쓴다
- 코드·`--dart-define` 값·assets에 비밀값(API 키, 서명 정보)을 넣지 않는다. 앱 바이너리는 풀어 볼 수 있다
- 로그: release에서 `LogInterceptor`를 넣지 않고, debug에서도 `Cookie`·`Set-Cookie`·`X-XSRF-TOKEN`은 가린다. 개인정보·사진 경로를 `print`·`debugPrint`로 남기지 않는다
- 전송 보안: release는 HTTPS만 쓴다. 인증서 고정(pinning)은 ADR로 정했을 때만 한다
- 권한: 매니페스트·`Info.plist`에는 쓰는 권한만 넣고, iOS 사용 목적 문구(`NS...UsageDescription`)는 실제 용도를 쓴다 (심사 반려 사유)

## 테스트
mobile-reviewer가 테스트를 쓴다.
- API mock: 개발용 mock은 mobile-feature가 `MockInterceptor`와 `assets/mock/*.json`(명세 응답 형식, 시각은 `Z`)으로 만들고 `API_MOCK`일 때만 켠다 (4단계 백엔드가 없을 때). 테스트는 이것 대신 Dio의 `httpClientAdapter`를 가짜 어댑터로 바꿔 요청을 기록하고 정해 둔 응답을 준다
- 단위(`test/`): Controller·Repository·`apiCall`. `ProviderContainer(overrides: [dioProvider.overrideWithValue(fakeDio)])`로 만든다. 플러그인은 `mocktail`로 Repository를 대체하거나 플러그인 채널 mock(`TestDefaultBinaryMessengerBinding`)을 쓴다
- 네트워크 계층: 에러 변환 3가지, 403 `CSRF_INVALID` 뒤 `me` 1회 후 1회만 재시도, `me`·로그인 401에서 로그인 이동이 없는지, 상태 변경 요청에 `X-XSRF-TOKEN`이 붙는지 (가짜 어댑터가 기록한 요청의 헤더 확인)
- **중복 요청**: Controller의 `submit()`을 `await` 없이 두 번 부른 뒤 둘 다 기다리고, 가짜 어댑터의 요청 수가 1인지 본다. 잠금을 빼면 테스트가 실패하는지 한 번 확인한다
- 위젯(`test/`): `pumpWidget(ProviderScope(overrides: ..., child: ...))`로 화면 상태별 UI를 확인한다. 대기는 `pump`/`pumpAndSettle`로 한다 (`Future.delayed` 금지)
- 통합(`integration_test/`): 인수 조건을 화면 흐름으로 옮긴다. 테스트 이름에 번호를 넣는다(`'ac01 주문 취소'`). 요소는 `find.text`·`find.bySemanticsLabel`로 찾고, 글자가 없으면 `find.byKey`
- 접근성 점검: 주요 화면 위젯 테스트에서 `expectLater(tester, meetsGuideline(androidTapTargetGuideline))`, `labeledTapTargetGuideline`, `textContrastGuideline`을 확인한다
- 날짜 표시: `Z`로 끝나는 시각이 로컬 시간으로 표시되는지 확인한다 (시간대는 테스트 실행 환경 `TZ`로 고정)

## 리뷰 점검
- Blocker: 토큰·쿠키·개인정보를 `shared_preferences`·평문 파일·로그에 저장, `PersistCookieJar` 기본 `FileStorage` 사용, main 매니페스트·Release `Info.plist`의 cleartext 허용, 코드·`--dart-define`의 비밀값, 데이터를 바꾸는 요청의 중복 방지 누락(버튼 비활성화만 있음), release 빌드에 mock 인터셉터·개발 주소가 들어감, iOS 권한 사용 목적 문구 누락
- Major: 메인 isolate에서 무거운 동기 작업(큰 이미지 디코딩·대량 반복), `await` 뒤 `mounted` 확인 없는 `state`·`context` 사용, 위젯 `build`에서 부수 효과(API 호출, `ref.read(...).doSomething()`), `ref.read`로 화면 상태 구독(`ref.watch`여야 함), 해제하지 않은 `StreamSubscription`·`TextEditingController`·`Timer`, `Semantics` 누락, 고정 글자 크기로 큰 글꼴에서 잘림, 플랫폼 분기(`Platform.isIOS`)가 화면 곳곳에 흩어짐
- Minor: 큰 위젯 분리, `const` 생성자 누락, 이름, 중복
- 슬롭 (`docs/rules/review.md` "슬롭 점검"의 이 스택 모습, Major): 테스트 대체가 필요 없는데 구현이 하나뿐인 `abstract class`+`Impl`, 필드만 옮기는 매퍼·DTO 계층, `core/ui`에 있는 위젯의 재구현, 호출마다 감싼 `try { } catch (_) { }`로 에러를 흘려보냄, 상태 하나에 Provider를 여러 개 쪼갬, 쓰지 않는 위젯·에셋·패키지

## 배포
- 서명: Android 업로드 키스토어(`*.jks`)와 `key.properties`, iOS 인증서·프로비저닝 프로파일은 저장소에 두지 않는다. CI 서명 정보는 infra가 GitHub secrets로 관리한다. Android 배포 서명은 Play App Signing을 쓴다
- CI 빌드(infra, `workflow_dispatch`만): `flutter build appbundle --release --dart-define=API_BASE_URL=...` → Play Console 내부 테스트 트랙, `flutter build ipa --release`(macOS 러너) → TestFlight. 업로드 키는 secrets
- Google Play 개발자 계정(등록비)·Apple Developer Program(연회비)은 유료라 가입은 `docs/templates/cost-approval.md`로 CEO 승인을 받는다
- 배포 빌드에 mock·cleartext 설정, 개발 주소가 들어가지 않는지, `--release`(Android R8 축소 포함)에서 앱이 동작하는지 mobile-feature가 확인한다

## 완료 기준
구현 담당 (mobile-feature) — 테스트 코드는 쓰지 않는다
- [ ] `flutter analyze` 에러 0, `dart format` 검사 통과, `flutter build apk --debug` 성공 (macOS면 iOS 빌드도)
- [ ] 화면 기획서의 모든 화면·상태 구현, 위젯에서 직접 API·플러그인 호출 없음
- [ ] 데이터를 바꾸는 요청의 중복 요청 방지 완료
- [ ] mock 사용 여부 명시, 연동 확인을 했으면 결과
- [ ] 리뷰 반려로 재작업했으면 리뷰에 적힌 실패 테스트를 `flutter test <파일> --plain-name '<이름>'`(통합은 `flutter test integration_test/<파일> -d {기기 ID}`)로 실행해 통과 확인

리뷰어 (mobile-reviewer)
- [ ] `flutter test` 전체 통과, 기기가 있으면 `flutter test integration_test` 통과 (기존 테스트 포함)
- [ ] mobile-feature 리포트의 중복 요청 방지 목록마다 테스트
- [ ] 통합 테스트로 커버한 인수 조건 번호 기록
