# Dev Agent Kit

Claude Code 또는 Codex로 1인 개발회사를 운영하는 키트. 당신은 **CEO**로서 방향을 정하고 승인만 하고, 메인 세션(**PM**)이 기획·백엔드·프론트·QA·인프라·보안 담당 에이전트(웹·앱 최대 14명 중 프로젝트에 필요한 만큼)에게 일을 나눠 맡긴다.

언어: 기본은 영어다. 한국어 템플릿·에이전트·명령어를 쓰려면 `--lang ko`로 설치한다 (`./claude/install.sh --lang ko`, `./codex/install.sh --lang ko`). 영어 안내는 [README.md](README.md).

## 처음 한 번: 세팅

1. 이 저장소를 포크해서 원하는 위치에 clone한다 (예: `git clone <내 포크 주소> ~/dev-agent-kit`).
2. 그 폴더에서 Claude Code를 열고 이렇게 말한다:
   > SETUP.md 읽고 세팅해줘

직접 하려면 `./claude/install.sh`. 지침이 "설치돼 있으면" 쓰는 외부 플러그인(최신 웹 플랫폼 가이드, Anthropic Security Guidance, Playwright CLI. Codex는 Security Guidance 대신 OpenAI Codex Security)은 선택이고 `./claude/plugins.sh`(Codex는 `./codex/plugins.sh`)로 설치한다. **Codex**를 쓰면 `./codex/install.sh`를 실행하고 아래 "Codex로 쓰기"를 본다. Windows는 Git Bash에서 같은 방법으로 하고, 주의할 점은 SETUP.md "Windows에서 세팅하기"에 있다.

## 새 프로젝트 시작

1. 프로젝트 폴더에서 Claude Code를 열고 `/agent-template`을 입력한다 (다른 폴더에 적용하려면 `/agent-template ~/projects/my-app`).

   먼저 프로젝트를 조사해 **실제로 할 일이 있는 에이전트만** 이유와 함께 제안한다. 승인하면 그 에이전트와 운영 규칙(`CLAUDE.md`), 문서 폴더(`docs/`)가 복사된다. 이미 있는 파일은 덮어쓰지 않는다.
   - **웹·앱**: 아래 "조직"의 에이전트 중에서 고르고, 그 에이전트가 쓰는 스택의 규칙 스킬만 들어간다.
   - **그 밖의 프로젝트**(게임, 명령줄 도구, 콘텐츠 등): 스택 없이 가벼운 규칙과 `researcher`, `game-designer`, `narrative-writer`, `developer`, `reviewer` 중 고른 것이 들어간다.
   - 맞는 에이전트가 없으면 새로 만들어 제안한다.

   직접 하려면 키트 폴더에서 `./claude/init-project.sh --list-agents`로 보고 `./claude/init-project.sh --agents be-api,be-reviewer --backend node --db none <경로>` 또는 `./claude/init-project.sh --light --agents developer,reviewer <경로>`. `--agents`를 빼면 예전처럼 웹·앱 에이전트 전체가 들어간다.
2. 그 프로젝트의 Claude Code에 말한다 (웹·앱이 아니면 "기획부터 시작해"):
   > 0단계(초기 세팅)부터 시작해

   PM이 기술 스택 기본값을 제안하면 확인해 준다. 그 뒤 백엔드·프론트 골격, 테스트, E2E 환경까지 PM이 알아서 만든다.

## 프로젝트를 진행할 때 당신이 하는 일

- **만들 기능을 한 줄로 말한다.** 예: "주문 취소 기능 만들자". 요구사항을 다 써 줄 필요가 없다.
- **PM의 질문에 답한다.** 중간 이상 규모의 기능이면 PM이 먼저 목표·사용자·범위·성공 기준·제약을 몇 개씩 묻는다(리버스 프롬프팅). 선택지와 추천안이 함께 나오니 고르기만 해도 된다. 답은 문서로 남아 기획 담당에게 전달된다.
- **승인한다.** PM이 멈추고 확인을 구하는 때는 기획 확정, API·DB 변경, 배포 실행, 비용이 드는 작업, 결제·개인정보 관련 결정이다. 나머지(구현, 리뷰, QA, 커밋)는 PM이 진행한다.
- **새 세션을 연다.** 단계나 기능이 끝나면 PM이 새 세션을 권한다. 새 세션에서는 "이어서 해"라고만 하면 PM이 인수인계 문서를 읽고 이어 간다.

기능 하나는 리서치 → 기획 → 설계 → 구현 → 팀 리뷰 → QA → 배포 순으로 흐른다. 작은 수정은 구현과 리뷰만 거친다. 파트별 리뷰어는 슬롭 코드(이미 있는 것을 또 만든 코드, 요청 안 한 기능, 증상만 막은 수정)를 막고 직접 확인한 근거로만 승인한다. 미룬 문제는 부채 장부에 모이고, 기능 3개마다(또는 5건이 넘으면) PM이 정리 작업을 제안한다. 세부는 `claude/project-template/CLAUDE.md` 2장.

## 조직

| 부서 | 에이전트 |
|---|---|
| 개발 PM | 메인 세션 |
| 기획 | planning-researcher, planning-spec |
| 백엔드 | be-domain, be-api, be-reviewer |
| 프론트엔드 | fe-design-system, fe-feature, fe-reviewer |
| 모바일 (선택) | mobile-feature, mobile-reviewer (플랫폼은 위임할 때 지정, 모바일을 고른 프로젝트에만 들어간다) |
| QA / 인프라 / DBA | qa, infra, dba |
| 보안 | security-reviewer (코드는 고치지 않고 담당별로 수정 요청) |

- 키트 에이전트에는 모델을 박아 두지 않는다. `/agent-template`이 프로젝트를 세팅할 때 두 묶음의 모델을 묻는다: **구현·리뷰 묶음**(구현, 리뷰, DB, 인프라, 보안)과 **기획·리서치·QA 묶음**(planning-researcher, planning-spec, qa, researcher, game-designer, narrative-writer). Codex는 추론 강도(`model_reasoning_effort`)도 묶음별로 묻는다. 고르지 않으면 도구 기본값(세션 모델)을 따른다. 정한 값은 그 프로젝트의 에이전트 파일에만 들어간다.

## 스택

| 영역 | 고를 수 있는 스택 |
|---|---|
| 백엔드 | Spring(Spring Boot + JPA/QueryDSL/MyBatis), Python(FastAPI + SQLAlchemy + Alembic), Node(표준 라이브러리, 빌드 없음) |
| DB | MySQL, PostgreSQL (Spring·Python), 없음(파일·메모리, Node) |
| 프론트 | React, Vue (TypeScript + Vite), Vanilla(빌드 없는 ES 모듈) |
| 모바일 (선택, 여러 개) | iOS(Swift + SwiftUI), Android(Kotlin + Jetpack Compose), Flutter(Dart, 한 코드로 iOS·Android) |

- 에이전트는 스택과 무관하게 역할만 정의하고, 경로·명령·코드 패턴 같은 스택 지시는 스택별 규칙 스킬(`shared/project-template/skills/`)에만 있다. 에이전트는 고른 스택의 스킬을 미리 불러와 쓴다.

- **목록에 없는 스택**: `/agent-template`에서 "Other"에 스택 이름(예: Go, Svelte)을 적으면, 공식 문서와 기존 코드를 근거로 그 스택의 규칙 스킬 초안을 **내 스택 폴더**(`~/.agents/dev-agent-kit/skills/`)에 만들고, 확인과 승인을 거쳐 그 스택으로 프로젝트를 만든다. 다음 프로젝트부터는 목록에 "(내 스택)"으로 나온다. 내 스택은 이 PC에만 있고 키트 저장소와 무관하다(Claude·Codex가 함께 쓴다). 키트에 넣고 싶어지면 `/agent-template 옮기기`(Codex는 `$agent-template 옮기기`)로 자기 키트 저장소로 옮긴다. 기존 프로젝트는 `/stack-check`가 같은 방식으로 "만듦" 후보를 낸다. 직접 만들려면 `shared/project-template/skills/README.md`의 "새 스택 추가하기". 에이전트는 고치지 않는다.

## 프로젝트에 맞게 고치기

- 복사된 에이전트와 규칙은 그 프로젝트의 파일이다. 에이전트는 역할만 담고, 프로젝트 고유 내용은 그 프로젝트의 `docs/`에서 따로 관리한다. 고친 것은 그 프로젝트에 커밋하면 되고, 키트가 바뀌어도 자동으로 따라가지 않는다.
- 프로젝트에만 필요한 에이전트(예: 퀀트 리서처)는 PM에게 만들어 달라고 하면 된다. 방법은 프로젝트 `CLAUDE.md` 1장.
- 키트와 프로젝트는 서로 독립이다. 프로젝트에서 정한 지침은 그 프로젝트에만 남고 키트로 올라가지 않는다. 키트를 고치려면 키트 저장소에서 직접 고친다.

## 명령어

세팅하면 어느 폴더에서나 쓸 수 있는 명령 세 개가 생긴다. 둘 다 직접 입력할 때만 동작한다.

| 명령 | 하는 일 |
|---|---|
| `/agent-template [경로]` | 프로젝트를 조사해 맞는 에이전트를 제안하고, 승인받은 것과 운영 규칙·`docs/`를 프로젝트에 복사한다. 경로를 생략하면 현재 폴더. 이미 있는 파일은 덮어쓰지 않는다 |
| `/harness-optimize [진단만]` | 프로젝트 지침을 공식 가이드 기준으로 다듬는다 (아래) |
| `/stack-check [진단만]` | 이 프로젝트에 지금 있는 에이전트·스택 스킬이 실제로 필요한지 점검한다 (아래) |

### 지침 다듬기: `/harness-optimize`

프로젝트를 진행하다 지침이 길어지거나 중복이 쌓이면, 그 프로젝트에서 `/harness-optimize`를 입력한다. CLAUDE.md·규칙 문서·에이전트·스킬을 공식 가이드 기준으로 진단해 정리하고, 파일별로 무엇을 지우고 고쳤는지 보고한다. 구조는 바꾸지 않는다. `/harness-optimize 진단만`은 보고만 한다.

### 에이전트·스택 점검: `/stack-check`

프로젝트가 자리 잡은 뒤나 방향이 바뀌었을 때 그 프로젝트에서 돌린다. 기준은 공통 템플릿이 아니라 그 프로젝트의 코드·계획·위임 기록이다. 에이전트별 위임 기록·관련 폴더·위임 1회 시작 비용, 규칙 스킬과 실제 코드 스택의 차이, 미리 로드되지만 쓰이지 않는 스킬 절, 이 프로젝트에서 켜지지 않은 플러그인 지시를 근거로 항목마다 유지·줄임·뺌·바꿈을 제안한다. 빼거나 바꾸는 것은 승인한 뒤에만 적용한다.

## Codex로 쓰기

같은 조직·흐름·스택을 Codex에서도 쓸 수 있다. 에이전트·스택 스킬·`docs/` 원본은 `shared/`에 한 벌만 있고, 프로젝트에 넣을 때 도구 형식으로 바꾼다.

| | Claude Code | Codex |
|---|---|---|
| 설치 | `./claude/install.sh` → `~/.claude` | `./codex/install.sh` → `~/.agents/skills`, `~/.codex/hooks.json` (훅은 Codex `/hooks`에서 한 번 신뢰) |
| 새 프로젝트 | `/agent-template` | `$agent-template` |
| 운영 규칙 | `CLAUDE.md` (`@`로 `docs/rules/` 불러옴) | `AGENTS.md` (PM이 "읽음:" 표시된 `docs/rules/`를 읽음) |
| 에이전트 | `.claude/agents/*.md` | `.codex/agents/*.toml` |
| 스택 스킬 | `.claude/skills/` | `.agents/skills/` |
| 전역 개인 지침 | `~/.claude/CLAUDE.md` | `~/.codex/AGENTS.md` (키트가 건드리지 않음) |

`/harness-optimize`, `/stack-check`도 Codex에서는 `$harness-optimize`, `$stack-check`로 부른다. Claude Code 전용인 권한 규칙과 외부 플러그인은 Codex에 설치하지 않는다.

## 키트 업데이트와 다른 PC

키트는 템플릿이라 자동 동기화가 없다. 설치하면 실행 파일이 두 도구가 함께 쓰는 `~/.agents/dev-agent-kit/`에 한 벌 복사돼, 그 뒤에는 키트 폴더를 지우거나 옮겨도 동작한다(내 스택을 키트로 옮길 때만 키트 저장소가 필요하다). 새 버전은 키트 폴더에서 `git pull` 후 `./claude/install.sh`(Codex는 `./codex/install.sh`)를 실행하면 전역 설정(명령어, 권한 규칙, 가드 훅)이 갱신되고, 에이전트·규칙은 다음에 만드는 프로젝트부터 적용된다. 다른 PC에서는 키트를 clone해서 처음 세팅과 같이 하면 된다. 자세한 내용은 SETUP.md "4. 키트 업데이트와 다른 PC".

## 라이선스

MIT

외부 플러그인: `claude/plugins.sh`, `codex/plugins.sh`가 설치하는 선택 플러그인은 이 저장소에 들어 있지 않다. 각자의 원본에서 받으며 각자의 라이선스를 따른다: modern-web-guidance (Apache-2.0), Security Guidance (Apache-2.0), Playwright CLI (Apache-2.0, Microsoft), Codex Security (OpenAI, OpenAI 플러그인 마켓플레이스에서 OpenAI 약관에 따라 설치). 이름은 설명용으로만 쓰며, 키트는 그 소유자와 관계가 없고 보증받지 않았다. 키트는 이것들 없이도 동작한다.
