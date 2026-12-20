---
name: mobile-ios
description: Swift 6 + SwiftUI, Xcode(XcodeGen project definition), Swift Package Manager, Swift Testing, XCTest + XCUITest. Recommended: when targeting iPhone, iPad users and making deep use of platform features (widgets, push, health, maps, etc.).
---

# Mobile iOS

The mobile agents (mobile-feature, mobile-reviewer) load this with the Skill tool for iOS work. The backend contract (`docs/api/*.yaml`, `_common.yaml`) is the same as for web; this skill covers how to consume it from iOS.

## Default decisions
| Item | Default |
|---|---|
| Language, UI | Swift 6 (language mode 6, strict concurrency complete), SwiftUI, Observation (`@Observable`) |
| Minimum OS | iOS 17 (iPhone, iPad). Confirm and fix it in Step 0 |
| Build | Xcode; the project is defined in XcodeGen `project.yml` (`.xcodeproj` is generated, so do not commit it); dependencies via Swift Package Manager |
| Network | `URLSession` + async/await, `Codable`. Do not use third-party network libraries |
| Lint | `swift-format` (bundled with Xcode). Use SwiftLint if chosen in Step 0 |
| Tests | Unit: Swift Testing (`import Testing`); UI: XCUITest (XCTest) |

Fix the Xcode and XcodeGen versions and the simulator model to the latest stable releases in Step 0 and record them in `docs/rules/stack.md`. Also record the app name (`{App}`), the bundle ID and the simulator name (`{Simulator}`).

## Commands
```bash
cd mobile/ios && xcodegen generate                       # project.yml → {App}.xcodeproj (every time after editing project.yml)
cd mobile/ios && xcodebuild -project {App}.xcodeproj -scheme {App} \
  -destination 'platform=iOS Simulator,name={Simulator}' build          # build (check including warnings)
cd mobile/ios && xcrun swift-format lint --recursive --strict App Core Features Tests
cd mobile/ios && xcodebuild ... -only-testing:{App}Tests test           # unit tests
cd mobile/ios && xcodebuild ... -only-testing:{App}UITests test         # UI tests
cd mobile/ios && xcodebuild ... test                                    # all tests
xcrun simctl list devices available                                     # list simulators
xcrun simctl boot '{Simulator}' && open -a Simulator                     # start the simulator (PM starts it)
```
- `...` stands for the same `-project`, `-scheme`, `-destination` as the build command above. If you need to inspect results, add `-resultBundlePath build/Test.xcresult`.
- Without macOS and Xcode, builds and tests cannot run. Do not run them in its place; return "blocked" (unblocking condition: macOS + Xcode).

## Folder structure and ownership
```
mobile/ios/
├── project.yml, .swift-format, .gitignore    # targets: {App}, {App}Tests, {App}UITests
├── Config/                 # Debug.xcconfig, Release.xcconfig (API_BASE_URL etc.), Info.plist, Debug-only ATS exception
├── App/                    # @main entry point, root navigation, session state (SessionStore)
├── Core/
│   ├── Network/            # APIClient, ApiResponse, ErrorBody, FieldError, PageResponse, ApiError, CSRF, cookie handling
│   ├── Storage/            # Keychain wrapper, settings storage
│   ├── UI/                 # common components, design tokens (color, font, spacing), SubmitLock
│   └── Mock/               # dev API mock (MockURLProtocol, spec-based response JSON). Compiled in Debug only
├── Features/{Domain}/      # {Screen}View, {Screen}Model(@Observable), {Domain}API (domain folder, not a feature-name folder)
└── Tests/
    ├── Unit/               # Swift Testing
    ├── UI/                 # XCUITest
    └── Support/            # test-only stubs and helpers
```
| Area | Owner |
|---|---|
| `project.yml`, `Config/`, `.swift-format`, `.gitignore`, `App/`, `Core/`, `Features/` | mobile-feature |
| `Tests/`, test target dependencies in `project.yml` (test-only packages) | mobile-reviewer (edit only that part of `project.yml` directly) |
| iOS build in `.github/workflows/`, signing secrets | infra (`docs/rules/ownership.md`) |

## Skeleton
- mobile-feature (Step 0)
  - Define the app, unit test and UI test targets in `project.yml` and generate with `xcodegen generate`. `SWIFT_VERSION: 6`, `SWIFT_STRICT_CONCURRENCY: complete`, deployment target = minimum OS
  - Per-environment config: put `API_BASE_URL` in xcconfig, expose it through Info.plist and read it from `Bundle.main`. Debug uses `http://localhost:{backend port}` (the simulator connects to the Mac's localhost; the port comes from the infra report), Release uses the HTTPS production address
  - ATS: put the `NSAllowsLocalNetworking` exception only in the Debug Info.plist. Do not put an ATS exception in Release
  - `Core/Network`: the APIClient, common types and error conversion from "API calls and auth", `Core/UI/SubmitLock`, the `me` call at app start and `SessionStore`
  - `Core/Mock`: with the launch argument `-api-mock`, add `MockURLProtocol` to `URLSessionConfiguration.protocolClasses` (only inside `#if DEBUG`)
  - Definition of done: build and lint pass, and an empty root screen runs on the simulator
- mobile-reviewer (Step 0): `StubURLProtocol` in `Tests/Support` (records requests, sets responses), a UI test launch helper (`-api-mock`, scenario arguments), and one unit test and one UI test to confirm everything works

## Screens and components
- A screen = `{Screen}View` (draws only) + `{Screen}Model` (`@MainActor @Observable`, state and actions). Views do not call the API directly
- Put common components and design tokens in `Core/UI`; screens compose them. Use only tokens and Dynamic Type font styles for color and font (no fixed-pt fonts)
- Navigation: `NavigationStack(path:)` + value-based `navigationDestination`. Gather routes in a single `Hashable` enum
- Build every state UI (loading, empty, error, no permission, processing) as in the screen spec. Prefer `ContentUnavailableView` for empty and error states
- Accessibility: `accessibilityLabel` on icon-only buttons, `accessibilityHidden(true)` on decorative images, touch targets of at least 44pt, nothing clipped at the largest Dynamic Type size. Add `accessibilityIdentifier` to elements without text so UI tests can find them
- Keep screen text in `Localizable.xcstrings`

## State and data
- Keep screen state as Model properties, expressed as `enum LoadState<T> { idle, loading, loaded(T), failed(ApiError) }`
- Start async work with the View's `.task {}` so it is cancelled automatically when the screen goes away. Do not use detached `Task.detached`
- Do form validation in the Model per the PRD validation rules, and show the server 400 `fieldErrors` as per-field errors
- App lifecycle: when `scenePhase` returns to `.active`, call `me` again to check the session. Restore in-progress form values with `@SceneStorage` (excluding sensitive values)
- Local storage: settings in `UserDefaults`; sensitive data per "Storage and security". Build an offline cache only when the spec calls for it
- Time: decode response times (UTC ending in `Z`) to `Date` and display local time on screen with `Date.FormatStyle`

## API calls and auth
The web's same-origin cookie model does not apply as is. By default the app handles **session cookie + CSRF header** itself. Other approaches such as token auth are decided by ADR and need be-api support, so raise them as "Decisions needed".
- Create exactly one `APIClient`. On `URLSessionConfiguration.default`, set `httpCookieStorage = .shared` and `httpShouldSetCookies = true`. Address = `API_BASE_URL` + spec path (`/api/...`)
- CSRF: attach the `XSRF-TOKEN` value from `HTTPCookieStorage.shared.cookies(for: baseURL)` as the `X-XSRF-TOKEN` header on state-changing requests (POST, PUT, PATCH, DELETE)
- Call `GET /api/auth/me` at app start and after login and logout (when logged out it returns `data: null`; this request also receives the `XSRF-TOKEN` cookie)
- Create the common types with the same names as `_common.yaml`:
  ```swift
  struct ApiResponse<T: Decodable>: Decodable { let success: Bool; let data: T?; let error: ErrorBody? }
  struct ErrorBody: Decodable { let code: String; let message: String; let fieldErrors: [FieldError] }
  struct FieldError: Decodable { let field: String; let reason: String }
  struct ApiError: Error { let status: Int; let code: String; let message: String?; let fieldErrors: [FieldError] }
  ```
- Date decoding: use `JSONDecoder.dateDecodingStrategy = .custom` and try `ISO8601DateFormatter` both with and without fractional seconds. The default `.iso8601` cannot read fractional seconds
- Error conversion: if the body has `error`, `ApiError(status, code, message, fieldErrors)`; if the body has a different format, `ApiError(status, "HTTP_\(status)")`; on `URLError` (connection failure, timeout), `ApiError(0, "NETWORK_ERROR")`. Do not show a cancel (`CancellationError`, `URLError.cancelled`) as an error
- 403 `CSRF_INVALID`: call `me` again to get a token and retry **only once** (pass whether this is a retry as an argument to prevent loops). Show a no-permission message for any other 403
- 401: switch `SessionStore` to logged out and send the user to the login screen. A 401 from `me` or the login request does not navigate
- In the dev environment, if the backend sends a `Secure` cookie, the cookie is not sent back over `http://localhost`. Do not work around it yourself; raise it as "Decisions needed" (cookie settings in the backend dev profile, or local HTTPS)
- Keep request and response type names the same as the spec schema names, and convert page numbers (1-based on screen, 0-based in the API) only in `{Domain}API`

## Duplicate request prevention
- The Model's action function checks and sets the lock synchronously on the `@MainActor`, then starts the `Task`. Both calls are on the same main actor, so the second call of a rapid double tap is stopped by the lock:
  ```swift
  func submit() { guard lock.begin() else { return }; Task { defer { lock.end() }; await send() } }
  ```
  Use `Core/UI/SubmitLock` for the lock, and show the processing state with the button's `.disabled(lock.isLocked)` + `ProgressView`. Do not rely on `.disabled` alone
- Keyboard submit (`.onSubmit`) also goes through the same `submit()`
- Do not auto-retry non-idempotent requests. If the spec has `Idempotency-Key`, create one `UUID().uuidString` per user intent; reuse the same key when resending after a network error, and use a new key only after success
- For toggles, ignore extra taps while a request is in flight. For search input, make the request after `try await Task.sleep(for: .milliseconds(300))` inside `.task(id: query)` (the earlier task is cancelled when the input changes)
- After create or payment completes, remove the form screen from `path` and replace it with the result screen so back does not return to the form. On 409, show a message and then query again

## Storage and security
- Keep session cookies in `HTTPCookieStorage` (the app sandbox). Store all other sensitive data such as tokens and passwords only in the Keychain (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`). Do not store them in `UserDefaults`, files or `@AppStorage`
- Do not put secrets (API keys, signing info) in code, xcconfig or Info.plist. An app bundle can be unpacked and inspected
- Logs: use `Logger` (os), and do not log cookies, headers, request bodies or personal data. Keep the default private marking on dynamic values
- Transport security: Release uses HTTPS only. Use certificate pinning only when decided by ADR
- Screens where sensitive information must not appear in screen captures or the app switcher are masked when the screen spec or PRD calls for it

## Tests
mobile-reviewer writes the tests.
- API mock: mobile-feature builds the dev mock with `MockURLProtocol` in `Core/Mock` and JSON in the spec response format (times ending in `Z`) and turns it on only with the launch argument `-api-mock` (when the Step 4 backend does not exist yet, `#if DEBUG`). Unit tests use `StubURLProtocol`; UI tests use this mock through scenario arguments
- Unit (`Tests/Unit`, Swift Testing): Model, APIClient, conversion logic. `@Test`, `#expect`, `@MainActor` tests. Replace the API with a `URLSession` that has `StubURLProtocol`, and make responses follow the spec format (times ending in `Z`)
- APIClient: the 3 error conversions, retry only once after a 403 `CSRF_INVALID` followed by one `me` call, no login navigation on a 401 from `me` or login, and `X-XSRF-TOKEN` attached to state-changing requests
- **Duplicate requests**: call the Model's `submit()` twice without an `await` in between, wait for the work to finish, and check that `StubURLProtocol` recorded 1 request. Verify once that the test fails when the lock is removed
- UI (`Tests/UI`, XCUITest): translate acceptance criteria into screen flows. Put the number in the test name (`test_AC01_cancel_order`). Launch the app with `launchArguments = ["-api-mock", "-mock-scenario", "<name>"]` to use the `Core/Mock` responses
  - Find elements by accessibility label (`app.buttons["Save"]`), or by `accessibilityIdentifier` when there is no text. Wait for time with `waitForExistence(timeout:)` (no `sleep`)
  - Accessibility check: run `app.performAccessibilityAudit()` once per main screen
- Date display: pin the `TimeZone` and check that times ending in `Z` are shown in local time

## Review checklist
- Blocker: tokens, cookies or personal data stored in `UserDefaults`, plaintext files, logs; an ATS exception in Release; secrets in code or config; missing duplicate prevention on data-changing requests (only `.disabled`); force unwrapping (`!`, `try!`) on network and user input paths; mock code outside `#if DEBUG`
- Major: changing UI state off the main actor; work that blocks the main actor (synchronous I/O, `DispatchSemaphore` waits); strong reference cycles in closures, `Task` (capturing `self`); hiding concurrency warnings with `@unchecked Sendable`, `nonisolated(unsafe)`; calling the API directly from a View; showing cancellation as an error; missing accessibility labels; fixed-pt fonts
- Minor: splitting large Views, naming, duplication
- Slop (this stack's form of "Slop check" in `docs/rules/review.md`, Major): a `protocol` with only one implementation and no need for a test double, reimplementing common Views, styles, `do/catch`, `try?` that ignores errors, conversion types that only move fields, unused Views, extensions

## Deployment
- Do not keep signing certificates, provisioning profiles or App Store Connect API keys in the repository. Local development uses Xcode automatic signing, and infra manages CI signing info as GitHub secrets
- CI build (infra, `workflow_dispatch` only): `xcodegen generate` → `xcodebuild -configuration Release archive` → `-exportArchive -exportOptionsPlist`. macOS runners use up the free quota quickly, so check the cost before running
- Internal test distribution goes through TestFlight. The Apple Developer Program is paid (annual fee), so get CEO approval via `docs/templates/cost-approval.md` for signing up and renewing
- mobile-feature checks with the Release build settings that the release build contains no mock (`Core/Mock`), no Debug ATS exception and no dev address

## Definition of done
Implementer (mobile-feature) — do not write test code
- [ ] Build succeeds (no warnings) and `swift-format lint` has 0 errors
- [ ] Every screen and state in the screen spec is implemented, with no direct API calls from Views
- [ ] Duplicate request prevention is done for data-changing requests
- [ ] State whether mock was used, and the result if integration was verified
- [ ] If reworking after a review rejection, run the failing tests named in the review with `-only-testing:` and confirm they pass

Reviewer (mobile-reviewer)
- [ ] All tests (unit + UI) pass (including existing tests)
- [ ] A test for each item in the mobile-feature report's duplicate-prevention list
- [ ] Record the numbers of the acceptance criteria covered by UI tests
