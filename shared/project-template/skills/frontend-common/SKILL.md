---
name: frontend-common
description: Framework-independent TypeScript frontend rules. Defines folder structure, state and form principles, API client, auth and errors, duplicate request prevention policy, types, style, test policy, and definition of done by role. Framework code lives in the same-titled section of the framework skill (`frontend-<stack>`).
---

# Frontend Common

The build is Vite + TypeScript. Framework-specific code follows the same-titled section of the framework skill. If it conflicts with existing code, check the existing style and report the mismatch. Auth and connection methods follow `docs/rules/stack.md`.

Which web APIs, HTML and CSS features to use follows the web platform criteria in the project's `docs/rules/frontend.md`. This skill covers structure, state management, the API client and naming. The Baseline target follows `docs/rules/stack.md`.

## Folder structure

```
frontend/
├── package.json, lockfile, vite.config.ts, tsconfig*.json, eslint config, index.html, .env.development   # fe-feature
├── vitest.config.ts                                           # fe-reviewer
├── public/mockServiceWorker.js                                # fe-feature (MSW)
└── src/
    ├── main.ts(x)      # fe-feature: entry point (includes conditional MSW start)
    ├── app/            # fe-feature: router, global setup (server state client etc.), per-route layout placement
    ├── shared/
    │   ├── api/        # fe-feature: http client, ApiError, common types (ApiResponse, PageResponse)
    │   ├── ui/         # fe-design-system: general-purpose components such as Button, Input, Modal
    │   │   └── layout/ # fe-design-system: layout components such as AppShell, Header
    │   ├── styles/     # fe-design-system: design tokens, global styles
    │   ├── hooks/      # fe-feature: common hooks such as useSubmitLock (folder name is in the framework skill "Skeleton")
    │   └── lib/        # fe-feature: pure utilities (format, date)
    ├── features/
    │   └── {domain}/   # fe-feature: e.g. auth, post, order (a domain name, not a feature name)
    │       ├── api/    # API functions for this domain + query hooks
    │       ├── components/
    │       ├── hooks/
    │       ├── types.ts
    │       └── index.ts  # export only the public API
    ├── mocks/          # fe-feature: MSW handlers (shared by dev mocks and tests)
    └── test/           # fe-reviewer: test setup, render helpers
```

- Import between features only through `features/{x}/index.ts`. Do not import internal files directly.
- `shared` does not import `features` (dependency direction: features → shared).
- E2E lives in the top-level `e2e/` outside `frontend/` (owned by qa). Vitest does not pick up E2E files.
- The app build tsconfig (`tsconfig.app.json` from the Vite template) excludes `**/*.test.ts(x)` and `src/test/`. Type checking of test files is handled on the Vitest side (so test files do not break `npm run build`).

## Components

- If a file exceeds 150 lines, consider splitting it.
- Split criteria:
  - Screen (page) components: fetch data, combine state, place child components
  - Presentational components: receive props only and render. No API calls or global state access
- Authoring syntax, event names and forbidden patterns are in the framework skill "Components".

## State and forms

- Server state (API data) is cached by a server state library (default TanStack Query). Do not copy data received from the server into a global store.
- Treat login state through the `me` query (`GET /api/auth/me`) as well, and do not copy it into a global store.
- Only global client state (theme, sidebar open, etc.) goes in a global store. Tools are in the framework skill "State and forms".
- Compute derivable values instead of keeping them as state (memoize only when it is costly).
- Forms: define validation rules in a single Zod schema and use the screen spec's wording for error messages. Also add native attributes (`type`, `autocomplete`, `inputmode`, `required`, `maxLength`) for input assistance and accessibility. Put `novalidate` on the form so the browser's default validation bubble does not overlap with the message.
- Show `fieldErrors` sent by the server with a 400 as errors on the matching fields.
- Form library wiring and the code that applies `fieldErrors` are in the framework skill "State and forms"; query keys and invalidation are in "Server state and API calls".

## API client, auth and errors

- Create only one axios instance, in `shared/api/http.ts`.
  - `baseURL: '/api'` (same origin. In development the Vite proxy forwards to the backend: `server: { proxy: { '/api': 'http://localhost:{backend port}' } }` in `vite.config.ts`, the port is the value from the infra 0-2 report)
  - Cookie auth: `withCredentials: true`. Do not read or store tokens in JS (no localStorage or sessionStorage)
  - CSRF: for state-changing requests, send the `XSRF-TOKEN` cookie value in the `X-XSRF-TOKEN` header (same as axios defaults `xsrfCookieName`/`xsrfHeaderName`; attached automatically because it is same origin)
  - CSRF failure retry: on 403 + `CSRF_INVALID`, get the token again with `GET /api/auth/me` and retry only once (a retry marker flag prevents infinite loops)
  - Success response interceptor: unwrap `ApiResponse<T>` and return only `data`
  - Error response interceptor: the backend sends failures as 4xx/5xx status codes.
    - If `error.response` exists and the body has `error` → `ApiError(status, code, message, fieldErrors)`
    - If `error.response` exists but the body has a different format (proxy error etc.) → `ApiError(status, 'HTTP_' + status)`
    - Only when `error.response` is absent (connection failure, timeout, cancellation) → `ApiError(0, 'NETWORK_ERROR')`
  - 401: send to the login screen (after trying the token refresh procedure once, if an ADR decided on one). But do not redirect for a 401 from `GET /api/auth/me` or the login request, or on public routes (prevents infinite redirects)
  - 403 (except `CSRF_INVALID`): handle with a no-permission screen or notice
- Login state and CSRF token: at app start, load the `me` query (`GET /api/auth/me`, `data: null` when logged out) first. This request also receives the `XSRF-TOKEN` cookie. After a successful login or logout the server changes the CSRF token, so reload the `me` query. Implementation is in the framework skill "Server state and API calls".
- Match the backend response types:
  ```ts
  export interface ApiResponse<T> { success: boolean; data: T; error: ErrorBody | null }
  export interface ErrorBody { code: string; message: string; fieldErrors: { field: string; reason: string }[] }
  export interface PageResponse<T> { content: T[]; page: number; size: number; totalElements: number; totalPages: number }  // page starts at 0
  export interface CursorPageResponse<T> { content: T[]; nextCursor: string | null }                                      // null means last
  ```
- The page number shown on screen starts at 1; the `page` sent to the API starts at 0. Do the conversion in one place only (`shared/api` or where Pagination is used).
- Do not call axios/fetch directly in components. Always go through a function or query hook in `features/{x}/api`.
- Keep request/response types consistent with `docs/api/{feature}.yaml` (OpenAPI). Name types the same as the schema names in the spec.
- Show error messages through common handling (toast etc.) by default, and handle individually only when a screen needs its own handling (field errors, 409 notice).
- MSW mock: handlers in `src/mocks/` follow the API spec response format (times are UTC ending in `Z`). Start it from the entry point with a dynamic import only when `import.meta.env.DEV && import.meta.env.VITE_API_MOCKING === 'true'`. The default is off: `VITE_API_MOCKING=false` in `.env.development`, and use the `npm run dev:mock` (`VITE_API_MOCKING=true vite`) script when developing with mocks. No msw code may enter the production bundle and no Service Worker may be registered (the `public/mockServiceWorker.js` file being copied to dist is harmless if it is not registered). fe-feature installs the `msw` package as a devDependency.

## Duplicate request prevention

Every request that changes data (create, update, delete, payment) must not go out twice because of double click, rapid clicks, repeated Enter, or resubmission via back navigation. Frontend prevention is the first line of defense for user experience, and the final defense is the backend (unique constraint, idempotency key). Do both.

- Block with a synchronous lock. A mutation's `isPending` or `disabled` is applied after the next render, so it cannot block a second click that arrives in the same tick. Use the common hook `shared/hooks/useSubmitLock` (ignore while in progress, release in `finally` when done). Implementation is in the framework skill "Duplicate request prevention".
- Show it on screen too: while a request is in flight, disable the submit button with the `loading` prop of the `shared/ui` Button and show loading.
- Handle forms with the form's submit event, not a button click (Enter submission also goes through the same lock).
- Be careful with retries
  - Do not set `retry` on non-idempotent mutations (TanStack Query mutation default is 0 retries)
  - If the API spec has an `Idempotency-Key` header, create one key per user intent (`crypto.randomUUID()`, works only on HTTPS or localhost). Use the same key when resending after a network error, and create a new key only after success
- Actions that are not forms
  - Toggles such as like and bookmark: ignore extra clicks while in progress, or apply an optimistic update and send only the last state to the server
  - Lookups triggered by continuous input such as search text: debounce of about 300ms. Cancel stale requests by passing the `signal` that Query provides to axios
- After completion
  - Navigate with `replace` after create or payment completes, so going back does not return to the form and resubmit
  - Do not end a backend 409 Conflict (already processed request, concurrent edit conflict) as a plain error; show a notice and then fetch the latest data again

## TypeScript

- `strict: true`. No `any`; if unavoidable, use `unknown` and then a type guard.
- Use `interface` for object shapes and `type` for unions/utility combinations.
- Define API request/response types in `features/{x}/types.ts` and match the spec schema and backend DTO names (`PostResponse`, `PostCreateRequest`).
- Use an `as const` object + union type instead of enum.
- For dates, receive the API's ISO-8601 string (UTC, ending in `Z`) and convert it to local time on screen (`shared/lib/date`). A string without an offset is a backend bug, so do not patch it up; report it.

## Style

- The styling approach follows the style row of `docs/rules/stack.md` (default: CSS Modules + CSS variable tokens). Do not mix approaches. fe-feature installs and configures the tooling in Step 0.
- Use colors, spacing and font sizes only as design tokens (CSS variables or Tailwind config). No hardcoding.
- Accessibility and native element usage criteria follow the project's `docs/rules/frontend.md`.
- Position calculation for tooltips and dropdowns built with popover may be done in JS (since anchor positioning is not yet in the Baseline target). Use the popover's native behavior for opening/closing by click, closing with Esc, and closing on outside click. Tooltips opened on mouse hover or focus have no native behavior, so opening them may also be handled in JS.

## Performance

- Route-level lazy loading (router dynamic import). Framework API is in the framework skill "Components".
- Apply memoization only when there is a measured problem. Do not scatter it by default.
- For web performance details such as images and resource priority, follow the installed web platform guide skill, if there is one.

## Naming

- Component files: `PascalCase` (extension is in the framework skill "Components")
- Hooks: `useCamelCase.ts`, utilities: `camelCase.ts`
- boolean: `is/has/can` prefix
- Constants: `UPPER_SNAKE_CASE`

## Consolidation and simplification

- When the same UI pattern repeats 3 times, move it up to `shared/ui` (request it from fe-design-system). Duplication is allowed up to 2 times.
- Do not move a component used by only one feature up to `shared`.
- If props exceed 7, the component has too much responsibility, so consider splitting or composition (passing child content).

## Tests

fe-reviewer writes them. Tool-specific code is in the framework skill "Tests".

- Vitest + Testing Library, environment jsdom. In `src/test/setup.ts`, start MSW `setupServer(...handlers)` with the `src/mocks/` handlers, and override with `server.use(...)` per test.
- The render helper (`src/test/render.ts(x)`) wraps each test in a fresh server state client (retries off) and a Router.
- Find elements by role/label. Do not inspect implementation details (class names, internal state).
- http client: verify that after a 403 `CSRF_INVALID` response it reloads `me` and retries only once, and that a 401 from `me` or login does not redirect to the login screen.
- Duplicate request test: send the event twice in the same tick and check that the handler is called once. With two `await user.click()` calls a re-render comes in between and the button is already disabled, so even an implementation with only `isPending` and no lock would pass. Check once that the test fails when the lock is removed.
- Text hidden by CSS is not caught by jsdom. jsdom does not apply CSS, so text removed with `visibility: hidden` or `display: none` still passes name and text checks. For common components that hide or swap text by state (loading buttons etc.), hand it to qa to verify with `toHaveAccessibleName` and axe in a real-browser e2e.
- Date display tests check that a time the handler gives ending in `Z` is converted to local time.

## Definition of done

Before ending the work, check all items for your role and report the results.

Implementers (fe-feature, fe-design-system) — do not write tests (fe-reviewer owns them)
- [ ] `npm run build` succeeds (0 type errors)
- [ ] `npm run lint` 0 errors
- [ ] No direct API calls in components, no `any`, no index keys in lists
- [ ] Loading / error / empty state UI handled
- [ ] Duplicate request prevention done for requests that change data ("Duplicate request prevention")
- [ ] If rework was due to a review rejection, run the failing tests named in the review with `npm run test -- <file>` and confirm they pass (do not edit the test code)

Reviewer (fe-reviewer)
- [ ] `npm run test` passes in full (including existing tests)
- [ ] Write a test for each item in the fe-feature report's duplicate request prevention list
- [ ] Record the numbers of the acceptance criteria covered
