#!/usr/bin/env bash
# Installs the third-party plugin the kit rules use "if installed" into Codex (optional; the kit works without it)
# Same list as claude/plugins.sh minus security-guidance, which is Claude-only.
set -uo pipefail
CODEX="$(command -v codex || echo /Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex)"
"$CODEX" plugin marketplace add GoogleChrome/modern-web-guidance </dev/null
"$CODEX" plugin add modern-web-guidance@googlechrome </dev/null
