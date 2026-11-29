#!/usr/bin/env bash
# install.sh 회귀 테스트: 임시 CLAUDE_CONFIG_DIR에 설치해 본다 (실제 ~/.claude 는 건드리지 않는다)
# 사용법: bash tests/install_test.sh   (node 필요)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fail() { echo "FAIL: $*"; exit 1; }
ok()   { echo "ok - $*"; }

# 키트 사본 (local/ 없이)
mkdir -p "$T/kit"; cp -R "$ROOT/install.sh" "$ROOT/global" "$ROOT/hooks" "$ROOT/project-template" "$T/kit/"
C="$T/claude"; mkdir -p "$C"
run() { CLAUDE_CONFIG_DIR="$C" bash "$T/kit/install.sh" >/dev/null; }

# 예전 버전이 남긴 상태: 자동 동기화 훅, 전역 키트 에이전트(manifest), 사용자 전역 에이전트, 외부 스킬, 내용이 다른 harness-optimize, deny 규칙
mkdir -p "$C/agents" "$C/skills/harness-optimize" "$C/skills/aws-x" "$C/.dev-company-sync"
echo old > "$C/agents/be-api.md"; echo mine > "$C/agents/my.md"; echo ext > "$C/skills/aws-x/SKILL.md"
echo edited > "$C/skills/harness-optimize/SKILL.md"
printf 'x\tagents/be-api.md\nx\tskills/harness-optimize/SKILL.md\n' > "$C/.dev-company-sync/manifest"
cat > "$C/settings.json" <<'EOF'
{"permissions":{"deny":["Bash(git push *)"]},
 "hooks":{"SessionStart":[{"matcher":"startup","hooks":[{"type":"command","command":"bash x/sync.sh --hook # dev-company-kit sync"}]}],
          "SessionEnd":[{"hooks":[{"type":"command","command":"bash x/sync.sh --hook # dev-company-kit sync"},{"type":"command","command":"echo keep"}]}],
          "PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"echo mine"}]}]}}
EOF
run; run   # 두 번 실행해도 결과가 같아야 한다

cmp -s "$ROOT/global/skills/harness-optimize/SKILL.md" "$C/skills/harness-optimize/SKILL.md" || fail "전역 스킬이 설치되지 않음"
grep -rqx edited "$C"/backup-dev-company-*/skills/harness-optimize/SKILL.md || fail "내용이 다른 기존 스킬을 백업하지 않음"
grep -q "Bash($T/kit/init-project.sh:\*)" "$C/skills/agent-template/SKILL.md" || fail "agent-template에 키트 경로가 채워지지 않음"
grep -q "{{KIT_DIR}}" "$C/skills/agent-template/SKILL.md" && fail "{{KIT_DIR}}가 남음"
ok "전역 스킬 설치 + 백업 + 키트 경로 치환"

[ ! -e "$C/agents/be-api.md" ] || fail "예전 전역 키트 에이전트가 남음"
grep -rqx old "$C"/backup-dev-company-*/agents/be-api.md || fail "지우기 전에 백업하지 않음"
[ -e "$C/agents/my.md" ] && [ -e "$C/skills/aws-x/SKILL.md" ] || fail "사용자 에이전트·외부 스킬이 지워짐"
[ ! -e "$C/.dev-company-sync" ] || fail "예전 동기화 상태 폴더가 남음"
ok "예전 전역 키트 파일 정리"

node -e '
  const s = require(process.argv[1]), guard = process.argv[2];
  const cmds = (ev) => (s.hooks[ev] || []).flatMap(e => e.hooks.map(h => h.command));
  const all = ["SessionStart", "SessionEnd", "PreToolUse"].flatMap(cmds);
  const fail = (m) => { console.log("FAIL: " + m); process.exit(1); };
  if (all.some(c => c.includes("dev-company-kit sync"))) fail("자동 동기화 훅이 남음");
  if (!cmds("SessionEnd").includes("echo keep") || !cmds("PreToolUse").includes("echo mine")) fail("사용자 훅이 지워짐");
  const g = cmds("PreToolUse").filter(c => c.includes("dev-company-kit guard"));
  if (g.length !== 1 || !g[0].includes(guard)) fail("가드 훅 등록이 잘못됨: " + JSON.stringify(g));
  if (!s.permissions.deny.includes("Bash(git push *)")) fail("deny 규칙이 지워짐");
  if (!(s.permissions.ask || []).length) fail("ask 규칙이 병합되지 않음");
' "$C/settings.json" "$T/kit/hooks/guard.js"
ok "settings.json: 권한 병합, 가드 훅 1개, 동기화 훅 제거, 사용자 훅·deny 보존"

# local/overlay 덧붙임
mkdir -p "$T/kit/local/overlay/global/skills/harness-optimize"; echo LOCAL-ONLY > "$T/kit/local/overlay/global/skills/harness-optimize/SKILL.md"
run
grep -q LOCAL-ONLY "$C/skills/harness-optimize/SKILL.md" || fail "덧붙임이 붙지 않음"
grep -q LOCAL-ONLY "$T/kit/global/skills/harness-optimize/SKILL.md" && fail "덧붙임이 저장소 파일에 들어감"
ok "local/overlay 덧붙임"

echo "all passed"
