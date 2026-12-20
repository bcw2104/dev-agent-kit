#!/usr/bin/env bash
# Apply the project template for Claude Code. Options: see the header of shared/init-project.sh
exec bash "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/shared/init-project.sh" --tool claude "$@"
