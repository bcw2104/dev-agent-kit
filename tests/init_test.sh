#!/usr/bin/env bash
# init-project.sh 회귀 테스트: 스택 조합마다 임시 폴더에 적용해 고른 스킬만 들어가고 자리표시자가 남지 않는지 본다.
# 사용법: bash tests/init_test.sh
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

LIST="$(bash "$ROOT/init-project.sh" --list)"
[ "$(echo "$LIST" | grep -c '추천:')" = "$(echo "$LIST" | wc -l | tr -d ' ')" ] || fail "--list의 모든 스택에 추천 설명이 있어야 함"
bash "$ROOT/init-project.sh" "$T/x" >/dev/null 2>&1 && fail "스택 없이 실행이 성공함"
bash "$ROOT/init-project.sh" --backend nope --db mysql --frontend react "$T/x" >/dev/null 2>&1 && fail "없는 스택으로 실행이 성공함"

for be in $(echo "$LIST" | awk -F'\t' '$1=="backend"{print $2}'); do
 for db in $(echo "$LIST" | awk -F'\t' '$1=="db"{print $2}'); do
  for fe in $(echo "$LIST" | awk -F'\t' '$1=="frontend"{print $2}'); do
    P="$T/$be-$db-$fe"
    if ! grep -q "^| \`db-$db\` |" "$ROOT/project-template/.claude/skills/backend-$be/SKILL.md"; then
      bash "$ROOT/init-project.sh" --backend "$be" --db "$db" --frontend "$fe" "$P" >/dev/null 2>&1 && fail "$be/$db: 지원하지 않는 조합이 성공함"
      echo "ok - $be + $db 는 지원하지 않는 조합으로 거부됨"; continue
    fi
    bash "$ROOT/init-project.sh" --backend "$be" --db "$db" --frontend "$fe" "$P" >/dev/null
    got="$(ls "$P/.claude/skills" | sort | tr '\n' ' ')"
    want="$(printf '%s\n' "backend-$be" "db-$db" frontend-common "frontend-$fe" | sort | tr '\n' ' ')"
    [ "$got" = "$want" ] || fail "$be/$db/$fe: 복사된 스킬이 다름: $got"
    grep -rl '{{BACKEND}}\|{{DB}}\|{{FRONTEND}}' "$P" && fail "$be/$db/$fe: 자리표시자가 남음"
    grep -q "^  - backend-$be$" "$P/.claude/agents/be-api.md" || fail "$be/$db/$fe: be-api skills에 backend-$be 없음"
    grep -q "^  - frontend-$fe$" "$P/.claude/agents/fe-feature.md" || fail "$be/$db/$fe: fe-feature skills에 frontend-$fe 없음"
    [ "$(ls "$P/.claude/agents" | wc -l | tr -d ' ')" = "$(ls "$ROOT/project-template/.claude/agents" | wc -l | tr -d ' ')" ] || fail "$be/$db/$fe: 에이전트 수가 다름"
    other="$(grep -h '^| `db-' "$P/.claude/skills/backend-$be/SKILL.md" | grep -v "^| \`db-$db\` |" || true)"
    [ -z "$other" ] || fail "$be/$db/$fe: 고르지 않은 DB 행이 남음: $other"
    grep -q "^| \`db-$db\` |" "$P/.claude/skills/backend-$be/SKILL.md" || fail "$be/$db/$fe: 고른 DB 행이 없음"
    grep -q "^  - db-$db$" "$P/.claude/agents/dba.md" || fail "$be/$db/$fe: dba skills에 db-$db 없음"
    echo "ok - $be + $db + $fe"
  done
 done
done

# 다시 실행해도 기존 파일을 덮어쓰지 않는다
echo mine > "$P/.claude/agents/qa.md"
bash "$ROOT/init-project.sh" --backend "$be" --db "$db" --frontend "$fe" "$P" >/dev/null
[ "$(cat "$P/.claude/agents/qa.md")" = mine ] || fail "기존 파일을 덮어씀"
echo "ok - 기존 파일 보존"
echo "all passed"
