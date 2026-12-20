#!/usr/bin/env bash
# Dev Agent Kit install (Codex): installs the kit's global setup for Codex, one way. Safe to run again.
# - copies codex/global/skills/* ($agent-template, $harness-optimize, $stack-check) into ~/.agents/skills/ (Codex user skills)
# - copies init-project.sh, the templates and the guard hook into ~/.agents/dev-agent-kit/ (the bundle shared with the Claude version; works without the kit folder afterwards)
# - registers the guard hook (shared/hooks/guard.js in the bundle) under PreToolUse in ~/.codex/hooks.json
# Agents and rule skills are not installed globally (codex/init-project.sh copies them into each project).
# Run it again after changing the kit or pulling a new version.
# Usage: ./codex/install.sh [--lang en|ko]   (default: the language of the previous install, else en. CODEX_HOME and AGENTS_SKILLS_DIR change the install locations)
set -euo pipefail

KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CODEX_DIR="${CODEX_HOME:-$HOME/.codex}"
SKILLS_DIR="${AGENTS_SKILLS_DIR:-$HOME/.agents/skills}"
RUNTIME="${DEV_AGENT_KIT_LOCAL:-$HOME/.agents/dev-agent-kit}"
BACKUP_DIR="$CODEX_DIR/backup-dev-agent-kit-$(date +%Y%m%d-%H%M%S)"

KIT_LANG=""; [ -f "$RUNTIME/LANG" ] && KIT_LANG="$(cat "$RUNTIME/LANG")"
while [ $# -gt 0 ]; do
  case "$1" in
    --lang) KIT_LANG="${2:-}"; shift; [ $# -gt 0 ] && shift ;;
    *) echo "Unknown option: $1 (usage: ./codex/install.sh [--lang en|ko])"; exit 1 ;;
  esac
done
KIT_LANG="${KIT_LANG:-en}"
case "$KIT_LANG" in en) CONTENT="$KIT_DIR" ;; ko) CONTENT="$KIT_DIR/ko" ;; *) echo "Unknown --lang: $KIT_LANG (en or ko)"; exit 1 ;; esac
SRC="$CONTENT/codex/global/skills"

command -v node >/dev/null 2>&1 || { echo "! node not found. Install node 18 or later and run again"; exit 1; }
echo "== Dev Agent Kit install (Codex): skills $SKILLS_DIR, hooks $CODEX_DIR/hooks.json (language: $KIT_LANG)"
mkdir -p "$CODEX_DIR" "$SKILLS_DIR"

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
put codex "$KIT_DIR/codex/init-project.sh" "$KIT_DIR"/codex/project-template*
put ko/shared "$KIT_DIR"/ko/shared/*
put ko/codex "$KIT_DIR"/ko/codex/project-template*
printf '%s\n' "$KIT_DIR" > "$RUNTIME/KIT_REPO"   # kit repository that built the bundle ({{KIT_REPO}} in skills)
printf '%s\n' "$KIT_LANG" > "$RUNTIME/LANG"      # default language for init-project.sh

# 1. Global skills. Existing files with different content are backed up, then overwritten
# shortcut: skill files removed from the kit are not removed; add a cleanup step when a skill is removed
TMP="$(mktemp)"; trap 'rm -f "$TMP"' EXIT
esc() { printf '%s' "$1" | sed 's/[&|\\]/\\&/g'; }
# In skills {{KIT_DIR}} is the bundle, {{KIT_REPO}} the kit repository, {{KIT_LOCAL}} the bundle folder holding my stacks (skills/ below it, kept on reinstall)
RT_ESC="$(esc "$RUNTIME")"; REPO_ESC="$(esc "$KIT_DIR")"; LOCAL_ESC="$RT_ESC"
while IFS= read -r p; do
  sed -e "s|{{KIT_DIR}}|$RT_ESC|g" -e "s|{{KIT_REPO}}|$REPO_ESC|g" -e "s|{{KIT_LOCAL}}|$LOCAL_ESC|g" "$SRC/$p" > "$TMP"
  dst="$SKILLS_DIR/$p"
  cmp -s "$TMP" "$dst" && continue
  if [ -f "$dst" ]; then mkdir -p "$BACKUP_DIR/skills/$(dirname "$p")"; cp "$dst" "$BACKUP_DIR/skills/$p"; fi
  mkdir -p "$(dirname "$dst")"; cp "$TMP" "$dst"; echo "+ skills/$p"
done < <(cd "$SRC" && find . -type f ! -name .DS_Store ! -name Thumbs.db ! -name desktop.ini | sed 's|^\./||' | sort)

# 2. hooks.json: keep exactly one guard hook, pointing to the current bundle. User hooks are left alone
node -e '
  const fs = require("fs"), path = require("path");
  const [hooksPath, guardPath, backupPath] = process.argv.slice(1);
  const raw = fs.existsSync(hooksPath) ? fs.readFileSync(hooksPath, "utf8").trim() : "";
  const s = raw ? JSON.parse(raw) : {};
  const before = JSON.stringify(s);
  const h = s.hooks = s.hooks || {};
  const MARK = "dev-agent-kit guard", guard = `node "${guardPath}" # ${MARK}`;
  const strip = (list) => (list || [])
    .map(e => ({ ...e, hooks: (e.hooks || []).filter(x => !String(x.command || "").includes(MARK)) }))
    .filter(e => e.hooks.length);
  // Codex sends shell commands as Bash and file edits as apply_patch (Edit|Write also match)
  if (!(h.PreToolUse || []).some(e => (e.hooks || []).some(x => x.command === guard)))
    h.PreToolUse = strip(h.PreToolUse).concat({
      matcher: "^(Bash|apply_patch|Edit|Write)$",
      hooks: [{ type: "command", command: guard, timeout: 10, statusMessage: "Dev Agent Kit guard" }],
    });
  if (JSON.stringify(s) !== before) {
    if (raw) { fs.mkdirSync(path.dirname(backupPath), { recursive: true }); fs.copyFileSync(hooksPath, backupPath); }
    fs.writeFileSync(hooksPath, JSON.stringify(s, null, 2) + "\n");
    console.log("~ hooks.json: guard hook applied (trust it once with /hooks in Codex before it runs)");
  }
' "$CODEX_DIR/hooks.json" "$RUNTIME/shared/hooks/guard.js" "$BACKUP_DIR/hooks.json"

if [ -d "$BACKUP_DIR" ]; then  # keep only the latest backup
  for b in "$CODEX_DIR"/backup-dev-agent-kit-*; do [ "$b" = "$BACKUP_DIR" ] || rm -rf "$b"; done
  echo "  Backup before overwrite: $BACKUP_DIR (older backups removed)"
fi
echo "== Done. For a new project, run \$agent-template in Codex in that folder (or ./codex/init-project.sh --list)"
