#!/usr/bin/env bash
# Copies the dev company operating rules, the common agents, the rule skills of the chosen stack and the handoff doc folder (docs/) into a project. claude/init-project.sh and codex/init-project.sh call it with --tool.
#   --tool claude: CLAUDE.md, .claude/agents/*.md, .claude/skills/
#   --tool codex : AGENTS.md, .codex/agents/*.toml (agent definitions converted), .agents/skills/
# Language: --lang en|ko. Default: the LANG file of the installed bundle, then $DEV_AGENT_KIT_LANG, then en. Korean content lives under ko/ with the same paths.
# Stack skills are looked up in the kit (shared/project-template/skills/) and in my stack folder ($DEV_AGENT_KIT_LOCAL/skills, default ~/.agents/dev-agent-kit/skills).
#   My stacks are stacks the user created after installing. With the same name, my stack wins over the kit's (to adapt a kit skill or add a DB row).
# Templates are shared/project-template{,-light}/; a file at the same path under the tool folder (claude|codex)/project-template{,-light}/ overrides it (CLAUDE.md, AGENTS.md, ...).
# Existing files are never overwritten. {{BACKEND}}, {{DB}}, {{FRONTEND}} become the chosen skill names, {{MOBILE}} the chosen mobile skill list.
# Without mobile (optional), mobile-* agents and skills are not copied and lines ending in <!--mobile--> are dropped.
# Lines ending in <!--claude--> or <!--codex--> go only into that tool's version (rules that depend on tool features).
# Usage (via the tool folder's init-project.sh):
#   ./init-project.sh --list                                        stacks you can choose and when to use them
#   ./init-project.sh --backend <stack> --db <engine> --frontend <stack> [--mobile <platform,...>] <project path>
#     e.g. --backend spring --db mysql --frontend react --mobile ios,android   (no --mobile = no mobile)
#   ./init-project.sh --list-agents                                 agents you can choose (web = web/app, light = other projects)
#   ./init-project.sh --agents <name,...> [stack options] <project path>   copy only the chosen web/app agents; stacks they do not use are skipped
#   ./init-project.sh --light --agents <name,...> <project path>           non-web/app project: light rules and the chosen agents, no stack
# Models (optional, any usage): kit agents carry no model. Without these the tool default (session model) applies.
#   --model-build <model>   build & review group (every agent outside LIGHT_GROUP)
#   --model-light <model>   planning, research & QA group (LIGHT_GROUP)
#   --effort-build <level>, --effort-light <level>   Codex only: model_reasoning_effort (e.g. low, medium, high)
set -euo pipefail

KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KIT_LANG="${DEV_AGENT_KIT_LANG:-}"
if [ -f "$KIT_DIR/LANG" ]; then KIT_LANG="$(cat "$KIT_DIR/LANG")"; fi
prev=""; for a in "$@"; do if [ "$prev" = --lang ]; then KIT_LANG="$a"; fi; prev="$a"; done
KIT_LANG="${KIT_LANG:-en}"
case "$KIT_LANG" in
  en) CONTENT="$KIT_DIR"; NONE="N/A"; PRELOAD_LINE='Read the following rule skill files before work (\"preloaded\" below means these files): ' ;;
  ko) CONTENT="$KIT_DIR/ko"; NONE="해당 없음"; PRELOAD_LINE='작업 전에 다음 규칙 스킬 파일을 읽는다(아래 \"미리 불러와 있다\"는 이 파일들을 말한다): ' ;;
  *) echo "Unknown --lang: $KIT_LANG (en or ko)"; exit 1 ;;
esac
TEMPLATE="$CONTENT/shared/project-template"
SKILLS="$TEMPLATE/skills"
LOCAL_SKILLS="${DEV_AGENT_KIT_LOCAL:-$HOME/.agents/dev-agent-kit}/skills"
sk() {  # skill name -> its folder (my stack first). Empty if none
  if [ -f "$LOCAL_SKILLS/$1/SKILL.md" ]; then echo "$LOCAL_SKILLS/$1"; elif [ -f "$SKILLS/$1/SKILL.md" ]; then echo "$SKILLS/$1"; fi
}
names() {  # $1 = area prefix (backend, ...). Skill names from the kit and my stack (deduplicated)
  for d in "$SKILLS"/"$1"-*/ "$LOCAL_SKILLS"/"$1"-*/; do [ -f "$d/SKILL.md" ] && basename "$d"; done | sort -u
}
LIGHT_TEMPLATE="$CONTENT/shared/project-template-light"

dbs_of() {  # DBs with a row in the backend skill DB table = DBs that backend supports
  grep -o '^| `db-[a-z0-9-]*` |' "$(sk "$1")/SKILL.md" | sed 's/^| `//; s/` |$//'
}
list_stacks() {  # stack skill names and descriptions by area (frontend-common is always copied, so it is left out)
  local d
  for d in $(names backend) $(names db) $(names frontend) $(names mobile); do
    [ "$d" = frontend-common ] && continue
    extra=""; case "$d" in backend-*) extra=" (supported DB: $(dbs_of "$d" | sed 's/db-//g' | tr '\n' ' ' | sed 's/ $//; s/ /, /g'))" ;; esac
    case "$(sk "$d")" in "$LOCAL_SKILLS"/*) extra="$extra (my stack)" ;; esac
    printf '%s\t%s\t%s%s\n' "${d%%-*}" "${d#*-}" "$(sed -n 's/^description: //p' "$(sk "$d")/SKILL.md" | head -1)" "$extra"
  done
}

list_agents() {
  local f
  for f in "$TEMPLATE"/agents/*.md; do printf 'web\t%s\t%s\n' "$(basename "$f" .md)" "$(sed -n 's/^description: //p' "$f" | head -1)"; done
  for f in "$LIGHT_TEMPLATE"/agents/*.md; do printf 'light\t%s\t%s\n' "$(basename "$f" .md)" "$(sed -n 's/^description: //p' "$f" | head -1)"; done
}

TOOL=""; BACKEND=""; DB=""; FRONTEND=""; MOBILE_ARG=""; TARGET=""; AGENTS_ARG=""; LIGHT=""
MODEL_BUILD=""; MODEL_LIGHT=""; EFFORT_BUILD=""; EFFORT_LIGHT=""
# Group that works with a lighter model (planning, research, QA). Everything else (build, review, DB, infra, security) is the build group
LIGHT_GROUP=" planning-researcher planning-spec qa researcher game-designer narrative-writer "
while [ $# -gt 0 ]; do
  case "$1" in
    --tool) TOOL="${2:-}"; shift; [ $# -gt 0 ] && shift ;;
    --list) list_stacks; exit 0 ;;
    --list-agents) list_agents; exit 0 ;;
    --light) LIGHT=1; shift ;;
    --lang) shift; [ $# -gt 0 ] && shift ;;  # read above
    --agents) AGENTS_ARG="${2:-}"; [ -n "$AGENTS_ARG" ] || { echo "--agents needs agent names"; exit 1; }; shift; [ $# -gt 0 ] && shift ;;
    --backend) BACKEND="${2:-}"; shift; [ $# -gt 0 ] && shift ;;
    --db) DB="${2:-}"; shift; [ $# -gt 0 ] && shift ;;
    --frontend) FRONTEND="${2:-}"; shift; [ $# -gt 0 ] && shift ;;
    --mobile) MOBILE_ARG="${2:-}"; shift; [ $# -gt 0 ] && shift ;;
    --model-build) MODEL_BUILD="${2:-}"; shift; [ $# -gt 0 ] && shift ;;
    --model-light) MODEL_LIGHT="${2:-}"; shift; [ $# -gt 0 ] && shift ;;
    --effort-build) EFFORT_BUILD="${2:-}"; shift; [ $# -gt 0 ] && shift ;;
    --effort-light) EFFORT_LIGHT="${2:-}"; shift; [ $# -gt 0 ] && shift ;;
    -*) echo "Unknown option: $1"; exit 1 ;;
    *) TARGET="$1"; shift ;;
  esac
done

case "$TOOL" in
  claude) MAIN=CLAUDE.md; AGENT_OUT=.claude/agents; SKILL_OUT=.claude/skills; APP="Claude Code" ;;
  codex) MAIN=AGENTS.md; AGENT_OUT=.codex/agents; SKILL_OUT=.agents/skills; APP=Codex ;;
  *) echo "--tool claude or --tool codex is required (run claude/init-project.sh or codex/init-project.sh)"; exit 1 ;;
esac
if [ "$TOOL" = claude ] && [ -n "$EFFORT_BUILD$EFFORT_LIGHT" ]; then echo "--effort-* is for Codex only"; exit 1; fi
MERGE_NAME="${MAIN%.md}.dev-company.md"

AGENTS=""   # chosen agent names (space separated). Empty = all
AGENT_DIR="${LIGHT:+$LIGHT_TEMPLATE}"; AGENT_DIR="${AGENT_DIR:-$TEMPLATE}/agents"
for a in $(echo "$AGENTS_ARG" | tr ',' ' '); do
  [ -f "$AGENT_DIR/$a.md" ] || { echo "No such agent: $a (available: $(ls "$AGENT_DIR" | sed -n 's/\.md$//p' | tr '\n' ' '))"; exit 1; }
  case " $AGENTS " in *" $a "*) ;; *) AGENTS="${AGENTS:+$AGENTS }$a" ;; esac
done
chosen() { [ -z "$AGENTS" ] && return 0; case " $AGENTS " in *" $1 "*) return 0 ;; esac; return 1; }

# Codex wording: replace Claude-only names in the shared templates with Codex names (unchanged for claude). English and Korean rules both apply
tool_words() {
  if [ "$TOOL" = claude ]; then cat; return; fi
  sed -e 's/does not receive CLAUDE\.md (`omitClaudeMd`)/does not rely on AGENTS.md/g' \
      -e 's/does not receive CLAUDE\.md/does not rely on AGENTS.md/g' \
      -e 's/set `omitClaudeMd: true` in the frontmatter, //g' \
      -e 's/put `omitClaudeMd: true` in the frontmatter, and put /put /g' \
      -e 's/ (`omitClaudeMd`)//g' \
      -e 's/frontmatter `skills:`/the rule skill list on the first line of the definition/g' \
      -e 's/with the Skill tool/by reading the skill file (.agents\/skills\/<name>\/SKILL.md)/g' \
      -e 's/ (the Design canvas in Claude artifacts)//g; s/Claude Design canvas/design canvas/g' \
      -e 's/CLAUDE\.md를 받지 않고(`omitClaudeMd`)/AGENTS.md에 기대지 않고/g' \
      -e 's/CLAUDE\.md를 받지 않으므로(`omitClaudeMd`)/AGENTS.md에 기대지 않으므로/g' \
      -e 's/CLAUDE\.md를 받지 않는다/AGENTS.md에 기대지 않는다/g' \
      -e 's/frontmatter에 `omitClaudeMd: true`를 두고, //g' \
      -e 's/(`omitClaudeMd`)//g' \
      -e 's/CLAUDE\.dev-company\.md/AGENTS.dev-company.md/g; s/CLAUDE\.md/AGENTS.md/g' \
      -e 's|\.claude/agents/{\([^}]*\)}\.md|.codex/agents/{\1}.toml|g; s|\.claude/agents/\([a-z-]*\)\.md|.codex/agents/\1.toml|g' \
      -e 's|~/\.claude/agents/|~/.codex/agents/|g; s|\.claude/agents/|.codex/agents/|g; s|\.claude/skills/|.agents/skills/|g' \
      -e 's/frontmatter `skills:`/정의 첫 줄의 읽을 규칙 스킬 목록/g' \
      -e 's/Skill 도구로/스킬 파일(.agents\/skills\/<이름>\/SKILL.md)을 읽어/g' \
      -e 's/(Claude 아티팩트의 Design 캔버스)//g; s/Claude Design 캔버스/디자인 캔버스/g; s/Claude Design/디자인 캔버스/g' \
    | sed -E 's/`\/(agent-template|stack-check|harness-optimize)/`$\1/g'
}

# Convert a Claude agent definition (.md, frontmatter + body) into a Codex agent (.toml). The preloaded skills: list becomes the first body line (PRELOAD_LINE)
# tools are not carried over (the guard hook restricts tools). Model and effort are added only when chosen with --model-* / --effort-*
to_toml() {  # stdin = rendered .md, stdout = .toml. $1 = model, $2 = effort (omitted when empty)
  awk -v model="${1:-}" -v effort="${2:-}" -v pre="$PRELOAD_LINE" '
    function esc(s) { gsub(/\\/, "\\\\", s); gsub(/"/, "\\\"", s); return s }
    NR == 1 && $0 == "---" { fm = 1; next }
    fm && $0 == "---" { fm = 0; next }
    fm {
      if ($0 ~ /^name: /) name = substr($0, 7)
      else if ($0 ~ /^description: /) desc = substr($0, 14)
      else if ($0 ~ /^skills: *$/) ins = 1
      else if ($0 ~ /^skills: /) { n = split(substr($0, 9), a, /, */); for (i = 1; i <= n; i++) if (a[i] != "") sk = sk (sk ? ", " : "") "`.agents/skills/" a[i] "/SKILL.md`" }
      else if (ins && $0 ~ /^  - /) { s = substr($0, 5); sk = sk (sk ? ", " : "") "`.agents/skills/" s "/SKILL.md`" }
      else ins = 0
      next
    }
    { if ($0 ~ /\047\047\047/) bad = 1; body = body $0 "\n" }
    END {
      if (bad) { print "The agent body contains '\'''\'''\'', so it cannot be converted to TOML" > "/dev/stderr"; exit 1 }
      sub(/^\n+/, "", body)
      if (sk) body = pre sk ".\n\n" body
      printf "name = \"%s\"\ndescription = \"%s\"\n", esc(name), esc(desc)
      if (model != "") printf "model = \"%s\"\n", esc(model)
      if (effort != "") printf "model_reasoning_effort = \"%s\"\n", esc(effort)
      printf "developer_instructions = \047\047\047\n%s\047\047\047\n", body
    }'
}

out_path() {  # template-relative path -> project-relative path
  case "$1" in
    agents/*) if [ "$TOOL" = codex ]; then echo "$AGENT_OUT/$(basename "$1" .md).toml"; else echo "$AGENT_OUT/${1#agents/}"; fi ;;
    skills/*) echo "$SKILL_OUT/${1#skills/}" ;;
    *) echo "$1" ;;
  esac
}
src_of() {  # $1 = shared template folder, $2 = relative path. A file at the same path in the tool folder wins
  local over="$CONTENT/$TOOL/$(basename "$1")/$2"
  if [ -f "$over" ]; then echo "$over"; else echo "$1/$2"; fi
}
files_of() {  # $1 = shared template folder. Relative paths of shared + tool folder files (deduplicated)
  { (cd "$1" && find . -type f ! -name .DS_Store); [ -d "$CONTENT/$TOOL/$(basename "$1")" ] && (cd "$CONTENT/$TOOL/$(basename "$1")" && find . -type f ! -name .DS_Store); } | sed 's|^\./||' | sort -u
}
model_of() {  # $1 = agent name -> "model|effort" (the value chosen for its group)
  case "$LIGHT_GROUP" in *" $1 "*) printf '%s|%s' "$MODEL_LIGHT" "$EFFORT_LIGHT" ;; *) printf '%s|%s' "$MODEL_BUILD" "$EFFORT_BUILD" ;; esac
}
finish() {  # apply tool wording; for agents add the chosen model and convert for Codex; write to $1 (project-relative path)
  local dst="$TARGET/$1"; mkdir -p "$(dirname "$dst")"
  if [ "${1#"$AGENT_OUT"/}" = "$1" ]; then tool_words > "$dst"; return; fi
  local m e; IFS='|' read -r m e <<< "$(model_of "$(basename "${1%.*}")")" || true
  if [ "$TOOL" = codex ]; then tool_words | to_toml "$m" "$e" > "$dst"
  else tool_words | awk -v model="$m" 'NR > 1 && !done && $0 == "---" { if (model != "") print "model: " model; done = 1 } { print }' > "$dst"; fi
}

if [ -n "$LIGHT" ]; then
  if [ -z "$TARGET" ] || [ -z "$AGENTS" ]; then echo "Usage: ./init-project.sh --light --agents <name,...> <project path>"; exit 1; fi
  if [ -n "$BACKEND$DB$FRONTEND$MOBILE_ARG" ]; then echo "--light does not take stack options"; exit 1; fi
  mkdir -p "$TARGET"; TARGET="$(cd "$TARGET" && pwd)"
  ROWS="$(mktemp)"; trap 'rm -f "$ROWS"' EXIT
  for a in $AGENTS; do echo "| \`$a\` | $(sed -n 's/^description: //p' "$AGENT_DIR/$a.md" | head -1) |"; done > "$ROWS"
  files_of "$LIGHT_TEMPLATE" | while IFS= read -r f; do
    case "$f" in agents/*) chosen "$(basename "$f" .md)" || continue ;; CLAUDE.md|AGENTS.md) [ "$f" = "$MAIN" ] || continue ;; esac
    rel="$(out_path "$f")"
    if [ -e "$TARGET/$rel" ]; then
      if [ "$f" != "$MAIN" ]; then echo "! $rel already exists, left as is"; continue; fi
      rel="$MERGE_NAME"; echo "! $MAIN already exists, saved as $MERGE_NAME. Merge the two files."
    fi
    sed -e "/{{AGENT_ROWS}}/r $ROWS" -e '/{{AGENT_ROWS}}/d' "$(src_of "$LIGHT_TEMPLATE" "$f")" | finish "$rel"; echo "+ $rel"
  done
  echo; echo "Agents: $AGENTS"
  exit 0
fi

# With --agents only the stacks those agents use are needed. Unused stacks are filled with $NONE and their skills are not copied
needs() { for a in $AGENTS; do grep -q "^  - {{$1}}$" "$AGENT_DIR/$a.md" && return 0; done; return 1; }
skip_stack() { [ -n "$AGENTS" ] && ! needs "$1"; }
if [ -z "$BACKEND" ] && [ -z "$DB" ] && skip_stack BACKEND && skip_stack DB; then BACKEND="$NONE"; DB="$NONE"; else BACKEND="backend-${BACKEND#backend-}"; DB="db-${DB#db-}"; fi
if [ -z "$FRONTEND" ] && skip_stack FRONTEND; then FRONTEND="$NONE"; else FRONTEND="frontend-${FRONTEND#frontend-}"; fi
stack_ok() { [ "$1" = "$NONE" ] || [ -n "$(sk "$1")" ]; }
if [ -z "$TARGET" ] || ! stack_ok "$BACKEND" || ! stack_ok "$DB" || ! stack_ok "$FRONTEND" || [ "$FRONTEND" = frontend-common ]; then
  echo "Usage: ./init-project.sh --backend <stack> --db <engine> --frontend <stack> <project path>"
  echo "Available stacks:"; list_stacks | awk -F'\t' '{print "  " $1 ": " $2}'
  exit 1
fi
MOBILES=""   # chosen mobile skill names (space separated). none or empty = no mobile
for m in $(echo "$MOBILE_ARG" | tr ',' ' '); do
  [ "$m" = none ] && continue
  m="mobile-${m#mobile-}"
  [ -n "$(sk "$m")" ] || { echo "No such mobile platform: ${m#mobile-} (available: $(names mobile | sed 's/mobile-//' | tr '\n' ' '))"; exit 1; }
  case " $MOBILES " in *" $m "*) ;; *) MOBILES="${MOBILES:+$MOBILES }$m" ;; esac
done
MOBILE_LIST="$(echo "$MOBILES" | sed 's/ /, /g')"
if [ -n "$AGENTS" ] && [ -z "$MOBILES" ]; then
  case " $AGENTS " in *" mobile-"*) echo "mobile-* agents need --mobile"; exit 1 ;; esac
fi
if [ "$BACKEND" != "$NONE" ] && ! dbs_of "$BACKEND" | grep -qx "$DB"; then
  echo "$BACKEND does not support $DB. Available DBs: $(dbs_of "$BACKEND" | tr '\n' ' ')"; exit 1
fi
mkdir -p "$TARGET"
TARGET="$(cd "$TARGET" && pwd)"

render() {  # $1 = source file (absolute), $2 = project-relative target. Drops table rows of unchosen DBs ("| `db-…` |"), <!--mobile--> lines without mobile and lines of the other tool, then fills placeholders
  awk -v tool="$TOOL" -v keep="| \`$DB\` |" -v mobile="${MOBILES:+1}" -v none="$([ "$FRONTEND" = "$NONE" ] && echo 1)" -v agents="$AGENTS" -v org="$({ [ "$2" = "$MAIN" ] || [ "$2" = "$MERGE_NAME" ]; } && echo 1)" '
    none && $0 == "  - frontend-common" { next }
    org && agents != "" && /^\| [^|]+ \| `[a-z-]+` \|/ { split($0, c, "`"); if (index(" " agents " ", " " c[2] " ") == 0) next }
    index($0, "| `db-") == 1 && index($0, keep) != 1 { next }
    /<!--mobile-->/ { if (mobile == "") next; sub(/ ?<!--mobile-->/, "") }
    /<!--claude-->/ { if (tool != "claude") next; sub(/ ?<!--claude-->/, "") }
    /<!--codex-->/ { if (tool != "codex") next; sub(/ ?<!--codex-->/, "") }
    { print }' "$1" \
    | sed -e "s|{{BACKEND}}|$BACKEND|g" -e "s|{{DB}}|$DB|g" -e "s|{{FRONTEND}}|$FRONTEND|g" -e "s|{{MOBILE}}|$MOBILE_LIST|g" | finish "$2"
}
copy() {  # $1 = template-relative path. Copies only when missing
  local rel; rel="$(out_path "$1")"
  if [ -e "$TARGET/$rel" ]; then echo "! $rel already exists, left as is"; return; fi
  render "$(src_of "$TEMPLATE" "$1")" "$rel"; echo "+ $rel"
}

if [ -e "$TARGET/$MAIN" ]; then
  render "$(src_of "$TEMPLATE" "$MAIN")" "$MERGE_NAME"
  echo "! $MAIN already exists, saved as $MERGE_NAME. Merge the two files."
else
  copy "$MAIN"
fi

# Common agents and the chosen stack rule skills (per-project copies; later kit changes are not applied automatically)
for f in "$TEMPLATE"/agents/*.md; do
  chosen "$(basename "$f" .md)" || continue
  case "$(basename "$f")" in mobile-*) [ -n "$MOBILES" ] || continue ;; esac
  copy "agents/$(basename "$f")"
done
COMMON=frontend-common; [ "$FRONTEND" = "$NONE" ] && COMMON="$NONE"
for s in "$BACKEND" "$DB" "$COMMON" "$FRONTEND" $MOBILES; do
  [ "$s" = "$NONE" ] && continue
  if [ -e "$TARGET/$SKILL_OUT/$s" ]; then echo "! $SKILL_OUT/$s/ already exists, left as is"; continue; fi
  src="$(sk "$s")"
  (cd "$src" && find . -type f ! -name .DS_Store | sed 's|^\./||') | while IFS= read -r f; do render "$src/$f" "$SKILL_OUT/$s/$f"; done
  echo "+ $SKILL_OUT/$s/"
done

files_of "$TEMPLATE" | grep '^docs/' | while IFS= read -r f; do
  [ -e "$TARGET/$f" ] || copy "$f" >/dev/null
done
for d in "$TEMPLATE"/docs/*/; do
  name="$(basename "$d")"; mkdir -p "$TARGET/docs/$name"
  [ -n "$(ls -A "$TARGET/docs/$name")" ] || touch "$TARGET/docs/$name/.gitkeep"
done
echo "+ docs/"

echo
echo "Stacks: $BACKEND, $DB, $COMMON, $FRONTEND${MOBILES:+, $MOBILE_LIST}"
if [ -n "$AGENTS" ]; then
  echo "Agents: $AGENTS"
  OUT="$(for f in "$AGENT_DIR"/*.md; do a="$(basename "$f" .md)"; chosen "$a" || printf '%s|' "$a"; done)$NONE"
  echo "Places to tidy up (lines that mention unchosen agents or unused stacks; delete them or hand them to another owner for this project):"
  (cd "$TARGET" && grep -rnoE --include='*.md' --include='*.toml' "$OUT" "${MAIN%.md}"*.md docs/rules "$AGENT_OUT" | sort -u | awk -F: '{k=$1":"$2; if(k!=p){printf "%s  %s:%s  %s", (p==""?"":"\n"), $1, $2, $3; p=k} else printf ", %s", $3} END{print ""}') || true
fi
echo "Next: open $APP in this project and ask it to start from Step 0 (initial setup) ($MAIN section 2)."
