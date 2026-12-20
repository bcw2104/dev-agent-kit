#!/usr/bin/env bash
# Dev Agent Kit install (Claude Code): installs the kit's global setup into ~/.claude, one way. Safe to run again.
# - copies claude/global/skills/* (/agent-template, /harness-optimize, /stack-check) into ~/.claude/skills/
# - copies init-project.sh, the templates and the guard hook into ~/.agents/dev-agent-kit/ (the bundle shared with the Codex version; works without the kit folder afterwards)
# - merges claude/global/settings/permissions.json into settings.json and registers the guard hook (shared/hooks/guard.js in the bundle)
# Agents and rule skills are not installed globally (claude/init-project.sh copies them into each project).
# Run it again after changing the kit or pulling a new version.
# Usage: ./claude/install.sh [--lang en|ko]   (default: the language of the previous install, else en)
set -euo pipefail

KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
RUNTIME="${DEV_AGENT_KIT_LOCAL:-$HOME/.agents/dev-agent-kit}"
BACKUP_DIR="$CLAUDE_DIR/backup-dev-agent-kit-$(date +%Y%m%d-%H%M%S)"

KIT_LANG=""; [ -f "$RUNTIME/LANG" ] && KIT_LANG="$(cat "$RUNTIME/LANG")"
while [ $# -gt 0 ]; do
  case "$1" in
    --lang) KIT_LANG="${2:-}"; shift; [ $# -gt 0 ] && shift ;;
    *) echo "Unknown option: $1 (usage: ./claude/install.sh [--lang en|ko])"; exit 1 ;;
  esac
done
KIT_LANG="${KIT_LANG:-en}"
case "$KIT_LANG" in en) CONTENT="$KIT_DIR" ;; ko) CONTENT="$KIT_DIR/ko" ;; *) echo "Unknown --lang: $KIT_LANG (en or ko)"; exit 1 ;; esac
SKILLS_SRC="$CONTENT/claude/global"

command -v node >/dev/null 2>&1 || { echo "! node not found. Install node 18 or later and run again"; exit 1; }
echo "== Dev Agent Kit install: $CLAUDE_DIR (language: $KIT_LANG)"
mkdir -p "$CLAUDE_DIR"

backup() {  # $1 = path relative to ~/.claude
  mkdir -p "$BACKUP_DIR/$(dirname "$1")"; cp "$CLAUDE_DIR/$1" "$BACKUP_DIR/$1"
}

# 0. Bundle: copy init-project.sh, the templates (both languages), the guard hook and the check script to one place shared by both tools (~/.agents/dev-agent-kit/).
#    shared/ exists once; tool files go to claude/ and codex/, Korean content to ko/. skills/ (my stacks) is never touched.
#    Hooks and skills point to this bundle, so the kit folder can be deleted or moved. The kit repository is used only to move my stacks into the kit.
mkdir -p "$RUNTIME"
put() {  # $1 = folder inside the bundle, rest = sources. Left as is when the content is the same
  local name="$1"; shift
  rm -rf "$RUNTIME/$name.new"; mkdir -p "$RUNTIME/$name.new"; cp -R "$@" "$RUNTIME/$name.new/"
  find "$RUNTIME/$name.new" \( -name .DS_Store -o -name Thumbs.db -o -name desktop.ini \) -delete
  if diff -rq "$RUNTIME/$name.new" "$RUNTIME/$name" >/dev/null 2>&1; then rm -rf "$RUNTIME/$name.new"
  else rm -rf "$RUNTIME/$name"; mv "$RUNTIME/$name.new" "$RUNTIME/$name"; echo "+ dev-agent-kit/$name/ (bundle: $RUNTIME)"; fi
}
put shared "$KIT_DIR"/shared/*
put claude "$KIT_DIR/claude/init-project.sh" "$KIT_DIR"/claude/project-template*
put ko/shared "$KIT_DIR"/ko/shared/*
put ko/claude "$KIT_DIR"/ko/claude/project-template*
printf '%s\n' "$KIT_DIR" > "$RUNTIME/KIT_REPO"   # kit repository that built the bundle ({{KIT_REPO}} in skills)
printf '%s\n' "$KIT_LANG" > "$RUNTIME/LANG"      # default language for init-project.sh

# 1. Global skills. Existing files with different content are backed up, then overwritten
# shortcut: skill files removed from the kit are not removed from ~/.claude; add a cleanup step when a skill is removed
TMP="$(mktemp)"; trap 'rm -f "$TMP"' EXIT
esc() { printf '%s' "$1" | sed 's/[&|\\]/\\&/g'; }
# In skills {{KIT_DIR}} is the bundle, {{KIT_REPO}} the kit repository, {{KIT_LOCAL}} the bundle folder holding my stacks (skills/ below it, kept on reinstall)
RT_ESC="$(esc "$RUNTIME")"; REPO_ESC="$(esc "$KIT_DIR")"; LOCAL_ESC="$RT_ESC"
while IFS= read -r p; do
  sed -e "s|{{KIT_DIR}}|$RT_ESC|g" -e "s|{{KIT_REPO}}|$REPO_ESC|g" -e "s|{{KIT_LOCAL}}|$LOCAL_ESC|g" "$SKILLS_SRC/$p" > "$TMP"
  dst="$CLAUDE_DIR/$p"
  cmp -s "$TMP" "$dst" && continue
  [ -f "$dst" ] && backup "$p"
  mkdir -p "$(dirname "$dst")"; cp "$TMP" "$dst"; echo "+ $p"
done < <(cd "$SKILLS_SRC" && find skills -type f ! -name .DS_Store ! -name Thumbs.db ! -name desktop.ini | sort)

# 2. settings.json: merge permission rules and env, register the guard hook
node -e '
  const fs = require("fs"), path = require("path");
  const [settingsPath, rulesPath, guardPath, backupPath] = process.argv.slice(1);
  const raw = fs.existsSync(settingsPath) ? fs.readFileSync(settingsPath, "utf8").trim() : "";
  const s = raw ? JSON.parse(raw) : {};
  const before = JSON.stringify(s);
  const rules = JSON.parse(fs.readFileSync(rulesPath, "utf8"));
  const p = s.permissions = s.permissions || {};
  // the remove list is taken out of ask and allow (rules the kit wants in that list stay). deny is the user safety net and is left alone
  const remove = new Set(rules.remove || []);
  for (const k of ["ask", "allow"]) {
    const want = rules[k] || [];
    const cur = (p[k] || []).filter(r => !remove.has(r) || want.includes(r));
    p[k] = cur.concat(want.filter(r => !cur.includes(r)));
  }
  if (rules.env) s.env = { ...(s.env || {}), ...rules.env };
  // guard hook: keep exactly one, pointing to the current bundle
  const strip = (list, mark) => (list || [])
    .map(e => ({ ...e, hooks: (e.hooks || []).filter(h => !String(h.command || "").includes(mark)) }))
    .filter(e => e.hooks.length);
  const h = s.hooks = s.hooks || {};
  const MARK = "dev-agent-kit guard", guard = `node "${guardPath}" # ${MARK}`;
  if (!(h.PreToolUse || []).some(e => (e.hooks || []).some(x => x.command === guard)))
    h.PreToolUse = strip(h.PreToolUse, MARK).concat({
      matcher: "Bash|PowerShell|Edit|Write|MultiEdit|NotebookEdit",
      hooks: [{ type: "command", command: guard, timeout: 10 }],
    });
  if (JSON.stringify(s) !== before) {
    if (raw) { fs.mkdirSync(path.dirname(backupPath), { recursive: true }); fs.copyFileSync(settingsPath, backupPath); }
    fs.writeFileSync(settingsPath, JSON.stringify(s, null, 2) + "\n");
    console.log("~ settings.json: permission rules, env and guard hook applied");
  }
' "$CLAUDE_DIR/settings.json" "$KIT_DIR/claude/global/settings/permissions.json" "$RUNTIME/shared/hooks/guard.js" "$BACKUP_DIR/settings.json"

if [ -d "$BACKUP_DIR" ]; then  # keep only the latest backup
  for b in "$CLAUDE_DIR"/backup-dev-agent-kit-*; do [ "$b" = "$BACKUP_DIR" ] || rm -rf "$b"; done
  echo "  Backup before overwrite: $BACKUP_DIR (older backups removed)"
fi
echo "== Done. For a new project, run /agent-template in Claude Code in that folder (or ./claude/init-project.sh --list)"
