#!/usr/bin/env bash
# Installs the third-party plugins the kit rules use "if installed" (optional; the kit works without them)
set -uo pipefail
# Modern web platform guidance (frontend agents and security-reviewer)
claude plugin marketplace add GoogleChrome/modern-web-guidance
claude plugin install modern-web-guidance@googlechrome
# security-guidance (Anthropic): only if not already enabled in your claude.ai account
claude plugin marketplace add anthropics/claude-plugins-official
claude plugin install security-guidance@claude-plugins-official
