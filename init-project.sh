#!/usr/bin/env bash
# 프로젝트에 개발회사 운영 규칙(CLAUDE.md), 공통 에이전트·고른 스택의 규칙 스킬(.claude/), 인수인계 문서 폴더(docs/)를 복사한다.
# 기존 파일은 덮어쓰지 않는다. 복사하는 파일의 {{BACKEND}}·{{DB}}·{{FRONTEND}}는 고른 스킬 이름으로 바꾼다.
# 사용법:
#   ./init-project.sh --list                                        고를 수 있는 스택과 추천 상황
#   ./init-project.sh --backend <스택> --db <엔진> --frontend <스택> <프로젝트 경로>   예: --backend spring --db mysql --frontend react
set -euo pipefail

KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE="$KIT_DIR/project-template"
SKILLS="$TEMPLATE/.claude/skills"

dbs_of() {  # 백엔드 스킬 "DB 연결" 표에 행이 있는 DB = 그 백엔드가 지원하는 DB
  grep -o '^| `db-[a-z0-9-]*` |' "$SKILLS/$1/SKILL.md" | sed 's/^| `//; s/` |$//'
}
list_stacks() {  # 영역별 스택 스킬 이름과 description (frontend-common은 항상 복사하므로 뺀다)
  local d
  for d in "$SKILLS"/backend-*/ "$SKILLS"/db-*/ "$SKILLS"/frontend-*/; do
    d="$(basename "$d")"; [ "$d" = frontend-common ] && continue
    extra=""; case "$d" in backend-*) extra=" (지원 DB: $(dbs_of "$d" | sed 's/db-//g' | tr '\n' ' ' | sed 's/ $//; s/ /, /g'))" ;; esac
    printf '%s\t%s\t%s%s\n' "${d%%-*}" "${d#*-}" "$(sed -n 's/^description: //p' "$SKILLS/$d/SKILL.md" | head -1)" "$extra"
  done
}

BACKEND=""; DB=""; FRONTEND=""; TARGET=""
while [ $# -gt 0 ]; do
  case "$1" in
    --list) list_stacks; exit 0 ;;
    --backend) BACKEND="${2:-}"; shift; [ $# -gt 0 ] && shift ;;
    --db) DB="${2:-}"; shift; [ $# -gt 0 ] && shift ;;
    --frontend) FRONTEND="${2:-}"; shift; [ $# -gt 0 ] && shift ;;
    -*) echo "알 수 없는 옵션: $1"; exit 1 ;;
    *) TARGET="$1"; shift ;;
  esac
done
BACKEND="backend-${BACKEND#backend-}"; DB="db-${DB#db-}"; FRONTEND="frontend-${FRONTEND#frontend-}"
if [ -z "$TARGET" ] || [ ! -f "$SKILLS/$BACKEND/SKILL.md" ] || [ ! -f "$SKILLS/$DB/SKILL.md" ] || [ ! -f "$SKILLS/$FRONTEND/SKILL.md" ] || [ "$FRONTEND" = frontend-common ]; then
  echo "사용법: ./init-project.sh --backend <스택> --db <엔진> --frontend <스택> <프로젝트 경로>"
  echo "고를 수 있는 스택:"; list_stacks | awk -F'\t' '{print "  " $1 ": " $2}'
  exit 1
fi
if ! dbs_of "$BACKEND" | grep -qx "$DB"; then
  echo "$BACKEND는 $DB를 지원하지 않는다. 고를 수 있는 DB: $(dbs_of "$BACKEND" | tr '\n' ' ')"; exit 1
fi
mkdir -p "$TARGET"
TARGET="$(cd "$TARGET" && pwd)"

render() {  # $1 = 템플릿 파일, $2 = 대상 파일. 고르지 않은 DB의 표 행("| `db-…` |")을 빼고 스택 자리표시자를 바꿔 복사한다
  mkdir -p "$(dirname "$2")"
  awk -v keep="| \`$DB\` |" 'index($0, "| `db-") != 1 || index($0, keep) == 1' "$1" \
    | sed -e "s/{{BACKEND}}/$BACKEND/g" -e "s/{{DB}}/$DB/g" -e "s/{{FRONTEND}}/$FRONTEND/g" > "$2"
}
copy() {  # $1 = 템플릿 기준 상대 경로. 없을 때만 복사한다
  if [ -e "$TARGET/$1" ]; then echo "! $1이 이미 있어 그대로 두었다"; return; fi
  render "$TEMPLATE/$1" "$TARGET/$1"; echo "+ $1"
}

if [ -e "$TARGET/CLAUDE.md" ]; then
  render "$TEMPLATE/CLAUDE.md" "$TARGET/CLAUDE.dev-company.md"
  echo "! CLAUDE.md가 이미 있어 CLAUDE.dev-company.md로 저장했다. 두 파일을 병합해야 한다."
else
  copy CLAUDE.md
fi

# 공통 에이전트와 고른 스택의 규칙 스킬 (프로젝트별 사본. 키트가 바뀌어도 자동 반영되지 않는다)
for f in "$TEMPLATE"/.claude/agents/*.md; do copy ".claude/agents/$(basename "$f")"; done
for s in "$BACKEND" "$DB" frontend-common "$FRONTEND"; do
  if [ -e "$TARGET/.claude/skills/$s" ]; then echo "! .claude/skills/$s/이 이미 있어 그대로 두었다"; continue; fi
  (cd "$TEMPLATE" && find ".claude/skills/$s" -type f ! -name .DS_Store) | while IFS= read -r f; do
    render "$TEMPLATE/$f" "$TARGET/$f"
  done
  echo "+ .claude/skills/$s/"
done

for d in "$TEMPLATE"/docs/*/; do
  name="$(basename "$d")"
  mkdir -p "$TARGET/docs/$name"
  for f in "$d"*; do
    if [ -f "$f" ] && [ ! -e "$TARGET/docs/$name/$(basename "$f")" ]; then copy "docs/$name/$(basename "$f")"; fi
  done
  [ -n "$(ls -A "$TARGET/docs/$name")" ] || touch "$TARGET/docs/$name/.gitkeep"
done
echo "+ docs/"

echo
echo "스택: $BACKEND, $DB, frontend-common, $FRONTEND"
echo "다음 할 일: 이 프로젝트에서 Claude Code를 열고 '0단계(초기 세팅)부터 시작해'라고 요청한다 (CLAUDE.md 2장)."
