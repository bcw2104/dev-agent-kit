# 스택 규칙 스킬

에이전트 본문은 스택과 무관한 역할·책임만 쓰고, 스택마다 다른 지시(경로, 도구, 명령, 코드 패턴, 금지 패턴)는 모두 이 폴더의 스택 스킬에 둔다. `init-project.sh`는 고른 스택의 스킬만 프로젝트에 복사하고, 에이전트 frontmatter의 `{{BACKEND}}`·`{{DB}}`·`{{FRONTEND}}`를 고른 스킬 이름으로, `{{MOBILE}}`을 고른 모바일 스킬 목록으로 바꾼다. 줄 끝에 `<!--mobile-->`가 붙은 줄은 모바일을 고르지 않으면 빠진다(이 README는 복사하지 않는다).

| 영역 | 스킬 폴더 | 복사 |
|---|---|---|
| 백엔드 | `backend-<스택>` (예: `backend-spring`, `backend-python`) | 고른 것 하나 |
| DB | `db-<엔진>` (예: `db-mysql`, `db-postgresql`) | 고른 것 하나 |
| 프론트 공통 | `frontend-common` (프레임워크와 무관한 규칙) | 항상 |
| 프론트 프레임워크 | `frontend-<스택>` (예: `frontend-react`, `frontend-vue`) | 고른 것 하나 |
| 모바일 (선택) | `mobile-<플랫폼>` (예: `mobile-ios`, `mobile-android`) | 고른 것 전부 (없으면 0개. 그때는 모바일 에이전트도 복사하지 않는다) |

## 새 스택 추가하기
`/agent-template`에서 목록에 없는 스택을 고르거나 `/stack-check`가 맞는 스킬이 없다고 판단하면 이 절차로 스킬을 만든다. 사람이 직접 만들 때도 같다.
- 설치한 뒤 만드는 스택은 **내 스택 폴더**(`~/.agents/dev-agent-kit/skills/`, 환경변수 `DEV_AGENT_KIT_LOCAL`로 바꿀 수 있다)에 둔다. `init-project.sh`가 키트 스킬과 함께 찾고, 같은 이름이면 내 스택이 우선한다. 키트 저장소와 무관해 다시 설치해도 남는다. 아래 6(확인)은 키트 테스트 대신 `/agent-template` 6장의 확인을 쓴다.
- 키트 저장소에 넣는 것은 키트를 고치는 사람이 직접 하거나, `/agent-template 옮기기`로 내 스택을 옮길 때다.
0. 모바일 플랫폼도 같은 절차다 (`mobile-<플랫폼>`).
1. **근거**: 그 스택의 공식 문서로 현재 안정 버전, 프로젝트 생성 방법, 표준 테스트·마이그레이션 도구를 확인한다. 기존 프로젝트에서 만드는 경우는 그 코드의 빌드 파일·설정·테스트가 먼저다 (이미 정한 것을 따른다).
2. **출발점**: 같은 영역에서 가장 가까운 기존 스킬을 복사해 `backend-<스택>/SKILL.md`, `db-<엔진>/SKILL.md`, `frontend-<스택>/SKILL.md` 중 하나를 만든다. `name`은 폴더 이름과 같게 한다.
3. **frontmatter**: `description`의 첫 문장은 스택 한 줄 요약, 둘째 문장은 `추천:`으로 시작하는 추천 상황이다 (`/agent-template`이 스택을 고를 때 보여 준다).
4. **필수 절**: 아래 "필수 절"을 같은 제목(`## 제목`), 같은 순서로 모두 두고, 표의 "읽는 담당"이 그 절에서 찾는 것을 그 스택 기준으로 구체적으로 쓴다 (명령, 경로, 설정 키, 금지 패턴). 일반 지식은 쓰지 않는다. 해당 없으면 절은 두고 "해당 없음"과 대신 할 일을 쓴다. 출발점 스킬의 다른 스택 내용이 남지 않게 한다.
5. **조합**: 백엔드 스킬의 "DB 연결" 표의 행이 그 백엔드가 지원하는 DB다. 표에 없는 조합은 `init-project.sh`가 거부한다. 새 DB를 추가하면 그 DB를 쓸 백엔드 스킬에 행을 넣고, 새 백엔드를 추가하면 지원할 DB 행을 넣는다 (DB 스킬마다 지원하는 백엔드가 하나 이상 있어야 한다).
6. **확인**: `bash tests/harness_test.sh`, `bash tests/init_test.sh`가 통과해야 한다. 에이전트는 고치지 않는다 (에이전트가 찾는 절 제목만 맞추면 된다).
7. **승인**: 초안을 사용자에게 보여 주고 승인받은 뒤 쓴다. 확인하지 못한 사실(버전, 설정 키)은 초안에 표시해 함께 알린다. 키트 커밋·push는 사용자가 지시할 때 한다.

## 필수 절

### 백엔드 (`backend-*`)
| 절 제목 | 읽는 담당 | 내용 |
|---|---|---|
| `기본 결정값` | PM(0단계) | `docs/rules/stack.md` 표에 채울 기본값: 언어·프레임워크 버전, 데이터 접근·마이그레이션 도구, 인증 구현, 테스트 도구 (DB 엔진·문자셋은 DB 스킬) |
| `명령어` | 전원 | 빌드·정적 검사, SmokeTest, 전체 테스트, 로컬 기동, 마이그레이션 적용, 의존성 목록 명령 |
| `DB 연결` | be-api, be-reviewer, dba | DB 스킬(`db-*`)마다 한 행: 드라이버, 마이그레이션 도구의 DB 모듈, 방언·연결 설정, 시간 타입 매핑, 테스트 컨테이너 모듈, 세션 테이블 스키마 |
| `폴더 구조와 소유` | 전원 | `backend/` 아래 경로와 소유 담당(be-api, be-domain, be-reviewer, dba) 표 |
| `골격` | be-api, be-reviewer, dba (0단계) | 프로젝트 생성, 의존성, 설정 파일, 공통 코드 목록, 보안 기본 설정, 헬스체크, 테스트 기반, 세션 테이블 |
| `레이어 책임` | be-api, be-domain, be-reviewer | 계층별로 하는 일과 하지 않는 일 |
| `공통 응답·예외` | be-api, be-domain, be-reviewer | ApiResponse 등 공통 타입, ErrorCode, 예외 처리, 시각 직렬화(UTC, `Z`) |
| `조회·DB 접근` | be-domain, dba, be-reviewer | 조회 방식 선택 기준, 조회 전용 결과 타입, 금지 패턴 |
| `엔티티·모델` | be-domain, dba | 엔티티(모델) 작성 규칙, 상태 변경, 타임스탬프 |
| `마이그레이션` | dba | 도구, 파일 위치·이름·번호, 작성 방식, 롤백, 적용 명령 (DDL 방언은 DB 스킬) |
| `트랜잭션·동시성` | be-api, be-domain, be-reviewer | 트랜잭션 경계, 원자적 갱신·락·유니크·멱등성 키 구현 |
| `성능` | be-domain, be-reviewer, dba | N+1 등 성능 규칙 |
| `검증·보안·로깅` | be-api, be-reviewer, security-reviewer | 입력 검증, 인증·CSRF·인가 구현, 로그인 구현 순서, 로깅 |
| `테스트` | be-reviewer | 도구, 위치, 통합·슬라이스·동시성 테스트 방법, 보안 기본 테스트 |
| `리뷰 점검` | be-reviewer, security-reviewer | 이 스택에서 Blocker·Major로 보는 패턴 (인젝션, 시간 타입, 트랜잭션 오용 등)과 이 스택의 슬롭 모습(`docs/rules/review.md` "슬롭 점검") |
| `배포` | infra, qa | Dockerfile 기준, CI 명령, 배포 전 마이그레이션 순서, 테스트가 건드리면 안 되는 시스템 테이블 |
| `완료 기준` | 구현 담당, be-reviewer | 역할별 완료 기준 |

### DB (`db-*`)
| 절 제목 | 읽는 담당 | 내용 |
|---|---|---|
| `기본 결정값` | PM(0단계) | 엔진·버전, 문자셋·정렬, 로컬 개발용 컨테이너 이미지 |
| `DDL 규칙` | dba | PK, 시간, 금액, enum 성격 값, 문자열·JSON, 테이블 옵션, 제약·인덱스 이름 |
| `인덱스` | dba, be-domain | 이 엔진의 인덱스 종류와 특징, 인덱스를 못 타는 패턴 |
| `실행 계획` | dba | 실행 계획 명령과 볼 지표 |
| `동시성·잠금` | be-domain, be-reviewer, dba | 기본 격리 수준, 락 동작의 특징, 대용량 변경의 잠금 영향 |
| `로컬·테스트 환경` | infra, be-reviewer | docker-compose 서비스 정의, 테스트 컨테이너 이미지·버전, 헬스체크 |

### 프론트 프레임워크 (`frontend-*`, `frontend-common` 제외)
| 절 제목 | 읽는 담당 | 내용 |
|---|---|---|
| `기본 결정값` | PM(0단계) | 프레임워크·라우터·상태관리·폼·테스트 도구 버전 |
| `명령어` | 전원 | 개발 서버, mock 모드, 빌드, 린트, 테스트, 미리보기 |
| `골격` | fe-feature, fe-reviewer (0단계) | 프로젝트 생성, 진입점, 라우터·서버 상태 설정, 테스트 기반 |
| `컴포넌트` | fe-design-system, fe-feature, fe-reviewer | 컴포넌트 작성 규칙과 금지 패턴 |
| `상태·폼` | fe-feature, fe-reviewer | 클라이언트 상태, 폼·검증 |
| `서버 상태·API 호출` | fe-feature, fe-reviewer | 쿼리·뮤테이션 작성, 캐시 무효화 |
| `중복 요청 방지` | fe-feature, fe-reviewer | `frontend-common`의 정책을 이 프레임워크로 구현하는 코드 |
| `테스트` | fe-reviewer | 컴포넌트·훅 테스트 방법 |
| `리뷰 점검` | fe-reviewer, security-reviewer | 이 프레임워크에서 Blocker·Major로 보는 패턴 (XSS 경로 등)과 슬롭 모습 |
| `배포` | infra | `frontend/Dockerfile` 기준(정적 빌드 서빙), CI 명령, 프로덕션 빌드에 넣지 않을 mock 환경변수 |

### 모바일 (`mobile-*`)
모바일 에이전트(mobile-feature, mobile-reviewer)는 스킬을 미리 불러오지 않는다. PM이 위임할 때 플랫폼을 지정하면 그 플랫폼 스킬만 Skill 도구로 불러온다.

| 절 제목 | 읽는 담당 | 내용 |
|---|---|---|
| `기본 결정값` | PM(0단계) | 언어·UI 프레임워크·최소 OS 버전·빌드 도구·테스트 도구 |
| `명령어` | 전원 | 빌드, 린트·정적 검사, 단위 테스트, UI 테스트, 시뮬레이터·에뮬레이터 실행 (CLI 기준) |
| `폴더 구조와 소유` | 전원 | `mobile/<플랫폼>/` 아래 경로와 소유 담당(mobile-feature, mobile-reviewer) 표 |
| `골격` | mobile-feature, mobile-reviewer (0단계) | 프로젝트 생성, 모듈 구성, 환경별 설정(API 주소), 네트워크 계층, 테스트 기반 |
| `화면·컴포넌트` | mobile-feature, mobile-reviewer | 화면 구성, 공통 컴포넌트·디자인 토큰, 내비게이션, 접근성 |
| `상태·데이터` | mobile-feature, mobile-reviewer | 화면 상태, 비동기 처리, 로컬 저장, 앱 생명주기 |
| `API 호출·인증` | mobile-feature, mobile-reviewer, security-reviewer | 백엔드 공통 응답 형식 처리, 세션 쿠키·CSRF 헤더(또는 ADR로 정한 방식), 401·403·네트워크 오류 처리 |
| `중복 요청 방지` | mobile-feature, mobile-reviewer | 버튼 연타·재시도에서 같은 요청을 한 번만 보내는 구현 |
| `저장·보안` | mobile-feature, security-reviewer | 토큰·민감정보 저장소, 전송 보안, 로그에 남기지 않을 것 |
| `테스트` | mobile-reviewer | 단위·UI 테스트 도구, 위치, API mock, 인수 조건을 UI 테스트로 옮기는 방법 |
| `리뷰 점검` | mobile-reviewer, security-reviewer | 이 플랫폼에서 Blocker·Major로 보는 패턴과 슬롭 모습 |
| `배포` | infra, mobile-feature | 서명·인증서 관리, CI 빌드, 내부 테스트 배포 (스토어 계정·유료 항목은 비용 승인) |
| `완료 기준` | mobile-feature, mobile-reviewer | 역할별 완료 기준 |
