#!/usr/bin/env bash
# init-project.sh regression test (based on claude/init-project.sh, with Codex conversion checks at the end): applies each stack combination to a temp folder and checks that only the chosen skills go in and no placeholder is left.
# English is the default; a Korean section at the end runs full and light projects with --lang ko for both tools.
# Usage: bash tests/init_test.sh
set -euo pipefail
export DEV_AGENT_KIT_LOCAL="$(mktemp -d)"   # do not use the real my-stack folder
unset DEV_AGENT_KIT_LANG                     # the language default is tested explicitly below
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fail() { echo "FAIL: $*"; exit 1; }
hangul_in() { find "$@" -type f -exec perl -CSD -ne 'if (/[\x{AC00}-\x{D7A3}]/) { print "$ARGV\n"; close ARGV }' {} +; }   # files containing Hangul
CLAUDE_ONLY='claude|omitClaudeMd|Skill tool|Skill 도구|\{\{|<!--mobile-->'   # must not be left in a Codex project (both languages)

LIST="$(bash "$ROOT/claude/init-project.sh" --list)"
[ "$(echo "$LIST" | grep -c 'Recommended:')" = "$(echo "$LIST" | wc -l | tr -d ' ')" ] || fail "every stack in --list needs a recommendation"
bash "$ROOT/claude/init-project.sh" "$T/x" >/dev/null 2>&1 && fail "running without stacks succeeded"
bash "$ROOT/claude/init-project.sh" --backend nope --db mysql --frontend react "$T/x" >/dev/null 2>&1 && fail "running with an unknown stack succeeded"

for be in $(echo "$LIST" | awk -F'\t' '$1=="backend"{print $2}'); do
 for db in $(echo "$LIST" | awk -F'\t' '$1=="db"{print $2}'); do
  for fe in $(echo "$LIST" | awk -F'\t' '$1=="frontend"{print $2}'); do
    P="$T/$be-$db-$fe"
    if ! grep -q "^| \`db-$db\` |" "$ROOT/shared/project-template/skills/backend-$be/SKILL.md"; then
      bash "$ROOT/claude/init-project.sh" --backend "$be" --db "$db" --frontend "$fe" "$P" >/dev/null 2>&1 && fail "$be/$db: an unsupported combination succeeded"
      echo "ok - $be + $db rejected as unsupported"; continue
    fi
    bash "$ROOT/claude/init-project.sh" --backend "$be" --db "$db" --frontend "$fe" "$P" >/dev/null
    got="$(ls "$P/.claude/skills" | sort | tr '\n' ' ')"
    want="$(printf '%s\n' "backend-$be" "db-$db" frontend-common "frontend-$fe" | sort | tr '\n' ' ')"
    [ "$got" = "$want" ] || fail "$be/$db/$fe: copied skills differ: $got"
    grep -rl '{{BACKEND}}\|{{DB}}\|{{FRONTEND}}' "$P" && fail "$be/$db/$fe: placeholder left"
    grep -q "^  - backend-$be$" "$P/.claude/agents/be-api.md" || fail "$be/$db/$fe: be-api skills lack backend-$be"
    grep -q "^  - frontend-$fe$" "$P/.claude/agents/fe-feature.md" || fail "$be/$db/$fe: fe-feature skills lack frontend-$fe"
    [ "$(ls "$P/.claude/agents" | wc -l | tr -d ' ')" = "$(ls "$ROOT/shared/project-template/agents" | grep -vc '^mobile-')" ] || fail "$be/$db/$fe: agent count differs"
    other="$(grep -h '^| `db-' "$P/.claude/skills/backend-$be/SKILL.md" | grep -v "^| \`db-$db\` |" || true)"
    [ -z "$other" ] || fail "$be/$db/$fe: rows of unchosen DBs left: $other"
    grep -q "^| \`db-$db\` |" "$P/.claude/skills/backend-$be/SKILL.md" || fail "$be/$db/$fe: row of the chosen DB missing"
    grep -q "^  - db-$db$" "$P/.claude/agents/dba.md" || fail "$be/$db/$fe: dba skills lack db-$db"
    echo "ok - $be + $db + $fe"
  done
 done
done
grep -q '^## Rules to read first$' "$P/.claude/agents/be-api.md" || fail "default language: agents are not English"
[ -z "$(hangul_in "$P")" ] || fail "default language: Korean text in an English project: $(hangul_in "$P" | head -3)"
echo "ok - English by default (no Hangul in the project)"

# Mobile: when chosen, mobile-* agents and only the chosen platform skills go in; otherwise no mobile agents or lines
MOB="$(echo "$LIST" | awk -F'\t' '$1=="mobile"{print $2}' | tr '\n' ',' | sed 's/,$//')"
if [ -n "$MOB" ]; then
  M="$T/mobile-all"; bash "$ROOT/claude/init-project.sh" --backend "$be" --db "$db" --frontend "$fe" --mobile "$MOB" "$M" >/dev/null
  for m in $(echo "$MOB" | tr ',' ' '); do [ -f "$M/.claude/skills/mobile-$m/SKILL.md" ] || fail "mobile-$m skill not copied"; done
  [ -f "$M/.claude/agents/mobile-feature.md" ] || fail "mobile chosen but no mobile-feature"
  grep -rq '<!--mobile-->' "$M" && fail "mobile marker (<!--mobile-->) left"
  grep -q 'mobile-feature' "$M/CLAUDE.md" || fail "mobile chosen but no mobile row in CLAUDE.md"
  first="${MOB%%,*}"; O="$T/mobile-one"; bash "$ROOT/claude/init-project.sh" --backend "$be" --db "$db" --frontend "$fe" --mobile "$first" "$O" >/dev/null
  [ "$(ls "$O/.claude/skills" | grep -c '^mobile-')" = 1 ] || fail "one platform chosen but mobile skill count differs"
  grep -q "mobile-$first" "$O/.claude/agents/mobile-feature.md" || fail "{{MOBILE}} not replaced by the chosen platform"
  echo "ok - mobile chosen ($MOB / $first)"
fi
grep -rqE 'mobile-[a-z]' "$P/.claude/agents" "$P/CLAUDE.md" "$P/docs/rules" && fail "mobile not chosen but mobile agents or lines left: $(grep -rnoE 'mobile-[a-z]+' "$P/.claude/agents" "$P/CLAUDE.md" "$P/docs/rules" | head -3)"
bash "$ROOT/claude/init-project.sh" --backend "$be" --db "$db" --frontend "$fe" --mobile nope "$T/bad" >/dev/null 2>&1 && fail "unknown mobile platform succeeded"
echo "ok - no mobile means no mobile elements"

# Running again does not overwrite existing files
echo mine > "$P/.claude/agents/qa.md"
bash "$ROOT/claude/init-project.sh" --backend "$be" --db "$db" --frontend "$fe" "$P" >/dev/null
[ "$(cat "$P/.claude/agents/qa.md")" = mine ] || fail "existing file overwritten"
echo "ok - existing files kept"

# --agents: only the chosen agents and the stacks they use go in
INIT="$ROOT/claude/init-project.sh"
[ "$(bash "$INIT" --list-agents | wc -l | tr -d ' ')" = "$(ls "$ROOT"/shared/project-template/agents/*.md "$ROOT"/shared/project-template-light/agents/*.md | wc -l | tr -d ' ')" ] || fail "--list-agents count differs"
A="$T/api-only"; OUT="$(bash "$INIT" --backend node --db none --agents be-api,be-reviewer,security-reviewer "$A")" || fail "--agents without a frontend failed (unused stack value breaks init-project.sh)"
[ "$(ls "$A/.claude/agents" | tr '\n' ' ')" = "be-api.md be-reviewer.md security-reviewer.md " ] || fail "--agents must copy only the chosen agents"
[ "$(ls "$A/.claude/skills" | sort | tr '\n' ' ')" = "backend-node db-none " ] || fail "an unused frontend skill went in"
grep -q '^  - frontend' "$A/.claude/agents/security-reviewer.md" && fail "an agent preloads a frontend skill that is not there"
grep -q '^| [^|]* | `fe-feature` |' "$A/CLAUDE.md" && fail "an unchosen agent left in the org table"
grep -q '^| [^|]* | `be-api` |' "$A/CLAUDE.md" || fail "a chosen agent missing from the org table"
grep -rq '{{' "$A/.claude/agents" "$A/CLAUDE.md" "$A/docs/rules" && fail "--agents: placeholder left"
echo "$OUT" | grep -q 'docs/rules/ownership.md:.*fe-feature' || fail "places to tidy up not printed"
bash "$INIT" --agents planning-spec "$T/plan-only" >/dev/null || fail "agents that use no stack must go in without stacks"
grep -rq 'N/A' "$T/plan-only/CLAUDE.md" "$T/plan-only/docs/rules" || fail "unused stacks must be filled with N/A"
for bad in "--agents be-api" "--agents fe-feature" "--agents mobile-feature" "--agents nope" "--light" "--light --agents be-api" "--light --agents developer --backend node"; do
  # shellcheck disable=SC2086
  bash "$INIT" $bad "$T/bad-agents" >/dev/null 2>&1 && fail "a wrong combination succeeded: $bad"
done
[ ! -e "$T/bad-agents" ] || fail "a rejected combination created the folder"
echo "ok - choosing agents"

# Models: only the value chosen per group goes in; without a choice there is no model line (tool default)
MD="$T/model"; bash "$INIT" --agents be-api,qa --backend node --db none --model-build opus --model-light sonnet "$MD" >/dev/null
grep -qx 'model: opus' "$MD/.claude/agents/be-api.md" || fail "models: build group (be-api) lacks opus"
grep -qx 'model: sonnet' "$MD/.claude/agents/qa.md" || fail "models: planning/QA group (qa) lacks sonnet"
[ "$(awk '/^---$/{n++; next} n==1' "$MD/.claude/agents/be-api.md" | grep -c '^model:')" = 1 ] || fail "models: must appear once, inside the frontmatter"
MD="$T/model-none"; bash "$INIT" --agents be-api --backend node --db none "$MD" >/dev/null
! grep -q '^model' "$MD/.claude/agents/be-api.md" || fail "models: model line present without a choice"
MD="$T/model-x"; bash "$ROOT/codex/init-project.sh" --agents be-api,qa --backend node --db none --model-build m-build --effort-build high --effort-light low "$MD" >/dev/null
grep -qx 'model = "m-build"' "$MD/.codex/agents/be-api.toml" && grep -qx 'model_reasoning_effort = "high"' "$MD/.codex/agents/be-api.toml" || fail "models: Codex build group values missing"
! grep -q '^model = ' "$MD/.codex/agents/qa.toml" && grep -qx 'model_reasoning_effort = "low"' "$MD/.codex/agents/qa.toml" || fail "models: Codex QA group values wrong"
! bash "$INIT" --agents qa --effort-build high "$T/model-e" >/dev/null 2>&1 || fail "models: --effort accepted by the Claude version"
echo "ok - models per group"

# --light: light rules and the chosen agents only. Existing files are not overwritten
light_agents_ok() {  # $1 = light template folder
  local f n k
  for f in "$1"/agents/*.md; do
    n="$(basename "$f" .md)"
    for k in "name: $n" "description: ..*" "tools: ..*" "omitClaudeMd: true"; do sed -n '2,/^---$/p' "$f" | grep -q "^$k$" || fail "light/$n: frontmatter lacks '$k' ($1)"; done
    grep -q '`docs/project.md`' "$f" || fail "light/$n: does not read the project-specific content (docs/project.md) ($1)"
  done
}
light_agents_ok "$ROOT/shared/project-template-light"; light_agents_ok "$ROOT/ko/shared/project-template-light"
G="$T/light"; bash "$INIT" --light --agents researcher,developer "$G" >/dev/null
[ "$(ls "$G/.claude/agents" | tr '\n' ' ')" = "developer.md researcher.md " ] || fail "light: only the chosen agents must go in"
[ ! -e "$G/.claude/skills" ] || fail "light: stack skills went in"
[ "$(grep -c '^| `' "$G/CLAUDE.md")" = 2 ] || fail "light: agent table differs"
grep -rq '{{' "$G" && fail "light: placeholder left"
[ -z "$(hangul_in "$G")" ] || fail "light: Korean text in an English project"
for r in $(sed -n 's/^@//p' "$G/CLAUDE.md"); do [ -f "$G/$r" ] || fail "light: $r missing"; done
echo mine > "$G/docs/decisions.md"; echo mine > "$G/CLAUDE.md"
bash "$INIT" --light --agents reviewer "$G" >/dev/null
[ "$(cat "$G/docs/decisions.md" "$G/CLAUDE.md" | tr '\n' ' ')" = "mine mine " ] && [ -f "$G/CLAUDE.dev-company.md" ] || fail "light: existing file overwritten"
echo "ok - light project"

# Codex version: the same templates go into AGENTS.md, .codex/agents/*.toml, .agents/skills/ and no Claude-only words are left
CX="$ROOT/codex/init-project.sh"
codex_ok() {  # $1 = Codex web/app project, $2 = "Read" mark of AGENTS.md, $3 = preload line start, $4 = Claude project to compare skills with
  local X="$1" r
  [ -f "$X/AGENTS.md" ] && [ ! -e "$X/CLAUDE.md" ] && [ ! -e "$X/.claude" ] || fail "codex: only AGENTS.md expected ($X)"
  [ "$(ls "$X/.codex/agents" | grep -c '\.toml$')" = "$(ls "$ROOT/shared/project-template/agents" | wc -l | tr -d ' ')" ] || fail "codex: agent count differs ($X)"
  [ "$(ls "$X/.agents/skills" | sort | tr '\n' ' ')" = "$(ls "$4/.claude/skills" | sort | tr '\n' ' ')" ] || fail "codex: skills differ from the Claude version ($X)"
  grep -rqiE "$CLAUDE_ONLY" "$X/.codex" "$X/.agents" "$X/docs" "$X/AGENTS.md" && fail "codex: Claude-only words or placeholders left: $(grep -rliE "$CLAUDE_ONLY" "$X/.codex" "$X/.agents" "$X/docs" "$X/AGENTS.md" | head -3)"
  grep -q "\.agents/skills/backend-$be/SKILL\.md" "$X/.codex/agents/be-api.toml" || fail "codex: be-api does not read the backend skill ($X)"
  grep -q "^$3.*\.agents/skills/backend-$be/SKILL\.md" "$X/.codex/agents/be-api.toml" || fail "codex: be-api preload line is not '$3...' ($X)"
  for r in $(sed -n "s/^$2\`\(.*\)\`\$/\1/p" "$X/AGENTS.md"); do [ -f "$X/$r" ] || fail "codex: $r of AGENTS.md missing ($X)"; done
  [ "$(grep -c "^$2\`docs/rules/" "$X/AGENTS.md")" = "$(ls "$ROOT/shared/project-template/docs/rules" | wc -l | tr -d ' ')" ] || fail "codex: AGENTS.md does not make the PM read all of docs/rules ($X)"
  [ "$(wc -c < "$X/AGENTS.md")" -lt 30000 ] || fail "codex: AGENTS.md is close to the Codex default limit (32KiB) ($X)"
  node -e '
    // Minimal TOML check: the three keys exist and developer_instructions is closed (Codex requires these three)
    const fs = require("fs");
    for (const f of process.argv.slice(1)) {
      const t = fs.readFileSync(f, "utf8");
      if (!/^name = "[a-z0-9-]+"\ndescription = ".+"\ndeveloper_instructions = \x27{3}\n[\s\S]+\x27{3}\n$/.test(t)) { console.log("FAIL: codex: TOML format differs: " + f); process.exit(1); }
    }' "$X"/.codex/agents/*.toml
}
X="$T/codex"; bash "$CX" --backend "$be" --db "$db" --frontend "$fe" --mobile "$MOB" "$X" >/dev/null
codex_ok "$X" "Read: " "Read the following rule skill files before work" "$M"
[ -z "$(hangul_in "$X")" ] || fail "codex: Korean text in an English project: $(hangul_in "$X" | head -3)"
L="$T/codex-light"; bash "$CX" --light --agents developer,reviewer "$L" >/dev/null
[ "$(ls "$L/.codex/agents" | tr '\n' ' ')" = "developer.toml reviewer.toml " ] && [ "$(grep -c '^| `' "$L/AGENTS.md")" = 2 ] || fail "codex light: agents differ"
grep -rqiE "$CLAUDE_ONLY" "$L" && fail "codex light: Claude-only words left: $(grep -rliE "$CLAUDE_ONLY" "$L" | head -3)"
bash "$CX" --light --agents researcher "$L" >/dev/null; [ -f "$L/AGENTS.dev-company.md" ] || fail "codex light: existing AGENTS.md overwritten"
bash "$ROOT/shared/init-project.sh" --backend node --db none --frontend vanilla "$T/notool" >/dev/null 2>&1 && fail "running without --tool succeeded"
echo "ok - Codex version"

# Korean (--lang ko): content comes from ko/, script messages stay English, Codex conversion leaves no Claude-only words
KL="$(bash "$INIT" --lang ko --list)"
[ "$(echo "$KL" | grep -c '추천:')" = "$(echo "$KL" | wc -l | tr -d ' ')" ] || fail "ko: every stack in --list needs a recommendation (추천:)"
[ "$(echo "$KL" | wc -l)" = "$(echo "$LIST" | wc -l)" ] || fail "ko: --list has a different number of stacks than English"
KC="$T/ko-claude"; OUT="$(bash "$INIT" --lang ko --backend "$be" --db "$db" --frontend "$fe" --mobile "$MOB" "$KC")"
echo "$OUT" | grep -q '^Next: ' || fail "ko: script messages must stay English"
for f in "$KC"/.claude/agents/*.md; do grep -q '^## 먼저 읽을 규칙$' "$f" || fail "ko: $(basename "$f") is not Korean (no '## 먼저 읽을 규칙')"; done
[ "$(ls "$KC/.claude/agents" | tr '\n' ' ')" = "$(ls "$M/.claude/agents" | tr '\n' ' ')" ] && [ "$(ls "$KC/.claude/skills" | tr '\n' ' ')" = "$(ls "$M/.claude/skills" | tr '\n' ' ')" ] || fail "ko: agents or skills differ from English"
grep -rq '{{\|<!--mobile-->\|<!--codex-->' "$KC" && fail "ko: placeholder or marker left"
grep -q '^| `db-' "$KC/.claude/skills/backend-$be/SKILL.md" && [ "$(grep -c '^| `db-' "$KC/.claude/skills/backend-$be/SKILL.md")" = 1 ] || fail "ko: DB rows not reduced to the chosen DB"
for r in $(sed -n 's/^@//p' "$KC/CLAUDE.md"); do [ -f "$KC/$r" ] || fail "ko: $r missing"; done
[ -n "$(hangul_in "$KC/CLAUDE.md" "$KC/docs/rules")" ] || fail "ko: CLAUDE.md and docs/rules are not Korean"
bash "$INIT" --lang ko --agents planning-spec "$T/ko-plan" >/dev/null && grep -rq '해당 없음' "$T/ko-plan/CLAUDE.md" "$T/ko-plan/docs/rules" || fail "ko: unused stacks must be filled with 해당 없음"
KX="$T/ko-codex"; bash "$CX" --lang ko --backend "$be" --db "$db" --frontend "$fe" --mobile "$MOB" "$KX" >/dev/null
codex_ok "$KX" "읽음: " "작업 전에 다음 규칙 스킬 파일을 읽는다" "$KC"
grep -q '먼저 읽을 규칙' "$KX/.codex/agents/be-api.toml" || fail "ko codex: agents are not Korean"
KG="$T/ko-light"; bash "$INIT" --lang ko --light --agents researcher,developer "$KG" >/dev/null
[ "$(ls "$KG/.claude/agents" | tr '\n' ' ')" = "developer.md researcher.md " ] && [ "$(grep -c '^| `' "$KG/CLAUDE.md")" = 2 ] || fail "ko light: agents differ"
[ -n "$(hangul_in "$KG/CLAUDE.md")" ] && [ -n "$(hangul_in "$KG/.claude/agents")" ] || fail "ko light: files are not Korean"
grep -rq '{{' "$KG" && fail "ko light: placeholder left"
KGX="$T/ko-codex-light"; bash "$CX" --lang ko --light --agents developer,reviewer "$KGX" >/dev/null
[ "$(ls "$KGX/.codex/agents" | tr '\n' ' ')" = "developer.toml reviewer.toml " ] && [ -n "$(hangul_in "$KGX/AGENTS.md")" ] || fail "ko codex light: agents differ or not Korean"
grep -rqiE "$CLAUDE_ONLY" "$KGX" && fail "ko codex light: Claude-only words left: $(grep -rliE "$CLAUDE_ONLY" "$KGX" | head -3)"
# Language default: DEV_AGENT_KIT_LANG when there is no bundle LANG file, --lang wins, unknown languages are rejected
DEV_AGENT_KIT_LANG=ko bash "$INIT" --agents qa "$T/env-ko" >/dev/null && grep -q '^## 먼저 읽을 규칙$' "$T/env-ko/.claude/agents/qa.md" || fail "DEV_AGENT_KIT_LANG=ko not used"
DEV_AGENT_KIT_LANG=ko bash "$INIT" --lang en --agents qa "$T/env-en" >/dev/null && grep -q '^## Rules to read first$' "$T/env-en/.claude/agents/qa.md" || fail "--lang en does not override DEV_AGENT_KIT_LANG"
bash "$INIT" --lang xx --agents qa "$T/bad-lang" >/dev/null 2>&1 && fail "unknown --lang succeeded"
[ ! -e "$T/bad-lang" ] || fail "unknown --lang created the folder"
echo "ok - Korean (--lang ko) for Claude and Codex, web/app and light"

# My stack: stacks the user creates after installing are looked up in DEV_AGENT_KIT_LOCAL/skills and win over the kit's with the same name
LS="$DEV_AGENT_KIT_LOCAL/skills"; mkdir -p "$LS/backend-mine" "$LS/backend-node"
sed 's/^name: backend-node$/name: backend-mine/; s/^description: /description: my stack test. /' "$ROOT/shared/project-template/skills/backend-node/SKILL.md" > "$LS/backend-mine/SKILL.md"
{ cat "$ROOT/shared/project-template/skills/backend-node/SKILL.md"; echo "LOCAL-OVERRIDE"; } > "$LS/backend-node/SKILL.md"
L2="$(bash "$ROOT/claude/init-project.sh" --list)"   # grep -q may close the pipe early and fail under pipefail, so read into a variable
echo "$L2" | grep -q $'^backend\tmine\t.*(my stack)' || fail "my stack not shown as (my stack) in --list"
[ "$(echo "$L2" | grep -c $'^backend\tnode\t')" = 1 ] || fail "kit and my stack with the same name listed twice"
for tool in claude codex; do
  D="$T/mine-$tool"; bash "$ROOT/$tool/init-project.sh" --agents be-api --backend mine --db none "$D" >/dev/null || fail "$tool: applying with my stack failed"
  sd="$D/.claude/skills"; [ "$tool" = codex ] && sd="$D/.agents/skills"
  grep -q '^name: backend-mine$' "$sd/backend-mine/SKILL.md" || fail "$tool: my stack skill not copied"
  bash "$ROOT/$tool/init-project.sh" --agents be-api --backend node --db none "$D-node" >/dev/null
  grep -q LOCAL-OVERRIDE "$D-node/${sd#"$D/"}/backend-node/SKILL.md" || fail "$tool: my stack must win with the same name"
done
node "$ROOT/shared/stack-check/check.js" "$T/mine-claude" >/dev/null || fail "stack-check failed on a my-stack project"
node "$ROOT/shared/stack-check/check.js" "$KC" >/dev/null || fail "stack-check failed on a Korean project"
node "$ROOT/shared/stack-check/check.js" "$KX" >/dev/null || fail "stack-check failed on a Korean Codex project"
node "$ROOT/shared/stack-check/check.js" "$X" >/dev/null || fail "stack-check failed on an English Codex project"
# Flutter has ios/ and android/ folders too: it must be read as flutter, not native. A broken symlink must not crash the walk
F="$T/flutter"; mkdir -p "$F/android/app" "$F/ios/Runner.xcodeproj"; printf 'dependencies:\n  flutter:\n    sdk: flutter\n' > "$F/pubspec.yaml"
echo 'plugins { id("com.android.application") }' > "$F/android/app/build.gradle.kts"; ln -s missing-target "$F/.env"
FO="$(node "$ROOT/shared/stack-check/check.js" "$F")" || fail "stack-check crashed on a broken symlink"
echo "$FO" | grep -q '^| Mobile | - | flutter |' || fail "stack-check must read a Flutter project as flutter"
rm -rf "$DEV_AGENT_KIT_LOCAL"
echo "ok - my stack, stack-check in both languages"
echo "all passed"
