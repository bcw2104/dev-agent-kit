#!/usr/bin/env bash
# Installs the third-party tools the kit rules use "if installed" into Codex (optional; the kit works without them)
# Same list as claude/plugins.sh, except security-guidance (Claude-only) is replaced by Codex Security.
set -uo pipefail
CODEX="$(command -v codex || echo /Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex)"
"$CODEX" plugin marketplace add GoogleChrome/modern-web-guidance </dev/null
"$CODEX" plugin add modern-web-guidance@googlechrome </dev/null
# Direct browser control (Playwright CLI and its skill, same as the Claude version)
npm i -g @playwright/cli@latest && rm -rf "${AGENTS_SKILLS_DIR:-$HOME/.agents/skills}/playwright-cli" && cp -R "$(npm root -g)/@playwright/cli/skills/playwright-cli" "${AGENTS_SKILLS_DIR:-$HOME/.agents/skills}/"
# Codex Security (official OpenAI, from the openai-curated marketplace): security-reviewer uses its change review ($codex-security:security-diff-scan)
"$CODEX" plugin add codex-security@openai-curated </dev/null
