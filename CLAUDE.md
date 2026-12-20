# Kit maintenance instructions

This repository is a kit for running a one-person dev company with Claude Code or Codex. The user (CEO) sets direction and approves, and the main session (PM) divides the work among role-based agents. The kit installs these operating rules, agents and stack skills into new projects. So the standard for any change is "do the PM and agents work correctly with less CEO involvement?"

`shared/project-template*`, `claude/project-template*` and `codex/project-template*` are templates that get copied into other projects, so they are things to edit here, not instructions to follow here.

## Structure
| Path | Install / use | When editing |
|---|---|---|
| `shared/project-template/` (agents, skills, docs) | `shared/init-project.sh` copies it into the project. For Codex, it converts agents to `.toml` and rewrites Claude-only wording (`tool_words`) | Common source for both tools. Keep the `{{BACKEND}}`, `{{DB}}`, `{{FRONTEND}}` placeholders and the `<!--mobile-->` line markers. For lines that depend on a feature only one tool has, add `<!--claude-->` or `<!--codex-->` at the end so the line goes only into that tool's version. Write agents in Claude format (.md) |
| `shared/project-template-light/` | Copied with `--light` for projects that are not web/app | Do not put project-specific content in it |
| `claude/project-template*/CLAUDE.md`, `codex/project-template*/AGENTS.md` (+ `codex/project-template/docs/templates/agent.md`) | Used in place of the `shared/` file at the same path | Edit the PM operating rules in both versions together (section titles must match). The light version keeps the `{{AGENT_ROWS}}` line |
| `shared/hooks/guard.js`, `shared/stack-check/check.js` | Shared by both tools. They run from the installed bundle (`~/.agents/dev-agent-kit/`) that both tools share | Also consider Codex input (`apply_patch`, no project path environment variable) |
| `claude/global/`, `claude/install.sh`, `claude/plugins.sh` | Installed and merged into `~/.claude/`. The `shared/` and `claude/` templates are copied into `~/.agents/dev-agent-kit/` (installed bundle) so they work without the kit folder | Edit here, not `~/.claude/`. In skills, refer to installed-bundle files as `{{KIT_DIR}}`, to things only in the kit repository (tests, moving my stack) as `{{KIT_REPO}}`, and to the my stack folder as `{{KIT_LOCAL}}` |
| `codex/global/`, `codex/install.sh` | Installed into `~/.agents/skills/`, `~/.codex/hooks.json`, and `~/.agents/dev-agent-kit/` (installed bundle, shared with the Claude version) | The kit does not touch `~/.codex/AGENTS.md` (the user's personal instructions) |
| `ko/`, `README.ko.md`, `SETUP.ko.md` | Korean content, used with `--lang ko`. `ko/` mirrors the English paths (`ko/shared/...`, `ko/claude/...`, `ko/codex/...`) | Every content change goes into both languages in the same commit: same file, same headings, placeholders and line markers (`tests/parity_test.sh` checks this). Scripts and their messages exist once, in English |

## When receiving a request (reverse prompting)
- In the kit too, work the same way as the template `claude/project-template/CLAUDE.md` "CEO interview before planning". Do not ask the user to write out all the requirements.
- Ask when: adding or changing an agent, stack or workflow, or changing rules across several files. Proceed without asking for small edits such as typos or reference cleanup.
- Do not ask about anything you can learn from files or git history. Ask 3-4 questions at a time, with options and a recommendation (AskUserQuestion). Order: problem to solve -> scope of impact (which stacks, agents, commands) -> inclusions and exclusions -> definition of done -> whether to apply to existing projects.
- Stop once you have enough to make the change without guessing. List any item the user answered "your call" on as an assumption in the report.

## Principles
- Agents (`shared/project-template/agents/`, `shared/project-template-light/agents/`) define only the role. Stack-specific paths, commands and code patterns go only in stack skills (`shared/project-template/skills/`).
- If you newly write Claude-only wording (`CLAUDE.md`, `.claude/`, the Skill tool, `omitClaudeMd`) in a common file, check with `bash tests/init_test.sh` that the Codex version rewrites it. If it does not, add a rule to `tool_words` in `shared/init-project.sh`.
- Do not write project-specific content (subject matter, terms, product criteria, decisions) in agents. The same applies after they are copied into a project. Manage project-specific content separately in that project's documents (for `project-template/`, the matching docs in `docs/` and project-specific skills; for `project-template-light/`, `docs/project.md`).
- Follow the "Adding a new stack" procedure in `shared/project-template/skills/README.md` for a new stack. Put things directly into the kit only when editing the kit itself; stacks users create after installation go to the my stack folder (`~/.agents/dev-agent-kit/skills/`).
- If you change a skill section title that agents look up, fix the places that reference it too.
- If you add or remove files, agents or plugins, update the lists and counts in `README.md` and `SETUP.md` too (12 agents, 14 with mobile, etc.).
- English is the default language. Write new content in English first, then the Korean twin under `ko/`. Outside `ko/` and the `.ko.md` files, Korean appears only where a script must match Korean content (`tool_words` in `shared/init-project.sh`, regexes in `check.js`).
- External plugins stay optional: every rule that uses one says "if installed" and works without it. Reference external plugin skills only in the agent's "Plugin skills (if installed)" section, and use only plugins that are in `plugins.sh` (modern-web-guidance, security-guidance, Playwright CLI, and Codex Security for Codex).

## Verification (needs node)
| What you changed | Run |
|---|---|
| Agents, skills, docs | `bash tests/harness_test.sh` |
| `shared/init-project.sh`, stack skills, templates | `bash tests/init_test.sh` |
| `shared/hooks/guard.js` | `bash tests/guard_test.sh` |
| `claude/install.sh`, `claude/global/settings/` | `bash tests/install_test.sh` |
| `codex/install.sh`, `codex/global/` | `bash tests/codex_install_test.sh` |
| Anything under `ko/` or its English twin | `bash tests/parity_test.sh` |

## Commits
- Only when the user instructs. Message format: `type: English summary` (`feat`, `fix`, `refactor`, `docs`, `chore`).

## Tools
- When writing a new skill or substantially rewriting one: `skill-creator`. The procedure and required sections in the README take precedence.
- To check Claude Code specs such as frontmatter keys, hooks, settings, skill loading: the `claude-code-guide` agent.
- To check hook and permission formats: `update-config`. But do not edit the real `~/.claude/settings.json`; edit `claude/global/settings/` and `claude/install.sh`.
- `fewer-permission-prompts`: putting its result into `claude/global/settings/permissions.json` or a template spreads it to every kit user, so confirm with the user before adding it.
