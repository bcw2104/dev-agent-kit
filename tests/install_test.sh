#!/usr/bin/env bash
# claude/install.sh regression test: installs into a temp CLAUDE_CONFIG_DIR (the real ~/.claude is not touched)
# Covers the default (English) install, then --lang ko, and that a later install without --lang keeps ko.
# Usage: bash tests/install_test.sh   (needs node)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fail() { echo "FAIL: $*"; exit 1; }
ok()   { echo "ok - $*"; }
hangul_in() { find "$@" -type f -exec perl -CSD -ne 'if (/[\x{AC00}-\x{D7A3}]/) { print "$ARGV\n"; close ARGV }' {} +; }   # files containing Hangul
unset DEV_AGENT_KIT_LANG

# Copy of the whole kit (both languages)
mkdir -p "$T/kit"; (cd "$ROOT" && tar --exclude .git --exclude .DS_Store -cf - .) | tar -xf - -C "$T/kit"
[ -d "$T/kit/ko/shared" ] && [ -d "$T/kit/ko/claude" ] || fail "kit copy lacks ko/"
C="$T/claude"; mkdir -p "$C"
export DEV_AGENT_KIT_LOCAL="$T/common"   # bundle shared by both tools (the real ~/.agents/dev-agent-kit is not touched)
mkdir -p "$T/common/skills/backend-mine"; echo mine > "$T/common/skills/backend-mine/SKILL.md"   # my stack
mkdir -p "$C/backup-dev-agent-kit-00000000-000000"   # old backup: removed once a new backup is made
run() { CLAUDE_CONFIG_DIR="$C" bash "$T/kit/claude/install.sh" "$@" >/dev/null; }

# State left by the user or an earlier install: user global agent, external skill, edited harness-optimize, deny rule, user hooks, guard hook with an old path
mkdir -p "$C/agents" "$C/skills/harness-optimize" "$C/skills/aws-x"
echo mine > "$C/agents/my.md"; echo ext > "$C/skills/aws-x/SKILL.md"
echo edited > "$C/skills/harness-optimize/SKILL.md"
cat > "$C/settings.json" <<'EOF'
{"permissions":{"deny":["Bash(git push *)"]},
 "hooks":{"SessionEnd":[{"hooks":[{"type":"command","command":"echo keep"}]}],
          "PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"echo mine"},{"type":"command","command":"node /old/guard.js # dev-agent-kit guard"}]}]}}
EOF
run; run   # running twice gives the same result

cmp -s "$ROOT/claude/global/skills/harness-optimize/SKILL.md" "$C/skills/harness-optimize/SKILL.md" || fail "global skill not installed"
grep -rqx edited "$C"/backup-dev-agent-kit-*/skills/harness-optimize/SKILL.md || fail "existing skill with different content not backed up"
grep -q "Bash($T/common/claude/init-project.sh:\*)" "$C/skills/agent-template/SKILL.md" || fail "kit path not filled in agent-template"
grep -rq "{{KIT_" "$C/skills" && fail "{{KIT_DIR}} or {{KIT_REPO}} left"
[ "$(cat "$T/common/LANG")" = en ] || fail "default install must write LANG=en"
[ -z "$(hangul_in "$C/skills")" ] || fail "default install put Korean skills: $(hangul_in "$C/skills" | head -3)"
ok "global skills installed (English by default) + backup + kit paths filled"

[ -e "$C/agents/my.md" ] && [ -e "$C/skills/aws-x/SKILL.md" ] || fail "user agent or external skill removed"
ok "user global files kept"

node -e '
  const s = require(process.argv[1]), guard = process.argv[2];
  const cmds = (ev) => (s.hooks[ev] || []).flatMap(e => e.hooks.map(h => h.command));
  const fail = (m) => { console.log("FAIL: " + m); process.exit(1); };
  if (!cmds("SessionEnd").includes("echo keep") || !cmds("PreToolUse").includes("echo mine")) fail("user hooks removed");
  const g = cmds("PreToolUse").filter(c => c.includes("dev-agent-kit guard"));
  if (g.length !== 1 || !g[0].includes(guard)) fail("guard hook registered wrong: " + JSON.stringify(g));
  if (!s.permissions.deny.includes("Bash(git push *)")) fail("deny rule removed");
  if (!(s.permissions.ask || []).length) fail("ask rules not merged");
' "$C/settings.json" "$T/common/shared/hooks/guard.js"
ok "settings.json: permissions merged, one guard hook (old path replaced), user hooks and deny kept"

# --lang ko: Korean global skills, LANG=ko, Korean templates in the bundle; a later install without --lang keeps ko
CLAUDE_CONFIG_DIR="$C" bash "$T/kit/claude/install.sh" --lang xx >/dev/null 2>&1 && fail "unknown --lang succeeded"
run --lang ko
[ "$(cat "$T/common/LANG")" = ko ] || fail "--lang ko must write LANG=ko"
cmp -s "$ROOT/ko/claude/global/skills/harness-optimize/SKILL.md" "$C/skills/harness-optimize/SKILL.md" || fail "--lang ko did not install Korean global skills"
[ -n "$(hangul_in "$C/skills/agent-template")" ] || fail "--lang ko: agent-template is not Korean"
grep -q "$T/common/claude/init-project.sh" "$C/skills/agent-template/SKILL.md" && ! grep -rq "{{KIT_" "$C/skills" || fail "--lang ko: kit paths not filled"
[ -f "$T/common/ko/shared/project-template/agents/be-api.md" ] && [ -f "$T/common/ko/claude/project-template/CLAUDE.md" ] || fail "bundle lacks the Korean templates"
run
[ "$(cat "$T/common/LANG")" = ko ] || fail "install without --lang did not keep ko"
cmp -s "$ROOT/ko/claude/global/skills/harness-optimize/SKILL.md" "$C/skills/harness-optimize/SKILL.md" || fail "install without --lang switched skills back to English"
ok "--lang ko installs Korean skills and LANG=ko; a later install without --lang keeps ko"

# Works without the kit folder through the bundle: applying to a project (in the bundle's language), guard hook
[ -f "$T/common/KIT_REPO" ] || fail "bundle not in the shared location"
rm -rf "$T/kit"
R="$T/common"
bash "$R/claude/init-project.sh" --backend node --db none --frontend vanilla "$T/after" >/dev/null || fail "applying from the bundle after deleting the kit failed"
[ -f "$T/after/CLAUDE.md" ] || fail "operating rules not copied after deleting the kit"
grep -q '^## 먼저 읽을 규칙$' "$T/after/.claude/agents/be-api.md" || fail "bundle LANG=ko not used as the init-project.sh default"
bash "$R/claude/init-project.sh" --lang en --backend node --db none --frontend vanilla "$T/after-en" >/dev/null || fail "--lang en from the bundle failed"
grep -q '^## Rules to read first$' "$T/after-en/.claude/agents/be-api.md" || fail "--lang en does not override the bundle LANG"
out="$(echo '{"agent_type":"qa","tool_name":"Bash","tool_input":{"command":"git commit -m x"},"cwd":"/nowhere"}' | node "$R/shared/hooks/guard.js")"
echo "$out" | grep -q '"deny"' || fail "guard hook does not block after deleting the kit"
node "$R/shared/stack-check/check.js" "$T/after" >/dev/null || fail "stack-check failed after deleting the kit (Korean project)"
node "$R/shared/stack-check/check.js" "$T/after-en" >/dev/null || fail "stack-check failed after deleting the kit (English project)"
grep -q "$T/kit" "$C/skills/agent-template/SKILL.md" || fail "{{KIT_REPO}} not replaced by the kit repository path"
[ -f "$R/skills/backend-mine/SKILL.md" ] || fail "reinstall removed my stack"
ok "works without the kit folder (bundle $R), my stack kept"

[ "$(ls -d "$C"/backup-dev-agent-kit-* 2>/dev/null | wc -l | tr -d " ")" = 1 ] || fail "not exactly one backup left"
[ ! -e "$C/backup-dev-agent-kit-00000000-000000" ] || fail "old backup not removed"
ok "only the latest backup kept"
echo "all passed"
