---
name: agent-template
description: dev-agent-kit 템플릿(CLAUDE.md, 공통 에이전트, 고른 스택의 규칙 스킬, docs/)을 프로젝트에 복사한다. 백엔드·DB·프론트 스택을 추천과 함께 물어본다.
disable-model-invocation: true
argument-hint: "[프로젝트 경로, 생략하면 현재 폴더]"
allowed-tools: Bash({{KIT_DIR}}/init-project.sh:*)
---

dev-agent-kit 템플릿을 프로젝트에 복사한다. 에이전트와 규칙 스킬은 전역에서 공유하지 않고 프로젝트의 `.claude/`에 사본으로 들어가며, 스택 스킬은 고른 것만 들어간다.

1. 대상 경로: `$ARGUMENTS`가 경로면 그 경로, 비어 있으면 현재 작업 폴더. 경로가 아니라 질문이면 실행하지 말고 답한다.
2. 스택 목록: `{{KIT_DIR}}/init-project.sh --list` (한 줄에 `영역 → 스택 → 설명`, 설명의 `추천:`이 추천 상황).
3. 추천 근거 모으기: 대상 폴더의 README·코드·`package.json`·`pyproject.toml`·`build.gradle` 등으로 이미 정해진 스택이나 프로젝트 성격을 확인한다. 알 수 없으면 무엇을 만드는 프로젝트인지 한 문장으로 묻는다.
4. AskUserQuestion으로 백엔드·DB·프론트를 한 번에 묻는다 (질문 3개). 선택지는 목록의 스택 전부이고, 근거에 가장 맞는 것을 첫 번째에 두고 `(추천)`을 붙인 뒤 설명에 추천 이유를 한 줄로 쓴다.
5. 실행: `{{KIT_DIR}}/init-project.sh --backend <스택> --db <엔진> --frontend <스택> <대상 경로>`
   - 스크립트는 기존 파일을 덮어쓰지 않는다.
6. 결과를 짧게 보고한다:
   - 고른 스택, 새로 추가된 파일·폴더 (에이전트는 개수로 묶어도 된다)
   - `CLAUDE.dev-company.md`가 생겼으면 기존 CLAUDE.md와 병합이 필요하다고 알린다
   - "이미 있어 그대로 두었다"는 항목이 있으면 함께 알린다
7. 다음 단계로 "0단계(초기 세팅)부터 시작해"를 안내한다. 0단계는 사용자가 요청할 때만 시작한다.
