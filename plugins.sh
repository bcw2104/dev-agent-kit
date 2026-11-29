#!/usr/bin/env bash
# 키트 지침이 "설치돼 있으면" 활용하는 외부 플러그인 설치 (선택. 없어도 키트는 동작한다)
set -uo pipefail
claude plugin marketplace add anthropics/knowledge-work-plugins
claude plugin marketplace add GoogleChrome/modern-web-guidance
claude plugin install engineering@knowledge-work-plugins
claude plugin install data@knowledge-work-plugins
claude plugin install modern-web-guidance@googlechrome
# 선택: 화면 점검용
claude plugin marketplace add pbakaus/impeccable
claude plugin install impeccable@impeccable
# security-guidance: claude.ai 계정에서 켜지 않은 경우에만
claude plugin marketplace add anthropics/claude-plugins-official
claude plugin install security-guidance@claude-plugins-official
