---
name: agent-template
description: dev-agent-kit 템플릿(CLAUDE.md, 공통 에이전트·규칙 스킬, .claude/office.json, docs/)을 프로젝트에 복사한다.
disable-model-invocation: true
argument-hint: "[프로젝트 경로, 생략하면 현재 폴더]"
allowed-tools: Bash({{KIT_DIR}}/init-project.sh:*)
---

dev-agent-kit 템플릿을 프로젝트에 복사한다. 공통 에이전트·규칙 스킬은 전역에서 공유하지 않고 프로젝트의 `.claude/agents/`, `.claude/skills/`에 사본으로 들어간다.

1. 대상 경로: `$ARGUMENTS`가 경로면 그 경로, 비어 있으면 현재 작업 폴더. 경로가 아니라 질문이면 실행하지 말고 답한다.
2. 실행: `{{KIT_DIR}}/init-project.sh <대상 경로>`
   - 스크립트는 기존 파일을 덮어쓰지 않는다.
3. 결과를 짧게 보고한다:
   - 새로 추가된 파일·폴더 목록 (에이전트·스킬은 개수로 묶어도 된다)
   - `CLAUDE.dev-company.md`가 생겼으면 기존 CLAUDE.md와 병합이 필요하다고 알린다
   - "이미 있어 그대로 두었다"는 항목이 있으면 함께 알린다
4. 다음 단계로 "0단계(초기 세팅)부터 시작해"를 안내한다. 0단계는 사용자가 요청할 때만 시작한다.
