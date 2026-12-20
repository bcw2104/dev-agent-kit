---
name: agent-template
description: Investigates the project first, proposes only the agents it needs, and brings the approved agents and rules (AGENTS.md, .codex/agents/, .agents/skills/, docs/) into the project. For web/app projects it also picks the stack; non-web/app projects such as games, tools, and content use lightweight rules. If no suitable agent or stack exists, it drafts one.
---

Do not import a fixed bundle of agents wholesale. **Investigate the project and import only the agents that have real work to do.** Agents and rules are not shared globally; they are copied into the project.

## 1. Investigate
0. If the request is "move" (my stack into the kit), do only section 8.
1. Target path: if the user gave a path after `$agent-template`, use it; if not, use the current working folder. If it is a question rather than a path, answer it and do not run anything.
2. Read the evidence that already exists: this conversation, and in the target folder the README, planning docs, code, and build files (`package.json`, `pyproject.toml`, `build.gradle`, `go.mod`, `project.godot`, etc.), plus any existing `AGENTS.md`, `CLAUDE.md`, `.codex/agents/`, and `.claude/agents/`. Do not open files that hold secrets.
3. If you cannot tell what is being built, ask in one sentence.
4. If the evidence on what work that kind of project needs is thin, search the web (production process, cases of similar size, needed specialist roles). Do not search again for what has already been researched.
5. Summarize: what is being built, at what size, at what stage right now, and a **list of the work that will actually be done from here on**.

## 2. Choose agents
1. See the candidates: `{{KIT_DIR}}/codex/init-project.sh --list-agents` (one line each: `kind → name → description`).
2. Pick one kind.
   - `web`: projects that build a server, web screens, or a mobile app. Stack rules and the step-by-step workflow come with it.
   - `light`: every other project (games, command-line tools, content, research, etc.). Only lightweight rules come with it, with no stack.
3. Match the work list to agents one by one.
   - Do not include an agent with no work to own. Write roles that might be needed later only as "add later".
   - Do not assign an agent to small work the PM (main session) can do directly.
   - For a project that builds code, separate the implementer from the checker. If it handles auth, payments, or personal data, include `security-reviewer` (`web`).
   - Write work that no existing agent fits as a **new agent**. Do not create a new one that overlaps an existing role. A different subject matter alone is not a new role.
4. For `web`, decide only the stacks that the chosen agents use. Recommend from `{{KIT_DIR}}/codex/init-project.sh --list` whatever fits the evidence. The DBs usable with each backend follow "supported DB" in that list. For a stack not on the list, see section 6.

## 3. Proposal and approval
Show the following briefly and get approval by asking with numbered choices. Do not create files before approval.
- 2-3 lines of what the investigation found, with the evidence
- A table: `agent | work it will own in this project | imported / newly created`
- Agents left out, with a one-line reason each, and what to add later and when
- For `web`, choices per stack. Put the recommendation first, with `(recommended)` and the reason. If the stack is not on the list, say they can write the stack name directly.
- Model: ask for the model and reasoning effort (`low`, `medium`, `high`) of each of the two groups. The model choices are the `model` value in `~/.codex/config.toml` and any name the user writes. The build & review group (outside LIGHT_GROUP: implementation, review, DB, infra, security) and the planning, research & QA group (planning-researcher, planning-spec, qa, researcher, game-designer, narrative-writer). The first choice is "Tool default (recommended)" (no model line is added, so the session model is used). If the user does not choose or says "your call", use the tool default and note it in the report.

## 4. Import
- `web`: `{{KIT_DIR}}/codex/init-project.sh --agents <name,...> [--backend <stack> --db <engine>] [--frontend <stack>] [--mobile <platform,...>] [--model-build <model>] [--model-light <model>] [--effort-build <effort>] [--effort-light <effort>] <target path>`. Omit the stacks that the chosen agents do not use.
- `light`: `{{KIT_DIR}}/codex/init-project.sh --light --agents <name,...> [--model-build <model>] [--model-light <model>] [--effort-build <effort>] [--effort-light <effort>] <target path>`
- Attach the model options only for the group that was chosen (omit them for the tool default). Project-specific agents you create use the same group value.
- The script does not overwrite existing files. If `AGENTS.dev-company.md` is created, merge it with the existing `AGENTS.md`. If the project has a `CLAUDE.md` for Claude Code, keep both.

## 5. Fit to the project
1. Write the approved new agents to the target's `.codex/agents/{name}.toml` and add them to the `AGENTS.md` agent table.
   - `light`: follow the format of the imported agents (`name`, `description`, `developer_instructions`, with the docs to read first, tasks, and out of scope inside it).
   - `web`: follow the procedure in the target's `docs/templates/project-agents.md`.
2. **Do not put project-specific content (subject matter, terms, product criteria, decisions) in agent definitions.** The same applies to newly created agents. Write the project-specific content found in the investigation in `docs/project.md` for `light`, or in the matching document under `docs/` for `web`.
3. For `web`, if the script prints "Places to tidy up", look at every one of those lines. If the work of an agent that does not exist is not needed, delete it; if it is needed, hand it to an imported agent or the PM. Also delete the steps and commands of stacks you do not use. Folder names such as `infra/` can stay as they are.
4. For `light`, write the decisions already made in `docs/decisions.md`, and the current stage and next tasks in `docs/progress.md`.
5. Verify: the `AGENTS.md` table matches the files in `.codex/agents/`, and every file that `AGENTS.md` points to with "Read:" and every `.agents/skills/` file that agents are told to read exists. No agent file contains a project name or project-specific term.

## 6. Stacks not on the list (`web`)
Create a new stack skill in this PC's **my stack folder** (`{{KIT_LOCAL}}/skills/`). Do not put it in the kit repository (the kit is the original that many people receive and use, so it is not mixed with the stacks each person adds. Moving is section 8, only when the user asks).
1. Follow steps 1-5 and "Required sections" of "Adding a new stack" in `{{KIT_DIR}}/shared/project-template/skills/README.md`. Start from a kit skill (`{{KIT_DIR}}/shared/project-template/skills/`) or my stack. Check versions and tools in the official docs, and if code already exists, follow its decisions.
2. If a kit skill must be changed (e.g. adding a new DB to the "DB connection" table of a kit backend), copy that skill to the my stack folder under the same name and edit it. With the same name, my stack takes priority.
3. Verify: the list of `## ` section titles matches the kit skill of the same area, it appears as "(my stack)" in `{{KIT_DIR}}/codex/init-project.sh --list`, and no `{{` remains when applied with that stack in a temporary folder.
4. Show a draft summary (key decisions per section, facts you could not verify) and get approval. If approved, import it as in section 4; if not, delete the skill folder and have the user pick again from the list.

## 7. Report
- The agents imported and newly created, the stacks chosen, the existing files left as they were, and what you could not verify
- Next step: for `web`, "start from Step 0 (initial setup)"; for `light`, "start from planning". Start only when the user asks.

## 8. Move my stack into the kit repository (only when the user asks)
Do this only when asked, as in `$agent-template move`. Do not do sections 1-7.
1. Have the user choose the skill to move from `{{KIT_LOCAL}}/skills/`.
2. Kit repository: if `{{KIT_REPO}}` exists, use that folder; if not, ask the user for the folder where they cloned the kit. Show `git remote -v` in that folder and get confirmation that the place to push is the user's own repository (a fork). If it is someone else's original repository, tell them to fork it and use that.
3. Move it to `<kit>/shared/project-template/skills/<name>/`. If the kit has one with the same name, show the differences and ask whether to overwrite.
4. If `bash <kit>/tests/harness_test.sh` and `bash <kit>/tests/init_test.sh` pass, update the installed bundle with `bash <kit>/codex/install.sh` and delete that skill from the my stack folder. If they fail, revert it in the kit and leave my stack as it is.
5. Commit and push only when the user instructs.
