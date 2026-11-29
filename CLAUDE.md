# 키트 작업 지침

이 저장소는 Claude Code로 1인 개발회사를 운영하는 키트다. 사용자(CEO)는 방향을 정하고 승인만 하고, 메인 세션(PM)이 역할별 에이전트에게 일을 나눈다. 키트는 이 운영 규칙·에이전트·스택 스킬을 새 프로젝트에 깔아 주는 도구다. 그래서 고칠 때 기준은 "CEO가 덜 개입해도 PM과 에이전트가 맞게 일하는가"다.

`project-template/`은 다른 프로젝트에 복사될 템플릿이라 여기서 따르는 지침이 아니라 고치는 대상이다.

## 구조
| 경로 | 설치·적용 | 고칠 때 |
|---|---|---|
| `global/skills/`, `global/settings/permissions.json`, `hooks/guard.js` | `install.sh`가 `~/.claude/`에 설치·병합 | `~/.claude/`가 아니라 여기를 고친다 |
| `project-template/` | `init-project.sh`가 프로젝트로 복사 | `{{BACKEND}}`·`{{DB}}`·`{{FRONTEND}}` 자리표시자와 `<!--mobile-->` 줄 표시를 유지한다 |
| `plugins.sh` | 사용자가 선택 실행 | 외부 플러그인 목록 |
| `graphify-out/` | gitignore된 로컬 그래프 | 커밋하지 않는다 |

## 요청 받을 때 (리버스 프롬프팅)
- 키트에서도 템플릿 `project-template/CLAUDE.md` "기획 전 CEO 인터뷰"와 같은 방식으로 한다. 사용자에게 요구사항을 다 써 달라고 하지 않는다.
- 묻는 경우: 에이전트·스택·작업 흐름 추가나 변경, 여러 파일에 걸친 규칙 변경. 오타, 참조 정리 같은 작은 수정은 묻지 않고 진행한다.
- 파일·git 기록으로 알 수 있는 것은 묻지 않는다. 한 번에 3~4개씩 선택지와 추천안을 붙여 묻는다(AskUserQuestion). 순서: 해결할 문제 → 영향 범위(어느 스택·에이전트·명령) → 포함·제외 → 완료 기준 → 기존 프로젝트 반영 여부.
- 추측 없이 고칠 수 있을 만큼 모이면 멈춘다. 사용자가 "알아서"라고 한 항목은 가정으로 보고에 적는다.

## 원칙
- 에이전트(`project-template/.claude/agents/`)는 역할만 정의한다. 스택별 경로·명령·코드 패턴은 스택 스킬(`project-template/.claude/skills/`)에만 쓴다.
- 새 스택은 `project-template/.claude/skills/README.md` "새 스택 추가하기" 절차를 따른다.
- 에이전트가 찾는 스킬 절 제목을 바꾸면 참조하는 쪽도 같이 고친다.
- 파일·에이전트·플러그인을 추가하거나 빼면 `README.md`·`SETUP.md`의 목록과 개수(에이전트 12명, 모바일 포함 14명 등)도 맞춘다.
- 외부 플러그인 스킬은 에이전트의 "플러그인 스킬 (설치돼 있으면)" 절에서만 참조하고, `plugins.sh`에 있는 플러그인만 쓴다.

## 확인 (node 필요)
| 고친 것 | 실행 |
|---|---|
| 에이전트·스킬·문서 | `bash tests/harness_test.sh` |
| `init-project.sh`, 스택 스킬 | `bash tests/init_test.sh` |
| `hooks/guard.js` | `bash tests/guard_test.sh` |
| `install.sh`, `global/settings/` | `bash tests/install_test.sh` |

## 커밋
- 사용자가 지시할 때만 한다. 메시지는 `type: 한국어 요약` (`feat`, `fix`, `refactor`, `docs`, `chore`).

## 도구
- 스킬을 새로 쓰거나 크게 고칠 때: `skill-creator`. README의 절차와 필수 절이 우선한다.
- frontmatter 키, hooks, settings, 스킬 로딩 같은 Claude Code 스펙 확인: `claude-code-guide` 에이전트.
- hook·권한 형식 확인: `update-config`. 단, 실제 `~/.claude/settings.json`을 고치지 말고 `global/settings/`·`install.sh`를 고친다.
- `fewer-permission-prompts`: 결과를 `global/settings/permissions.json`이나 `project-template/`에 넣으면 키트 사용자 모두에게 퍼지므로, 넣기 전에 사용자에게 확인한다.
