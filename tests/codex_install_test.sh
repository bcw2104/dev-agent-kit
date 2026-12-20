#!/usr/bin/env bash
# codex/install.sh regression test: installs into a temp CODEX_HOME and skill folder (the real ~/.codex, ~/.agents are not touched)
# Covers the default (English) install, then --lang ko, and that a later install without --lang keeps ko.
# Usage: bash tests/codex_install_test.sh   (needs node)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fail() { echo "FAIL: $*"; exit 1; }
ok()   { echo "ok - $*"; }
hangul_in() { find "$@" -type f -exec perl -CSD -ne 'if (/[\x{AC00}-\x{D7A3}]/) { print "$ARGV\n"; close ARGV }' {} +; }   # files containing Hangul
unset DEV_AGENT_KIT_LANG

# Copy of the whole kit (both languages)
mkdir -p "$T/kit"; (cd "$ROOT" && tar --exclude .git --exclude .DS_Store -cf - .) | tar -xf - -C "$T/kit"
[ -d "$T/kit/ko/shared" ] && [ -d "$T/kit/ko/codex" ] || fail "kit copy lacks ko/"
C="$T/codex"; S="$T/skills"; mkdir -p "$C" "$S/harness-optimize"
export DEV_AGENT_KIT_LOCAL="$T/common"   # bundle shared by both tools (the real ~/.agents/dev-agent-kit is not touched)
mkdir -p "$T/common/skills/backend-mine"; echo mine > "$T/common/skills/backend-mine/SKILL.md"   # my stack
echo edited > "$S/harness-optimize/SKILL.md"
cat > "$C/hooks.json" <<'EOF'
{"hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"echo mine"},{"type":"command","command":"node /old/guard.js # dev-agent-kit guard"}]}],
          "Stop":[{"hooks":[{"type":"command","command":"echo keep"}]}]}}
EOF
mkdir -p "$C/backup-dev-agent-kit-00000000-000000"   # old backup: removed once a new backup is made
run() { CODEX_HOME="$C" AGENTS_SKILLS_DIR="$S" bash "$T/kit/codex/install.sh" "$@" >/dev/null; }
run; run   # running twice gives the same result

for s in agent-template harness-optimize stack-check; do
  [ -f "$S/$s/SKILL.md" ] && [ -f "$S/$s/agents/openai.yaml" ] || fail "$s skill not installed"
done
cmp -s "$ROOT/codex/global/skills/harness-optimize/SKILL.md" "$S/harness-optimize/SKILL.md" || fail "English global skill not installed by default"
grep -rqx edited "$C"/backup-dev-agent-kit-*/skills/harness-optimize/SKILL.md || fail "existing skill with different content not backed up"
grep -q "$T/common/codex/init-project.sh --list-agents" "$S/agent-template/SKILL.md" || fail "kit path not filled in agent-template"
grep -rq "{{KIT_" "$S" && fail "{{KIT_DIR}} or {{KIT_REPO}} left"
[ "$(cat "$T/common/LANG")" = en ] || fail "default install must write LANG=en"
[ -z "$(hangul_in "$S")" ] || fail "default install put Korean skills: $(hangul_in "$S" | head -3)"
ok "global skills installed (English by default) + backup + kit paths filled"

node -e '
  const s = require(process.argv[1]), guard = process.argv[2];
  const cmds = (ev) => (s.hooks[ev] || []).flatMap(e => e.hooks.map(h => h.command));
  const fail = (m) => { console.log("FAIL: " + m); process.exit(1); };
  const g = cmds("PreToolUse").filter(c => c.includes("dev-agent-kit guard"));
  if (g.length !== 1 || !g[0].includes(guard)) fail("guard hook registered wrong: " + JSON.stringify(g));
  if (!cmds("PreToolUse").includes("echo mine") || !cmds("Stop").includes("echo keep")) fail("user hooks removed");
  const m = s.hooks.PreToolUse.find(e => e.hooks.some(h => h.command === g[0])).matcher;
  for (const t of ["Bash", "apply_patch"]) if (!new RegExp(m).test(t)) fail(`matcher does not catch ${t}: ${m}`);
' "$C/hooks.json" "$T/common/shared/hooks/guard.js"
ok "hooks.json: one guard hook (old path replaced), user hooks kept"

# --lang ko: Korean global skills, LANG=ko, Korean templates in the bundle; a later install without --lang keeps ko
CODEX_HOME="$C" AGENTS_SKILLS_DIR="$S" bash "$T/kit/codex/install.sh" --lang xx >/dev/null 2>&1 && fail "unknown --lang succeeded"
run --lang ko
[ "$(cat "$T/common/LANG")" = ko ] || fail "--lang ko must write LANG=ko"
cmp -s "$ROOT/ko/codex/global/skills/harness-optimize/SKILL.md" "$S/harness-optimize/SKILL.md" || fail "--lang ko did not install Korean global skills"
cmp -s "$ROOT/ko/codex/global/skills/harness-optimize/agents/openai.yaml" "$S/harness-optimize/agents/openai.yaml" || fail "--lang ko did not install the Korean openai.yaml"
[ -n "$(hangul_in "$S/agent-template")" ] || fail "--lang ko: agent-template is not Korean"
grep -q "$T/common/codex/init-project.sh --list-agents" "$S/agent-template/SKILL.md" && ! grep -rq "{{KIT_" "$S" || fail "--lang ko: kit paths not filled"
[ -f "$T/common/ko/shared/project-template/agents/be-api.md" ] && [ -f "$T/common/ko/codex/project-template/AGENTS.md" ] || fail "bundle lacks the Korean templates"
run
[ "$(cat "$T/common/LANG")" = ko ] || fail "install without --lang did not keep ko"
cmp -s "$ROOT/ko/codex/global/skills/harness-optimize/SKILL.md" "$S/harness-optimize/SKILL.md" || fail "install without --lang switched skills back to English"
ok "--lang ko installs Korean skills and LANG=ko; a later install without --lang keeps ko"

# Works without the kit folder through the bundle: applying to a project (in the bundle's language), guard hook
[ -f "$T/common/KIT_REPO" ] || fail "bundle not in the shared location"
rm -rf "$T/kit"
R="$T/common"
bash "$R/codex/init-project.sh" --backend node --db none --frontend vanilla "$T/after" >/dev/null || fail "applying from the bundle after deleting the kit failed"
[ -f "$T/after/AGENTS.md" ] || fail "operating rules not copied after deleting the kit"
grep -q '먼저 읽을 규칙' "$T/after/.codex/agents/be-api.toml" || fail "bundle LANG=ko not used as the init-project.sh default"
bash "$R/codex/init-project.sh" --lang en --backend node --db none --frontend vanilla "$T/after-en" >/dev/null || fail "--lang en from the bundle failed"
grep -q 'Rules to read first' "$T/after-en/.codex/agents/be-api.toml" || fail "--lang en does not override the bundle LANG"
out="$(echo '{"agent_type":"qa","tool_name":"Bash","tool_input":{"command":"git commit -m x"},"cwd":"/nowhere"}' | node "$R/shared/hooks/guard.js")"
echo "$out" | grep -q '"deny"' || fail "guard hook does not block after deleting the kit"
node "$R/shared/stack-check/check.js" "$T/after" >/dev/null || fail "stack-check failed after deleting the kit (Korean project)"
node "$R/shared/stack-check/check.js" "$T/after-en" >/dev/null || fail "stack-check failed after deleting the kit (English project)"
grep -q "$T/kit" "$S/agent-template/SKILL.md" || fail "{{KIT_REPO}} not replaced by the kit repository path"
[ -f "$R/skills/backend-mine/SKILL.md" ] || fail "reinstall removed my stack"
ok "works without the kit folder (bundle $R), my stack kept"
[ "$(ls -d "$C"/backup-dev-agent-kit-* 2>/dev/null | wc -l | tr -d " ")" = 1 ] || fail "not exactly one backup left"
[ ! -e "$C/backup-dev-agent-kit-00000000-000000" ] || fail "old backup not removed"
ok "only the latest backup kept"
echo "all passed"
