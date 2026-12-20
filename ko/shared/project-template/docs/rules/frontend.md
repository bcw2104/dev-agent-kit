# 프론트엔드 부서 규칙

웹 화면을 만들고 검증하는 담당(fe-design-system, fe-feature, fe-reviewer, qa)과, 쿠키·CSRF·보안 헤더처럼 브라우저 동작에 걸린 설정을 다루는 be-api·infra가 따른다.

## 웹 플랫폼 기준
- **Baseline 목표**는 `docs/rules/stack.md` 표의 "웹 Baseline 목표" 행을 따른다.
- 우선순위:
  - **어떤 웹 API/HTML/CSS 기능을 쓸지** → Baseline 목표 안의 네이티브 기능 우선 (플러그인 스킬 `modern-web-guidance`가 설치돼 있으면 그것으로 웹 기능과 Baseline 상태를 확인한다)
  - **폴더 구조, 상태관리, API 클라이언트, 네이밍** → `frontend-common`, 프레임워크 코드는 프레임워크 스킬(`frontend-<스택>`)
  - 예: `shared/ui`의 Modal은 `frontend-common` 위치에 두되, 구현은 네이티브 `<dialog>`로 한다.
- 커스텀 JS로 구현하기 전에 같은 일을 하는 네이티브 기능(dialog, popover, details, container queries, 폼 검증 등)이 Baseline 목표 안에 있는지 먼저 확인한다.

## 화면 확인은 스크립트로 (토큰 절감)
- 화면을 열어 보는 확인(시각 확인·연동 확인·스크린숏)은 **Playwright 스크립트**로 한다: 스크립트가 화면을 열고 스크린숏을 파일로 저장하고, 확인 결과(요소 존재·문구·가로 넘침·콘솔 오류 수 등)를 **몇 줄로 출력**한다. 스크립트는 작업 폴더 밖(scratchpad)이나 `e2e/`(qa 소유) 기존 도우미를 쓴다.
- 스크립트 출력으로 원인이 보이지 않으면 스크립트에 출력(콘솔 로그, 해당 요소의 HTML, 실패한 네트워크 요청)을 더해 다시 돌린다. 도구로 브라우저를 한 단계씩 조작하지 않는다: 페이지 스냅샷이 크다. 로컬 환경에서만 쓴다(운영은 보기만, 로그인·제출 금지).
- 스크린숏은 `e2e/screenshots/…`에 저장하고 리포트에 경로를 적는다(PM이 파일로 직접 본다).
