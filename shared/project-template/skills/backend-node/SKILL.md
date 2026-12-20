---
name: backend-node
description: Rules for a Node.js 22 LTS backend (standard library only: `node:http`, `node:fs/promises`, `node:test`, ES modules, no build, zero dependencies). Recommended: lightweight local tools and small services that run without external dependencies, or when you want to run directly without a build.
---

# Node.js backend rules

The baseline version is the value pinned in the project ADR and in `engines` of `backend/package.json`. If this document differs from the project's `docs/rules/stack.md` or ADR, the project wins. If a project-specific rule skill exists (listed in `docs/rules/stack.md`), load it too. Since there is no framework, build the things other backends get from a framework (routing, body parsing, cookies, CSRF, error conversion) by hand once in `backend/src/http/` and `common/`, and have everything use that.

## Default decisions
| Item | Default |
|---|---|
| Runtime | **Node.js 22 LTS** (`engines: { "node": ">=22.9" }`, `.nvmrc`), ES modules (`"type": "module"`), no build or transpile |
| Framework | None. `node:http` + a hand-built router |
| Dependencies | 0 in both `dependencies` and `devDependencies`. To add one, write the reason (why the standard library is not enough) in an ADR and get CEO approval |
| Types | Optional: `// @ts-check` at the top of the file + JSDoc `@typedef`, `@param`. Editor checking only; no `tsc` build |
| Data access and migrations | The DB row in 'DB connection' (for now only `db-none`: file storage + schema-version conversion functions) |
| Time | All UTC. Code uses `Date`/epoch ms; storage and responses use `toISOString()` (ends in `Z`) |
| Authentication | Server session (HttpOnly cookie + in-server-memory session Map) or whatever the ADR decides. Password hash `crypto.scrypt`. A 127.0.0.1-only single-user tool may pick "no authentication + Host check" by ADR |
| CSRF | Double submit: `XSRF-TOKEN` cookie + `X-XSRF-TOKEN` header |
| Tests | `node:test` + `node:assert/strict`, `fetch` against a real HTTP server (temporary port) |

DB engine and storage format follow `{{DB}}` 'Default decisions'.

## Commands
Run everything from `cd backend`. There is nothing to `npm install` (zero dependencies). Keep the scripts in `package.json` `scripts` under the same names.
```bash
npm run check     # build and static check: for f in $(find src test -name '*.js'); do node --check "$f" || exit 1; done
node --test test/smoke.test.js                    # SmokeTest
npm test          # all tests: node --test "test/**/*.test.js"
node --test --test-name-pattern='{name}' test/{file}.test.js   # a specific test
npm start         # local startup: node --env-file-if-exists=../.env src/server.js
npm run migrate   # apply migrations: node src/migrate.js (bring the data folder's files to the latest schema)
npm ls --all      # dependency list (empty by default: "no dependencies")
```

## DB connection
Only the row for the DB this project chose remains in the table below. This backend currently supports only `db-none`. If another DB is needed, a driver dependency appears, so first add that DB's row to this skill (ADR + CEO approval) and then combine them.

| DB | Driver | Migrations | Connection settings | Time type mapping | Test environment | Session storage |
|---|---|---|---|---|---|---|
| `db-none` | None. A single `common/store.js` that reads and writes with `node:fs/promises` | Pure function `up(data)` in `migrations/{NNNN}_{desc}.js`. Apply, in order, only numbers greater than the file's `schemaVersion` | Data folder `DATA_DIR` (`.env`, default `./data`). Read once at startup and loaded into memory | Stored as ISO 8601 strings (`Z`), left as is on read (compare with `Date.parse`) | A temporary `DATA_DIR` made with `fs.mkdtemp`. No containers | In-memory `Map` (session ID hash → user and expiry). Not saved to a file (log in again after restart) |

## Folder structure and ownership
```
backend/
├── package.json, .nvmrc, jsconfig.json (when enabling type checking), .gitignore
├── migrations/                 # {NNNN}_{desc}.js
├── src/
│   ├── server.js               # entry point: read config → open store → createServer().listen
│   ├── app.js                  # createApp(deps): register routes, return the request handler (tests import this)
│   ├── migrate.js              # migration apply entry point
│   ├── http/                   # router, body (size limit, JSON), cookies, csrf, session, static, routes/{domain}.js
│   ├── common/                 # config, store, time, api-response, errors, logger, ids(crypto)
│   └── domain/{domain}/        # service.js (rules, state changes), repo.js (store access, in-memory index), errors.js
└── test/                       # helpers.js (server start, temp folder), smoke.test.js, {domain}.test.js
```
| Area | Owner |
|---|---|
| `package.json`, `.nvmrc`, `jsconfig.json`, backend `.gitignore` | be-api |
| `src/server.js`, `app.js`, `migrate.js`, `http/`, `common/` (including `common/store.js`) | be-api |
| `migrations/` | dba |
| `src/domain/{domain}/` | be-domain |
| `test/` | be-reviewer |
| `backend/Dockerfile`, `.dockerignore` | infra |

- Dependency direction: `http/routes/` → `domain/*/service.js` → `repo.js` → `common/`. `common/` does not import domains. Domains do not import each other; combining several domains happens in one place, `domain/{combination name}/service.js`, not in a route handler.
- be-domain only reads `common/` and `http/`. If something must change, request it from be-api.

## Skeleton
Created once per owner in Step 0.
- **be-api**
  - After `npm init -y`, set `"type": "module"`, `"private": true`, `engines` and `scripts` ('Commands'). Do not add dependencies
  - Settings: `common/config.js` reads `process.env` once and exports a validated object (key names exactly as in `.env.example`: `PORT`, `HOST`, `DATA_DIR`, `COOKIE_SECURE`). Do not read `process.env` anywhere else
  - Common code: `common/api-response.js` (`ok`, `fail`, `page`), `common/errors.js` (`ErrorCode`, `BusinessError`), `common/time.js` (`nowIso()`), `common/logger.js` (one JSON line), `common/store.js` ('DB connection'), `http/router.js`, `http/body.js` (size limit default 1MB), `http/cookies.js`, `http/csrf.js`, `http/session.js`, `http/static.js` (only when serving static files)
  - Default security setup: session, CSRF and `requireUser` ("Validation, security and logging"). Do not emit CORS headers. Default binding `127.0.0.1` (`HOST=0.0.0.0` only in containers)
  - Health check `GET /api/health` (public, `ok({ status: 'UP' })`)
  - `src/server.js` listens only when `process.argv[1] === fileURLToPath(import.meta.url)`. Tests import `createApp` and start it on a temporary port
  - Log and exit in `process.on('unhandledRejection')` and `uncaughtException` (do not keep silently running). On `SIGTERM`, call `server.close()`, finish pending store writes, then exit
  - Definition of done: `npm run check` passes, `node -e "import('./src/app.js')"` succeeds. Mark startup "unverified" in the report
- **dba**: sessions live in memory, so there is no session table. Record the data file list, `schemaVersion` 0 and the storage format in `docs/db/_project.md`, and create `migrations/` as an empty folder (`.gitkeep`)
- **be-reviewer**: `test/helpers.js` (temporary `DATA_DIR` + `listen(0)` + `baseUrl` + cookie and CSRF helpers + cleanup), default security tests, `test/smoke.test.js` ("Tests"). Definition of done: `npm test` passes

## Layer responsibilities
| Layer | Does | Does not do |
|---|---|---|
| `http/routes/{domain}.js` | Register paths, validate the body, call services, respond with `ok()` | Business rules, direct store access |
| `domain/{domain}/service.js` | Rules, state transitions, grouping writes (a single `store.update`) | Handling `req` and `res`, importing other domains |
| `domain/{domain}/repo.js` | Store reads and writes, maintaining in-memory indexes (`Map`) | Business judgment |
| `common/store.js` | File reads, atomic writes, write serialization, applying migrations | Domain knowledge |

- A handler is `async (ctx) => value`. The router wraps the return value in `ok(value)` and converts thrown exceptions into error responses. Handlers do not call `res.writeHead` directly (the only exception is streams such as SSE and file downloads, with the reason in a comment).
- Do not put store objects into responses as is; pick fields into a response object (prevents exposing internal fields and password hashes).
- Consolidate logic once it repeats 3 times. Duplication is tolerated up to 2 times.

## Common responses and exceptions
Same format as `frontend-common`. Define it with JSDoc.
```js
/** @typedef {Object} FieldError @property {string} field @property {string} reason */
/** @typedef {Object} ErrorBody @property {string} code @property {string} message @property {FieldError[]} fieldErrors */
/** @template T @typedef {Object} ApiResponse @property {boolean} success @property {T | null} data @property {ErrorBody | null} error */
// PageResponse: { content, page(0-based), size, totalElements, totalPages }, CursorPageResponse: { content, nextCursor(null means last) }
export const ok = (data) => ({ success: true, data: data ?? null, error: null });
export const fail = (code, message, fieldErrors = []) => ({ success: false, data: null, error: { code, message, fieldErrors } });
```
- JSON fields are stored in camelCase and emitted as is (no conversion layer).
- Error codes: the `ErrorCode` object in `common/errors.js` (`{ status, code, message }`, `Object.freeze`). Common ones: `INVALID_INPUT`, `UNAUTHORIZED`, `FORBIDDEN`, `CSRF_INVALID`, `NOT_FOUND`, `CONFLICT`, `PAYLOAD_TOO_LARGE`, `INTERNAL_ERROR`; domain ones are `{DOMAIN}_{NNN}` in `domain/{domain}/errors.js`. **Use only the codes and HTTP statuses defined in `docs/api/{feature}.yaml`.**
- Unify exceptions on a single `new BusinessError(code, fieldErrors?)`. A single error-handling place in the router converts: `BusinessError` → its status, body JSON parse failure → 400 `INVALID_INPUT`, size exceeded → 413, no route → 404, no method → 405, anything else → 500 `INTERNAL_ERROR` (no message or stack in the response, only in the log).
- All API paths are under `/api/`, with response headers `Content-Type: application/json; charset=utf-8`, `Cache-Control: no-store`, `X-Content-Type-Options: nosniff`.
- Timestamps: both responses and storage use `new Date(...).toISOString()`. Request timestamps are accepted only as strings with an offset (`/Z$|[+-]\d\d:\d\d$/`) and are converted to UTC before storing. Do not use local-time APIs such as `toLocaleString` or `getHours` on the server.
- Do not swallow exceptions with `try/catch`. If you catch one, log it and either convert it to `BusinessError` or rethrow.

## Queries and DB access
- The store is a single instance of `common/store.js`. Read the file at startup and keep it in memory; reads come from memory (do not read the file on every request).
- For keys looked up often (ID, owner, unique values), `repo.js` maintains `Map` indexes. Update the indexes together on the write path.
- List APIs are always paginated (`PageResponse` or `CursorPageResponse`). Pick the sort key only from an allow list.
- Authorization: the read and change functions take `ownerId` as an argument and filter by it (do not fetch and then compare in the handler).
- Forbidden: handing the store array outside so callers modify it directly (pass only copies or response objects), and `fs.*Sync` on the request path.

## Entities and models
- Models are plain objects + JSDoc `@typedef`, not classes. Match the shape exactly to `docs/db/{feature}.md` (dba).
- IDs are `crypto.randomUUID()`. The common fields `createdAt` and `updatedAt` (ISO `Z`) are set by the service with `nowIso()` from `common/time.js`.
- Store money as integers in the smallest unit (won, cents). Do not compute fractional money with `number`.
- Enum-like values are strings + `Object.freeze({ ... })` constants.
- State transitions happen in one place only: a function in `service.js`.

## Migrations
- Owner: dba. Location `backend/migrations/`, file name `{NNNN}_{description}.js` (highest number just before writing + 1, description in English snake_case).
- A file is `export const version = N; export function up(data) { ...; return data; }`. It is a function with pure input and output and does no file I/O (the store does).
- Apply: `npm run migrate` (before deploy). At server startup, if the file's `schemaVersion` is lower than the code's latest number, refuse to start (do not apply automatically).
- Rollback: before applying, the store leaves `{file}.v{previous number}.bak`. Reverting means restoring the backup file, and it is written in `docs/db/{feature}.md`. Do not use `down`.
- Storage format rules are in `{{DB}}` 'DDL rules'.

## Transactions and concurrency
- The premise is a single process and single thread. One write = one `store.update((data) => { ... })`, and do not `await` inside the callback (inside the synchronous callback, read-decide-write is never interrupted). The store serializes writes to the same file with a promise queue (`{{DB}}` 'Concurrency and locking').
- For contention points (deduction, duplicate creation, state transition, count), look for `await` boundaries: with `const x = repo.get(); await somethingAsync(); repo.save(x)`, another request can slip in between. Put the decision and the write in the same `store.update` callback.
- Duplicate creation: check the unique index (`Map`) inside the `update` callback, and if present, 409 `CONFLICT`.
- Irreversible external calls: record `Idempotency-Key` in the store as key → result, and return the stored result for the same key. Make the external call outside the `update` callback.
- External HTTP: set explicit timeouts with global `fetch` + `AbortSignal.timeout(ms)`. Retry only idempotent requests.
- Running 2 or more processes breaks this rule. If such a requirement appears, raise it as "Decisions needed".
- Write a `Contention point | Failure scenario | Response` table in the report.

## Performance
- Do not do synchronous I/O or heavy CPU work on the request path (the event loop blocks every request). Use `node:worker_threads` for big computations, and only the async version of scrypt (a promisified `crypto.scrypt`).
- List queries use the in-memory index. If a full-array `filter` or `sort` on every request goes beyond a few thousand records of data, add an index.
- Store writes rewrite the whole file on every request. If writes are frequent, the store batches them at short intervals (the data size limit is in `{{DB}}` 'Default decisions').
- Reduce large-response lists with pagination. Cut off body reception the moment it exceeds the limit.

## Validation, security and logging
- Input validation: `http/body.js` checks the size limit (default 1MB, over that is 413) and `Content-Type: application/json`, then parses. Field validation uses small per-route validation functions (such as `requireString(field, {max})` in `common/validate.js`), and failure is 400 `INVALID_INPUT` + `fieldErrors`. Ignore unknown fields and pick only the known ones (do not merge the request body wholesale into objects: `__proto__`, `constructor` pollution).
- Authentication (server session by default): session ID `crypto.randomBytes(32).toString('base64url')`, stored in the in-memory Map as a `sha256` hash, with sliding expiry. Cookie `HttpOnly; SameSite=Lax; Path=/`, and `Secure` follows `COOKIE_SECURE` (turned off only on local http). Passwords are the result of `crypto.scrypt` (16-byte salt, `N=2**15, r=8, p=1, maxmem=64MB`) stored as `scrypt$N$salt$hash`, compared with `crypto.timingSafeEqual`.
- CSRF: POST, PUT, PATCH and DELETE are processed only if the `XSRF-TOKEN` cookie (readable by JS, `Path=/`) matches the `X-XSRF-TOKEN` header. Since lengths may differ, convert both sides with `sha256` and then `timingSafeEqual`. Failure is 403 `CSRF_INVALID`; unauthenticated is 401 `UNAUTHORIZED`. The token is reissued at login and logout, and `GET /api/auth/me` sends it down (when not logged in, 200 with `data: null`).
- Authorization: when registering a route, `{ auth: 'user' }` is the default, and only public paths (`/api/health`, login and sign-up, `/api/auth/me`) are explicitly marked `{ auth: 'public' }`.
- Login order (route, session and CSRF are be-api; account lookup and hash verification are be-domain's `domain/user/service.js`): account lookup and hash verification (failure is 401, do not distinguish "not found" from "wrong") → delete the existing session and issue a new session ID → set the cookie → reissue `XSRF-TOKEN`. Logout: delete the session, expire the cookie, reissue the token.
- Local tool that chose "no authentication": bind only to `127.0.0.1` and return 403 if the `Host` header is not `localhost` or `127.0.0.1` (+port) (prevents DNS rebinding). Keep the CSRF check as is.
- Static file and file-path routes: check that `path.resolve(root, decodeURIComponent(rel))` starts with `root + path.sep` (prevents path escape). Do not produce directory listings.
- Read secrets only through `config.js` and never leave them in code, stored files, logs or responses. Do not commit `.env`.
- Logging: `common/logger.js` (one JSON line, `ts` in ISO `Z`). Direct `console.log` is forbidden. Do not log passwords, tokens, session IDs, cookies or personal data.

## Tests
- Tooling: `node:test` (`describe`, `it`, `before`, `after`) + `node:assert/strict`. Location `backend/test/`, files `*.test.js`. Do not add test dependencies either.
- Integration tests are the default: `helpers.js` makes a temporary `DATA_DIR` with `fs.mkdtemp`, starts the server with `createApp` on `listen(0, '127.0.0.1')`, and calls it with global `fetch`. In `after`, `server.close()` and `fs.rm(dir, { recursive: true })`. Test files do not share data folders.
- Replace external HTTP with a fake client injected into the service (do not overwrite global `fetch`). Inject time with `createApp({ now })` or use `mock.timers`.
- By layer: domain rules and boundary values get `service.js` unit tests; the API gets request validation, response format, the spec's error codes and statuses, and whether response timestamps end in `Z`.
- **SmokeTest** (`test/smoke.test.js`, Step 0): start with an empty temp folder → after applying all migrations, `schemaVersion` is the latest → `GET /api/health` 200.
- Default security tests: POST without a token → 403 `CSRF_INVALID`; unauthenticated POST with a token after receiving the cookie from `GET /api/auth/me` → 401; both in ApiResponse format. Body over 1MB → 413, `../` path → 404, access to another user's data denied.
- Concurrency: for every contention point, send simultaneously with `await Promise.all(Array.from({ length: 20 }, () => fetch(...)))` and verify the final state (no negatives, only 1 created) and the file content (re-read and JSON parse succeeds).
- For idempotency-key APIs, send twice with the same key and check it is processed only once.
- Test names may describe the behavior in plain words: `it('rejects the order when stock is insufficient')`.

## Review checklist
Severity follows `docs/rules/review.md`; in this stack, check the following.
- **Blocker**
  - Read-decide-write across an `await` boundary, `await` inside a `store.update` callback
  - No path-escape check on static and file routes, no body size limit
  - Merging the request body wholesale into a stored object with `Object.assign`, spread or recursive merge (prototype pollution)
  - Storing passwords without a hash or with a fast hash (`sha256`), comparing tokens and sessions with `===`
  - Reads or changes without an owner condition, logging or exposing sensitive data in responses
  - Response timestamps that do not end in `Z`, computing money with fractional `number`
- **Major**
  - Unhandled promises (calls without `await` or `.catch`), no `unhandledRejection` handling
  - `fs.*Sync` or heavy synchronous work on the request path
  - Handlers writing to `res` directly or swallowing exceptions, error codes or statuses not in the spec
  - External `fetch` without a timeout, direct `process.env` reads, `console.log`
  - Adding dependencies without a reason or approval
- **Slop** (this stack's form of `docs/rules/review.md` "Slop check", Major): class hierarchies or factories with only one implementation, per-handler `try/catch` or response formats built despite common error and response handling, utilities or added dependencies for things standard features (`node:crypto`, global `fetch`, `structuredClone`, `URL`) can do, unused exports

## Deployment
- `backend/Dockerfile`: `FROM node:22-slim` (digest pinning is an ADR matter), `ENV TZ=UTC NODE_ENV=production HOST=0.0.0.0`, copy only `package.json`, `src/` and `migrations/` (no build or `npm ci` step), app files owned by root + `USER node`, `DATA_DIR` as a volume, `HEALTHCHECK` on `/api/health`, `CMD ["node", "src/server.js"]`.
- CI command: `cd backend && npm run check && npm test` (no Docker needed).
- Deployment order: back up the data folder → `npm run migrate` → replace the app → check `GET /api/health`. If it fails, roll back with the previous image and the `.bak` files.
- Cleaning up test and E2E data deletes only the business data the tests created. Do not touch `schemaVersion` or `.bak` files.

## Definition of done
- **Implementer (be-api, be-domain)** — do not write test code
  - [ ] `cd backend && npm run check` passes
  - [ ] If the storage format or migrations changed, `node --test test/smoke.test.js` passes
  - [ ] If reworked after a review rejection, confirm the failing tests named in the review pass with `node --test --test-name-pattern='...'` (do not fix test code)
  - [ ] Zero dependencies kept (`npm ls --all`), no synchronous I/O on the request path
  - [ ] Race condition review of write features done (contention points and responses, or not applicable with the reason)
  - [ ] If there are new ErrorCodes or APIs, state them in the change notes
- **Reviewer (be-reviewer)**
  - [ ] All of `npm test` passes (including existing tests)
  - [ ] A concurrency test for every contention point
  - [ ] Record the numbers of the acceptance criteria covered
- **be-api skeleton (0-3)**: `npm run check` passes, `node -e "import('./src/app.js')"` succeeds. The PM checks the real startup and CSRF flow in 0-6
- **dba design mode**
  - [ ] Confirm with `node --test test/smoke.test.js` that the full migration applies to an empty folder without errors, and write in the report whether the format in `docs/db/{feature}.md` matches the migration result
