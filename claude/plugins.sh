#!/usr/bin/env bash
# Installs the third-party plugins the kit rules use "if installed" (optional; the kit works without them)
set -uo pipefail
# Modern web platform guidance (frontend agents and security-reviewer)
claude plugin marketplace add GoogleChrome/modern-web-guidance
claude plugin install modern-web-guidance@googlechrome
# security-guidance (Anthropic): only if not already enabled in your claude.ai account
claude plugin marketplace add anthropics/claude-plugins-official
claude plugin install security-guidance@claude-plugins-official
# Direct browser control (qa, fe-feature, fe-reviewer use it only for exceptions to "Check screens with scripts"). Playwright CLI and its skill
npm i -g @playwright/cli@latest && rm -rf "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills/playwright-cli" && cp -R "$(npm root -g)/@playwright/cli/skills/playwright-cli" "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills/"
