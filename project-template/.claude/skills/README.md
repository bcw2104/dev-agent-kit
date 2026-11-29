# 스택 규칙 스킬

에이전트 본문은 스택과 무관한 역할·책임만 쓰고, 스택마다 다른 지시(경로, 도구, 명령, 코드 패턴, 금지 패턴)는 모두 이 폴더의 스택 스킬에 둔다. `init-project.sh`는 고른 스택의 스킬만 프로젝트에 복사하고, 에이전트 frontmatter의 `{{BACKEND}}`·`{{DB}}`·`{{FRONTEND}}`를 고른 스킬 이름으로 바꾼다(이 README는 복사하지 않는다).

| 영역 | 스킬 폴더 | 복사 |
|---|---|---|
| 백엔드 | `backend-<스택>` (예: `backend-spring`, `backend-python`) | 고른 것 하나 |
| DB | `db-<엔진>` (예: `db-mysql`, `db-postgresql`) | 고른 것 하나 |
| 프론트 공통 | `frontend-common` (프레임워크와 무관한 규칙) | 항상 |
| 프론트 프레임워크 | `frontend-<스택>` (예: `frontend-react`, `frontend-vue`) | 고른 것 하나 |

## 새 스택 추가하기
1. 같은 영역의 기존 스킬을 복사해 `backend-<스택>/SKILL.md`, `db-<엔진>/SKILL.md`, `frontend-<스택>/SKILL.md` 중 하나를 만든다. `name`은 폴더 이름과 같게 한다.
2. frontmatter `description`의 첫 문장은 스택 한 줄 요약, 둘째 문장은 `추천:`으로 시작하는 추천 상황이다 (`/agent-template`이 스택을 고를 때 보여 준다).
3. 아래 "필수 절"을 같은 제목(`## 제목`)으로 모두 둔다. 에이전트가 이 제목으로 찾아 읽는다. 해당 없으면 절은 두고 "해당 없음"이라고 쓴다.
4. 새 DB를 추가하면 모든 백엔드 스킬의 "DB 연결" 표에 그 DB 행을 넣는다. 새 백엔드를 추가하면 그 스킬의 "DB 연결" 표에 모든 DB 행을 넣는다 (표에 없는 조합은 쓸 수 없다).
5. `bash tests/harness_test.sh`, `bash tests/init_test.sh`로 확인한다. 에이전트는 고치지 않는다.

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
| `리뷰 점검` | be-reviewer, security-reviewer | 이 스택에서 Blocker·Major로 보는 패턴 (인젝션, 시간 타입, 트랜잭션 오용 등) |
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
| `리뷰 점검` | fe-reviewer, security-reviewer | 이 프레임워크에서 Blocker·Major로 보는 패턴 (XSS 경로 등) |
| `배포` | infra | `frontend/Dockerfile` 기준(정적 빌드 서빙), CI 명령, 프로덕션 빌드에 넣지 않을 mock 환경변수 |
