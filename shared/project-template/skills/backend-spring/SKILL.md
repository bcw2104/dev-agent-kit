---
name: backend-spring
description: Spring Boot 4.1 + JPA/QueryDSL/MyBatis + Flyway backend. Recommended: business systems with complex transactions and domain rules, long-term maintenance, Java teams.
---

# Spring backend rules

Backend code follows the rules below. If a rule conflicts with existing code, check the existing code style first and report the mismatch in the work result. Confirmed versions, DB and auth method follow `docs/rules/stack.md`.

## Default decisions

| Item | Default |
|---|---|
| Language and framework | Java 21, **Spring Boot 4.1.x** (pin down to the patch version. Spring Framework 7, Spring Security 7, Hibernate 7, Jackson 3, Testcontainers 2), Gradle |
| Data access | Spring Data JPA, **QueryDSL** (the OpenFeign fork `io.github.openfeign.querydsl` that supports Hibernate 7; confirm the version by compiling in Step 0 and pin it), MyBatis |
| Migrations | Flyway (Boot 4's Flyway starter + the Flyway DB module from 'DB connection') |
| Project creation | Generate with Spring Initializr and record the actual dependency names in the ADR |
| Time | Store everything in UTC (JVM, JDBC, DB). Entities use `LocalDateTime` (UTC), **API responses use `OffsetDateTime` (UTC, ending in `Z`)** |
| Auth implementation | Spring Security. Choose by ADR between a server session (Spring Session JDBC; the dba migrates the session table) and a JWT in a cookie |
| CSRF | `csrf.spa()` ('Validation, security and logging') |
| Tests | JUnit 5, Mockito, Testcontainers (the test container module from 'DB connection') |

DB engine, version, charset and DB time type follow `{{DB}}` 'Default decisions'.

## Commands

Run everything from `backend/`. Integration tests (including SmokeTest) need Docker.

| Purpose | Command |
|---|---|
| Build and static checks (implementer) | `./gradlew build -x test` |
| SmokeTest | `./gradlew test --tests '*SmokeTest'` |
| A specific test | `./gradlew test --tests '...'` |
| All tests (reviewer) | `./gradlew test` |
| CI | `./gradlew build` |
| Local run | `./gradlew bootRun` (local profile by default, reads `../.env`, Flyway applies automatically) |
| Apply migrations | No separate command. Flyway applies them at startup, and SmokeTest applies all of them to a fresh container DB |
| Check Q-type generation | `./gradlew compileJava` |
| Dependency list | `./gradlew dependencies` |

## DB connection

Only the row for the DB this project chose stays in the table below (delete the other DB rows when creating the project). Do not combine with a DB that is not in the table.

| DB | Driver and Flyway module | Connection settings | Time type mapping | Testcontainers module | Session table schema | Notes |
|---|---|---|---|---|---|---|
| `db-mysql` | `com.mysql:mysql-connector-j` (runtime), `org.flywaydb:flyway-mysql` | `jdbc:mysql://{host}:3306/{db}?connectionTimeZone=UTC`. Hibernate auto-detects the dialect (do not set `hibernate.dialect`) | Entity `LocalDateTime` (UTC) ↔ `DATETIME(6)`. `hibernate.jdbc.time_zone: UTC`. Responses use `OffsetDateTime` | `org.testcontainers:testcontainers-mysql` (`MySQLContainer`; check the package against the BOM) | Use `org/springframework/session/jdbc/schema-mysql.sql` from the `spring-session-jdbc` jar as is. Tables `SPRING_SESSION`, `SPRING_SESSION_ATTRIBUTES`. It is a library schema, so the `db-mysql` 'DDL rules' do not apply (`CHAR(36)` `PRIMARY_ID`, times are epoch-millisecond `BIGINT`) | The JPA `jakarta.persistence.lock.timeout` hint is not honored (only NOWAIT works) |
| `db-postgresql` | `org.postgresql:postgresql` (runtime), `org.flywaydb:flyway-database-postgresql` | `jdbc:postgresql://{host}:5432/{db}`. Hibernate auto-detects the dialect. If the JVM is UTC, the driver sets the session `TimeZone` to UTC | Entity `LocalDateTime` (UTC) ↔ `timestamptz`. `hibernate.jdbc.time_zone: UTC` stores UTC values. Check with the Step 0 SmokeTest that `ddl-auto: validate` accepts the column type; if not, raise the mapping approach as "Decisions needed". Responses use `OffsetDateTime` | `org.testcontainers:testcontainers-postgresql` (`PostgreSQLContainer`; check the package against the BOM) | Use `org/springframework/session/jdbc/schema-postgresql.sql` from the `spring-session-jdbc` jar as is. Tables `spring_session`, `spring_session_attributes`. It is a library schema, so the `db-postgresql` 'DDL rules' do not apply (`CHAR(36)` `PRIMARY_ID`, times are epoch-millisecond `BIGINT`) | Do not trust the `lock.timeout` hint until a test confirms it is honored. Set the lock wait time per connection with `spring.datasource.hikari.connection-init-sql: SET lock_timeout = '3s'` (be-api; value in the ADR). Flyway: create `CREATE INDEX CONCURRENTLY` in a migration file containing only that statement (Flyway runs it outside a transaction automatically, and mixing it with other statements fails). Put `SET LOCAL lock_timeout = '3s';` before the DDL of migrations that run inside a transaction |

## Folder structure and ownership

Domain-based structure.

```
backend/src/main/java/com/{company}/{app}
├── {App}Application.java
├── global/
│   ├── config/                 # JPA Auditing, Security, Web, QuerydslConfig
│   ├── entity/                 # BaseTimeEntity
│   ├── exception/              # ErrorCode (interface), CommonErrorCode, BusinessException, GlobalExceptionHandler
│   ├── idempotency/            # Common Idempotency-Key handling (create it when needed; includes entity and repository)
│   ├── security/               # SecurityConfig, EntryPoint and AccessDeniedHandler, UserDetailsService adapter
│   └── response/               # ApiResponse, ErrorBody, FieldError, PageResponse, CursorPageResponse
└── domain/
    └── {domain}/               # e.g. member, post, order (domain name, not feature name)
        ├── controller/
        ├── application/        # Use cases that combine multiple domains
        ├── dto/                # request/, response/
        ├── service/            # Single-domain service
        ├── entity/
        ├── repository/         # JPA Repository, QueryDSL custom Repository (…Custom, …Impl)
        │   └── query/          # Query-only DTOs (JPA/QueryDSL projections, MyBatis results)
        ├── mapper/             # MyBatis Mapper interfaces (only when needed)
        └── exception/          # {Domain}ErrorCode
backend/src/main/resources
├── application.yml, application-{profile}.yml
├── db/migration/               # Flyway (Spring Boot default location)
└── mapper/{domain}/*.xml       # MyBatis XML
```

| Path | Owner |
|---|---|
| `backend/build.gradle`, `settings.gradle`, Gradle Wrapper (`gradlew`, `gradlew.bat`, `gradle/`), backend `.gitignore` | be-api (be-reviewer adds test dependencies `testImplementation` and `testRuntimeOnly` directly) |
| `backend/src/main/resources/application*.yml` | be-api |
| `{App}Application.java`, `global/` (common responses, exceptions, config, security, BaseTimeEntity, idempotency) | be-api. be-domain only reads; if `BaseTimeEntity`, `BusinessException` or `ErrorCode` is missing or must change, ask be-api |
| `domain/{domain}/controller/`, `dto/`, `application/` | be-api |
| `domain/{domain}/entity/`, `repository/` (including `query/`), `mapper/`, `service/`, `exception/` | be-domain |
| `backend/src/main/resources/mapper/` (MyBatis XML) | be-domain |
| `backend/src/main/resources/db/migration/` | dba |
| `backend/src/test/` (including test resources) | be-reviewer |
| `backend/Dockerfile`, `.dockerignore` | infra |

- Do not create a layer-based structure (top-level controller/, service/).
- **Calls between domains happen only in the Application layer.** A Service does not call another domain's Service or Repository.
- Put a use case that combines multiple domains in the `application/` of the **primary domain** (the one whose state changes). Example: placing an order that deducts stock goes in `domain/order/application/`.

## Skeleton

### be-api (0-3)
- **Generate with Spring Initializr (start.spring.io)**: the confirmed Spring Boot 4.1.x, Java 21, Gradle. Dependencies: Spring Web (MVC), Validation, Spring Data JPA, MyBatis Framework, Flyway Migration, the DB driver ('DB connection'), Spring Security, Lombok, Testcontainers. Add Spring Session JDBC for the server session approach. Write the actual generated dependency names in the report (the PM moves them into ADR 0001)
  - Boot 4 split starters by technology (Flyway is auto-configured only with the Flyway starter, and test slices also have per-technology test starters). Base dependency names on the Initializr output and do not write them from memory
  - If the Flyway DB module from 'DB connection' is missing, add it
  - **QueryDSL** (not in Initializr, so add it by hand): instead of the original `com.querydsl` 5.x, use the JPA module and annotation processor (APT) of the OpenFeign fork `io.github.openfeign.querydsl`. Pick a version that matches Hibernate 7, confirm with `./gradlew compileJava` that a Q-type is generated and compiles for one entity, then pin it in `build.gradle` and write it in the report (the PM moves it into the ADR)
- `build.gradle`: `jvmArgs '-Duser.timezone=UTC'` on the `bootRun` and `test` tasks (do not set the JVM default time zone in `main()`)
- `application.yml`
  - `spring.profiles.default: local`, profiles are local and prod (the test profile belongs to be-reviewer)
  - `spring.config.import: optional:file:../.env[.properties]` (the `.env` at the repository root; Spring Boot does not read `.env` automatically), DB connection uses the key names from `.env.example`, URL format in 'DB connection'
  - `spring.jpa.hibernate.ddl-auto: validate`, `spring.jpa.properties.hibernate.jdbc.time_zone: UTC`, `spring.jpa.properties.hibernate.default_batch_fetch_size: 100`
  - MyBatis: `mybatis.mapper-locations: classpath:mapper/**/*.xml`, `mybatis.configuration.map-underscore-to-camel-case: true`
  - Flyway default location (`classpath:db/migration`), no servlet context-path ('Validation, security and logging' CSRF)
  - For the server session approach, `spring.session.jdbc.initialize-schema: never` (the table comes from the dba migration)
- `global/`: all types from 'Common responses and exceptions' (`CommonErrorCode` with `UNAUTHORIZED`, `FORBIDDEN`, `CSRF_INVALID`, `CONFLICT`, etc.), `BaseTimeEntity`, `@EnableJpaAuditing` + a UTC-based `DateTimeProvider`, `QuerydslConfig` (`JPAQueryFactory` bean)
- Security ('Validation, security and logging'): the ADR's auth method, a `PasswordEncoder` bean, `csrf(csrf -> csrf.spa())`, an `AuthenticationEntryPoint` (401) and `AccessDeniedHandler` (403; CSRF failures use `CSRF_INVALID`) that respond in `ApiResponse` format, authorization defaults (authentication required; `permitAll` only for `/api/health`, `/api/auth/me`, login and signup). Keep `/api/auth/me` as `permitAll` from 0-3: before the auth feature exists there is no handler and it returns 404, and the frontend treats this 401 or 404 as not logged in. The setup is same-origin, so CORS is not opened
- Health check: `GET /api/health` (`permitAll`, `ApiResponse.ok`). Do not use an actuator path

### dba (0-3, server sessions only)
- Copy the session table schema (library SQL) from 'DB connection' as is into `V1__create_spring_session.sql`. It is a library schema, so the 'DDL rules' do not apply

### be-reviewer (0-4)
- Test dependencies: add only the test starters missing from the dependencies be-api created with Initializr, and write the actual names in the report
- The container `@TestConfiguration` from 'Tests', a common base class for integration tests, basic security tests, `src/test/resources/application-test.yml` (only what is needed), SmokeTest

## Layer responsibilities

| Layer | Does | Does not |
|---|---|---|
| Controller | Request validation (@Valid), calls Application or Service, wraps the response | Business logic, returning an Entity |
| Application | Combines multiple domain services, transaction boundaries, external integration, retries | Implementing single-domain rules |
| Service | Single-domain business logic | HTTP handling, calling other domains |
| Repository/Mapper | Data access | Business decisions |
| Entity | State and domain behavior | Presentation-layer concerns |

- A Controller never returns an Entity. Always a Response DTO.
- DTOs are Java `record` by default. Convert Entity → DTO with the static factory `XxxResponse.from(entity)`.
- An API that uses only one domain may have the Controller call the Service directly.
- Consolidate when the same logic repeats 3 times. Up to 2 times, duplication is allowed (prevents premature abstraction).
- Do not create an interface (XxxService + XxxServiceImpl) for a Service with a single implementation.

## Common responses and exceptions

```java
public record ApiResponse<T>(boolean success, T data, ErrorBody error) {
    public static <T> ApiResponse<T> ok(T data) { return new ApiResponse<>(true, data, null); }
    public static ApiResponse<Void> fail(ErrorCode code) { return fail(code, List.of()); }
    public static ApiResponse<Void> fail(ErrorCode code, List<FieldError> fieldErrors) {
        return new ApiResponse<>(false, null, ErrorBody.of(code, fieldErrors));
    }
}
public record ErrorBody(String code, String message, List<FieldError> fieldErrors) { ... }
public record FieldError(String field, String reason) {}
// PageResponse<T>(content, page, size, totalElements, totalPages), CursorPageResponse<T>(content, nextCursor) — 'Performance'

public interface ErrorCode { HttpStatus status(); String code(); String message(); }
public enum CommonErrorCode implements ErrorCode { INVALID_INPUT, UNAUTHORIZED, FORBIDDEN, CSRF_INVALID, NOT_FOUND, CONFLICT, INTERNAL_ERROR ... }  // global, be-api
public enum OrderErrorCode implements ErrorCode { ORDER_001, ... }                                                                            // domain/order/exception, be-domain
```

- Use a single exception, `BusinessException(ErrorCode)`. Do not create per-domain exception classes.
- Error code format is `{DOMAIN}_{NNN}` (e.g. `ORDER_001`). **Use the code and HTTP status defined in the API spec (`docs/api/{feature}.yaml`).** If you need a code that is not in the spec, raise it as "Decisions needed".
- **Send failure responses with the ErrorCode's HTTP status code**, and the body is in `ApiResponse.fail(...)` format. Success is 2xx + `success: true`.
- `GlobalExceptionHandler` is a `@RestControllerAdvice` that **extends `ResponseEntityExceptionHandler`**. The parent handles standard Spring MVC exceptions (malformed JSON, missing parameters or headers, type mismatch, 404, 405, 406, 413, 415, etc.) with proper status codes, so do not list them one by one. Override `handleExceptionInternal` to wrap every response in `ApiResponse.fail` format, and fill `fieldErrors` for validation failures (`MethodArgumentNotValidException`, `HandlerMethodValidationException`).
- Exceptions handled directly on top of that (each as its own `@ExceptionHandler` so the more specific ones are caught before the catch-all):
  - `BusinessException` → the status of its ErrorCode
  - `ConstraintViolationException` → 400 + `fieldErrors`
  - `AuthenticationException` → 401, `AccessDeniedException` → 403 (so a login failure inside a controller or a `@PreAuthorize` denial does not become 500)
  - `OptimisticLockingFailureException` → 409 (`CommonErrorCode.CONFLICT`)
  - `PessimisticLockingFailureException` (subtypes such as `CannotAcquireLockException`. Spring converts DB error codes for lock wait timeout, deadlock and serialization failure into this family. Codes are in `{{DB}}` 'Concurrency and locking') → 409 (`CommonErrorCode.CONFLICT`). Automatic retry follows the retry rule in 'Transactions and concurrency' as is (Application layer, outside the transaction)
  - `DataIntegrityViolationException` → 409. However, convert a unique violation that has business meaning into a domain ErrorCode in the service and throw that ('Transactions and concurrency')
  - Any other `Exception` → 500. Do not put internal messages or stack traces in the response
- **Exceptions raised in Spring Security filters do not pass through `@RestControllerAdvice`.** Register an `AuthenticationEntryPoint` (401, `UNAUTHORIZED`) and an `AccessDeniedHandler` (403) so they respond in the same format. The `AccessDeniedHandler` distinguishes a CSRF failure (`CsrfException`) with the `CSRF_INVALID` code (this is the basis for the frontend to fetch a token again and retry).
- Do not swallow exceptions with try-catch. If you catch one, log it and convert it to a BusinessException.
- **Time serialization**: time fields in Response DTOs are `OffsetDateTime`: `entity.getCreatedAt().atOffset(ZoneOffset.UTC)`. Emitting `LocalDateTime` as is drops the offset from the JSON (`2026-11-19T01:00:00`) and the browser misreads it as local time. Also accept times in request DTOs as `OffsetDateTime` and convert to UTC before storing.
- Jackson 3 packages are `tools.jackson.*` (the annotation package `com.fasterxml.jackson.annotation` is unchanged).

## Queries and DB access

Choose from the top. If there is no reason to use a lower one, use the upper one. be-domain writes MyBatis XML, QueryDSL and complex JPA queries, and the dba reviews their performance.

| Approach | Use for | Do not use for |
|---|---|---|
| **Spring Data JPA** (method-name queries, simple `@Query`) | Single-row lookups, simple lookups with fixed conditions, create, update and delete, writes with domain logic, atomic UPDATE (`@Modifying @Query`, 'Transactions and concurrency'). **Default** | Searches where conditions are attached optionally |
| **QueryDSL** | List and search queries where conditions are attached optionally, join queries that follow entity associations, query-only DTO projections. **Query only** | Writes (including bulk update and delete), statistics and report SQL |
| **MyBatis** | Queries that need hand-tuned SQL such as statistics and reports, DB-specific features such as window functions, large batches | Simple CRUD, queries an entity can handle |

- Do not mix approaches for **writes** to the same table. Do writes only with JPA (prevents persistence-context mismatch). Reads may use different approaches even on the same table.
- Receive query results as query-only DTOs (`repository/query/`), not Entities (using Entities directly risks N+1 and dirty-checking problems).
- Do not use `${}` in MyBatis XML (if unavoidable, such as a sort column, use it only after whitelist validation). Always `#{}`.
- Do not build native query strings from user input. Do not use a sort column straight from input.

### QueryDSL
- **Q-types**: generated under `build/` at build time by the annotation processor (APT). Do not commit them and do not edit them by hand.
- **Structure** (per domain):
  ```
  repository/
  ├── OrderRepository.java              # extends JpaRepository<Order, Long>, OrderRepositoryCustom
  ├── OrderRepositoryCustom.java        # Declares QueryDSL query methods
  ├── OrderRepositoryImpl.java          # Implementation (the name must be {Repository}Impl. Spring Data finds it by this suffix)
  └── query/OrderSummaryDto.java        # Query-only DTO
  ```
- **Dynamic conditions**: for each condition, make a private method that returns a `BooleanExpression`, and return `null` when there is no value. `where(a(), b(), c())` ignores `null`. Do not concatenate condition strings directly.
- **Projection**: fill DTOs with `Projections.constructor(...)`. Do not bind DTOs to QueryDSL with `@QueryProjection` (DTOs are also used in other layers).
- **Paging**: content with `offset/limit` + `fetch()`, count with a separate `select(count)` query, and run the count query only when needed via `PageableExecutionUtils.getPage(...)`. Do not use the deprecated `fetchResults()` and `fetchCount()`. Convert the result to the common `PageResponse`.
- **Joins**: follow the N+1 rules in 'Performance' as is. No collection `fetchJoin()` + paging.
- **String templates**: do not concatenate user input into `Expressions.stringTemplate` or `numberTemplate`. Always pass values as parameters (`{0}`) (injection prevention).
- **For dba review**: for a query with dynamic conditions the actual SQL differs by condition combination, so write the SQL of representative combinations (no conditions, commonly used combinations) in the report.

## Entities and models

- No `@Setter`. Change state through meaningful methods (`member.changeNickname(...)`).
- `@NoArgsConstructor(access = AccessLevel.PROTECTED)` + a static factory or @Builder (on the constructor only).
- All associations use `fetch = FetchType.LAZY`. Always change the default EAGER of `@ManyToOne`.
- Inherit common time columns from `global/entity/BaseTimeEntity` (@MappedSuperclass, createdAt/updatedAt, Auditing).
- Time fields are UTC-based `LocalDateTime`, and the DB column type follows the time type mapping in 'DB connection'. Convert to `OffsetDateTime` (UTC) when exposing through the API ('Common responses and exceptions').
- Pinning UTC: the JVM time zone comes from the `build.gradle` jvmArgs ('Skeleton') and the production Dockerfile ('Deployment'), and JDBC from `hibernate.jdbc.time_zone: UTC`. Register a UTC-based `DateTimeProvider` for Auditing so time does not drift even when run from an IDE.
- Enum columns use `@Enumerated(EnumType.STRING)` + a string column in the DB (`{{DB}}` 'DDL rules'). If `validate` fails, compare the column definition (length) with the dba document.
- PK is `@Id @GeneratedValue(strategy = GenerationType.IDENTITY)` (matches the auto-increment or IDENTITY PK in the DDL rules). IDENTITY disables Hibernate's JDBC batch INSERT (INSERTs go out one at a time even if you set `hibernate.jdbc.batch_size`). If bulk INSERT performance is needed, raise the approach as "Decisions needed".
- The dba manages the schema with Flyway migrations. `ddl-auto` is `validate`.

## Migrations

- **Tool and location**: Flyway; create files only in `backend/src/main/resources/db/migration/`.
- **File name**: `V{n}__{description}.sql`. `{n}` is the highest number in the folder just before writing + 1, and description is English snake_case. The Step 0 session table is `V1__create_spring_session.sql`.
- **DDL**: follow `{{DB}}` 'DDL rules' (match string columns for enum-like values to JPA `EnumType.STRING`)
- **Rollback**: write a rollback SQL for each migration in `docs/db/{feature}.md`.
- **Execution plan**: check it on the local DB as in `{{DB}}` 'Execution plan'.
- **Verify application**: with SmokeTest, check that the full migration applies to a fresh DB and matches the entities under `validate` ('Commands').

## Transactions and concurrency

- Put `@Transactional(readOnly = true)` on Service classes and `@Transactional` only on write methods. Do not do long-running work such as external API calls inside a transaction.

**Every write feature must be reviewed for "what if the same request arrives twice at the same time?"** Assume multiple servers and requests handled concurrently by multiple threads.

- **Example contention points**: deducting stock, balance, points or coupon quantity; claiming a seat or reservation; duplicate signup, duplicate application, duplicate payment; state transitions (payment pending → paid); counts such as views and likes
- **Forbidden patterns**
  - Check-then-act: running `if (!exists(email)) save(...)` or `if (stock >= qty) stock -= qty` without a lock
  - Read-modify-write: incrementing or decrementing a shared value by reading an entity, changing it and saving through dirty checking (causes lost updates)
  - `synchronized`, in-JVM locks: useless with multiple servers
- **Countermeasures** (consider from the top)
  1. **DB unique constraint**: block duplicate signup and duplicate application with a UNIQUE constraint. A prior lookup is only for a friendly message, not a defense
     - `save()` may defer the INSERT until commit, so the service cannot catch the violation. To convert the violation into a domain error, use `saveAndFlush()`, catch `DataIntegrityViolationException` and throw a `BusinessException` (after catching, do not continue other work in the same transaction)
  2. **Atomic UPDATE**: `UPDATE product SET stock = stock - :qty WHERE id = :id AND stock >= :qty`, then treat 0 affected rows as failure. Counts too: `SET cnt = cnt + 1`
     - Write it as `@Modifying(flushAutomatically = true, clearAutomatically = true) @Query`. With only `clearAutomatically`, changes to other entities not yet flushed are lost
     - `clearAutomatically` clears the persistence context, so **every entity loaded before it becomes detached.** Changing those entities afterwards is not saved. Make the atomic UPDATE the last write of the use case, or reload the entity you will change after running it. Note this in the method comment and the report
  3. **Conditional state transition**: put the previous state in the condition, as in `UPDATE orders SET status = 'PAID' WHERE id = :id AND status = 'PENDING'`, and judge success by the affected row count
  4. **Optimistic lock** (`@Version`): for edits where conflicts are rare (post and profile edits). On conflict, the default is to respond 409 "try again". If automatic retry is needed, retry up to 3 times **in the Application layer, outside the transaction**, in a new transaction (retrying inside the same transaction is useless)
  5. **Pessimistic lock** (`@Lock(PESSIMISTIC_WRITE)`, `SELECT ... FOR UPDATE`): when conflicts are frequent and complex validation is needed. Always lock in the same order (e.g. ascending id) to prevent deadlocks, and keep transactions short
     - Lock wait timeout and deadlock are 409, and automatic retry follows the same rule as item 4 (Application layer, outside the transaction, up to 3 times) ('Common responses and exceptions')
     - Set the lock wait time with the DB setting in `{{DB}}` 'Concurrency and locking' (how to configure it per connection is in the Notes column of 'DB connection'). For whether the JPA `jakarta.persistence.lock.timeout` hint is honored, see the Notes column of 'DB connection'. Do not report it as configured when you only added the hint
  6. **Idempotency key**: use only for requests whose duplicates cannot be blocked by a business key or unique constraint. The targets are requests with irreversible side effects, such as payments and calls to external systems. Do not use it for create requests such as signup and application that a unique constraint can block. Return the first request's result to a second request with the same key (defined in the API spec). Build the common handling once in `global/idempotency/` and reuse it (the key storage table is designed by the dba)
     - **Claiming the key and looking up the stored response happen in a different transaction from the business transaction** (before the business transaction starts, or in `REQUIRES_NEW`). If you catch a unique violation inside the business transaction and return the stored response, that transaction is already rollback-only, so `UnexpectedRollbackException` (500) occurs at commit
     - Flow: ① claim the key (in progress, record the expiry time, separate transaction) → ② business processing (business transaction) → ③ store the result (done, separate transaction). If the same key is in progress, return 409; if done, return the stored response. If the business step fails, delete the key to allow retry
     - If the server dies between ② and ③, the key stays "in progress". Treat an in-progress key past its expiry time (e.g. 10 minutes) as failed and allow it to be claimed again. For cases like payments where you must check whether processing actually happened, reconcile the result by querying the external system
  - Methods that need new infrastructure, such as a Redis distributed lock, cost money, so raise them as "Decisions needed"
- For the default isolation level and lock behavior (such as gap locks), see `{{DB}}` 'Concurrency and locking'

## Performance

- When a list query uses associated entities, always apply one of the following:
  - `fetch join` or `@EntityGraph` (up to a single collection)
  - `default_batch_fetch_size: 100` (`application.yml` in 'Skeleton')
- No collection fetch join + paging combination (causes in-memory paging).
- List APIs always paginate. `page` starts at 0. Respond with the common `PageResponse<T>` (`content`, `page`, `size`, `totalElements`, `totalPages`), or for the cursor approach `CursorPageResponse<T>` (`content`, `nextCursor`; `nextCursor: null` on the last page). Do not serialize Spring Data `Page` as is.
- Check with `docs/db/{feature}.md` that query condition and sort columns have indexes, and if not, include it in the work result as a request to the dba.

## Validation, security and logging

- Bean Validation on Request DTOs (@NotBlank, @Size, etc.). Business validation in the Service.
- Do not log passwords, tokens or personal data. In responses too, include only the personal data the screen needs, and mask it if necessary.
- HTML security headers such as CSP are set by the reverse proxy (infra). The backend handles CORS, cookie attributes, CSRF, and authentication and authorization.
- **CSRF (SPA approach)**: use Spring Security 7's `http.csrf(csrf -> csrf.spa())`. It sends down an `XSRF-TOKEN` cookie that JS can read and accepts the raw token in the `X-XSRF-TOKEN` header. Do not assemble `CookieCsrfTokenRepository` by hand (the default constructor is HttpOnly and the default request handler expects a masked token, so an SPA gets 403). Do not set the servlet context-path to `/api`; map controllers to `/api/**` (with a context-path the cookie path becomes `/api` and page JS cannot read it).
- **The CSRF token changes on login and logout.** So the frontend calls `GET /api/auth/me` at app start and after logout to receive a new token cookie (`frontend-common` 'API client, auth and errors'). `GET /api/auth/me` is `permitAll` and returns 200 with `data: null` when not logged in.
- Authorization: authentication is required by default, and only public paths (`/api/health`, `/api/auth/me`, login, signup, etc.) are `permitAll`. For access to another user's data, check the owner in the Service.

### Login implementation (JSON API)
- Ownership: security config, the `PasswordEncoder` bean, the `UserDetailsService` adapter (`global/security/`), and the login, logout and me controllers belong to be-api. The member entity, member lookup, signup rules and password hash storage (using the `PasswordEncoder` bean) belong to be-domain's member service.
- When logging in directly in a controller, follow all of the following steps in order. If any is missing, the next request becomes 401 or the app is open to session fixation attacks:
  1. `AuthenticationManager.authenticate(UsernamePasswordAuthenticationToken.unauthenticated(...))`
  2. Create a new `SecurityContext`, put the authentication in it and set it on the `SecurityContextHolderStrategy`
  3. `SecurityContextRepository.saveContext(context, request, response)` (since Spring Security 6 it is not saved automatically)
  4. `SessionAuthenticationStrategy.onAuthentication(...)` (changes the session ID, replaces the CSRF token)
- A wrong password raises `AuthenticationException` → 401 ('Common responses and exceptions'). Do not distinguish "no such user" from "wrong password" in the response.
- Logout uses Spring Security's `logout()` configuration, and the success response is also in `ApiResponse` format.

## Tests

- Boot 4 note: the packages of test slice annotations (`@DataJpaTest`, `@WebMvcTest`, `@AutoConfigureTestDatabase`, etc.) changed. Check imports against the actual classpath. There is no `@MockBean`; use `@MockitoBean`. Testcontainers 2 changed module artifact names and container class packages ('DB connection' test container module). Use the generated BOM as the basis.
- Integration tests **start the same image as `{{DB}}` 'Local and test environment' with Testcontainers**. Do not use an embedded DB such as H2.
  - **Define the container as a `@Bean @ServiceConnection` DB container in a `@TestConfiguration` class** that every integration test `@Import`s. If you put it in a static `@Container` field of a test class, the container stops when the class ends, but the cached Spring context is reused and the connection breaks in the next class
  - The container bean starts **once per Spring context**. Reduce context combinations: integration tests use one common base class, and do not create a different `@MockitoBean` combination per test. If many containers still start and it is slow or runs out of memory, switch to a singleton container (start once in a static initializer block) and write it in the report
  - `@DataJpaTest` and `@MybatisTest` cannot inherit the `@SpringBootTest` base class, so `@Import` the same `@TestConfiguration` and add `@AutoConfigureTestDatabase(replace = Replace.NONE)`. Without it, they try to swap in an embedded DB and fail. Slice tests do not read regular config classes, so also `@Import` the JPA Auditing config and `QuerydslConfig` (when using QueryDSL custom Repositories) (without Auditing, `created_at` becomes NULL and violates a constraint; without QuerydslConfig, there is no `JPAQueryFactory` bean and it fails)
  - Put test profile settings only in `src/test/resources/application-test.yml` (do not put a same-named file on the main side. With the same name, the test file hides the main file entirely)
  - Make the Flyway migrations apply to the test DB as they are (doubles as schema validation)
- **SmokeTest** (created in Step 0): apply the full migration to a fresh container DB + start the context with `ddl-auto: validate` + `/api/health` returns 200. The implementer and the dba run this test to confirm the schema and entities match.
- **Basic security tests** (Step 0): POST without a token → 403 `CSRF_INVALID` (ApiResponse format), unauthenticated POST with a token → 401 (ApiResponse format).
- Service and Application: verify core logic and orchestration flow with unit tests (Mockito) or integration tests.
- Repository/Mapper custom queries: verify queries with `@DataJpaTest` (including QueryDSL) / `@MybatisTest`. Verify QueryDSL dynamic conditions separately for no conditions, one at a time, and all present.
- Controller: `@WebMvcTest` for request validation, response format, error codes and HTTP status.
- **Authorization and CSRF**: "deny access to another user's data" and CSRF are meaningless in a `@WebMvcTest` that mocks the Service. Verify them with integration tests where the real security config applies. Verify at least one state-changing request through the real flow without `with(csrf())` (GET to receive the `XSRF-TOKEN` cookie → POST with it in the header).
- Verify that time fields in responses end with `Z` (UTC offset).
- For APIs with an idempotency key, send twice with the same key and verify it is processed once and the same response comes back.
- **Concurrency tests**: send N concurrent requests with `ExecutorService` + `CountDownLatch` and verify the final values (no negative stock, 1 duplicate, 1 state transition).
  - Do not put `@Transactional` on test methods or classes. If you do, fixtures are not committed and other threads cannot see them
  - Commit fixtures and clean up yourself when the test ends (delete in `@AfterEach` or empty the tables)
- If Docker is missing and Testcontainers cannot start, do not treat it as a test failure; report it as "blocked".
- Test names may use descriptive words in any language: `signup_with_duplicate_email_throws_exception()`.

## Review checklist

Severity follows `docs/rules/review.md`.
- **Blocker**
  - check-then-act, read-modify-write or `synchronized` on writes to shared values
  - A time field in a Response DTO is `LocalDateTime` (the offset is dropped and the time on screen is wrong)
  - Injection: MyBatis `${}` (no whitelist), input concatenated into `Expressions.stringTemplate` or `numberTemplate`, native query string concatenation, a sort column used straight from input
  - `csrf.spa()` not applied, or CSRF disabled
- **Check items** (judge severity by degree of violation)
  - Whether `@Modifying` is missing `flushAutomatically`, and whether an entity loaded before an atomic UPDATE is changed after it (it is detached, so it is not saved)
  - Whether the query approach matches the 'Queries and DB access' criteria, whether QueryDSL is used for writes (bulk update and delete), and whether `fetchResults()` or `fetchCount()` is used
  - Whether claiming and looking up the idempotency key are separated from the business transaction
  - Whether login follows every step of 'Validation, security and logging' "Login implementation"
  - Returning an Entity directly, `@Setter`, EAGER associations
  - Secrets: passwords or keys hardcoded in `application*.yml`
  - Dependency vulnerabilities: list the main library versions with `./gradlew dependencies` and check them
- **Slop** (this stack's form of `docs/rules/review.md` "Slop check", Major): an `interface` + `Impl` with only one implementation, mapper or `Converter` layers that only move fields (when a Response DTO static factory is enough), per-feature exception wrappers or `try-catch` that only catches and rethrows despite common exceptions and responses, unused Repository methods and `@Query`, configuration properties and `@Profile` branches not in the spec

## Deployment

- `backend/Dockerfile`: `-Duser.timezone=UTC` in the run options, `TZ=UTC`.
- CI: `./gradlew build` (a Docker runner where Testcontainers works).
- Apply Flyway migrations before deployment and check the rollback SQL in `docs/db/{feature}.md`.
- System tables that test and DB cleanup scripts must not touch: `flyway_schema_history`, the session tables `SPRING_SESSION` and `SPRING_SESSION_ATTRIBUTES` (lowercase `spring_session` and `spring_session_attributes` on PostgreSQL).

## Definition of done

Before ending work, check every item for your role and report the result.

**Implementer (be-domain, be-api)** — do not write tests (be-reviewer's job)
- [ ] `./gradlew build -x test` succeeds
- [ ] If you changed entities or migrations, `./gradlew test --tests '*SmokeTest'` passes (needs Docker. You run the existing test, not write one. Do not start the server yourself)
- [ ] If you reworked after a review rejection, run the failing tests named in the review with `./gradlew test --tests '...'` and confirm they pass (do not edit test code)
- [ ] No direct Entity return, @Setter or EAGER associations
- [ ] N+1 checked for list queries
- [ ] Race conditions reviewed for write features (contention points and countermeasures, or not applicable with the reason)
- [ ] New ErrorCodes and APIs, if any, stated in the change notes

**be-api skeleton (0-3)**: `./gradlew build -x test` succeeds. The PM checks the real startup, proxy and CSRF flow in 0-6, and the SmokeTest in 0-4 verifies the schema.

**dba design mode**: confirm with `./gradlew test --tests '*SmokeTest'` that the full migration applies to a fresh DB without errors. Entities may not exist yet, so check up to migration application. If changing an existing table makes an existing entity's `validate` fail, that is for be-domain to fix in Step 4, so write the failure details in the report and treat it as done.

**Reviewer (be-reviewer)**
- [ ] `./gradlew test` passes in full (including existing tests)
- [ ] A concurrency test written for every contention point in the concurrency review table
- [ ] Record the acceptance criteria numbers covered
