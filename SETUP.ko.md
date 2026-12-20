# Dev Agent Kit 세팅 가이드

> **Claude Code·Codex 세션용 문서.** 사용자가 "SETUP.md 읽고 세팅해줘"라고 요청하면 아래 단계를 순서대로 수행하고, Codex에서 요청받았으면 1~3장 대신 "Codex에서 세팅하기"를 따른다. 단계마다 결과를 짧게 보고한다. 실패한 단계는 건너뛰지 말고 원인과 사용자가 할 일을 알린다.

## 키트 구성

```
dev-agent-kit/
├── SETUP.md                 # 이 문서
├── README.md                # 사람용 요약
├── README.ko.md, SETUP.ko.md # 이 두 문서의 한국어판
├── ko/                      # 한국어 콘텐츠. 영어 원본과 같은 경로 (ko/shared, ko/claude, ko/codex). --lang ko로 쓴다
├── CLAUDE.md, LICENSE       # 이 키트를 고칠 때의 지침(영어), MIT 라이선스
├── .gitattributes           # .sh 파일을 LF로 유지 (Windows 클론 대비)
├── tests/                   # install_test.sh·codex_install_test.sh(설치), init_test.sh(템플릿 적용), harness_test.sh(참조 정합성), guard_test.sh(가드 훅), parity_test.sh(영어·한국어 파일 일치)
├── shared/                  # 두 도구가 함께 쓰는 원본
│   ├── init-project.sh      # 프로젝트에 템플릿 적용 (claude/·codex/의 init-project.sh가 --tool을 붙여 부른다)
│   ├── hooks/guard.js       # 가드 훅: 키트 에이전트의 금지 git 명령(역할별)·소유 영역 밖 수정 차단 (두 install.sh가 등록)
│   ├── stack-check/check.js # /stack-check·$stack-check의 사실 수집 스크립트
│   ├── project-template-light/ # 웹·앱이 아닌 프로젝트용: docs/와 에이전트 5개(researcher, game-designer, narrative-writer, developer, reviewer)
│   └── project-template/    # 웹·앱 프로젝트용 (에이전트는 고른 것만 복사)
│       ├── agents/          # 공통 에이전트 12개 + 모바일 2개. Claude 형식(.md) 원본이고, Codex 프로젝트에는 .toml로 바꿔 넣는다
│       ├── skills/          # 스택 규칙 스킬 (고른 것만 복사). 새 스택 추가 방법은 그 폴더의 README.md
│       └── docs/            # research, prd, screens, api, db, adr, security, handoff(에이전트 리포트), rules(에이전트가 읽는 규칙: basics, ownership, handoff, stack, review, frontend, qa), templates
├── claude/                  # Claude Code 전용
│   ├── install.sh           # 전역 설정(global/)을 ~/.claude에 설치·갱신 (한 방향, 다시 실행해도 안전)
│   ├── init-project.sh      # 프로젝트에 CLAUDE.md, .claude/agents/, .claude/skills/, docs/ 적용
│   ├── plugins.sh           # (선택) 지침이 "설치돼 있으면" 쓰는 외부 플러그인 설치
│   ├── global/skills/       # agent-template, harness-optimize, stack-check (같은 이름의 / 명령)
│   ├── global/settings/     # 권한 규칙 permissions.json (ask: 확인 창, allow: 확인 없이 실행, remove: 지울 규칙)
│   └── project-template{,-light}/CLAUDE.md # PM용 운영 규칙. docs/rules/를 @로 불러온다 (키트 에이전트는 CLAUDE.md를 받지 않고 필요한 docs/rules 파일만 읽는다)
└── codex/                   # Codex 전용
    ├── install.sh           # 전역 스킬을 ~/.agents/skills에, 가드 훅을 ~/.codex/hooks.json에 설치
    ├── init-project.sh      # 프로젝트에 AGENTS.md, .codex/agents/*.toml, .agents/skills/, docs/ 적용
    ├── plugins.sh           # (선택) 외부 플러그인을 Codex에 설치 (claude/plugins.sh와 같은 목록, security-guidance 제외)
    ├── global/skills/       # agent-template, harness-optimize, stack-check ($이름으로 부른다. agents/openai.yaml로 직접 부를 때만 동작)
    └── project-template{,-light}/ # AGENTS.md(PM용 운영 규칙. @ 대신 "읽음:"으로 docs/rules를 가리킨다), docs/templates/agent.md(TOML 템플릿)
```
- `claude/project-template*`·`codex/project-template*`에 있는 파일은 같은 경로의 `shared/` 파일 대신 쓰인다. 두 판의 운영 규칙(`CLAUDE.md`·`AGENTS.md`)은 절 제목이 같아야 한다(`tests/harness_test.sh`가 확인).

설치 범위 원칙:
- **에이전트, 규칙 스킬, CLAUDE.md, docs/** → 프로젝트 범위(복사). 프로젝트마다 고쳐 쓰고, 다른 프로젝트의 에이전트 목록·컨텍스트에 끼어들지 않는다.
- **/agent-template·/harness-optimize·/stack-check 스킬, 권한 규칙, 가드 훅** → 사용자 범위. 어느 프로젝트에서나 쓰는 도구와 안전장치다.

## 0. 사전 확인

다음을 실행해 버전을 확인한다.
```bash
claude --version
node -v      # 18 이상 (claude/install.sh가 settings.json 병합에 사용)
git --version
```
없는 도구가 있으면 설치 방법(macOS는 Homebrew, Windows는 winget 기준)을 안내하고 사용자가 설치할 때까지 기다린다.

**Windows라면 아래 "Windows에서 세팅하기"를 먼저 확인한다.** 이후 모든 셸 명령은 Git Bash에서 실행한다.

## 1. 에이전트와 스킬 설치

키트 폴더에서 실행한다.
```bash
chmod +x claude/*.sh codex/*.sh shared/init-project.sh
./claude/install.sh            # 영어 (기본)
./claude/install.sh --lang ko  # 한국어 템플릿·에이전트·명령어
```
- 언어: `--lang`은 전역 스킬과 `init-project.sh`가 프로젝트에 복사하는 모든 것의 언어를 고른다. 설치본(`LANG`)에 저장돼, 다시 `--lang`을 주기 전까지 이후 설치와 프로젝트 세팅이 그 언어를 쓴다. 프로젝트 하나만 다르게 하려면 `init-project.sh --lang en|ko`.
- 실행에 필요한 파일(`init-project.sh`, 템플릿, 가드 훅, 점검 스크립트)이 `~/.agents/dev-agent-kit/`(설치본)에 복사된다. Claude와 Codex가 함께 쓰는 한 벌이다(`shared/` 하나와 도구별 `claude/`, `codex/`, 내 스택 `skills/`). 훅과 스킬은 설치본을 가리키므로 **설치 뒤에는 키트 폴더를 옮기거나 지워도(외장 디스크를 빼도) 동작한다.** 키트 저장소가 필요한 것은 내 스택을 키트로 옮길 때뿐이다. 설치 뒤 새로 만드는 스택은 내 스택 폴더(`~/.agents/dev-agent-kit/skills/`)에 생기고 키트 저장소와 무관하다(다시 설치해도 남는다).
- 전역 스킬 `agent-template`, `harness-optimize`, `stack-check`가 `~/.claude/skills/`에 복사된다. 스킬의 `{{KIT_DIR}}`는 설치본 경로로, `{{KIT_REPO}}`는 이 키트 저장소 경로로 바뀐다.
- 이 PC에 이미 있던 파일 중 키트와 내용이 다른 것은 `~/.claude/backup-dev-agent-kit-{시각}/`에 백업한 뒤 키트 내용으로 바꾼다. 키트에 없는 이 PC만의 에이전트·스킬은 건드리지 않는다.
- `claude/global/settings/permissions.json`의 규칙이 `~/.claude/settings.json`의 `permissions`에 병합된다 (사용자가 직접 넣은 규칙은 유지, 바뀌면 병합 전 백업).
  - `ask` (실행 직전 확인 창): `terraform apply`·`destroy` 같은 IaC 적용 명령, 워크플로 실행 `gh workflow run`·`gh run rerun`(CI·배포 모두 수동 실행만 두고, CI는 사용자 지시 때만 돌리므로), `docker push` 등. ask 규칙은 auto 모드에서도 적용된다
  - `allow` (확인 없이 실행): `git add`, `git commit`, `git push`. push만으로는 배포나 CI가 돌지 않도록 모든 워크플로를 수동 실행(`workflow_dispatch`)으로만 만드는 규칙(infra, `docs/rules/basics.md`)이 있어서 push는 확인하지 않는다
  - `remove`: 예전 키트가 넣었지만 이제 빼는 규칙. 설치 때 ask·allow에서 지운다(deny는 그대로) (예: 예전의 `git push` 확인 규칙)
- `~/.claude/settings.json`의 `hooks.PreToolUse`에 가드 훅(설치본의 `shared/hooks/guard.js`)이 등록된다. 키트 서브에이전트 중 커밋하지 않는 역할(security-reviewer, planning-researcher, planning-spec, qa)의 커밋·푸시 등 git 쓰기 명령과, 모든 키트 서브에이전트의 브랜치 생성·전환, 머지, rebase, reset, cherry-pick, revert, stash, pull, force push, PR 생성·머지를 막는다. 구현 담당과 리뷰어는 PM 지시에 따라 커밋·푸시할 수 있다 (`docs/rules/basics.md` "Git"). 읽기 위주 역할(security-reviewer, planning-researcher, planning-spec)이 소유 영역 밖 파일을 Edit/Write로 고치는 것도 막는다. 메인 세션(PM)과 키트 밖 에이전트, 그리고 키트 규칙을 쓰지 않는 프로젝트(`docs/rules/basics.md`가 없는 프로젝트. 같은 이름의 qa·infra 담당이 있어도)에는 적용되지 않는다. Bash로 파일을 쓰는 것은 막지 못하는 보조 장치다.
- 키트 폴더는 `git clone`한 폴더로 둔다. 새 버전은 `git pull` 후 `./claude/install.sh`로 받는다 (아래 4장). 키트를 직접 고쳐 쓸 거면 포크(fork)해서 그 포크를 clone한다.
- 외부 플러그인은 선택이다. 쓰려면 `./claude/plugins.sh`로 설치한다 (아래 "외부 플러그인 (선택)").

## 2. 설치 확인

- `ls ~/.claude/skills`로 `agent-template`, `harness-optimize`, `stack-check`가 있는지 확인한다.
- `~/.claude/settings.json`의 `permissions.ask`에 `Bash(terraform apply *)`, `Bash(docker push *)`와 같은 내용의 `PowerShell(...)` 규칙이, `permissions.allow`에 `Bash(git commit *)`, `Bash(git push *)`가 들어갔는지 확인한다.
- `~/.claude/settings.json`의 `hooks.PreToolUse`에 `dev-agent-kit guard` 명령이 하나 있는지 확인한다.
- `./claude/install.sh`를 한 번 더 실행해 아무것도 바꾸지 않고 `== 완료`로 끝나는지 확인한다.

## 3. 프로젝트에 적용

새 프로젝트(또는 기존 프로젝트)마다 실행한다.
```bash
./claude/init-project.sh --list                                        # 고를 수 있는 스택과 추천 상황
./claude/init-project.sh --list-agents                                 # 고를 수 있는 에이전트
./claude/init-project.sh --agents be-api,be-reviewer --backend node --db none <프로젝트 경로>   # 웹·앱: 고른 것만
./claude/init-project.sh --light --agents developer,reviewer <프로젝트 경로>                    # 그 밖의 프로젝트
./claude/init-project.sh --backend spring --db mysql --frontend react <프로젝트 경로>           # 웹·앱 에이전트 전체
```
- 프로젝트에서 `/agent-template`로 실행하면 프로젝트를 조사해 맞는 에이전트와 스택을 제안하고, 승인받은 뒤 이 명령을 실행한다. `--agents`로 일부만 넣으면 스크립트가 "정리할 곳"을 출력하고, `/agent-template`이 그 줄을 프로젝트에 맞게 고친다.
- 아래는 웹·앱 프로젝트 기준이다. 가드 훅은 웹·앱 에이전트 이름에만 적용되고, `--light` 에이전트의 금지 사항은 지침으로만 지켜진다.
- `CLAUDE.md`, `.claude/agents/`(고른 에이전트. `--agents`를 생략하면 공통 에이전트 12개, 모바일을 고르면 2개 더), `.claude/skills/`(고른 백엔드·DB 스킬 + `frontend-common` + 고른 프론트 스킬, 모바일을 고르면 그 스킬), `docs/` 폴더가 생긴다. 이미 있는 파일은 덮어쓰지 않는다. 복사하는 파일의 `{{BACKEND}}`·`{{DB}}`·`{{FRONTEND}}`는 고른 스킬 이름으로 바뀐다. 기존 `CLAUDE.md`가 있으면 덮어쓰지 않고 `CLAUDE.dev-company.md`로 저장되므로 두 파일을 병합한다.
- 그 다음 그 프로젝트에서 Claude Code를 열고 **"0단계(초기 세팅)부터 시작해"**라고 요청한다. PM(메인 세션)이 `CLAUDE.md`의 **8. 기술 스택과 프로젝트 결정**을 규칙 스킬의 "기본 결정값"으로 채워 확인을 받고, 골격·테스트 기반·E2E 환경을 만든 뒤 **9. 명령어**를 실제 명령으로 고친다.
- 기존 프로젝트에 적용하면 8장의 확정값을 실제 구성에 맞게 채우고, 저장소 구조가 다르면 3장 소유권 표와 백엔드 규칙 스킬 "폴더 구조와 소유" 표의 경로도 맞춘다.
- 프로젝트에만 필요한 에이전트도 그 프로젝트의 `.claude/agents/`에 둔다 (CLAUDE.md 1장 "프로젝트 전용 에이전트", 템플릿은 `docs/templates/agent.md`). 복사된 공통 에이전트는 프로젝트에 맞게 바로 고쳐 쓴다.
- 프론트가 있는 프로젝트라면 Baseline 목표(기본 Widely available)가 맞는지 사용자에게 확인한다.
- 통합 테스트(Testcontainers)와 E2E에는 Docker가 필요하다 (macOS는 Docker Desktop 또는 OrbStack, Windows는 Docker Desktop).

### 프로젝트에서 안 쓰는 플러그인 끄기 (토큰 절감)
켜진 플러그인은 쓰지 않아도 스킬 목록·에이전트 목록·MCP 도구 이름이 매 세션 컨텍스트에 들어간다. 그 프로젝트에서 안 쓰는 플러그인은 **프로젝트의 `.claude/settings.json`**에서 끈다. 데스크톱 앱 설정이나 `/plugin`에서 끄면 다른 프로젝트에서도 꺼진다.

```json
{
  "enabledPlugins": {
    "<플러그인>@<마켓플레이스>": false,
    "<계정 동기화 플러그인>@synced": false
  }
}
```
- 키 이름은 `claude plugin list --json`의 `id`를 그대로 쓴다. claude.ai 계정에서 동기화된 플러그인은 `<이름>@synced`다. 손으로 쓰기보다 프로젝트 폴더에서 `claude plugin disable <id> --scope project`로 끄고, `claude plugin list`에서 `Status: ✘ disabled`인지 확인한다(틀린 키는 오류 없이 무시된다).
- 우선순위는 `settings.local.json` > 프로젝트 `settings.json` > 사용자 설정이라, 여기서 `false`로 두면 그 프로젝트에서만 꺼진다. 새 세션부터 적용된다.
- 보안 훅처럼 모든 프로젝트에 필요한 플러그인은 끄지 않는다.
- **클라우드 벤더 스킬·MCP(AWS 등)는 전역(`~/.claude/skills`, 사용자 범위 MCP)에 설치하지 않는다.** 설명이 모든 프로젝트의 매 세션에 들어가고, 연결 안 되는 MCP는 세션 시작을 늦춘다. 그 클라우드를 쓰는 프로젝트의 `.claude/skills/`·프로젝트 범위 MCP로만 설치하고, 작업이 끝나 안 쓰면 지운다. 전역에 깔렸으면 실제 호출 기록이 있는지 보고 지운다.
- 꺼 둔 플러그인이 필요해지면 그 키를 `true`로 바꾸거나 지워서 다시 켜고 **새 세션**에서 쓴다. 한 번 쓰고 말 일이면 끝난 뒤 다시 `false`로 돌린다.

## Codex에서 세팅하기

Codex(OpenAI)에서 같은 회사를 운영한다. 템플릿 원본(`shared/`)은 같고, 도구 전용 파일만 `codex/`에 있다. Claude Code와 함께 써도 서로의 설정을 건드리지 않는다.

1. 사전 확인: `node -v`(18 이상), Codex CLI 또는 데스크톱 앱.
2. 설치: 키트 폴더에서 `./codex/install.sh`
   - 실행 파일이 Claude판과 같은 설치본 `~/.agents/dev-agent-kit/`에 들어간다(`codex/`만 더해진다). 설치 뒤에는 키트 폴더 없이 동작한다.
   - 전역 스킬 `agent-template`, `harness-optimize`, `stack-check`가 `~/.agents/skills/`(Codex의 사용자 스킬 위치)에 복사된다. 각 스킬의 `agents/openai.yaml`이 `allow_implicit_invocation: false`라 `$agent-template`처럼 직접 부를 때만 동작한다.
   - 가드 훅이 `~/.codex/hooks.json`의 `PreToolUse`(셸 `Bash`, 파일 수정 `apply_patch`)에 등록된다. 막는 내용은 Claude판과 같다. **Codex는 새 훅을 한 번 신뢰해야 실행하므로** Codex CLI에서 `/hooks`로 확인·신뢰한다.
   - (선택) 외부 플러그인은 `./codex/plugins.sh`로 설치한다 (modern-web-guidance, Playwright CLI, Codex Security. 아래 "외부 플러그인 (선택)"). Codex에는 Claude Design 같은 디자인 캔버스가 없어, Codex판 규칙은 시안을 HTML 파일로 만들어 보여 준다.
   - 권한 규칙(`claude/global/settings/permissions.json`)은 옮기지 않는다. Codex는 샌드박스·승인 설정이 기본 보호이고, 비용 작업 승인은 운영 규칙(`AGENTS.md` 7장)이 맡는다.
3. 확인: `ls ~/.agents/skills`에 세 스킬이 있고, `~/.codex/hooks.json`에 `dev-agent-kit guard` 명령이 하나 있다. `./codex/install.sh`를 다시 실행하면 아무것도 바꾸지 않는다.
4. 프로젝트에 적용: 프로젝트 폴더의 Codex에서 `$agent-template`, 직접 하려면 `./codex/init-project.sh` (옵션은 3장과 같다). 프로젝트에 이렇게 들어간다:
   - `AGENTS.md`: PM용 운영 규칙. Codex에는 `@` 불러오기가 없어 PM이 세션 시작 때 "읽음:"으로 표시된 `docs/rules/` 파일을 읽는다.
   - `.codex/agents/{이름}.toml`: 공통 에이전트를 Codex 형식(`name`, `description`, `developer_instructions`)으로 바꾼 것. 미리 불러오던 스택 스킬은 `developer_instructions` 첫 줄의 "작업 전에 다음 규칙 스킬 파일을 읽는다"로 옮긴다. `model`·`model_reasoning_effort`는 세팅 때 고른 경우에만 들어가고, 아니면 메인 세션 모델을 쓴다.
   - `.agents/skills/`: 고른 스택 규칙 스킬. `docs/`: Claude판과 같다(Claude 전용 말만 바꾼다).
5. 전역 지침(답변 언어, 저장 위치 같은 개인 규칙)은 `~/.codex/AGENTS.md`에 둔다. 키트는 이 파일을 만들거나 고치지 않는다. Codex는 이 파일과 프로젝트의 `AGENTS.md`를 이어 붙여 읽는다.

## Windows에서 세팅하기

Windows 네이티브(Git Bash)에서 세팅한다. WSL 안에서 설치하면 WSL의 `~/.claude`에 들어가 Windows용 Claude Code에서 보이지 않으므로 쓰지 않는다.

1. 사전 도구 설치 (PowerShell 또는 터미널에서 사용자가 실행)
   ```powershell
   winget install Git.Git OpenJS.NodeJS.LTS
   ```
   설치 후 터미널을 다시 연다. Claude Code는 Git Bash가 있어야 Bash 도구를 쓴다.
2. 키트 받기: Git으로 받으면 `.gitattributes`가 `.sh` 파일을 LF로 유지한다. zip 등으로 복사해서 `$'\r': command not found` 오류가 나면 Git Bash에서 줄바꿈을 고친다.
   ```bash
   sed -i 's/\r$//' claude/*.sh codex/*.sh shared/init-project.sh
   ```
3. 1단계부터 **Git Bash에서** 그대로 진행한다. `~`는 `C:\Users\<이름>`이고 설치 위치는 `C:\Users\<이름>\.claude`다. `chmod`는 Windows에서 효과가 없지만 오류도 나지 않는다.
4. 비용 확인 규칙 점검: Windows용 Claude Code는 Git Bash와 함께 PowerShell 도구도 쓸 수 있어서(claude.ai 계정은 기본 활성화), 키트는 `Bash(...)` 규칙마다 같은 `PowerShell(...)` 규칙을 함께 넣는다. 설치 후 Claude Code에서 `docker push dev-agent-kit/ask-test` 실행을 요청해 **확인 창이 뜨는지** 본다. 확인 창에서는 거부한다. Bash와 PowerShell 양쪽에서 확인하려면 각각 "Bash로", "PowerShell로" 실행을 요청한다.
5. `node`가 Git Bash에서 안 잡히면(`command not found`) 터미널을 다시 열거나 Node 설치 경로를 PATH에 추가한 뒤 `./claude/install.sh`를 다시 실행한다.

## 4. 키트 업데이트와 다른 PC

키트는 템플릿이라 자동 동기화를 두지 않는다. 저장소가 기준이고, 필요할 때 받아서 설치한다.

- **키트 새 버전 받기**: 키트 폴더에서 `git pull` → `./claude/install.sh`(Codex도 쓰면 `./codex/install.sh`도). 전역 설정(`/agent-template`, `/stack-check`, `/harness-optimize`, 권한 규칙, 가드 훅)이 갱신된다. 공통 에이전트·규칙 스킬(`shared/project-template/`)은 다음 `init-project.sh`부터 적용되고, 이미 만든 프로젝트에는 필요할 때 직접 반영한다.
- **다른 PC**: 키트를 clone하고 1장부터 같은 순서로 설치한다.
- **키트 고치기**: 키트 폴더에서 고치고 commit·push한다. 전역 스킬은 `~/.claude/skills/`·`~/.agents/skills/`가 아니라 키트의 `claude/global/skills/`·`codex/global/skills/`를 고친 뒤 각 `install.sh`로 설치한다 (`~/.claude`에서 고친 내용은 다음 설치 때 백업 후 덮어쓴다).
- 에이전트·스킬·문서를 고친 뒤에는 `bash tests/harness_test.sh`(템플릿 적용을 고쳤으면 `tests/init_test.sh`, 가드 훅을 고쳤으면 `tests/guard_test.sh`, 설치 스크립트를 고쳤으면 `tests/install_test.sh`·`tests/codex_install_test.sh`, 영어·한국어 내용을 고쳤으면 `tests/parity_test.sh`도)로 확인한다.
- 설치 뒤에는 키트 폴더를 옮기거나 지워도 된다. 단 내 스택을 키트로 옮기기(`/agent-template 옮기기`)는 키트 저장소가 있어야 하므로, 옮겼으면 새 위치에서 `./claude/install.sh`(와 `./codex/install.sh`)를 다시 실행해 저장소 경로를 갱신한다.

## 외부 플러그인 (선택)

키트 지침은 몇몇 외부 플러그인 스킬을 **설치돼 있으면** 쓴다 (에이전트의 "플러그인 스킬 (설치돼 있으면)" 절, `docs/rules/basics.md`의 "플러그인"). 없어도 키트는 그대로 동작한다.
- 설치: 키트 폴더에서 `./claude/plugins.sh` (modern-web-guidance, security-guidance, Playwright CLI와 그 스킬). Codex는 `./codex/plugins.sh` (modern-web-guidance, Playwright CLI, 그리고 Claude 전용 security-guidance 대신 OpenAI Codex Security. Codex Security는 security-reviewer가 변경분 리뷰를 부를 때만 돈다). Playwright CLI는 npm이 필요하다. 두 도구에 같은 플러그인을 깔아 두면 같은 지침으로 동작한다.
- 외부 플러그인: `claude/plugins.sh`, `codex/plugins.sh`가 설치하는 선택 플러그인은 이 저장소에 들어 있지 않다. 각자의 원본에서 받으며 각자의 라이선스를 따른다: modern-web-guidance (Apache-2.0), Security Guidance (Apache-2.0), Playwright CLI (Apache-2.0, Microsoft), Codex Security (OpenAI, OpenAI 플러그인 마켓플레이스에서 OpenAI 약관에 따라 설치). 이름은 설명용으로만 쓰며, 키트는 그 소유자와 관계가 없고 보증받지 않았다. 키트는 이것들 없이도 동작한다.
- 설치한 플러그인 스킬 이름이 지침과 다르면(`claude plugin list`로 확인) `shared/project-template/`의 해당 절을 고친다.
