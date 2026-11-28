# 소유권

모든 에이전트가 따른다. **소유 영역의 기준은 이 표 하나다** (에이전트 정의에는 경로를 다시 적지 않는다. 저장소 구조가 다르면 이 표만 고친다).

- 자기 행의 영역만 수정하고, 나머지는 읽기만 한다. 다른 영역 변경이 필요하면 리포트의 "요청 사항"에 `[담당] 내용`으로 넘긴다. 표에 없는 파일이 필요하면 PM이 담당을 정하고 진행판에 적는다.
- 다른 담당이 자기 영역의 의존성·설정 추가를 요청하면 검토해서 반영한다.
- security-reviewer·planning-researcher·planning-spec의 영역 밖 Edit/Write는 가드 훅이 막는다.

| 영역 | 소유자 |
|---|---|
| `docs/research/` | planning-researcher |
| `docs/security/` (위협 모델, 점검 이력) | security-reviewer (그 밖의 파일은 읽기만 한다) |
| `docs/prd/`, `docs/screens/` | planning-spec |
| `docs/api/` | be-api |
| `docs/db/`, `backend/src/main/resources/db/migration/` | dba |
| `docs/adr/{NNNN}-{주제}.md` | PM이 위임할 때 번호·파일 이름을 지정한 담당 (0단계 ADR은 PM). 규칙은 `docs/rules/handoff.md`의 "ADR" |
| 프로젝트 루트 `README.md` (프로젝트 소개, 실행 방법) | PM |
| `docs/rules/` (부서별 규칙), `.claude/agents/`, `.claude/skills/` (에이전트 정의·규칙 스킬), `.claude/office.json` (agent-office 부서 배치) | PM (이 운영 규칙의 일부라 바꾸려면 CEO 승인) |
| `docs/handoff/{feature}/README.md` (진행판) | PM |
| `docs/handoff/README.md` (인수인계 지도, 새 세션은 여기부터), `docs/handoff/_archive.md` (끝난 기록 보관, 회고용 — 작업 중에는 읽지 않는다) | PM |
| `docs/handoff/{feature}/{NN}-{에이전트}.md` | 그 리포트를 쓴 에이전트 (모든 에이전트가 자기 리포트를 쓴다) |
| `backend/build.gradle`, `settings.gradle`, Gradle Wrapper(`gradlew`, `gradlew.bat`, `gradle/`), 백엔드 `.gitignore` | be-api (테스트 의존성 `testImplementation`·`testRuntimeOnly`는 be-reviewer가 직접 추가) |
| `backend/src/main/resources/application*.yml` | be-api |
| `backend/.../{App}Application.java`, `backend/.../global/` (공통 응답·예외·설정·보안·BaseTimeEntity·멱등성) | be-api |
| `backend/.../domain/{domain}/controller/`, `dto/`, `application/` | be-api |
| `backend/.../domain/{domain}/entity/`, `repository/`(`query/` 포함), `mapper/`, `service/`, `exception/` | be-domain |
| `backend/src/main/resources/mapper/` (MyBatis XML) | be-domain |
| `backend/src/test/` (test 리소스 포함) | be-reviewer |
| `frontend/` 설정·진입점 (`package.json`, lockfile, `vite.config.ts`, `tsconfig*`, ESLint, `index.html`, `src/main.ts(x)`, `.env.development`, `.env.example`, 프론트 `.gitignore`), `frontend/public/` | fe-feature (테스트 도구 devDependencies는 fe-reviewer가 직접 추가. `msw`는 개발 mock에도 쓰므로 fe-feature가 설치) |
| `frontend/src/app/`, `features/`, `shared/api/`, `shared/hooks/`, `shared/lib/`, `mocks/` | fe-feature |
| `frontend/src/shared/ui/` (`layout/` 포함), `shared/styles/`, 디자인 토큰 | fe-design-system (예외: 0단계 0-3에 fe-feature가 `shared/styles/global.css` **빈 파일만** 만들어 `main.ts(x)`에서 import한다. 그 뒤 내용과 파일은 fe-design-system 소유) |
| `frontend/**/*.test.ts(x)`, `frontend/src/test/`, `frontend/vitest.config.ts` | fe-reviewer |
| `e2e/` (자체 `package.json`, `playwright.config.ts`, 시드·테스트 계정 포함) | qa |
| `docker-compose*.yml`, 루트 `.env.example`, 루트 `.gitignore`, `backend/Dockerfile`·`.dockerignore`, `frontend/Dockerfile`·`.dockerignore`, `.github/workflows/`, `infra/`, 리버스 프록시 설정 | infra |

- **백엔드가 Python이면** 위 표의 `backend/` 행 대신 `python-conventions` 1장의 경로·소유자를 쓴다 (담당 이름은 같다: be-api, be-domain, be-reviewer, dba).
- 리뷰어가 작성한 테스트는 QA가 시나리오 누락 관점에서 점검한다 (자기 채점 방지).
- 조회 방식(JPA / QueryDSL / MyBatis)은 spring-conventions 4장 기준으로 고른다. MyBatis XML, QueryDSL, 복잡한 JPA 쿼리는 be-domain이 작성하고 dba가 성능을 리뷰한다.
- 보안 헤더: CSP·HSTS·캐시 헤더는 infra(리버스 프록시)만 설정한다. be-api는 CORS, 쿠키 속성, CSRF, 인증·인가를 맡고 CSP를 설정하지 않는다.
