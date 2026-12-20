---
name: mobile-android
description: Kotlin + Jetpack Compose, Gradle(Kotlin DSL, version catalog), Retrofit, OkHttp + kotlinx.serialization, Hilt, JUnit + Compose UI Test, Espresso. Recommended: when targeting Android users and needing to support a wide range of devices (screen sizes, manufacturers, OS versions).
---

# Mobile Android

The mobile agents (mobile-feature, mobile-reviewer) load this with the Skill tool for Android work. The backend contract (`docs/api/*.yaml`, `_common.yaml`) is the same as for web; this skill covers how to consume it from Android.

## Default decisions
| Item | Default |
|---|---|
| Language, UI | Kotlin, Jetpack Compose (Material 3), Navigation Compose (type-safe routes) |
| Minimum OS | `minSdk 26` (Android 8.0); `targetSdk`, `compileSdk` use the latest stable API. Confirm and fix them in Step 0 |
| Build | Gradle Kotlin DSL (`*.gradle.kts`), version catalog (`gradle/libs.versions.toml`), Gradle wrapper. Start with a single `:app` module (splitting modules is a decision needed) |
| Architecture | ViewModel + `StateFlow`, Hilt (DI), Coroutines |
| Network | Retrofit + OkHttp + kotlinx.serialization (use Retrofit's official kotlinx-serialization converter) |
| Storage | DataStore; encrypt sensitive data with an Android Keystore key |
| Lint | Android Lint. Use ktlint, detekt if chosen in Step 0 |
| Tests | Unit: JUnit4 + kotlinx-coroutines-test + OkHttp MockWebServer; UI: Compose UI Test (+ Espresso); Hilt tests |

Fix the AGP, Kotlin and library versions and the emulator AVD to the latest stable releases in Step 0 and record them in `docs/rules/stack.md`. Also record the package name (`{pkg}`, e.g. `com.example.app`) and the AVD name (`{AVD}`).

## Commands
```bash
cd mobile/android && ./gradlew assembleDebug                 # build
cd mobile/android && ./gradlew lintDebug                     # static check (output: app/build/reports/lint-results-debug.html)
cd mobile/android && ./gradlew testDebugUnitTest             # unit tests (JVM)
cd mobile/android && ./gradlew connectedDebugAndroidTest     # UI tests (needs a running emulator or device)
cd mobile/android && ./gradlew assembleDebug -PapiMock=true  # mock-mode build (no backend)
cd mobile/android && ./gradlew :app:dependencies --configuration debugRuntimeClasspath
emulator -list-avds && adb devices                           # list AVDs and connected devices
emulator -avd {AVD} -no-snapshot-save &                      # start the emulator (PM starts it)
cd mobile/android && ./gradlew installDebug                  # install on the emulator
```
- Without the Android SDK (`ANDROID_HOME`) and a JDK, builds and tests cannot run. UI tests need an emulator or device. If missing, do not run them in its place; return "blocked" (state the condition that unblocks it).

## Folder structure and ownership
```
mobile/android/
├── settings.gradle.kts, build.gradle.kts, gradle.properties, gradle/libs.versions.toml, gradlew, gradle/wrapper/, .gitignore
└── app/
    ├── build.gradle.kts, proguard-rules.pro
    └── src/
        ├── main/
        │   ├── AndroidManifest.xml, res/
        │   └── java/{pkg}/
        │       ├── app/            # Application(@HiltAndroidApp), MainActivity, NavHost, session state (SessionRepository)
        │       ├── core/network/   # Retrofit, OkHttp setup, ApiResponse, ErrorBody, FieldError, PageResponse, ApiError, cookies, CSRF
        │       ├── core/storage/   # DataStore, Keystore encryption
        │       ├── core/ui/        # theme (design tokens), common composables, SubmitLock
        │       └── feature/{domain}/  # {Screen}Screen, {Screen}ViewModel, {Domain}Api (domain folder, not a feature-name folder)
        ├── debug/                  # dev mock (MockApiInterceptor, assets/mock/*.json), network_security_config allowing cleartext
        ├── test/java/{pkg}/        # unit tests
        └── androidTest/java/{pkg}/ # UI tests, HiltTestRunner, Hilt modules for tests
```
| Area | Owner |
|---|---|
| Root Gradle files, wrapper, version catalog, `app/build.gradle.kts`, `proguard-rules.pro`, `src/main/`, `src/debug/` | mobile-feature |
| `src/test/`, `src/androidTest/`, test dependencies (`testImplementation`, `androidTestImplementation`) and `testInstrumentationRunner` in the version catalog, `app/build.gradle.kts` | mobile-reviewer (edit only that part directly) |
| Android build in `.github/workflows/`, signing secrets | infra (`docs/rules/ownership.md`) |

## Skeleton
- mobile-feature (Step 0)
  - Write the Gradle files by hand (do not use the Android Studio wizard). Create the wrapper with `gradle wrapper --gradle-version <version>`; if Gradle is not installed locally, pass it to the PM under "Requests" as `[PM] Install Gradle`
  - Per-environment config: set `buildFeatures { buildConfig = true }` and `buildConfigField("String", "API_BASE_URL", ...)` for each build type. debug uses `http://10.0.2.2:{backend port}/` (the host PC's localhost from the emulator; the port comes from the infra report), release uses the HTTPS production address. With `-PapiMock=true`, set `API_MOCK=true`
  - cleartext: allow only `10.0.2.2` and `localhost` in `src/debug/res/xml/network_security_config.xml` and wire it in the debug manifest. Do not allow cleartext in main
  - `core/network`: the client, common types and error conversion from "API calls and auth"; provide the base URL through a Hilt `@ApiBaseUrl` binding (so UI tests can replace it), `core/ui/SubmitLock`, and the `me` call at app start
  - `src/debug/`: when `API_MOCK` is set, add `MockApiInterceptor` to OkHttp so it returns spec-based responses from `assets/mock/`
  - Definition of done: `assembleDebug`, `lintDebug` pass, and an empty root screen runs on the emulator
- mobile-reviewer (Step 0): test dependencies, `HiltTestRunner`, a MockWebServer-based test helper and a `@TestInstallIn` module that swaps `@ApiBaseUrl` for the MockWebServer address, `MainDispatcherRule`, and one unit test and one UI test to confirm everything works

## Screens and components
- A screen = `{Screen}Screen` (receives state and only draws; a stateless composable) + `{Screen}ViewModel` (state and actions). Composables do not call the API or Repository directly
- Put common composables and the theme (color, font and spacing tokens) in `core/ui`; screens compose them. Use only `MaterialTheme` tokens for color and font, and `sp` for text size
- Navigation: Navigation Compose `@Serializable` routes. Do not pass `NavController` to screens; receive `onXxx` callbacks instead
- Build every state UI (loading, empty, error, no permission, processing) as in the screen spec
- Accessibility: `contentDescription` on icons and images (`null` for decorative), touch targets of at least 48dp, nothing clipped at large font scales. Add `Modifier.testTag` to elements without text so UI tests can find them
- Keep screen text in `res/values/strings.xml`

## State and data
- The ViewModel exposes a single `StateFlow<{Screen}UiState>`, and the screen collects it with `collectAsStateWithLifecycle()`. Keep one-off events (navigation, snackbar) as state fields and consume them after handling
- Do async work in `viewModelScope`. Do not use `GlobalScope` or `runBlocking`. Inject `Dispatchers.IO` for I/O
- Do form validation in the ViewModel per the PRD validation rules, and show the server 400 `fieldErrors` as per-field errors
- Lifecycle: keep in-progress form values in `SavedStateHandle` so they are restored after process death and rotation (excluding sensitive values). When the app returns to the foreground (`Lifecycle.Event.ON_START`), check the session with `me`
- Local storage: settings in DataStore; sensitive data per "Storage and security". Build an offline cache only when the spec calls for it
- Time: decode response times (UTC ending in `Z`) to `java.time.Instant` (with a custom `KSerializer`) and display them converted with `ZoneId.systemDefault()` on screen

## API calls and auth
The web's same-origin cookie model does not apply as is. By default the app handles **session cookie + CSRF header** itself. Other approaches such as token auth are decided by ADR and need be-api support, so raise them as "Decisions needed".
- Create exactly one `OkHttpClient` and one `Retrofit` in `core/network`. Address = `@ApiBaseUrl` + spec path (`api/...`)
- Cookies: `PersistentCookieJar` (an OkHttp `CookieJar` implementation) stores cookies in memory and in encrypted DataStore so the session survives an app restart. Clear it on logout
- CSRF: `CsrfInterceptor` attaches the `XSRF-TOKEN` value from the cookie store as the `X-XSRF-TOKEN` header on state-changing requests (POST, PUT, PATCH, DELETE)
- Call `GET /api/auth/me` at app start and after login and logout (when logged out it returns `data: null`; this request also receives the `XSRF-TOKEN` cookie)
- Create the common types with the same names as `_common.yaml`:
  ```kotlin
  @Serializable data class ApiResponse<T>(val success: Boolean, val data: T? = null, val error: ErrorBody? = null)
  @Serializable data class ErrorBody(val code: String, val message: String, val fieldErrors: List<FieldError> = emptyList())
  @Serializable data class FieldError(val field: String, val reason: String)
  class ApiError(val status: Int, val code: String, override val message: String? = null, val fieldErrors: List<FieldError> = emptyList()) : Exception(message)
  ```
- Use `Json { ignoreUnknownKeys = true }` so added spec fields do not break the app
- Error conversion (in a single `apiCall { }` wrapper): if the body has `error`, `ApiError(status, code, message, fieldErrors)`; if the body has a different format, `ApiError(status, "HTTP_$status")`; on `IOException` (connection failure, timeout), `ApiError(0, "NETWORK_ERROR")`. Do not catch `CancellationException`; rethrow it
- 403 `CSRF_INVALID`: `apiCall` calls `me` again to get a token and retries **only once** (pass whether this is a retry as an argument to prevent loops). Show a no-permission message for any other 403
- 401: switch the state in `SessionRepository` to logged out, and the root NavHost watches it and sends the user to the login screen. A 401 from `me` or the login request does not navigate
- In the dev environment, if the backend sends a `Secure` cookie, the cookie is not sent back over `http://10.0.2.2`. Do not work around it yourself; raise it as "Decisions needed" (cookie settings in the backend dev profile, or local HTTPS)
- Keep request and response type names the same as the spec schema names, and convert page numbers (1-based on screen, 0-based in the API) only in the Repository that wraps `{Domain}Api`

## Duplicate request prevention
- The ViewModel's action function checks and sets the lock synchronously on the main thread, then starts the coroutine. It runs on the same thread as `onClick`, so the second call of a rapid double tap is stopped by the lock:
  ```kotlin
  fun submit() { if (!lock.tryLock()) return; viewModelScope.launch { try { send() } finally { lock.unlock() } } }
  ```
  Use `core/ui/SubmitLock` (`AtomicBoolean.compareAndSet`) for the lock, and show the processing state with the button's `enabled = !state.submitting` + a progress indicator. Do not rely on `enabled` alone (the state is reflected only after the next recomposition)
- Keyboard submit (`KeyboardActions(onDone)`) also goes through the same `submit()`
- Do not auto-retry non-idempotent requests in the app. OkHttp's default `retryOnConnectionFailure(true)` can resend a request on connection failure, so the server's idempotency key and unique constraints are the last line of defense. If the spec has `Idempotency-Key`, create one `UUID.randomUUID()` per user intent and keep it in the ViewModel; reuse the same key when resending after a network error, and use a new key only after success
- For toggles, ignore extra taps while a request is in flight. For search input, cancel the earlier request with `debounce(300)` + `collectLatest` on `snapshotFlow`/`StateFlow`
- After create or payment completes, remove the form from the stack with `navigate(result) { popUpTo(form) { inclusive = true } }` so back does not return to it. On 409, show a message and then query again

## Storage and security
- Store sensitive data such as session cookies and tokens in DataStore, encrypted with an Android Keystore AES-GCM key. Do not store them in plaintext `SharedPreferences`, DataStore or files. `EncryptedSharedPreferences` (security-crypto) is announced as deprecated, so do not use it in new code
- `android:allowBackup="false"` (or exclude sensitive storage with `dataExtractionRules`)
- Do not put secrets (API keys, signing info) in code, `gradle.properties`, `BuildConfig` or resources. An APK can be unpacked and inspected
- Logs: do not add `HttpLoggingInterceptor` in release, and in debug mask `Cookie`, `Set-Cookie`, `X-XSRF-TOKEN` with `redactHeader`. Do not write personal data to `Log`
- Transport security: release uses HTTPS only. Use certificate pinning only when decided by ADR
- Manifest: set `android:exported="false"` on components that need not be exposed. Screenshot blocking for sensitive screens (`FLAG_SECURE`) is done when the screen spec or PRD calls for it

## Tests
mobile-reviewer writes the tests.
- API mock: mobile-feature builds the dev mock in `src/debug/` with `MockApiInterceptor` and `assets/mock/*.json` (spec response format, times ending in `Z`) and turns it on only in `-PapiMock=true` builds (when the Step 4 backend does not exist yet). Tests use MockWebServer instead of this
- Unit (`src/test`): ViewModel, Repository, `apiCall`. `runTest` + `MainDispatcherRule` (`StandardTestDispatcher` as Main). Replace the API with MockWebServer, and make responses follow the spec format (times ending in `Z`)
- Network layer: the 3 error conversions, retry only once after a 403 `CSRF_INVALID` followed by one `me` call, no login navigation on a 401 from `me` or login, and `X-XSRF-TOKEN` attached to state-changing requests (check the header with `server.takeRequest()`)
- **Duplicate requests**: call the ViewModel's `submit()` twice without `advanceUntilIdle()` in between, then advance and check that `server.requestCount` is 1. Verify once that the test fails when the lock is removed
- UI (`src/androidTest`, Compose UI Test): translate acceptance criteria into screen flows. Put the number in the test name (`ac01_cancel_order`). `@HiltAndroidTest` + `createAndroidComposeRule<MainActivity>()`, and attach the API to MockWebServer through a `@TestInstallIn` module
  - Find elements with `onNodeWithText`, `onNodeWithContentDescription`, or `onNodeWithTag` when there is no text. Wait with `waitUntil { }` (no `Thread.sleep`)
  - Accessibility check: turn on `enableAccessibilityChecks()` (Espresso accessibility) on main screens, or check through the semantics tree (`onNode(hasContentDescription(...))`)
- Date display: pin the default time zone and check that times ending in `Z` are shown in local time

## Review checklist
- Blocker: tokens, cookies or personal data stored in plaintext `SharedPreferences`, DataStore, logs; cleartext allowed in the main manifest; secrets in code or config; missing duplicate prevention on data-changing requests (only `enabled`); serialization classes broken by R8 in release builds (missing `proguard-rules.pro` entries — verify with `assembleRelease`); mock code in `src/main`
- Major: network or disk work on the main thread; ViewModel or singleton holding `Context`, `Activity` (only `ApplicationContext` is allowed); lifecycle-unaware collection (`collectAsState`, `lifecycleScope.launch` collection without `repeatOnLifecycle`); swallowing `CancellationException`; calling the API directly from a composable; missing `contentDescription`; fixed `dp` text size
- Minor: splitting large composables, naming, duplication
- Slop (this stack's form of "Slop check" in `docs/rules/review.md`, Major): an `interface` + `Impl` with only one implementation and no need for a test double, a mapper layer that only moves fields, reimplementing composables that exist in `core/ui`, `runCatching` wrapped around every call that lets errors slip through, unused composables and resources

## Deployment
- Do not keep the upload keystore (`*.jks`) or passwords in the repository. `signingConfigs` reads from environment variables, and infra manages CI signing info as GitHub secrets. Use Play App Signing for release signing
- CI build (infra, `workflow_dispatch` only): `./gradlew bundleRelease` (AAB) → upload to the Play Console internal testing track (service account key in secrets)
- Internal test distribution goes through Google Play internal testing. A Google Play developer account is paid (registration fee), so get CEO approval via `docs/templates/cost-approval.md` before signing up
- mobile-feature checks that the release build contains no mock or cleartext config from `src/debug/` and no dev address, and that the app works with `isMinifyEnabled = true`

## Definition of done
Implementer (mobile-feature) — do not write test code
- [ ] `assembleDebug` succeeds and `lintDebug` has 0 errors
- [ ] Every screen and state in the screen spec is implemented, with no direct API calls from composables
- [ ] Duplicate request prevention is done for data-changing requests
- [ ] State whether mock was used, and the result if integration was verified
- [ ] If reworking after a review rejection, run the failing tests named in the review (unit: `testDebugUnitTest --tests <class>`, UI: `connectedDebugAndroidTest -Pandroid.testInstrumentationRunnerArguments.class=<class>`) and confirm they pass

Reviewer (mobile-reviewer)
- [ ] All of `testDebugUnitTest`, `connectedDebugAndroidTest` pass (including existing tests)
- [ ] A test for each item in the mobile-feature report's duplicate-prevention list
- [ ] Record the numbers of the acceptance criteria covered by UI tests
