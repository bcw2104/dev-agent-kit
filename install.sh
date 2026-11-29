#!/usr/bin/env bash
# Dev Agent Kit 설치: 키트의 전역 설정을 ~/.claude에 한 방향으로 설치한다. 다시 실행해도 안전하다.
# - global/skills/* (/agent-template, /harness-optimize) 를 ~/.claude/skills/에 복사한다 (local/overlay/global 덧붙임 포함)
# - global/settings/permissions.json(+ local/permissions.json)을 settings.json에 병합하고 가드 훅(hooks/guard.js)을 등록한다
# - 예전 버전이 남긴 자동 동기화 훅과 전역 키트 에이전트를 정리한다
# 에이전트·규칙 스킬은 전역에 두지 않는다 (init-project.sh가 프로젝트마다 복사).
# 키트를 고쳤거나 git pull로 새 버전을 받았으면 다시 실행한다.
# 사용법: ./install.sh
set -euo pipefail

KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
SRC="$KIT_DIR/global"
OVERLAY="$KIT_DIR/local/overlay/global"
BACKUP_DIR="$CLAUDE_DIR/backup-dev-company-$(date +%Y%m%d-%H%M%S)"

command -v node >/dev/null 2>&1 || { echo "! node가 없다. node 18 이상을 설치한 뒤 다시 실행한다"; exit 1; }
echo "== Dev Agent Kit 설치: $CLAUDE_DIR"
mkdir -p "$CLAUDE_DIR"

backup() {  # $1 = ~/.claude 기준 상대 경로
  mkdir -p "$BACKUP_DIR/$(dirname "$1")"; cp "$CLAUDE_DIR/$1" "$BACKUP_DIR/$1"
}

# 1. 전역 스킬. 내용이 다른 기존 파일은 백업 후 덮어쓴다
# shortcut: 키트에서 지운 스킬 파일은 ~/.claude에서 지우지 않는다, 스킬을 지우게 되면 그때 정리 단계를 넣는다
TMP="$(mktemp)"; trap 'rm -f "$TMP"' EXIT
KIT_ESC="$(printf '%s' "$KIT_DIR" | sed 's/[&|\\]/\\&/g')"   # 스킬의 {{KIT_DIR}}를 이 PC의 키트 경로로 바꾼다
while IFS= read -r p; do
  { sed "s|{{KIT_DIR}}|$KIT_ESC|g" "$SRC/$p"
    [ -f "$OVERLAY/$p" ] && { printf '\n%s\n' '<!-- local-overlay: 이 블록은 키트의 local/overlay에서 온다. 여기서 고치지 말고 그 파일을 고친다 -->'; cat "$OVERLAY/$p"; printf '%s\n' '<!-- /local-overlay -->'; }
  } > "$TMP"
  dst="$CLAUDE_DIR/$p"
  cmp -s "$TMP" "$dst" && continue
  [ -f "$dst" ] && backup "$p"
  mkdir -p "$(dirname "$dst")"; cp "$TMP" "$dst"; echo "+ $p"
done < <(cd "$SRC" && find skills -type f ! -name .DS_Store ! -name Thumbs.db ! -name desktop.ini | sort)

# 2. 예전 버전(sync.sh)이 전역에 설치한 키트 에이전트·규칙 스킬은 백업 후 지운다. 사용자가 따로 둔 파일은 그대로 둔다
STATE="$CLAUDE_DIR/.dev-company-sync"
if [ -f "$STATE/manifest" ]; then
  while IFS= read -r p; do
    [ -f "$CLAUDE_DIR/$p" ] || continue
    backup "$p"; rm -f "$CLAUDE_DIR/$p"; echo "- (전역에서 뺌, 프로젝트에 복사해 쓴다) $p"
  done < <(cut -f2 "$STATE/manifest" | grep -x -F -f <(cd "$KIT_DIR/project-template/.claude" && find agents skills -type f) || true)
  for d in agents skills; do [ -d "$CLAUDE_DIR/$d" ] && find "$CLAUDE_DIR/$d" -mindepth 1 -type d -empty -delete; done
  rm -rf "$STATE"
fi

# 3. settings.json: 권한 규칙·env 병합, 가드 훅 등록, 예전 자동 동기화 훅 제거
node -e '
  const fs = require("fs"), path = require("path");
  const [settingsPath, rulesPath, localPath, guardPath, backupPath] = process.argv.slice(1);
  const raw = fs.existsSync(settingsPath) ? fs.readFileSync(settingsPath, "utf8").trim() : "";
  const s = raw ? JSON.parse(raw) : {};
  const before = JSON.stringify(s);
  const rules = JSON.parse(fs.readFileSync(rulesPath, "utf8"));
  // 이 PC 전용 규칙(local/permissions.json, git 제외)을 함께 병합한다
  if (fs.existsSync(localPath)) {
    const extra = JSON.parse(fs.readFileSync(localPath, "utf8"));
    for (const k of ["ask", "allow", "remove"]) rules[k] = (rules[k] || []).concat(extra[k] || []);
    rules.env = { ...(rules.env || {}), ...(extra.env || {}) };
  }
  const p = s.permissions = s.permissions || {};
  // remove 목록은 ask·allow에서 지운다 (키트가 그 목록에 원하는 규칙은 남긴다). deny는 사용자가 건 안전장치라 건드리지 않는다
  const remove = new Set(rules.remove || []);
  for (const k of ["ask", "allow"]) {
    const want = rules[k] || [];
    const cur = (p[k] || []).filter(r => !remove.has(r) || want.includes(r));
    p[k] = cur.concat(want.filter(r => !cur.includes(r)));
  }
  if (rules.env) s.env = { ...(s.env || {}), ...rules.env };
  // 키트 훅: 예전 자동 동기화 훅은 지우고, 가드 훅은 현재 키트 경로로 하나만 둔다
  const strip = (list, mark) => (list || [])
    .map(e => ({ ...e, hooks: (e.hooks || []).filter(h => !String(h.command || "").includes(mark)) }))
    .filter(e => e.hooks.length);
  const h = s.hooks = s.hooks || {};
  for (const ev of ["SessionStart", "SessionEnd"]) {
    if (!h[ev]) continue;
    h[ev] = strip(h[ev], "dev-company-kit sync");
    if (!h[ev].length) delete h[ev];
  }
  const MARK = "dev-company-kit guard", guard = `node "${guardPath}" # ${MARK}`;
  if (!(h.PreToolUse || []).some(e => (e.hooks || []).some(x => x.command === guard)))
    h.PreToolUse = strip(h.PreToolUse, MARK).concat({
      matcher: "Bash|PowerShell|Edit|Write|MultiEdit|NotebookEdit",
      hooks: [{ type: "command", command: guard, timeout: 10 }],
    });
  if (JSON.stringify(s) !== before) {
    if (raw) { fs.mkdirSync(path.dirname(backupPath), { recursive: true }); fs.copyFileSync(settingsPath, backupPath); }
    fs.writeFileSync(settingsPath, JSON.stringify(s, null, 2) + "\n");
    console.log("~ settings.json: 권한 규칙·env·가드 훅 반영");
  }
' "$CLAUDE_DIR/settings.json" "$SRC/settings/permissions.json" "$KIT_DIR/local/permissions.json" "$KIT_DIR/hooks/guard.js" "$BACKUP_DIR/settings.json"

[ -d "$BACKUP_DIR" ] && echo "  덮어쓰기 전 백업: $BACKUP_DIR"
echo "== 완료. 새 프로젝트에는 ./init-project.sh <프로젝트 경로>"
