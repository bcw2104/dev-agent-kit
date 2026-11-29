# 기술 스택과 명령어

이 프로젝트의 기술 결정과 실행 명령이다. 기술 작업을 하는 에이전트와 PM이 따른다.

## 규칙 스킬
프로젝트를 만들 때 고른 스택의 규칙 스킬만 `.claude/skills/`에 있다: 백엔드 `{{BACKEND}}`, DB `{{DB}}`, 프론트 `frontend-common`(공통) + `{{FRONTEND}}`(프레임워크). 스택마다 다른 지시(경로, 도구, 명령, 코드 패턴)는 이 스킬들에만 있고, 개발 담당 에이전트는 frontmatter `skills:`로 미리 불러온다. 에이전트 본문이 "규칙 스킬의 '골격'"처럼 절 제목을 가리키면 그 스킬의 같은 제목 절을 따른다.
- 프로젝트 전용 규칙 스킬(`.claude/skills/`): 없음 (있으면 이름을 적고, 쓰는 에이전트의 `skills:`에 추가한다)

## 프로젝트 결정
0단계에서 PM이 기본값을 검토해 "확정값"을 채우고 CEO 승인을 받는다. 확정값이 비어 있으면 기본값을 따른다.
- **승인되면 표를 확정값만 남겨 정리한다** (이 문서는 모든 세션과 에이전트가 매번 읽는다): 기본값 열과 설명을 지우고 실제 버전·이름을 적는다. 결정 근거는 `docs/adr/0001-project-setup.md`에 남긴다.

| 항목 | 기본값 | 확정값 |
|---|---|---|
| 저장소 구조 | 모노레포: `backend/`, `frontend/`, `e2e/`, `infra/`, `docs/` | |
| 백엔드 (언어·프레임워크·데이터 접근·마이그레이션) | `{{BACKEND}}` "기본 결정값" | |
| DB (엔진·버전·문자셋) | `{{DB}}` "기본 결정값" | |
| 시간 | 모두 UTC로 저장하고 **API 응답 시각은 UTC(끝이 `Z`)**, 화면에서 로컬 시간으로 변환. DB 타입은 `{{DB}}` "DDL 규칙", 코드의 시간 타입은 `{{BACKEND}}` "DB 연결" | |
| 인증 | HttpOnly·Secure·SameSite=Lax 쿠키. 서버 세션 또는 쿠키에 담은 JWT 중 ADR로 결정 (구현은 `{{BACKEND}}` "기본 결정값"). 로그인 상태는 프론트가 `GET /api/auth/me`(비로그인이면 `data: null`)로 확인 | |
| CSRF | 쿠키 `XSRF-TOKEN` + 헤더 `X-XSRF-TOKEN`. 백엔드는 `{{BACKEND}}` "검증·보안·로깅", 프론트는 `frontend-common` "API 클라이언트·인증·에러" | |
| 프론트-백엔드 연결 | 같은 출처: 개발은 Vite proxy `/api`, 운영은 리버스 프록시. 백엔드는 경로 접두사(context-path) 없이 라우트를 `/api/**`로 둔다. 헬스체크 `/api/health` | |
| 페이징 | `page`는 0부터, 응답은 `PageResponse`(offset) 또는 `CursorPageResponse`(`nextCursor`) | |
| 프론트 (프레임워크·라우터·상태·폼) | `{{FRONTEND}}` "기본 결정값" | |
| 스타일 | `{{FRONTEND}}` "기본 결정값" | |
| 웹 Baseline 목표 | **Baseline Widely available** (브라우저 간 호환된 지 30개월 이상 된 기능). 더 최신 기능은 CEO 승인 후 이 값을 바꾼다. 승인 전에는 폴백이 있는 점진적 향상으로만 쓴다 | |
| 테스트 | 백엔드 `{{BACKEND}}`, 프론트 `{{FRONTEND}}` "기본 결정값". 테스트 DB는 `{{DB}}` "로컬·테스트 환경". E2E는 Playwright + axe | |
| 배포 대상 | 첫 배포 전에 infra가 제안하고 CEO가 결정 | |
| Infra (클라우드 사용 시) | 배포 대상과 함께 infra가 IaC 도구, 환경별 계정·프로필(`{프로젝트}-dev` / `{프로젝트}-prod`), 리전을 제안하고 ADR로 정한다 | |

- 클라우드 CLI·플러그인은 클라우드를 쓰기 시작할 때 설치한다. infra가 설치 필요를 보고하면 PM은 CEO에게 설치를 요청한다.
- 통합 테스트와 E2E는 Docker가 필요하다 (테스트 컨테이너, docker-compose).

## 명령어
0단계 0-6에서 PM이 아래 괄호 자리를 규칙 스킬의 "명령어"(`{{BACKEND}}`, `{{FRONTEND}}`)를 보고 이 프로젝트의 실제 명령으로 채운다. 채우기 전에는 스킬의 "명령어"를 쓴다.
```bash
# 로컬 환경 (PM이 백그라운드로 띄운다)
docker compose up -d                          # DB ({{DB}} "로컬·테스트 환경")
(백엔드 기동)                                  # ../.env 읽음. 마이그레이션 적용 방법은 {{BACKEND}} "명령어"
(프론트 개발 서버)                             # /api는 백엔드로 프록시, mock 꺼짐
(프론트 mock 모드)                             # 백엔드 없이 MSW mock으로 개발할 때

# 구현 담당 확인 (테스트 코드는 쓰지 않고 기존 SmokeTest만 실행, Docker 필요)
(백엔드 빌드·정적 검사) && (백엔드 SmokeTest)
(프론트 빌드) && (프론트 린트)

# 리뷰어 테스트 (Docker 필요)
(백엔드 전체 테스트)
(프론트 테스트)

# QA
cd e2e && npm run seed                            # 테스트 계정·데이터 (auth 기능 이후)
cd e2e && npx playwright test                     # webServer가 필요한 서버를 띄운다
(프론트 빌드) && (프론트 미리보기)                # 성능 측정 대상 (qa는 webServer로 띄운다)
```
