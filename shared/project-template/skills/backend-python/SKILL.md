---
name: backend-python
description: Rules for a Python backend (FastAPI + SQLAlchemy 2 async + Alembic, uv, pytest). Recommended: services heavy on data processing, ML or external API integration, quick prototypes, and teams comfortable with Python.
---

# Python backend rules

The baseline versions are the values pinned in the project ADR and in `backend/pyproject.toml` and `uv.lock`. If this document differs from the project's `docs/rules/stack.md` or ADR, the project wins. If a project-specific rule skill exists (listed in `docs/rules/stack.md`), load it too. `{app}` is the package name (the project name in snake_case).

## Default decisions
| Item | Default |
|---|---|
| Language and tooling | Python 3.13 (`.python-version`), **uv** |
| Framework | FastAPI + Pydantic v2 (settings via pydantic-settings) |
| DB access and migrations | SQLAlchemy 2 (async, driver per 'DB connection') + Alembic |
| Time | Store everything in UTC. Code uses aware UTC `datetime`; API responses use ISO 8601 ending in `Z` |
| Authentication | Server session (DB session table + HttpOnly cookie; the dba creates the session table with Alembic) or whatever the ADR decides. Password hash: argon2 (`argon2-cffi`) |
| CSRF | Double submit: `XSRF-TOKEN` cookie + `X-XSRF-TOKEN` header |
| Tests | pytest, pytest-asyncio, httpx, testcontainers (the module from 'DB connection'), respx, pytest-cov |
| Static checks | ruff (lint and format), mypy |

DB engine, version, charset and DB time types follow `{{DB}}` 'Default decisions'.

## Commands
Run everything from `cd backend` with `uv run ...`. Add dependencies with `uv add` (test dependencies with `uv add --group test`). Do not use pip or the system Python directly.
```bash
uv sync                                                            # install dependencies (per uv.lock)
uv run ruff check && uv run ruff format --check && uv run mypy src # build and static checks
uv run pytest tests/test_smoke.py                                  # SmokeTest (needs Docker)
uv run pytest                                                      # all tests (needs Docker)
uv run pytest tests/{path} -k '{name}'                             # a specific test
uv run alembic upgrade head                                        # apply migrations (the server does not apply them automatically, so run before startup)
uv run alembic downgrade -1                                        # verify rollback to the previous revision
uv run uvicorn {app}.api_main:app --reload                         # local startup (reads ../.env)
uv run python -c "import {app}.api_main"                           # verify the app imports (skeleton)
uv tree                                                            # dependency list (with versions)
```

## DB connection
Only the row for the DB this project chose remains in the table below (delete the other DB rows when creating the project). Do not combine with a DB that is not in the table. Alembic uses the same driver through an async `env.py`, so there are no per-DB extra modules.

| DB | Driver and URL | Connection settings | Time type mapping | testcontainers module | Dialect insert and bulk load | Session table schema | Locking and retry | Migration cautions |
|---|---|---|---|---|---|---|---|---|
| `db-mysql` | `aiomysql` (maintained by aio-libs and built on PyMySQL, so its behavior is proven), `mysql+aiomysql://...?charset=utf8mb4` | `connect_args={"init_command": "SET time_zone='+00:00'"}` | `DATETIME` has no time zone, so use a single `TypeDecorator` in `common/` (`UTCDateTime`, impl `mysql.DATETIME(fsp=6)`): on write, convert aware to naive UTC (raise an error if a naive value comes in); on read, attach UTC tzinfo and return an aware value | `testcontainers[mysql]` (`MySqlContainer`). The container's default URL (`get_connection_url()`) uses the pymysql driver, so do not use it; build `mysql+aiomysql://{user}:{password}@{host}:{port}/{db}?charset=utf8mb4` from the container's host, port and credentials | Ignore-duplicate and update use `sqlalchemy.dialects.mysql.insert(...).on_duplicate_key_update(...)`; bulk load uses batched `insert().values([...])` (do not use `LOAD DATA`) | First Alembic revision as designed by be-api; DDL per `db-mysql` 'DDL rules' | Retry target: a deadlock is an `OperationalError` with `e.orig.args[0] == 1213`. The named locks `GET_LOCK` and `RELEASE_LOCK` are per connection, so acquire and release them inside a single `async with engine.connect() as conn:` (releasing from a different connection in the session pool does not release it) | MySQL DDL is not transactional (earlier DDL stays even if a later one fails): put only one reversible change in each revision, and if it fails, clean up the leftover objects and apply again |
| `db-postgresql` | `asyncpg`, `postgresql+asyncpg://...` | `connect_args={"server_settings": {"timezone": "UTC"}}` | `DateTime(timezone=True)` ↔ `timestamptz`. The driver returns aware values | `testcontainers[postgres]` (`PostgresContainer`, get the URL with `driver="asyncpg"`) | Ignore-duplicate uses `sqlalchemy.dialects.postgresql.insert(...).on_conflict_do_nothing()`; bulk load uses batched insert or `COPY` (asyncpg `copy_records_to_table`) | First Alembic revision as designed by be-api; DDL per `db-postgresql` 'DDL rules' | Retry target: SQLSTATE `40P01` (deadlock) and `40001` (serialization failure). Detect with `exc.orig.sqlstate` of `DBAPIError` (the SQLAlchemy asyncpg adapter carries over the SQLSTATE of the asyncpg exception; the same value is also in `pgcode`), and keep a single detection function in `common/`. Named locks are transaction-scoped `pg_try_advisory_xact_lock`, so use them inside the same `session.begin()` | Write `CREATE INDEX CONCURRENTLY` inside `with op.get_context().autocommit_block():` (it runs only outside a transaction) |

## Folder structure and ownership
```
backend/
├── pyproject.toml, uv.lock, .python-version, .gitignore
├── alembic.ini, migrations/env.py
├── migrations/versions/
├── src/{app}/
│   ├── api_main.py        # FastAPI app entry point (uvicorn {app}.api_main:app)
│   ├── worker_main.py     # background worker entry point (only if present)
│   ├── cli.py             # batch and ops command entry point (only if present)
│   ├── common/            # config, db session, time, ApiResponse, error codes, exception handlers, logging, security utils, idempotency
│   ├── auth/              # session, CSRF, login router
│   ├── api/{domain}/      # router.py, schemas.py (request and response Pydantic models)
│   ├── usecases/          # composing multiple domains, transaction boundaries, composing external API integration
│   └── domain/{domain}/
│       ├── models.py      #   SQLAlchemy ORM models
│       ├── repository.py  #   reads and writes
│       ├── service.py     #   single-domain business logic
│       ├── errors.py      #   domain ErrorCode
│       ├── client.py      #   external system adapter (Protocol + real implementation + fake implementation)
│       └── (other pure-logic modules: calc.py, rules.py, etc.)
└── tests/                 # conftest.py, fixtures
```
| Area | Owner |
|---|---|
| `pyproject.toml`, `uv.lock`, `.python-version`, backend `.gitignore` | be-api (be-reviewer adds the `test` dependency group directly) |
| `alembic.ini`, `migrations/env.py` | be-api |
| `migrations/versions/` | dba |
| `src/{app}/api_main.py`, `worker_main.py`, `cli.py`, `common/`, `auth/` | be-api (account rules and password hash storage live in be-domain's `domain/user/service.py`) |
| `src/{app}/api/{domain}/`, `usecases/` | be-api |
| `src/{app}/domain/{domain}/` (including `client.py` and the fake implementation) | be-domain |
| `tests/` (including fixtures and the fake external adapter setup for tests) | be-reviewer |
| `backend/Dockerfile`, `.dockerignore` | infra |

- Dependency direction: `api/` → `usecases/` or `domain/*/service.py` → `repository.py`, `models.py` → `common/`. `common/` does not import domains. Domains do not import each other; composition happens in `usecases/`.
- be-domain only reads `common/` and `auth/`. If the timestamp mixin, `BusinessError` or `ErrorCode` is missing or needs changing, request it from be-api.

## Skeleton
Created once per owner in Step 0.
- **be-api**
  - Create `backend/` with `uv init --package`, pin the Python version, and `uv add` the dependencies per the ADR's stack (FastAPI, Pydantic v2, pydantic-settings, SQLAlchemy 2, the DB driver ('DB connection'), Alembic, argon2-cffi, httpx, uvicorn, and ruff and mypy for development). Write the actual package names and versions in the report (the PM copies them into the ADR)
  - Settings: `common/config.py` reads the repository root `../.env` with pydantic-settings (key names exactly as in `.env.example`). Do not read `os.environ` directly in code
  - Common code (`common/`): `CamelModel`, `ApiResponse`, `ErrorBody`, `FieldError`, `PageResponse`, `CursorPageResponse`, `ErrorCode`, `CommonErrorCode` (including `CSRF_INVALID`), `BusinessError`, exception handlers, `common/db.py` (engine, `async_sessionmaker`, `get_session`; connection settings per 'DB connection'), time utilities, the time column type (the time type mapping in 'DB connection') and UTC serialization, the timestamp mixin, structured logging
  - Default security setup (`auth/`): the ADR's authentication method, session, CSRF and the `current_user` dependency ("Validation, security and logging"). For server sessions, hand the session table design (session ID hash, user, expiry time, created and last-access times) to the dba. Do not open CORS
  - Health check `GET /api/health` (public, `ApiResponse.ok`)
  - Alembic initialization: make `migrations/env.py` read the ORM metadata and `../.env`
  - Definition of done: static checks pass, `uv run python -c "import {app}.api_main"` succeeds. Write the startup command in the report as "unverified"
- **dba** (for server sessions): create the session table as the first revision (`0001_create_session.py`) as designed by be-api, and record it in `docs/db/_project.md`. It is a table we design directly, not a library schema, so follow the DB rule skill 'DDL rules' for the DDL. There is no SmokeTest at this point, so extract the DDL that `op.create_table` will create with `uv run alembic upgrade head --sql` (prints only the SQL without connecting to the DB) and review it
- **be-reviewer**: the test dependency group, container and migration fixtures, the app client fixture, default security tests, `tests/test_smoke.py` ("Tests"). Definition of done: `uv run pytest` passes

## Layer responsibilities
| Layer | Does | Does not do |
|---|---|---|
| `api/{domain}/router.py` | Request validation (Pydantic), calls services and use cases, wraps responses | Business logic, returning ORM models, commit |
| `api/{domain}/schemas.py` | Request and response Pydantic models | Logic |
| `usecases/` | Composes multiple domain services, transaction boundaries, external integration, retries | Implementing single-domain rules |
| `domain/{domain}/service.py` | Single-domain business logic, transaction boundary (for a single domain) | HTTP handling, importing other domains |
| `domain/{domain}/repository.py` | Reads and writes | Business judgment, commit |
| `domain/{domain}/models.py` | State and state-transition methods | Presentation-layer concerns |
| `domain/{domain}/client.py` | Calls to external systems (this is the only place) | Business judgment |

- Routers do not return ORM models as is. Always convert to a response schema.
- For an API that uses only a single domain, the router may call the service directly.
- Put external adapters behind a Protocol interface and build a fake implementation alongside (the fake is for tests but lives in `src/`. Test code belongs to be-reviewer).
- Add type hints to every public function.
- Consolidate logic once it repeats 3 times. Duplication is tolerated up to 2 times. Do not create a Protocol for a service with only one implementation (external adapters are the exception).

## Common responses and exceptions
Same format as `frontend-common`.
```python
class ApiResponse(CamelModel, Generic[T]):
    success: bool
    data: T | None
    error: ErrorBody | None
class ErrorBody(CamelModel):  code: str; message: str; field_errors: list[FieldError]
class FieldError(CamelModel): field: str; reason: str
class PageResponse(CamelModel, Generic[T]):       content, page(0-based), size, total_elements, total_pages
class CursorPageResponse(CamelModel, Generic[T]): content, next_cursor (None means last)
```
- `CamelModel`: `alias_generator=to_camel`, `populate_by_name=True`. JSON is camelCase, Python is snake_case. Routers use `response_model` and `response_model_by_alias=True` (the default).
- Error codes: the `ErrorCode` enum (values hold http_status, code, message). Common ones are `CommonErrorCode` in `common/errors.py` (`INVALID_INPUT`, `UNAUTHORIZED`, `FORBIDDEN`, `CSRF_INVALID`, `NOT_FOUND`, `CONFLICT`, `INTERNAL_ERROR`); domain ones are `{DOMAIN}_{NNN}` in `domain/{domain}/errors.py`. **Use only the codes and HTTP statuses defined in `docs/api/{feature}.yaml`.** If you need a code that is not in the spec, raise it as "Decisions needed".
- Unify exceptions on a single `BusinessError(code: ErrorCode)`. Do not create per-domain exception classes.
- The exception handlers (`common/exception_handlers.py`) convert every failure into its HTTP status + the `ApiResponse` failure format:
  - `BusinessError` → the status of that code
  - `RequestValidationError` → 400 `INVALID_INPUT` + `fieldErrors`
  - Starlette `HTTPException` (404, 405, 413, etc.) → that status; the code is `HTTP_{status}` or a common code
  - SQLAlchemy `IntegrityError` (unique violation) → 409 `CONFLICT`. If it has business meaning, catch it in the service and rethrow it as a domain code
  - SQLAlchemy `StaleDataError` (optimistic lock) → 409 `CONFLICT`
  - Any other `Exception` → 500 `INTERNAL_ERROR`. Do not put internal messages or stack traces in the response
- Router prefix is `/api`; do not set a root_path or context path on the app.
- OpenAPI schema name = Pydantic model name = frontend type name. Compare the `/openapi.json` that FastAPI generates against `docs/api/{feature}.yaml` (the spec is the reference).
- Timestamps: response fields are aware UTC `datetime`, and the serialized result must end in `Z` (one common serializer). Request timestamps are also accepted only with an offset and converted to UTC before storing.
- Do not swallow exceptions with try/except. If you catch one, log it and either convert it to `BusinessError` or rethrow.

## Queries and DB access
- One `async_sessionmaker` in `common/db.py` for the engine and sessions. One session per request (`Depends(get_session)`).
- The default is composing SQLAlchemy `select()`. Build optional search conditions by adding `where()` only when the condition is present. Write statistics and DB-specific queries with `text()` + bind parameters.
- Receive read-only results as a dataclass or Pydantic model (do not pass ORM models to the presentation layer).
- List queries use `PageResponse` (offset, separate total-count query) or `CursorPageResponse` (sort-key based). List APIs are always paginated.
- Bulk loads use the dialect insert and bulk-load method from 'DB connection', not single ORM adds.
- Forbidden: concatenating SQL or sort columns with strings or f-strings (pick sort columns from an allow list), combining input into `text()`, applying functions to indexed columns, leading-`%` LIKE, comparisons across different types.
- Authorization: put the owner condition in the query when reading or changing data (do not stop at comparing after the fetch).

## Entities and models
- ORM models use the SQLAlchemy 2 style (`Mapped[...]`, `mapped_column`) and must match the dba migrations exactly. Verify with the SmokeTest's metadata comparison.
- Do not create migrations yourself with `alembic revision --autogenerate` just because you changed a model (that is the dba's job).
- The common columns `created_at` and `updated_at` (DB type and default per `{{DB}}` 'DDL rules'; on update, set to UTC in the application) use a single timestamp mixin in `common/`.
- Time columns use the time type mapping in 'DB connection'; money uses `Numeric(p, s)` + `Decimal`; enum-like values use `varchar` (if SQLAlchemy `Enum`, `native_enum=False`). Strings use `String(n)` with the length from `docs/db/` (a `String` without length fails DDL on MySQL and also breaks the SmokeTest comparison).
- Relationships default to `lazy="raise"` ("Performance").
- State transitions happen in one place only: a model method or a service function. Do not change state fields directly anywhere else.
- Models that need optimistic locking get a `version_id_col`.

## Migrations
- Tool: Alembic. Location `backend/migrations/versions/`.
- File name `{NNNN}_{description}.py` (description in English snake_case). `{NNNN}` is the highest number in the folder just before writing + 1, and set `revision` to the same 4-digit number so the order is easy to read. `down_revision` is the previous revision.
- Write SQL directly with `op.execute()` or use `op.create_table`. Treat autogenerate output as reference only and do not commit it as is (review by hand).
- DDL: follow `{{DB}}` 'DDL rules'. For per-DB transaction and locking cautions, see the Migration cautions column in 'DB connection'.
- Rollback: implement `downgrade()` in every revision and summarize it in `docs/db/{feature}.md` too. Verify with `uv run alembic downgrade -1`.
- The session table (for server sessions) is the first revision ("Skeleton").
- Execution plan: check on a local DB as in `{{DB}}` 'Execution plan'. If there is too little data to be meaningful, mark it "static analysis".
- Apply check: `uv run pytest tests/test_smoke.py` (full migration on a fresh DB).

## Transactions and concurrency
- **The transaction boundary is the service or use case function** (`async with session.begin():`). Do not commit in routers or repositories.
- Do not make external HTTP calls inside a transaction.
- Update denormalized columns in the same transaction as the source, and funnel the update path into one function.
- For every feature, find the points that break under concurrent requests, double clicks or retries (balance or quantity deduction, duplicate creation, state transitions, count increments and decrements). Responses:
  - Duplicate creation: unique constraint (`IntegrityError` → 409)
  - Increment or decrement: atomic UPDATE `update(Model).where(...).values(cnt=Model.cnt + 1)`. After that, `refresh` or re-query objects in the same session (values read earlier are stale). Note it in the function comment and the report
  - Pessimistic lock: `select(...).with_for_update()`. When locking multiple rows or domains together, keep the lock order consistent
  - Optimistic lock: `version_id_col` (`StaleDataError` → 409)
  - Deadlock and serialization failure: re-run the whole transaction. A single retry decorator in `common/` wraps the outside of `async with session.begin():` (the service or use case function), retries up to 3 times, and if it still fails returns 409 `CONFLICT`. The errors to retry are in the Locking and retry column of 'DB connection'. Do not retry inside a transaction
  - Irreversible external calls: `Idempotency-Key`. Build it once in `common/` and reuse it (the key storage table is designed by the dba), and do key claiming and lookup in a separate transaction from the business transaction
- Forbidden: read-compute-write, check-then-act, and guarding shared DB state with an application memory lock (`asyncio.Lock`, `threading.Lock`) (useless with multiple processes).
- For work that must not run in multiple background workers, let only one run using a DB advisory lock (`{{DB}}` 'Concurrency and locking'; connection and transaction scope per the Locking and retry column of 'DB connection'). See that section for the default isolation level and lock behavior too.
- External integration: clients set explicit timeouts, and retries use exponential backoff only for idempotent requests. For irreversible requests (payment, order creation, etc.), if the result is unknown do not resend; confirm by lookup.
- Write a `Contention point | Failure scenario | Response` table in the report.

## Performance
- No N+1: default relationships to `lazy="raise"` and state `selectinload`/`joinedload` explicitly for each query. Use `selectinload` for collections (collection `joinedload` + pagination inflates rows and breaks paging).
- Do not make blocking calls in async code (`requests`, `time.sleep`, sync DB drivers, heavy CPU work). Use `httpx.AsyncClient` for HTTP and `asyncio.to_thread` or a separate process for heavy work.
- Check the indexes for query conditions and sort columns in `docs/db/{feature}.md`, and if they are missing, pass them to the dba as a request.
- Bulk loads use the method from 'DB connection' ("Queries and DB access").

## Validation, security and logging
- Input validation: request schemas (Pydantic field constraints). Business validation in services. Validate external responses with Pydantic too, then convert to domain values.
- Authentication (server session by default): DB session table + cookie (`HttpOnly`, `Secure` (turned off by config for local http), `SameSite=Lax`, path `/`). The session ID is at least `secrets.token_urlsafe(32)` and is stored in the DB as a hash. Expiry is sliding. Passwords are stored only as argon2 hashes.
- CSRF: double submit. POST, PUT, PATCH and DELETE are processed only if the `XSRF-TOKEN` cookie (readable by JS, path `/`) matches the `X-XSRF-TOKEN` header (constant-time comparison, `secrets.compare_digest`). Failure is 403 `CSRF_INVALID`; unauthenticated is 401 `UNAUTHORIZED`. The token is reissued at login and logout, and `GET /api/auth/me` sends down the token cookie (when not logged in, 200 with `data: null`).
- Authorization: authentication is checked through a single dependency (`Depends(current_user)`). The default is authentication required, and public paths (`/api/health`, login and sign-up, `/api/auth/me`, etc.) are opened only explicitly. Own data only: put the owner condition in the query. It is a same-origin setup, so do not open CORS. HTML security headers such as CSP belong to infra (reverse proxy).
- Login implementation order (owners: router, session and CSRF are be-api; member lookup, sign-up rules and hash storage are be-domain's member service):
  1. Find the account through the member service and verify the password with argon2. Failure is 401, and do not distinguish "no such ID" from "wrong password"
  2. If an existing session exists, delete it from the DB and issue a new session ID (prevents session fixation)
  3. Store the session ID hash, user and expiry time in the session table and set the cookie
  4. Issue a new `XSRF-TOKEN`
  - Logout: delete the session from the DB, expire the cookie, reissue `XSRF-TOKEN`, and respond in `ApiResponse` format
- Secrets: read only from settings (`config.py`, `.env`) and never leave them in code, DB, logs or responses. Do not commit `.env`.
- Personal data: put only the fields the screen needs in responses, and mask as the spec says.
- Logging: standard `logging` + structured (JSON) format. No `print`. Do not log passwords, tokens, session IDs, API keys or personal data.
- Dependency vulnerabilities: extract versions with `uv tree` and check a vulnerability DB. If there is no tool like `pip-audit`, raise adopting one as "Decisions needed".

## Tests
- Tooling: pytest + pytest-asyncio (`asyncio_mode = "auto"`, `asyncio_default_fixture_loop_scope = "session"`, `asyncio_default_test_loop_scope = "session"`: session-scoped container and engine fixtures and the tests must share the same event loop to avoid the "attached to a different loop" error), httpx `AsyncClient` + `ASGITransport` to call the API, pytest-cov for coverage. Location `backend/tests/` (`conftest.py`, fixtures). Dependencies via `uv add --group test ...`.
- DB: apply the full Alembic migration to one session-scoped testcontainers container (the module from 'DB connection', image the same as `{{DB}}` 'Local and test environment'). Do not use embedded or SQLite DBs. Isolate each test with a transaction rollback or table cleanup.
- Integration tests (real app + real DB) are the default. Replace dependencies with `app.dependency_overrides`, external HTTP with respx, and external adapters with fake implementations. Tests do not call real external services (if needed, mark with `@pytest.mark.external` and exclude from the default run).
- By layer: domain rules, boundary values and exceptions get service and pure-logic unit tests; the API gets request validation, response format, the spec's error codes and HTTP statuses, and whether response timestamps end in `Z`. For dynamic conditions in repositories, test no conditions, one at a time, and all present separately.
- **SmokeTest** (`tests/test_smoke.py`, Step 0): full migration on a fresh DB → compare ORM metadata with the actual schema (no differences) → `GET /api/health` 200. Implementers and the dba run this test to check the schema.
- Default security tests: POST without a token → 403 `CSRF_INVALID`; unauthenticated POST with a token after receiving the cookie → 401; both in ApiResponse format. Authorization (denying access to another user's data) and CSRF use integration tests with the real dependencies applied, and at least one state-changing request is verified with the real flow (GET to receive the `XSRF-TOKEN` cookie → POST with it in the header).
- Concurrency: for every contention point, send concurrent requests with `asyncio.gather` and verify the final state (no negatives, only 1 created, 1 transition). Do not use rollback isolation; commit the fixtures and clean them up yourself when the test ends.
- For idempotency-key APIs, send twice with the same key and verify it is processed once and the same response comes back.
- If Docker is missing and containers cannot start, do not treat it as a test failure; report it as "blocked".
- Test names may describe the behavior in plain words: `test_rejects_the_order_when_stock_is_insufficient`.

## Review checklist
Severity follows `docs/rules/review.md`; in this stack, check the following.
- **Blocker**
  - Input reaches SQL or a sort column built with `text()`, f-strings or string concatenation (injection)
  - Naive datetime (`datetime.now()`, `datetime.utcnow()`, a time column that does not use the time type mapping in 'DB connection'), response timestamps that do not end in `Z`
  - Computing money, quantities or ratios with float
  - No response at a contention point, or read-modify-write, check-then-act or a memory lock on shared-value writes
  - Continuing to judge or save with a previously read object's values after an atomic UPDATE
  - Reads or changes without an owner condition (permission bypass), logging or exposing sensitive data in responses
- **Major**
  - Relationship loading not stated, `lazy="raise"` missing (N+1)
  - Transaction boundary somewhere other than a service or use case (commit in a router or repository), external calls inside a transaction
  - Blocking calls inside async functions
  - Idempotency-key claiming and lookup not separated from the business transaction
  - Deadlocks and serialization failures (the retry targets in 'DB connection') not retried, or retried inside a transaction
  - Swallowed exceptions, error codes or HTTP statuses not in the spec
  - Queries that do not use the indexes in `docs/db/`, model and migration mismatch
  - Direct `os.environ` reads, `print`
- **Slop** (this stack's form of `docs/rules/review.md` "Slop check", Major): a `Protocol` or `ABC` with only one implementation that is not an external adapter, intermediate models or conversion functions that just copy schema fields, `except Exception` wrapped around every function, utilities or added dependencies for things the standard library can do, unused functions and imports

## Deployment
- `backend/Dockerfile`: `TZ=UTC`, install with `uv sync --frozen --no-dev`, run `uvicorn {app}.api_main:app` (if there are workers or batches, use the `worker_main.py` and `cli.py` entry points separately).
- CI command: `cd backend && uv sync --frozen && uv run ruff check && uv run ruff format --check && uv run mypy src && uv run pytest` (a Docker runner where testcontainers runs).
- Deployment order: apply `uv run alembic upgrade head` before deploying and verify the `downgrade` path of each revision. Then replace the app and check `GET /api/health`.
- Cleaning up test and E2E data deletes only the business data the tests created. Do not touch `alembic_version` or the session table.

## Definition of done
- **Implementer (be-api, be-domain)** — do not write test code
  - [ ] `cd backend && uv run ruff check && uv run ruff format --check && uv run mypy src` passes
  - [ ] If models or migrations changed, `uv run pytest tests/test_smoke.py` passes (needs Docker. Run existing tests only. Do not keep a server running for long)
  - [ ] If reworked after a review rejection, confirm the failing tests named in the review pass with `uv run pytest tests/{path} -k '...'` (do not fix test code)
  - [ ] No direct ORM model returns, relationship loading stated (N+1 checked)
  - [ ] Race condition review of write features done (contention points and responses, or not applicable with the reason)
  - [ ] If there are new ErrorCodes or APIs, state them in the change notes
- **Reviewer (be-reviewer)**
  - [ ] All of `uv run pytest` passes (including existing tests)
  - [ ] A concurrency test for every contention point
  - [ ] Record the numbers of the acceptance criteria covered
- **be-api skeleton (0-3)**: the implementer static checks above pass, `uv run python -c "import {app}.api_main"` succeeds. The PM checks the real startup, proxy and CSRF flow in 0-6, and the SmokeTest in 0-4 verifies the schema
- **dba design mode**
  - [ ] Confirm with `uv run pytest tests/test_smoke.py` that the full migration applies to a fresh DB without errors. A metadata comparison mismatch with existing models is something be-domain aligns in Step 4, so write the failure details in the report and count it as done. If Docker is missing, "blocked" with the reason
