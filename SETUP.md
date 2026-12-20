# Dev Agent Kit Setup Guide

> **Document for Claude Code and Codex sessions.** When the user asks "Read SETUP.md and set it up", perform the steps below in order; if the request came in Codex, follow "Setting up on Codex" instead of Sections 1-3. Report each step's result briefly. Do not skip a failed step; report the cause and what the user needs to do.

## Kit layout

```
dev-agent-kit/
├── SETUP.md                 # this document
├── README.md                # summary for humans
├── README.ko.md, SETUP.ko.md # Korean versions of these two documents
├── ko/                      # Korean content, same paths as the English originals (ko/shared, ko/claude, ko/codex). Used with --lang ko
├── CLAUDE.md, LICENSE       # rules for editing this kit, MIT license
├── .gitattributes           # keeps .sh files LF (for Windows clones)
├── tests/                   # install_test.sh, codex_install_test.sh (install), init_test.sh (template application), harness_test.sh (reference consistency), guard_test.sh (guard hook), parity_test.sh (English and Korean files match)
├── shared/                  # sources shared by both tools
│   ├── init-project.sh      # applies the template to a project (init-project.sh in claude/ and codex/ call it with --tool)
│   ├── hooks/guard.js       # guard hook: blocks kit agents' forbidden git commands (per role) and edits outside their owned area (both install.sh register it)
│   ├── stack-check/check.js # fact-gathering script for /stack-check and $stack-check
│   ├── project-template-light/ # for projects that are not web/app: docs/ and 5 agents (researcher, game-designer, narrative-writer, developer, reviewer)
│   └── project-template/    # for web/app projects (only the chosen agents are copied)
│       ├── agents/          # 12 common agents + 2 mobile. Sources are in Claude format (.md); Codex projects get them converted to .toml
│       ├── skills/          # stack rule skills (only the chosen ones are copied). How to add a new stack is in that folder's README.md
│       └── docs/            # research, prd, screens, api, db, adr, security, handoff (agent reports), rules (rules agents read: basics, ownership, handoff, stack, review, frontend, qa), templates
├── claude/                  # Claude Code only
│   ├── install.sh           # installs and updates the global settings (global/) into ~/.claude (one-way, safe to rerun)
│   ├── init-project.sh      # applies CLAUDE.md, .claude/agents/, .claude/skills/, docs/ to a project
│   ├── plugins.sh           # (optional) installs the external plugins the instructions use "if installed"
│   ├── global/skills/       # agent-template, harness-optimize, stack-check (/ commands of the same name)
│   ├── global/settings/     # permission rules permissions.json (ask: confirmation prompt, allow: run without confirmation, remove: rules to delete)
│   └── project-template{,-light}/CLAUDE.md # operating rules for the PM. Loads docs/rules/ with @ (kit agents do not receive CLAUDE.md and read only the docs/rules files they need)
└── codex/                   # Codex only
    ├── install.sh           # installs global skills into ~/.agents/skills and the guard hook into ~/.codex/hooks.json
    ├── init-project.sh      # applies AGENTS.md, .codex/agents/*.toml, .agents/skills/, docs/ to a project
    ├── plugins.sh           # (optional) installs external plugins into Codex (same list as claude/plugins.sh, minus security-guidance)
    ├── global/skills/       # agent-template, harness-optimize, stack-check (called as $name. Works only when called directly, via agents/openai.yaml)
    └── project-template{,-light}/ # AGENTS.md (operating rules for the PM; points to docs/rules with "Read:" instead of @), docs/templates/agent.md (TOML template)
```
- Files in `claude/project-template*` and `codex/project-template*` are used in place of the `shared/` file at the same path. The operating rules of the two versions (`CLAUDE.md`, `AGENTS.md`) must have the same section titles (`tests/harness_test.sh` checks this).

Installation scope principles:
- **Agents, rule skills, CLAUDE.md, docs/** → project scope (copied). Edited per project, and they do not intrude on other projects' agent lists or context.
- **/agent-template, /harness-optimize and /stack-check skills, permission rules, guard hook** → user scope. Tools and safeguards used in every project.

## 0. Pre-checks

Run the following to check versions.
```bash
claude --version
node -v      # 18 or higher (claude/install.sh uses it to merge settings.json)
git --version
```
If a tool is missing, explain how to install it (Homebrew on macOS, winget on Windows) and wait until the user installs it.

**On Windows, check "Setting up on Windows" below first.** Run all shell commands afterward in Git Bash.

## 1. Install agents and skills

Run from the kit folder.
```bash
chmod +x claude/*.sh codex/*.sh shared/init-project.sh
./claude/install.sh            # English (default)
./claude/install.sh --lang ko  # Korean templates, agents and commands
```
- Language: `--lang` picks the language of the global skills and of everything `init-project.sh` copies into projects. It is saved in the installed bundle (`LANG`), so later installs and project setups keep it until you pass `--lang` again. A single project can override it with `init-project.sh --lang en|ko`.
- The files needed to run (`init-project.sh`, templates, guard hook, check script) are copied into `~/.agents/dev-agent-kit/` (installed bundle). It is one copy shared by Claude and Codex (a single `shared/`, plus per-tool `claude/` and `codex/`, and my stack `skills/`). Hooks and skills point to the installed bundle, so **after installation they work even if you move or delete the kit folder (or unplug the external disk).** The kit repository is needed only when moving my stack into the kit. Stacks you create after installation appear in the my stack folder (`~/.agents/dev-agent-kit/skills/`) and are independent of the kit repository (they survive reinstalls).
- The global skills `agent-template`, `harness-optimize`, `stack-check` are copied into `~/.claude/skills/`. In the skills, `{{KIT_DIR}}` becomes the installed bundle path and `{{KIT_REPO}}` becomes this kit repository's path.
- Files that already existed on this PC and differ from the kit are backed up to `~/.claude/backup-dev-agent-kit-{timestamp}/` and then replaced with the kit's content. Agents and skills that exist only on this PC and not in the kit are left alone.
- The rules in `claude/global/settings/permissions.json` are merged into `permissions` in `~/.claude/settings.json` (rules the user added themselves are kept; if it changes, a backup is made before merging).
  - `ask` (confirmation prompt just before running): IaC apply commands such as `terraform apply` and `destroy`, workflow runs `gh workflow run` and `gh run rerun` (CI and deployment are manual-run only, and CI runs only on user instruction), `docker push`, and so on. ask rules also apply in auto mode
  - `allow` (run without confirmation): `git add`, `git commit`, `git push`. There is a rule (infra, `docs/rules/basics.md`) that makes every workflow manual-run only (`workflow_dispatch`) so that a push alone triggers no deployment or CI, so push is not confirmed
  - `remove`: rules an older kit added but are now dropped. On install they are deleted from ask and allow (deny is left as is) (for example the old `git push` confirmation rule)
- The guard hook (`shared/hooks/guard.js` in the installed bundle) is registered in `hooks.PreToolUse` of `~/.claude/settings.json`. It blocks git write commands such as commit and push for kit subagent roles that do not commit (security-reviewer, planning-researcher, planning-spec, qa), and branch creation and switching, merge, rebase, reset, cherry-pick, revert, stash, pull, force push, and PR creation and merge for all kit subagents. Implementation owners and reviewers may commit and push on PM instruction (`docs/rules/basics.md` "Git"). It also blocks the read-mostly roles (security-reviewer, planning-researcher, planning-spec) from editing files outside their owned area with Edit/Write. It does not apply to the main session (PM), agents outside the kit, or projects that do not use the kit rules (projects without `docs/rules/basics.md`, even if they have qa or infra owners with the same names). It is a supplementary safeguard that cannot block writing files through Bash.
- Keep the kit folder as a `git clone`d folder. Get new versions with `git pull` and then `./claude/install.sh` (section 4 below). If you plan to modify the kit yourself, fork it and clone that fork.
- External plugins are optional. To use them, install with `./claude/plugins.sh` (below, "External plugins (optional)").

## 2. Verify the installation

- Run `ls ~/.claude/skills` and check that `agent-template`, `harness-optimize`, `stack-check` are there.
- Check that `permissions.ask` in `~/.claude/settings.json` contains `Bash(terraform apply *)`, `Bash(docker push *)` and the equivalent `PowerShell(...)` rules, and that `permissions.allow` contains `Bash(git commit *)`, `Bash(git push *)`.
- Check that `hooks.PreToolUse` in `~/.claude/settings.json` has exactly one `dev-agent-kit guard` command.
- Run `./claude/install.sh` once more and check that it changes nothing and ends with `== Done`.

## 3. Apply to a project

Run for each new (or existing) project.
```bash
./claude/init-project.sh --list                                        # selectable stacks and when to recommend them
./claude/init-project.sh --list-agents                                 # selectable agents
./claude/init-project.sh --agents be-api,be-reviewer --backend node --db none <project path>   # web/app: only the chosen ones
./claude/init-project.sh --light --agents developer,reviewer <project path>                    # other projects
./claude/init-project.sh --backend spring --db mysql --frontend react <project path>           # all web/app agents
```
- If you run `/agent-template` in the project, it investigates the project, proposes fitting agents and stacks, and after approval runs this command. If you include only some agents with `--agents`, the script prints "places to tidy up" and `/agent-template` adjusts those lines to the project.
- The following is for web/app projects. The guard hook applies only to web/app agent names, and the prohibitions of `--light` agents are kept by instructions alone.
- This creates `CLAUDE.md`, `.claude/agents/` (the chosen agents; if `--agents` is omitted, the 12 common agents, plus 2 more if you choose mobile), `.claude/skills/` (the chosen backend and DB skills + `frontend-common` + the chosen frontend skill, plus the chosen mobile skills), and the `docs/` folder. Existing files are not overwritten. `{{BACKEND}}`, `{{DB}}`, `{{FRONTEND}}` in the copied files become the chosen skill names. If a `CLAUDE.md` already exists, it is not overwritten but saved as `CLAUDE.dev-company.md`, so merge the two files.
- Then open Claude Code in that project and request **"Start from Step 0 (initial setup)"**. The PM (main session) fills **8. Tech stack and project decisions** in `CLAUDE.md` with the rule skills' "Default decisions" and gets confirmation, builds the skeleton, test foundation and E2E environment, and then changes **9. Commands** to the real commands.
- When applying to an existing project, fill the confirmed values in section 8 to match the actual setup, and if the repository structure differs, also adjust the paths in the section 3 ownership table and the backend rule skill's "Folder structure and ownership" table.
- Agents only the project needs are also placed in that project's `.claude/agents/` (CLAUDE.md section 1 "Project-specific agents", template in `docs/templates/agent.md`). Edit the copied common agents right away to fit the project.
- If the project has a frontend, ask the user whether the Baseline target (default Widely available) is right.
- Integration tests (Testcontainers) and E2E need Docker (Docker Desktop or OrbStack on macOS, Docker Desktop on Windows).

### Turning off plugins the project does not use (saves tokens)
Enabled plugins put their skill list, agent list and MCP tool names into the context every session, even when unused. Turn off the plugins this project does not use in the **project's `.claude/settings.json`**. Turning them off in the desktop app settings or `/plugin` turns them off in other projects too.

```json
{
  "enabledPlugins": {
    "<plugin>@<marketplace>": false,
    "<account-synced plugin>@synced": false
  }
}
```
- Use the `id` from `claude plugin list --json` as the key name. Plugins synced from a claude.ai account are `<name>@synced`. Rather than writing it by hand, run `claude plugin disable <id> --scope project` in the project folder and check in `claude plugin list` that it shows `Status: ✘ disabled` (a wrong key is silently ignored).
- Precedence is `settings.local.json` > project `settings.json` > user settings, so setting `false` here turns it off only in that project. It applies from a new session.
- Do not turn off plugins that every project needs, such as security hooks.
- **Do not install cloud vendor skills or MCPs (AWS, etc.) globally (`~/.claude/skills`, user-scope MCP).** Their descriptions go into every session of every project, and an MCP that fails to connect slows session start. Install them only as `.claude/skills/` or project-scope MCP in projects that use that cloud, and delete them when the work is done and they are unused. If they are already installed globally, check whether there are actual call records and delete them.
- If you need a plugin you turned off, set its key back to `true` or delete it to turn it on again, and use it in a **new session**. If it is a one-time use, set it back to `false` when finished.

## Setting up on Codex

Run the same company in Codex (OpenAI). The template sources (`shared/`) are the same, and only tool-specific files are in `codex/`. Using it together with Claude Code does not touch each other's settings.

1. Pre-check: `node -v` (18 or higher), Codex CLI or desktop app.
2. Install: from the kit folder, `./codex/install.sh`
   - The executable files go into the same installed bundle as the Claude version, `~/.agents/dev-agent-kit/` (only `codex/` is added). After installation it works without the kit folder.
   - The global skills `agent-template`, `harness-optimize`, `stack-check` are copied into `~/.agents/skills/` (Codex's user skill location). Each skill's `agents/openai.yaml` sets `allow_implicit_invocation: false`, so it works only when called directly, like `$agent-template`.
   - The guard hook is registered in `PreToolUse` of `~/.codex/hooks.json` (shell `Bash`, file edit `apply_patch`). What it blocks is the same as the Claude version. **Codex runs a new hook only after you trust it once, so** check and trust it with `/hooks` in the Codex CLI.
   - (Optional) Install the external plugins with `./codex/plugins.sh` (modern-web-guidance, Playwright CLI, Codex Security. Below, "External plugins (optional)"). Codex has no design canvas like Claude Design, so the Codex version of the rules builds mockups as HTML files and shows them.
   - The permission rules (`claude/global/settings/permissions.json`) are not carried over. In Codex the sandbox and approval settings are the default protection, and approval of paid work is handled by the operating rules (`AGENTS.md` section 7).
3. Verify: `ls ~/.agents/skills` shows the three skills, and `~/.codex/hooks.json` has exactly one `dev-agent-kit guard` command. Running `./codex/install.sh` again changes nothing.
4. Apply to a project: in Codex in the project folder, `$agent-template`; to do it yourself, `./codex/init-project.sh` (options are the same as section 3). It puts this into the project:
   - `AGENTS.md`: operating rules for the PM. Codex has no `@` loading, so at session start the PM reads the `docs/rules/` files marked "Read:".
   - `.codex/agents/{name}.toml`: the common agents converted to Codex format (`name`, `description`, `developer_instructions`). The stack skills that used to be preloaded move to the first line of `developer_instructions`, "Read the following rule skill files before work". `model` and `model_reasoning_effort` are set only if you choose them during setup; otherwise the main session model is used.
   - `.agents/skills/`: the chosen stack rule skills. `docs/`: the same as the Claude version (only Claude-only wording is changed).
5. Put global instructions (personal rules such as answer language and storage location) in `~/.codex/AGENTS.md`. The kit does not create or edit this file. Codex reads this file and the project's `AGENTS.md` concatenated.

## Setting up on Windows

Set up on native Windows (Git Bash). Do not install inside WSL, because it would go into WSL's `~/.claude` and not be visible to Claude Code for Windows.

1. Install prerequisite tools (the user runs this in PowerShell or a terminal)
   ```powershell
   winget install Git.Git OpenJS.NodeJS.LTS
   ```
   Reopen the terminal after installing. Claude Code needs Git Bash to use the Bash tool.
2. Get the kit: if you get it with Git, `.gitattributes` keeps `.sh` files LF. If you copied it by zip or similar and get a `$'\r': command not found` error, fix the line endings in Git Bash.
   ```bash
   sed -i 's/\r$//' claude/*.sh codex/*.sh shared/init-project.sh
   ```
3. Proceed from Step 1 **in Git Bash** as is. `~` is `C:\Users\<name>` and the install location is `C:\Users\<name>\.claude`. `chmod` has no effect on Windows but causes no error either.
4. Check the cost confirmation rules: Claude Code for Windows can use the PowerShell tool as well as Git Bash (enabled by default for claude.ai accounts), so the kit adds the same `PowerShell(...)` rule alongside every `Bash(...)` rule. After installation, ask Claude Code to run `docker push dev-agent-kit/ask-test` and see **whether a confirmation prompt appears**. Deny it at the prompt. To check both Bash and PowerShell, ask it to run it "with Bash" and "with PowerShell" respectively.
5. If `node` is not found in Git Bash (`command not found`), reopen the terminal or add the Node install path to PATH, then rerun `./claude/install.sh`.

## 4. Kit update and other PCs

The kit is a template, so it has no automatic sync. The repository is the reference, and you pull and install when needed.

- **Get a new kit version**: in the kit folder, `git pull` → `./claude/install.sh` (and `./codex/install.sh` too if you use Codex). The global settings (`/agent-template`, `/stack-check`, `/harness-optimize`, permission rules, guard hook) are updated. Common agents and rule skills (`shared/project-template/`) apply from the next `init-project.sh`; for projects already created, apply them yourself when needed.
- **Another PC**: clone the kit and install in the same order as section 1.
- **Modify the kit**: edit in the kit folder, then commit and push. For global skills, edit the kit's `claude/global/skills/` and `codex/global/skills/`, not `~/.claude/skills/` or `~/.agents/skills/`, and then install with each `install.sh` (changes made in `~/.claude` are backed up and overwritten at the next install).
- After editing agents, skills or docs, verify with `bash tests/harness_test.sh` (also `tests/init_test.sh` if you changed template application, `tests/guard_test.sh` if you changed the guard hook, `tests/install_test.sh` and `tests/codex_install_test.sh` if you changed the install scripts, and `tests/parity_test.sh` if you changed English or Korean content).
- After installation you may move or delete the kit folder. But moving my stack into the kit (`/agent-template move`) needs the kit repository, so if you moved it, rerun `./claude/install.sh` (and `./codex/install.sh`) from the new location to update the repository path.

## External plugins (optional)

The kit instructions use some external plugin skills **if installed** (the agents' "Plugin skills (if installed)" section, "Plugins" in `docs/rules/basics.md`). The kit works as is without them.
- Install: from the kit folder, `./claude/plugins.sh` (modern-web-guidance, security-guidance, Playwright CLI and its skill). For Codex, `./codex/plugins.sh` (modern-web-guidance, Playwright CLI, and OpenAI Codex Security in place of the Claude-only security-guidance; Codex Security runs only when security-reviewer calls its change review). Playwright CLI needs npm. If you install the same plugin in both tools, it works with the same instructions.
- Third-party plugins: the optional plugins that `claude/plugins.sh` and `codex/plugins.sh` install are not bundled in this repository. They are downloaded from their own sources and keep their own licenses: modern-web-guidance (Apache-2.0), Security Guidance (Apache-2.0), Playwright CLI (Apache-2.0, Microsoft), Codex Security (OpenAI, installed from OpenAI's plugin marketplace under OpenAI's terms). Names are used only to describe them; the kit is not affiliated with or endorsed by their owners. The kit works without them.
- If an installed plugin skill's name differs from the instructions (check with `claude plugin list`), fix the matching section in `shared/project-template/`.
