---
name: frontend-vanilla
description: Build-free vanilla JS (HTML + `<script type="module">`, no framework, bundler or runtime dependencies, types optionally via JSDoc + `// @ts-check`). Recommended: tools and dashboards with few screens, when you want to maintain it for a long time without a build chain.
---

# Frontend Vanilla

How to implement the rules of `frontend-common` without a build. Read same-titled sections together. Where `frontend-common` assumes Vite, TypeScript, MSW, Vitest or TanStack Query, the same-titled section of this skill takes over; the `frontend-common` rules not restated below (folder roles, dependency direction, response type shapes, CSRF retry, 401/403 handling, page number conversion, duplicate request policy, style and naming) apply as they are. Read `.ts(x)` as `.js`.

## Default decisions
| Item | Default |
|---|---|
| Frontend | HTML + ES modules, no framework, bundler or router library. Screen switching is per-page HTML or a `location.hash` router (`app/router.js`) |
| Types | Optional: `// @ts-check` + JSDoc. Response types are `@typedef`s in `shared/api/types.js` (same shapes as `frontend-common` 'API client, auth and errors'). No `tsc` build |
| State and forms | Module-level store (`shared/lib/store.js`), native form + small validation functions (no Zod) |
| Style | Plain CSS files + CSS variable design tokens (no CSS Modules) |
| Tests | `node --test` (pure modules); checks that need a DOM go to qa's Playwright e2e. 0 dependencies |
| Dev server | `frontend/dev-server.js` (`node:http`): static files + `/api` proxy. Replaces the Vite proxy |

For additional libraries (jsdom, ESLint, TypeScript, etc.), record the reason in an ADR and add them only as devDependencies after CEO approval.

## Commands
`frontend/package.json` has only `"type": "module"` and `scripts`, with no dependencies.
```bash
cd frontend && npm run dev        # node dev-server.js: static serving + /api → backend (BACKEND_URL, mock off)
cd frontend && npm run dev:mock   # node dev-server.js --mock: answers /api with src/mocks/handlers.js
cd frontend && npm run build      # no build. Syntax check only: for f in $(find src -name '*.js'); do node --check "$f" || exit 1; done
cd frontend && npm run lint       # no default tool (the build syntax check stands in). Introduce ESLint via ADR
cd frontend && npm test           # node --test "src/**/*.test.js"
cd frontend && npm run preview    # NODE_ENV=production node dev-server.js: serves src/ as is, without mock
```

## Skeleton
- fe-feature (0-3):
  - `frontend/index.html` (entry point `<script type="module" src="/src/main.js">`), `package.json`, `dev-server.js`, `.env.example` (`BACKEND_URL`, `PORT`)
  - `src/main.js`: load `me` → start the router. `src/app/router.js`: map hash path → screen function, and call the previous screen's cleanup function when the screen is replaced ("Components")
  - `src/shared/api/http.js` ("Server state and API calls"), `types.js`, `src/shared/lib/store.js`, `submitLock.js`, `query.js`. `shared/lib/` takes the place of `frontend-common`'s `shared/hooks/`
  - Add an empty `shared/styles/global.css` to `index.html` with `<link>` (owned by fe-design-system afterwards)
  - mock: `src/mocks/handlers.js` exports an object `{ 'GET /api/auth/me': (req) => ({ status, body }) }`, shared by `dev-server.js --mock` and the tests. Do not use MSW or a Service Worker
  - If the backend serves static files (e.g. a dependency-free Node backend), an ADR can have the backend serve `frontend/` instead of `dev-server.js`. Either way it is the same origin
- fe-reviewer (0-4): `src/test/fetch-stub.js` (a fake `fetch` that answers from handlers and records calls), and check that `npm test` runs. There is no `vitest.config.ts` or `src/test/setup.ts`

## Components
- A component = a function that creates and returns a DOM node: `export function PostCard(post, { onSelect }) { ...; return el; }`. Files are `PascalCase.js`.
- Screens that need cleanup (subscriptions, timers, `window` listeners) return `{ el, destroy }`, and the router or parent calls `destroy()` when replacing. Attach listeners with the `signal` of an `AbortController` and remove them all at once in `destroy`.
- For large static pieces of markup, clone a `<template>` in `index.html` with `content.cloneNode(true)`.
- Insert user and server data only through `textContent`, `setAttribute` and `element.value`. Build HTML strings only for constant markup.
- Use Web Components (`customElements.define`) only for independent widgets used across several screens that need lifecycle management, and write the reason in a comment.
- Screen lazy loading is `await import('./features/{x}/...')` in the router.
- Do not create global variables (every file is a module). Do not attach to `window.*`.

## State and forms
| Kind | Tool |
|---|---|
| Global client state (theme, sidebar) | `shared/lib/store.js`: `createStore(initial)` → `{ get, set(patch), subscribe(fn) → unsubscribe }` |
| Server state | `shared/lib/query.js` cache ("Server state and API calls"). Do not copy it into a store |
| Form state and validation | Native `<form novalidate>` + a pure function `(values) → { field: message }` in `features/{x}/validate.js` |
| Local UI state | Local variables inside the component function |

- Read form values with `new FormData(form)`. Add native attributes (`required`, `type`, `maxlength`, `autocomplete`) for accessibility and input assistance, and the validation function builds the messages from the screen spec's wording (read the "one Zod schema" rule of `frontend-common` 'State and forms' as one validation function).
- Show field errors with a single common function `showFieldErrors(form, errors)`: message `textContent` next to the field, `aria-invalid="true"`, `aria-describedby`. Server `fieldErrors` `[{field, reason}]` also go through the same function.
- Compute derived values at render time. In subscription callbacks, redraw only the parts that are needed.

## Server state and API calls
- A single `fetch` wrapper in `shared/api/http.js` takes the place of the axios instance: `/api` prefix, `credentials: 'same-origin'`, JSON body, `XSRF-TOKEN` from `document.cookie` sent in the `X-XSRF-TOKEN` header on state-changing requests, unwrap `ApiResponse` and return `data`, convert to `ApiError(status, code, message, fieldErrors)` (`HTTP_{status}` if the body has a different format, `NETWORK_ERROR` if `fetch` throws), one retry on 403 `CSRF_INVALID`, and the 401 redirect rules are the same as `frontend-common`.
- Domain API functions are in `features/{x}/api.js`. Components do not call `fetch` directly.
- Cache: `query(key, fn)` in `shared/lib/query.js` (a Map of key string → `{ data, promise, at }`, returns the same Promise if in progress) and `invalidate(prefix)` (delete matching keys + notify subscribers). Build keys with a domain prefix such as `'post:list:' + JSON.stringify(params)`.
- After a successful write, `invalidate` the related prefix. After login or logout, clear all previous user cache with `clearAll()` and call `me` again.
- Search cancellation uses `AbortController`: `abort()` the previous controller before a new request and pass the `signal` to `http.get(url, { signal })`. Do not show `AbortError` as a screen error.

## Duplicate request prevention
Implement the `frontend-common` policy with a synchronous lock. In vanilla `disabled` is applied immediately, but Enter submission and programmatic calls must also be blocked, so the lock is the standard:
```js
// shared/lib/submitLock.js
export function createSubmitLock() {
  let pending = null;
  return (run) => pending ?? (pending = Promise.resolve().then(run).finally(() => { pending = null; }));
}
// usage
const withLock = createSubmitLock();
form.addEventListener('submit', (e) => {
  e.preventDefault();
  withLock(async () => {
    setLoading(submitButton, true);              // disabled + aria-busy + loading indicator (shared/ui Button)
    try { await createPost(values(form)); location.replace('#/posts'); }
    finally { setLoading(submitButton, false); }
  });
}, { signal });
```
- While in progress it returns the same Promise (the second request does not go out). Toggle buttons use the same lock.
- Navigate after completion with `location.replace` (for a hash router, `location.replace('#/path')`).

## Tests
- Tools: `node:test` + `node:assert/strict`. Place `*.test.js` next to the target. Test pure modules without a DOM (`http.js`, `query.js`, `submitLock.js`, `validate.js`, `shared/lib/date.js`). Read the Vitest, Testing Library, jsdom and MSW items of `frontend-common` 'Tests' as this instead.
- `http.js` takes `fetch` as an argument (or replaces `globalThis.fetch`) and is verified with `src/test/fetch-stub.js`: after a 403 `CSRF_INVALID`, `me` once then one retry; an error body with a different format → `HTTP_{status}`; the redirect function is not called on a 401 from `me` or login.
- Duplicate requests: call the function under `withLock` twice in the same tick (`withLock(run); withLock(run);`) and check that the stub is called once. Check once that it fails when the lock is removed.
- Screen behavior (click, focus, field error display, accessible name) goes to qa's Playwright e2e instead of jsdom. fe-reviewer lists the scenarios handed off in the report.
- For date display, check with `TZ=Asia/Seoul node --test` that a `Z` time is converted to a local time string.

## Review checklist
- Blocker: user or server data in `innerHTML`, `insertAdjacentHTML` or `outerHTML`, an unvalidated user URL in `href`/`src` (`javascript:`), no lock on a data-changing request, a token stored in `localStorage`/`sessionStorage`
- Major: calling `fetch` directly in a component, event listeners, subscriptions and timers that remain after the screen is replaced (no `destroy`), global variable or `window.*` pollution, copying server data into a store, repeated layout reads and writes inside a loop (reading `offsetHeight` then writing `style`, forced synchronous layout)
- Minor: redrawing everything each time (when only the needed nodes could be updated), a long list built by attaching nodes one by one without a `DocumentFragment`
- Slop (this stack's form of "Slop check" in `docs/rules/review.md`, Major): state management, routers and event buses built per feature despite having `shared/lib`, utilities that wrap what platform features (`<dialog>`, `fetch`, `URLSearchParams`, `Intl`, `FormData`) already do, reimplementing components and helpers that exist in `shared/`, unused exports

## Deployment
- `frontend/Dockerfile` (infra): with no build step, serve static files such as `index.html`, `src/` and `shared/styles` from a static server image (e.g. `nginx:alpine`). Do not copy `src/mocks/`, `src/test/`, `*.test.js` or `dev-server.js` (`.dockerignore`). It is a hash router, so no fallback of unknown paths → `index.html` is needed. If an ADR has the backend serve static files, put it in the backend image without a `frontend/Dockerfile`.
- Cache headers (CSP, cache, compression) are set by infra at the reverse proxy: `index.html` is `no-cache`, JS and CSS use a short cache or revalidation. Reference files that change on each deploy from `index.html` with a `?v={commit hash}` query version (`import`s inside modules are relative paths, so leave them to revalidation caching).
- Do not use `--mock` or mock environment variables in production. Mock code must not enter the image.
- CI command: `cd frontend && npm run build && npm test` (there are no dependencies, so `npm ci` is not needed).
