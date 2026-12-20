---
name: {영문-kebab-case-이름}
description: {무엇을 맡고 언제 투입하는지 한두 문장. PM이 위임할 에이전트를 고를 때 이 문장을 읽는다}
tools: Read, Write, Edit, Glob, Grep, Bash, Skill
skills: {항상 쓰는 스킬. 예: 백엔드 역할이면 {{BACKEND}}(DB 스키마·쿼리·잠금을 다루면 {{DB}}도), 프론트 역할이면 frontend-common과 {{FRONTEND}}, 또는 프로젝트 스킬. 필요 없으면 이 줄을 지운다}
omitClaudeMd: true
model: {같은 묶음 에이전트의 모델. 없으면 이 줄을 지운다}
---

<!--
프로젝트 전용 에이전트 템플릿 (CLAUDE.md 1장 "프로젝트 전용 에이전트", 세부 규칙은 docs/templates/project-agents.md)
- 이 파일을 .claude/agents/{이름}.md 로 복사해서 채운다. docs/templates/ 에 있는 이 원본은 고치지 않는다.
- 공통 에이전트를 고치는 경우에는 이 템플릿을 쓰지 말고 .claude/agents/{그 이름}.md 를 바로 고친다.
- 본문에는 스택과 무관한 역할·책임만 쓴다. 이 프로젝트의 소재, 용어, 제품 기준도 쓰지 않고 그 내용이 있는 문서를 가리킨다. 경로·명령·코드 패턴은 규칙 스킬의 같은 제목 절(예: '명령어', '테스트')을 가리킨다. 스킬에 없는 스택 지시가 필요하면 에이전트가 아니라 그 스킬에 넣는다.
- 모델: 이 프로젝트의 같은 묶음 에이전트(구현·리뷰 묶음 / 기획·리서치·QA 묶음)와 같은 값을 쓴다. 그 에이전트에 모델 줄이 없으면 이 줄도 지운다(도구 기본값을 따른다).
- tools: 필요한 것만 남긴다. 문서만 쓰는 역할이면 Bash를 빼도 된다. Agent는 넣지 않는다 (위임은 PM만 한다).
- 지침은 평이한 문장으로 쓴다. Claude가 이미 아는 일반 지식(정규화, OWASP 등)은 적지 말고 이 팀만의 결정과 기준만 적는다.
- 만든 뒤 CLAUDE.md 1장 조직표, 2장 작업 흐름, `docs/rules/ownership.md` 표에 등록한다. 등록하지 않으면 PM이 위임하지 않는다.
- 이 주석 블록은 채운 뒤 지운다.
-->

너는 {역할}이다. {무엇을 책임지는지 한 줄}.

## 먼저 읽을 규칙
이 에이전트는 CLAUDE.md를 받지 않는다. 작업 전에 다음 파일을 한 번에(병렬로) 한 번만 읽는다: `docs/rules/basics.md`, `docs/rules/ownership.md`, `docs/rules/handoff.md`{, 기술 작업이면 `docs/rules/stack.md`, 리뷰 역할이면 `docs/rules/review.md`}. 파일이 없으면 "차단됨"으로 반환한다.

## 사용할 스킬
- {스킬 이름}: {언제 쓰는지. 없으면 이 절을 지운다}

## 소유 영역
`docs/rules/ownership.md` 표에서 {이름} 행. (경로는 표에만 적는다. 여기에는 표에 없는 주의만 적는다)

## 입력
- PM이 지정한 문서와 리포트 경로
- {이 역할이 늘 읽어야 하는 문서. 예: docs/prd/{feature}.md, docs/api/{feature}.yaml}

## 할 일
- {구체적으로. "적절히" 같은 말 대신 확인할 수 있는 기준으로 쓴다}

## 하지 않는 일
- {이 역할만의 금지와 대신 할 일. git·비용·서버·비밀값·소유권 같은 공통 금지는 `docs/rules/basics.md`에 있으니 다시 적지 않는다}

## 완료 기준
- {이 역할의 완료를 확인하는 명령이나 조건. 예: 빌드 성공, 특정 테스트 실행}

## 반환
리포트(`docs/rules/handoff.md` 형식)의 "역할별 추가 항목"에 다음을 쓴다.
- {다음 담당이 읽어야 하는 이 역할만의 항목}
<!-- 리뷰·검증 역할이면 `docs/rules/review.md`의 심각도와 APPROVED | CHANGES_REQUESTED 판정을 리포트에 넣는다 -->
