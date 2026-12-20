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
- 화면을 하나씩 조작하며 원인을 찾아야 할 때만 **Playwright CLI**(`playwright-cli`, 설치돼 있으면 스킬 `playwright-cli`)를 쓴다. 스냅샷(접근성 트리)은 크므로 통째로 읽지 말고 `playwright-cli find "<문구>"`나 `playwright-cli snapshot <대상>`으로 필요한 부분만 본다. 세션 이름(`-s=<담당>`)을 붙여 다른 담당과 브라우저를 섞지 않고, 쓴 이유를 리포트에 한 줄 적는다. 로컬 환경에만 쓰고(운영은 보기만, 로그인·제출 금지) 끝나면 브라우저를 닫는다.
- 스크린숏은 `e2e/screenshots/…`에 저장하고 리포트에 경로를 적는다(PM이 파일로 직접 본다).
