---
name: backend-python
description: Python 백엔드(FastAPI + SQLAlchemy 2 async + Alembic, uv, pytest) 규칙. 추천: 데이터 처리·ML·외부 API 연동이 많은 서비스, 빠른 프로토타입, Python에 익숙한 팀.
---

# Python 백엔드 규칙

기준 버전은 프로젝트 ADR과 `backend/pyproject.toml`·`uv.lock`에 고정한 값이다. 이 문서와 프로젝트 `docs/rules/stack.md`·ADR이 다르면 프로젝트 쪽이 우선한다. 프로젝트 전용 규칙 스킬이 있으면(`docs/rules/stack.md`에 적힘) 함께 불러온다. `{app}`은 패키지 이름(프로젝트 이름의 snake_case)이다.

## 기본 결정값
| 항목 | 기본값 |
|---|---|
| 언어·도구 | Python 3.13 (`.python-version`), **uv** |
| 프레임워크 | FastAPI + Pydantic v2 (설정은 pydantic-settings) |
| DB 접근·마이그레이션 | SQLAlchemy 2(async, 드라이버는 'DB 연결') + Alembic |
| 시간 | 모두 UTC로 저장. 코드는 aware UTC `datetime`, API 응답은 `Z`로 끝나는 ISO 8601 |
| 인증 | 서버 세션(DB 세션 테이블 + HttpOnly 쿠키, 세션 테이블은 dba가 Alembic으로 만든다) 또는 ADR로 정한 방식. 비밀번호 해시 argon2(`argon2-cffi`) |
| CSRF | 더블 서브밋: 쿠키 `XSRF-TOKEN` + 헤더 `X-XSRF-TOKEN` |
| 테스트 | pytest, pytest-asyncio, httpx, testcontainers('DB 연결'의 모듈), respx, pytest-cov |
| 정적 검사 | ruff(lint·format), mypy |

DB 엔진·버전·문자셋·DB 시간 타입은 `{{DB}}` '기본 결정값'을 따른다.

## 명령어
모두 `cd backend`에서 `uv run ...`으로 실행한다. 의존성 추가는 `uv add`(테스트 의존성은 `uv add --group test`). pip와 시스템 Python을 직접 쓰지 않는다.
```bash
uv sync                                                            # 의존성 설치 (uv.lock 기준)
uv run ruff check && uv run ruff format --check && uv run mypy src # 빌드·정적 검사
uv run pytest tests/test_smoke.py                                  # SmokeTest (Docker 필요)
uv run pytest                                                      # 전체 테스트 (Docker 필요)
uv run pytest tests/{경로} -k '{이름}'                             # 특정 테스트
uv run alembic upgrade head                                        # 마이그레이션 적용 (서버가 자동 적용하지 않으므로 기동 전에)
uv run alembic downgrade -1                                        # 직전 리비전으로 롤백 확인
uv run uvicorn {app}.api_main:app --reload                         # 로컬 기동 (../.env 읽음)
uv run python -c "import {app}.api_main"                           # 앱 import 확인 (골격)
uv tree                                                            # 의존성 목록 (버전 포함)
```

## DB 연결
아래 표에는 이 프로젝트가 고른 DB 행만 남는다 (프로젝트를 만들 때 다른 DB 행은 지운다). 표에 없는 DB와는 조합하지 않는다. Alembic은 async `env.py`로 같은 드라이버를 쓰므로 DB별 추가 모듈이 없다.

| DB | 드라이버·URL | 연결 설정 | 시간 타입 매핑 | testcontainers 모듈 | 방언 insert·대량 적재 | 세션 테이블 스키마 | 잠금·재시도 | 마이그레이션 주의 |
|---|---|---|---|---|---|---|---|---|
| `db-mysql` | `aiomysql` (aio-libs가 유지하고 PyMySQL 기반이라 동작이 검증됨), `mysql+aiomysql://...?charset=utf8mb4` | `connect_args={"init_command": "SET time_zone='+00:00'"}` | `DATETIME`에는 타임존이 없으므로 `common/`의 `TypeDecorator`(`UTCDateTime`, impl `mysql.DATETIME(fsp=6)`) 하나로 쓴다: 저장할 때 aware → naive UTC로 바꾸고(naive가 들어오면 오류), 읽을 때 UTC tzinfo를 붙여 aware로 돌려준다 | `testcontainers[mysql]` (`MySqlContainer`). 컨테이너의 기본 URL(`get_connection_url()`)은 pymysql 드라이버라 쓰지 않고, 컨테이너의 host·port·계정으로 `mysql+aiomysql://{user}:{password}@{host}:{port}/{db}?charset=utf8mb4`를 만든다 | 중복 무시·갱신은 `sqlalchemy.dialects.mysql.insert(...).on_duplicate_key_update(...)`, 대량 적재는 배치 `insert().values([...])` (`LOAD DATA`는 쓰지 않는다) | be-api 설계대로 Alembic 첫 리비전, DDL은 `db-mysql` 'DDL 규칙' | 재시도 대상: 데드락은 `OperationalError`이고 `e.orig.args[0] == 1213`. 이름 잠금 `GET_LOCK`·`RELEASE_LOCK`은 연결 단위라 `async with engine.connect() as conn:` 하나 안에서 잠그고 푼다 (세션 풀의 다른 연결에서 풀면 안 풀린다) | MySQL DDL은 트랜잭션이 아니다(실패해도 앞 DDL이 남는다): 리비전 하나에 되돌릴 수 있는 변경 하나만 넣고, 실패하면 남은 객체를 정리한 뒤 다시 적용한다 |
| `db-postgresql` | `asyncpg`, `postgresql+asyncpg://...` | `connect_args={"server_settings": {"timezone": "UTC"}}` | `DateTime(timezone=True)` ↔ `timestamptz`. 드라이버가 aware 값을 돌려준다 | `testcontainers[postgres]` (`PostgresContainer`, URL은 `driver="asyncpg"`로 받는다) | 중복 무시는 `sqlalchemy.dialects.postgresql.insert(...).on_conflict_do_nothing()`, 대량 적재는 배치 insert 또는 `COPY`(asyncpg `copy_records_to_table`) | be-api 설계대로 Alembic 첫 리비전, DDL은 `db-postgresql` 'DDL 규칙' | 재시도 대상: SQLSTATE `40P01`(데드락)·`40001`(직렬화 실패). 판별은 `DBAPIError`의 `exc.orig.sqlstate`(SQLAlchemy asyncpg 어댑터가 asyncpg 예외의 SQLSTATE를 옮겨 둔다. 같은 값이 `pgcode`에도 있다)로 하고, 판별 함수는 `common/`에 하나만 둔다. 이름 잠금은 트랜잭션 범위 `pg_try_advisory_xact_lock`이라 같은 `session.begin()` 안에서 쓴다 | `CREATE INDEX CONCURRENTLY`는 `with op.get_context().autocommit_block():` 안에 쓴다 (트랜잭션 밖에서만 돈다) |

## 폴더 구조와 소유
```
backend/
├── pyproject.toml, uv.lock, .python-version, .gitignore
├── alembic.ini, migrations/env.py
├── migrations/versions/
├── src/{app}/
│   ├── api_main.py        # FastAPI 앱 진입점 (uvicorn {app}.api_main:app)
│   ├── worker_main.py     # 백그라운드 워커 진입점 (있을 때만)
│   ├── cli.py             # 배치·운영 명령 진입점 (있을 때만)
│   ├── common/            # config, db 세션, 시간, ApiResponse, 에러 코드, 예외 핸들러, 로깅, 보안 유틸, 멱등성
│   ├── auth/              # 세션, CSRF, 로그인 라우터
│   ├── api/{domain}/      # router.py, schemas.py (요청·응답 Pydantic 모델)
│   ├── usecases/          # 여러 도메인 조합, 트랜잭션 경계, 외부 API 연동 조합
│   └── domain/{domain}/
│       ├── models.py      #   SQLAlchemy ORM 모델
│       ├── repository.py  #   조회·저장
│       ├── service.py     #   단일 도메인 비즈니스 로직
│       ├── errors.py      #   도메인 ErrorCode
│       ├── client.py      #   외부 시스템 어댑터 (Protocol + 실제 구현 + 가짜 구현)
│       └── (그 밖의 순수 로직 모듈: calc.py, rules.py 등)
└── tests/                 # conftest.py, 픽스처
```
| 영역 | 소유자 |
|---|---|
| `pyproject.toml`, `uv.lock`, `.python-version`, 백엔드 `.gitignore` | be-api (테스트 의존성 그룹 `test`는 be-reviewer가 직접 추가) |
| `alembic.ini`, `migrations/env.py` | be-api |
| `migrations/versions/` | dba |
| `src/{app}/api_main.py`, `worker_main.py`, `cli.py`, `common/`, `auth/` | be-api (계정 규칙·비밀번호 해시 저장은 be-domain의 `domain/user/service.py`) |
| `src/{app}/api/{domain}/`, `usecases/` | be-api |
| `src/{app}/domain/{domain}/` (`client.py`와 가짜 구현 포함) | be-domain |
| `tests/` (픽스처, 테스트용 가짜 외부 어댑터 설정 포함) | be-reviewer |
| `backend/Dockerfile`, `.dockerignore` | infra |

- 의존 방향: `api/` → `usecases/` 또는 `domain/*/service.py` → `repository.py`·`models.py` → `common/`. `common/`은 도메인을 import하지 않는다. 도메인끼리 서로 import하지 않고, 조합은 `usecases/`에서 한다.
- be-domain은 `common/`, `auth/`를 읽기만 한다. 타임스탬프 믹스인·`BusinessError`·`ErrorCode`가 없거나 바꿔야 하면 be-api에게 요청한다.

## 골격
0단계에 담당별로 한 번 만든다.
- **be-api**
  - `uv init --package`로 `backend/` 생성, Python 버전 고정, 의존성은 ADR의 스택대로 `uv add`(FastAPI, Pydantic v2, pydantic-settings, SQLAlchemy 2, DB 드라이버('DB 연결'), Alembic, argon2-cffi, httpx, uvicorn, 개발용 ruff·mypy). 실제 패키지 이름·버전을 리포트에 적는다 (PM이 ADR에 옮긴다)
  - 설정: `common/config.py`에서 pydantic-settings로 저장소 루트 `../.env`를 읽는다(키 이름은 `.env.example` 그대로). 코드에서 `os.environ`을 직접 읽지 않는다
  - 공통 코드(`common/`): `CamelModel`, `ApiResponse`·`ErrorBody`·`FieldError`·`PageResponse`·`CursorPageResponse`, `ErrorCode`·`CommonErrorCode`(`CSRF_INVALID` 포함), `BusinessError`, 예외 핸들러, `common/db.py`(엔진·`async_sessionmaker`·`get_session`, 연결 설정은 'DB 연결'), 시간 유틸·시간 컬럼 타입('DB 연결'의 시간 타입 매핑)과 UTC 직렬화, 타임스탬프 믹스인, 구조화 로깅
  - 보안 기본 설정(`auth/`): ADR의 인증 방식, 세션·CSRF·`current_user` 의존성("검증·보안·로깅"). 서버 세션이면 세션 테이블 설계(세션 ID 해시, 사용자, 만료 시각, 생성·최종 접근 시각)를 dba에게 넘긴다. CORS를 열지 않는다
  - 헬스체크 `GET /api/health` (공개, `ApiResponse.ok`)
  - Alembic 초기화: `migrations/env.py`가 ORM 메타데이터와 `../.env`를 읽게 한다
  - 완료 기준: 정적 검사 통과, `uv run python -c "import {app}.api_main"` 성공. 기동 명령은 리포트에 "미검증"으로 적는다
- **dba** (서버 세션일 때): be-api 설계대로 세션 테이블을 첫 리비전(`0001_create_session.py`)으로 만들고 `docs/db/_project.md`에 기록한다. 라이브러리 스키마가 아니라 직접 설계한 테이블이므로 DDL은 DB 규칙 스킬 'DDL 규칙'을 따른다. 이 시점에는 SmokeTest가 없으므로 `uv run alembic upgrade head --sql`(DB에 연결하지 않고 SQL만 출력)로 `op.create_table`이 만들 DDL을 뽑아 검토한다
- **be-reviewer**: 테스트 의존성 그룹, 컨테이너·마이그레이션 픽스처, 앱 클라이언트 픽스처, 보안 기본 테스트, `tests/test_smoke.py` ("테스트"). 완료 기준 `uv run pytest` 통과

## 레이어 책임
| 레이어 | 하는 일 | 하지 않는 일 |
|---|---|---|
| `api/{domain}/router.py` | 요청 검증(Pydantic), 서비스·유스케이스 호출, 응답 래핑 | 비즈니스 로직, ORM 모델 반환, commit |
| `api/{domain}/schemas.py` | 요청·응답 Pydantic 모델 | 로직 |
| `usecases/` | 여러 도메인 서비스 조합, 트랜잭션 경계, 외부 연동, 재시도 | 단일 도메인 규칙 구현 |
| `domain/{domain}/service.py` | 단일 도메인 비즈니스 로직, 트랜잭션 경계(단일 도메인일 때) | HTTP 처리, 다른 도메인 import |
| `domain/{domain}/repository.py` | 조회·저장 | 비즈니스 판단, commit |
| `domain/{domain}/models.py` | 상태와 상태 전이 메서드 | 표현 계층 관심사 |
| `domain/{domain}/client.py` | 외부 시스템 호출 (이곳 한 곳에서만) | 비즈니스 판단 |

- 라우터는 ORM 모델을 그대로 반환하지 않는다. 항상 응답 스키마로 바꾼다.
- 단일 도메인만 쓰는 API는 라우터가 서비스를 바로 호출해도 된다.
- 외부 어댑터는 Protocol 인터페이스 뒤에 두고 가짜 구현을 함께 만든다(가짜 구현은 테스트용이지만 `src/`에 둔다. 테스트 코드는 be-reviewer).
- 모든 공개 함수에 타입 힌트를 단다.
- 같은 로직이 3번 반복되면 공통화한다. 2번까지는 중복을 허용한다. 구현이 하나뿐인 서비스에 Protocol을 만들지 않는다(외부 어댑터는 예외).

## 공통 응답·예외
`frontend-common`과 같은 형식이다.
```python
class ApiResponse(CamelModel, Generic[T]):
    success: bool
    data: T | None
    error: ErrorBody | None
class ErrorBody(CamelModel):  code: str; message: str; field_errors: list[FieldError]
class FieldError(CamelModel): field: str; reason: str
class PageResponse(CamelModel, Generic[T]):       content, page(0부터), size, total_elements, total_pages
class CursorPageResponse(CamelModel, Generic[T]): content, next_cursor (None이면 마지막)
```
- `CamelModel`: `alias_generator=to_camel`, `populate_by_name=True`. JSON은 camelCase, Python은 snake_case. 라우터는 `response_model`과 `response_model_by_alias=True`(기본)를 쓴다.
- 에러 코드: `ErrorCode` enum(값에 http_status, code, message). 공통은 `common/errors.py`의 `CommonErrorCode`(`INVALID_INPUT`, `UNAUTHORIZED`, `FORBIDDEN`, `CSRF_INVALID`, `NOT_FOUND`, `CONFLICT`, `INTERNAL_ERROR`), 도메인은 `domain/{domain}/errors.py`의 `{DOMAIN}_{NNN}`. **코드와 HTTP 상태는 `docs/api/{feature}.yaml`에 정의된 것만 쓴다.** 명세에 없는 코드가 필요하면 "결정 필요"로 올린다.
- 예외는 `BusinessError(code: ErrorCode)` 하나로 통일한다. 도메인별 예외 클래스를 만들지 않는다.
- 예외 핸들러(`common/exception_handlers.py`)가 모든 실패를 그 HTTP 상태 + `ApiResponse` 실패 형식으로 바꾼다:
  - `BusinessError` → 해당 코드의 상태
  - `RequestValidationError` → 400 `INVALID_INPUT` + `fieldErrors`
  - Starlette `HTTPException`(404, 405, 413 등) → 그 상태, 코드는 `HTTP_{status}` 또는 공통 코드
  - SQLAlchemy `IntegrityError`(유니크 위반) → 409 `CONFLICT`. 업무상 의미가 있으면 서비스에서 잡아 도메인 코드로 바꿔 던진다
  - SQLAlchemy `StaleDataError`(낙관적 락) → 409 `CONFLICT`
  - 그 외 `Exception` → 500 `INTERNAL_ERROR`. 내부 메시지·스택트레이스를 응답에 넣지 않는다
- 라우터 접두사 `/api`, 앱에 root_path·context path를 두지 않는다.
- OpenAPI 스키마 이름 = Pydantic 모델 이름 = 프론트 타입 이름. FastAPI가 만든 `/openapi.json`을 `docs/api/{feature}.yaml`과 대조한다(명세가 기준).
- 시각: 응답 필드는 aware UTC `datetime`, 직렬화 결과가 `Z`로 끝나게 한다(공통 직렬화기 한 곳). 요청 시각도 오프셋이 있는 값으로 받아 UTC로 바꿔 저장한다.
- try/except로 예외를 삼키지 않는다. 잡았으면 로그를 남기고 `BusinessError`로 바꾸거나 다시 던진다.

## 조회·DB 접근
- 엔진·세션은 `common/db.py`의 `async_sessionmaker` 하나. 요청마다 세션 하나(`Depends(get_session)`).
- 기본은 SQLAlchemy `select()` 조립이다. 선택적 검색 조건은 조건이 있을 때만 `where()`를 붙여 조립한다. 통계·DB 특화 쿼리는 `text()` + 바인드 파라미터로 쓴다.
- 조회 전용 결과는 dataclass 또는 Pydantic 모델로 받는다(ORM 모델을 표현 계층으로 넘기지 않는다).
- 목록 조회는 `PageResponse`(offset, 총개수 쿼리 별도) 또는 `CursorPageResponse`(정렬 키 기반). 목록 API는 항상 페이징한다.
- 대량 적재는 ORM 단건 add가 아니라 'DB 연결'의 방언 insert·대량 적재 방식으로 한다.
- 금지: 문자열·f-string으로 SQL이나 정렬 컬럼을 이어 붙이기(정렬 컬럼은 허용 목록에서 고른다), `text()`에 입력 결합, 인덱스 컬럼에 함수 적용·앞 `%` LIKE·타입이 다른 비교.
- 인가: 데이터를 조회·변경할 때 소유자 조건을 쿼리에 넣는다(조회 후 비교로 끝내지 않는다).

## 엔티티·모델
- ORM 모델은 SQLAlchemy 2 스타일(`Mapped[...]`, `mapped_column`)이고 dba 마이그레이션과 정확히 일치시킨다. SmokeTest의 메타데이터 비교로 확인한다.
- 모델을 바꿨다고 `alembic revision --autogenerate`로 마이그레이션을 직접 만들지 않는다(dba 담당).
- 공통 컬럼 `created_at`, `updated_at`(DB 타입과 기본값은 `{{DB}}` 'DDL 규칙', 갱신 시 애플리케이션에서 UTC로 설정)은 `common/`의 타임스탬프 믹스인 하나로 쓴다.
- 시간 컬럼은 'DB 연결'의 시간 타입 매핑, 금액은 `Numeric(p, s)` + `Decimal`, enum 성격 값은 `varchar`(SQLAlchemy `Enum`이면 `native_enum=False`). 문자열은 `docs/db/`의 길이대로 `String(n)`을 쓴다 (길이 없는 `String`은 MySQL에서 DDL이 실패하고 SmokeTest 비교도 어긋난다).
- 관계는 `lazy="raise"`를 기본으로 한다("성능").
- 상태 전이는 모델 메서드나 service 함수 한 곳에서만 한다. 다른 곳에서 상태 필드를 직접 바꾸지 않는다.
- 낙관적 락이 필요한 모델은 `version_id_col`을 둔다.

## 마이그레이션
- 도구: Alembic. 위치 `backend/migrations/versions/`.
- 파일 이름 `{NNNN}_{description}.py`(description은 영문 snake_case). `{NNNN}`은 작성 직전 폴더의 가장 큰 번호 + 1이고, `revision`도 같은 4자리 번호로 지정해 순서를 읽기 쉽게 한다. `down_revision`은 직전 리비전.
- `op.execute()`로 SQL을 직접 쓰거나 `op.create_table`을 쓴다. autogenerate 결과는 참고만 하고 그대로 커밋하지 않는다(손으로 검토).
- DDL: `{{DB}}` 'DDL 규칙'을 따른다. DB별 트랜잭션·잠금 주의는 'DB 연결'의 마이그레이션 주의 열을 본다.
- 롤백: 리비전마다 `downgrade()`를 구현하고 `docs/db/{feature}.md`에도 요약한다. `uv run alembic downgrade -1`로 확인한다.
- 세션 테이블(서버 세션일 때)은 첫 리비전이다("골격").
- 실행 계획: 로컬 DB에서 `{{DB}}` '실행 계획'대로 본다. 데이터가 적어 의미 없으면 "정적 분석"으로 표시한다.
- 적용 확인: `uv run pytest tests/test_smoke.py` (새 DB에 전체 마이그레이션).

## 트랜잭션·동시성
- **트랜잭션 경계는 서비스·유스케이스 함수**(`async with session.begin():`). 라우터·repository에서 commit하지 않는다.
- 트랜잭션 안에서 외부 HTTP 호출을 하지 않는다.
- 반정규화 컬럼은 원본과 같은 트랜잭션에서 갱신하고, 갱신 경로를 한 함수로 모은다.
- 동시 요청·중복 클릭·재시도로 깨지는 지점(잔액·수량 차감, 중복 생성, 상태 전이, 카운트 증감)을 기능마다 찾는다. 대응:
  - 중복 생성: 유니크 제약 (`IntegrityError` → 409)
  - 증감·차감: 원자적 UPDATE `update(Model).where(...).values(cnt=Model.cnt + 1)`. 그 뒤 같은 세션의 객체는 `refresh` 또는 재조회한다(이전에 읽은 값은 낡았다). 함수 주석과 리포트에 적는다
  - 비관적 락: `select(...).with_for_update()`. 여러 행·도메인을 함께 잠그면 잠금 순서를 일정하게 한다
  - 낙관적 락: `version_id_col` (`StaleDataError` → 409)
  - 데드락·직렬화 실패: 트랜잭션 전체를 다시 실행한다. `common/`의 재시도 데코레이터 하나가 `async with session.begin():` 바깥(서비스·유스케이스 함수)을 감싸 최대 3회 재시도하고, 그래도 실패하면 409 `CONFLICT`. 재시도 대상 오류는 'DB 연결'의 잠금·재시도 열. 트랜잭션 안에서 재시도하지 않는다
  - 되돌릴 수 없는 외부 호출: `Idempotency-Key`. `common/`에 한 번 만들어 재사용하고(키 저장 테이블은 dba 설계), 키 선점·조회는 업무 트랜잭션과 분리된 별도 트랜잭션으로 한다
- 금지: 읽고-계산하고-쓰기, check-then-act, 애플리케이션 메모리 락(`asyncio.Lock`, `threading.Lock`)으로 공유 DB 상태 지키기(프로세스가 여러 개면 무용).
- 백그라운드 워커가 여러 개 뜨면 안 되는 작업은 DB advisory lock(`{{DB}}` '동시성·잠금', 연결·트랜잭션 범위는 'DB 연결'의 잠금·재시도 열)으로 하나만 돌게 한다. 기본 격리 수준과 락 동작도 그 절을 본다.
- 외부 연동: 클라이언트는 타임아웃을 명시하고, 재시도는 멱등한 요청에만 지수 백오프로 한다. 되돌릴 수 없는 요청(결제, 주문 생성 등)은 결과를 모르면 다시 보내지 말고 조회로 확정한다.
- 리포트에 `경합 지점 | 깨지는 상황 | 대응 방식` 표를 적는다.

## 성능
- N+1 금지: 관계는 `lazy="raise"`를 기본으로 하고 조회마다 `selectinload`/`joinedload`를 명시한다. 컬렉션은 `selectinload`(컬렉션 `joinedload` + 페이징은 행이 부풀어 페이징이 틀어진다).
- 비동기 코드에서 블로킹 호출(`requests`, `time.sleep`, 동기 DB 드라이버, 무거운 CPU 연산)을 하지 않는다. HTTP는 `httpx.AsyncClient`, 무거운 연산은 `asyncio.to_thread` 또는 별도 프로세스.
- 조회 조건·정렬 컬럼의 인덱스를 `docs/db/{feature}.md`로 확인하고, 없으면 dba 요청 사항으로 넘긴다.
- 대량 적재는 'DB 연결'의 방식 ("조회·DB 접근").

## 검증·보안·로깅
- 입력 검증: 요청 스키마(Pydantic 필드 제약). 비즈니스 검증은 서비스에서. 외부 응답도 Pydantic으로 검증한 뒤 도메인 값으로 바꾼다.
- 인증(서버 세션 기본): DB 세션 테이블 + 쿠키(`HttpOnly`, `Secure`(로컬 http는 설정으로 끔), `SameSite=Lax`, path `/`). 세션 ID는 `secrets.token_urlsafe(32)` 이상, DB에는 해시로 저장한다. 만료는 슬라이딩. 비밀번호는 argon2 해시로만 저장한다.
- CSRF: 더블 서브밋. `XSRF-TOKEN` 쿠키(JS가 읽을 수 있음, path `/`)와 `X-XSRF-TOKEN` 헤더가 일치해야 POST·PUT·PATCH·DELETE를 처리한다(상수 시간 비교, `secrets.compare_digest`). 실패는 403 `CSRF_INVALID`, 미인증은 401 `UNAUTHORIZED`. 토큰은 로그인·로그아웃 때 새로 발급하고, `GET /api/auth/me`가 토큰 쿠키를 내려준다(비로그인이면 `data: null`로 200).
- 인가: 인증 확인은 의존성(`Depends(current_user)`) 하나로 한다. 기본은 인증 필요이고, 공개 경로(`/api/health`, 로그인·가입, `/api/auth/me` 등)는 명시적으로만 연다. 본인 데이터만: 소유자 조건을 쿼리에 넣는다. 같은 출처 구성이라 CORS를 열지 않는다. CSP 등 HTML 보안 헤더는 infra(리버스 프록시) 담당이다.
- 로그인 구현 순서 (담당: 라우터·세션·CSRF는 be-api, 회원 조회·가입 규칙·해시 저장은 be-domain의 회원 서비스):
  1. 회원 서비스로 계정을 찾고 argon2로 비밀번호를 검증한다. 실패는 401이고 "아이디 없음"과 "비밀번호 틀림"을 구분하지 않는다
  2. 기존 세션이 있으면 DB에서 삭제하고 새 세션 ID를 발급한다(세션 고정 방지)
  3. 세션 ID 해시·사용자·만료 시각을 세션 테이블에 저장하고 쿠키를 설정한다
  4. `XSRF-TOKEN`을 새로 발급한다
  - 로그아웃: DB에서 세션 삭제, 쿠키 만료, `XSRF-TOKEN` 재발급, 응답은 `ApiResponse` 형식
- 비밀값: 설정(`config.py`, `.env`)에서만 읽고 코드·DB·로그·응답에 남기지 않는다. `.env`는 커밋하지 않는다.
- 개인정보: 응답에는 화면에 필요한 필드만 넣고, 명세대로 마스킹한다.
- 로깅: 표준 `logging` + 구조화(JSON) 포맷. `print` 금지. 비밀번호·토큰·세션 ID·API 키·개인정보는 로그에 남기지 않는다.
- 의존성 취약점: `uv tree`로 버전을 뽑아 취약점 DB를 확인한다. `pip-audit` 같은 도구가 없으면 도입을 "결정 필요"로 올린다.

## 테스트
- 도구: pytest + pytest-asyncio(`asyncio_mode = "auto"`, `asyncio_default_fixture_loop_scope = "session"`, `asyncio_default_test_loop_scope = "session"`: 세션 범위 컨테이너·엔진 픽스처와 테스트가 같은 이벤트 루프를 써야 "attached to a different loop" 오류가 나지 않는다), httpx `AsyncClient` + `ASGITransport`로 API 호출, 커버리지 pytest-cov. 위치 `backend/tests/`(`conftest.py`, 픽스처). 의존성은 `uv add --group test ...`.
- DB: testcontainers('DB 연결'의 모듈, 이미지는 `{{DB}}` '로컬·테스트 환경'과 같게) 세션 범위 컨테이너 하나에 Alembic 전체 마이그레이션을 적용한다. 내장·SQLite DB를 쓰지 않는다. 테스트마다 트랜잭션 롤백 또는 테이블 정리로 격리한다.
- 통합 테스트(실제 앱 + 실제 DB)가 기본이다. 의존성 교체는 `app.dependency_overrides`, 외부 HTTP는 respx, 외부 어댑터는 가짜 구현으로 바꾼다. 테스트에서 실제 외부 서비스를 부르지 않는다(필요하면 `@pytest.mark.external`로 표시하고 기본 실행에서 뺀다).
- 계층별: 도메인 규칙·경계값·예외는 service·순수 로직 단위 테스트, API는 요청 검증·응답 형식·명세의 에러 코드와 HTTP 상태, 응답 시각이 `Z`로 끝나는지. repository의 동적 조건은 조건 없음·하나씩·모두 있을 때를 나눠 검증한다.
- **SmokeTest**(`tests/test_smoke.py`, 0단계): 새 DB에 전체 마이그레이션 → ORM 메타데이터와 실제 스키마 비교(차이 없음) → `GET /api/health` 200. 구현 담당과 dba가 이 테스트를 실행해 스키마를 확인한다.
- 보안 기본 테스트: 토큰 없이 POST → 403 `CSRF_INVALID`, 쿠키를 받은 뒤 토큰을 담은 미인증 POST → 401, 둘 다 ApiResponse 형식. 인가(다른 사용자 데이터 접근 거부)와 CSRF는 실제 의존성이 적용된 통합 테스트로, 상태를 바꾸는 요청 하나 이상은 실제 흐름(GET으로 `XSRF-TOKEN` 쿠키 받기 → 헤더에 담아 POST)으로 검증한다.
- 동시성: 경합 지점마다 `asyncio.gather`로 동시 요청을 보내 최종 상태(음수 없음, 1건만 생성, 전이 1회)를 검증한다. 롤백 격리를 쓰지 않고 픽스처를 커밋한 뒤 테스트가 끝나면 직접 정리한다.
- 멱등성 키 API는 같은 키로 두 번 보내 한 번만 처리되고 같은 응답이 오는지 검증한다.
- Docker가 없어 컨테이너를 띄울 수 없으면 테스트 실패로 보지 말고 "차단됨"으로 보고한다.
- 테스트 이름은 한글 허용: `test_재고가_부족하면_주문을_거부한다`.

## 리뷰 점검
심각도는 `docs/rules/review.md`를 따르고, 이 스택에서는 다음을 본다.
- **Blocker**
  - `text()`·f-string·문자열 결합으로 만든 SQL이나 정렬 컬럼에 입력이 들어감 (인젝션)
  - naive datetime(`datetime.now()`, `datetime.utcnow()`, 'DB 연결'의 시간 타입 매핑을 쓰지 않은 시간 컬럼), 응답 시각이 `Z`로 끝나지 않음
  - 금액·수량·비율을 float로 계산
  - 경합 지점에 대응이 없음, 공유 값 쓰기에 읽고-수정하고-쓰기·check-then-act·메모리 락
  - 원자적 UPDATE 뒤 이전에 읽은 객체 값으로 계속 판단·저장
  - 소유자 조건 없는 조회·변경 (권한 우회), 민감정보 로깅·응답 노출
- **Major**
  - 관계 로딩 미명시·`lazy="raise"` 누락(N+1)
  - 트랜잭션 경계가 service·유스케이스가 아닌 곳(라우터·repository의 commit), 트랜잭션 안 외부 호출
  - async 함수 안 블로킹 호출
  - 멱등성 키 선점·조회가 업무 트랜잭션과 분리되지 않음
  - 데드락·직렬화 실패('DB 연결'의 재시도 대상)를 재시도하지 않거나 트랜잭션 안에서 재시도함
  - 예외를 삼킴, 명세에 없는 에러 코드·HTTP 상태
  - 조회가 `docs/db/`의 인덱스를 타지 않음, 모델과 마이그레이션 불일치
  - `os.environ` 직접 읽기, `print`
- **슬롭** (`docs/rules/review.md` "슬롭 점검"의 이 스택 모습, Major): 외부 어댑터가 아닌데 구현이 하나뿐인 `Protocol`·`ABC`, 스키마 필드를 그대로 복사한 중간 모델·변환 함수, 함수마다 감싼 `except Exception`, 표준 라이브러리로 되는 일에 만든 유틸·추가한 의존성, 쓰지 않는 함수·import

## 배포
- `backend/Dockerfile`: `TZ=UTC`, `uv sync --frozen --no-dev`로 설치, 실행은 `uvicorn {app}.api_main:app`(워커·배치가 있으면 `worker_main.py`·`cli.py` 진입점을 따로).
- CI 명령: `cd backend && uv sync --frozen && uv run ruff check && uv run ruff format --check && uv run mypy src && uv run pytest` (testcontainers가 도는 Docker 러너).
- 배포 순서: 배포 전 `uv run alembic upgrade head`를 적용하고, 리비전마다 `downgrade` 경로를 확인한다. 그 뒤 앱을 교체하고 `GET /api/health`를 확인한다.
- 테스트·E2E 데이터 정리는 테스트가 만든 업무 데이터만 지운다. `alembic_version`과 세션 테이블은 건드리지 않는다.

## 완료 기준
- **구현 담당 (be-api, be-domain)** — 테스트 코드는 쓰지 않는다
  - [ ] `cd backend && uv run ruff check && uv run ruff format --check && uv run mypy src` 통과
  - [ ] 모델·마이그레이션을 바꿨으면 `uv run pytest tests/test_smoke.py` 통과 (Docker 필요. 기존 테스트를 실행만 한다. 서버를 직접 오래 띄우지 않는다)
  - [ ] 리뷰 반려로 재작업했으면 리뷰에 적힌 실패 테스트를 `uv run pytest tests/{경로} -k '...'`로 통과 확인 (테스트 코드는 고치지 않는다)
  - [ ] ORM 모델 직접 반환 없음, 관계 로딩 명시(N+1 확인)
  - [ ] 쓰기 기능의 레이스 컨디션 검토 완료 (경합 지점과 대응 방식, 또는 해당 없음과 이유)
  - [ ] 새 ErrorCode·API가 있으면 변경 내역에 명시
- **리뷰어 (be-reviewer)**
  - [ ] `uv run pytest` 전체 통과 (기존 테스트 포함)
  - [ ] 경합 지점마다 동시성 테스트
  - [ ] 커버한 인수 조건 번호 기록
- **be-api 골격 (0-3)**: 위 구현 담당의 정적 검사 통과, `uv run python -c "import {app}.api_main"` 성공. 실제 기동, 프록시, CSRF 흐름 확인은 0-6에서 PM이 하고, 스키마 검증은 0-4의 SmokeTest가 한다
- **dba 설계 모드**
  - [ ] `uv run pytest tests/test_smoke.py`로 새 DB에 전체 마이그레이션이 오류 없이 적용됨을 확인. 기존 모델과 메타데이터 비교가 어긋나는 것은 4단계에서 be-domain이 맞출 부분이므로 실패 내용을 리포트에 적고 완료로 본다. Docker가 없으면 이유와 함께 "차단됨"
