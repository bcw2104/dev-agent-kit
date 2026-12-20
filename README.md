# Dev Agent Kit

A kit for running a one-person dev company with Claude Code or Codex. As the **CEO**, you set direction and approve, and the main session (**PM**) divides the work among agents for planning, backend, frontend, QA, infrastructure and security (up to 14 for web/app, as many as the project needs).

Language: English by default. For Korean templates, agents and commands, install with `--lang ko` (`./claude/install.sh --lang ko`, `./codex/install.sh --lang ko`); the Korean guide is [README.ko.md](README.ko.md).

## One-time setup

1. Fork this repository and clone it wherever you like (for example `git clone <my fork URL> ~/dev-agent-kit`).
2. Open Claude Code in that folder and say:
   > Read SETUP.md and set it up

To do it yourself, run `./claude/install.sh`. The external plugins that the instructions use "if installed" (modern web platform guidance, Anthropic Security Guidance, Playwright CLI; for Codex, OpenAI Codex Security instead of Security Guidance) are optional; install them with `./claude/plugins.sh` (for Codex, `./codex/plugins.sh`). If you use **Codex**, run `./codex/install.sh` and see "Using with Codex" below. On Windows, do the same in Git Bash; the caveats are in SETUP.md "Setting up on Windows".

## Starting a new project

1. Open Claude Code in the project folder and enter `/agent-template` (to apply it to another folder, `/agent-template ~/projects/my-app`).

   It first investigates the project and proposes **only the agents that have real work to do**, with reasons. Once you approve, those agents, the operating rules (`CLAUDE.md`) and the docs folder (`docs/`) are copied. Existing files are not overwritten.
   - **Web/app**: pick from the agents under "Organization" below; only the rule skills for the stacks those agents use are included.
   - **Other projects** (games, command-line tools, content, etc.): light rules with no stack, plus your pick of `researcher`, `game-designer`, `narrative-writer`, `developer`, `reviewer`.
   - If no existing agent fits, a new one is created and proposed.

   To do it yourself, from the kit folder run `./claude/init-project.sh --list-agents` to look, then `./claude/init-project.sh --agents be-api,be-reviewer --backend node --db none <path>` or `./claude/init-project.sh --light --agents developer,reviewer <path>`. Without `--agents`, all web/app agents are included as before.
2. Tell Claude Code in that project (for non-web/app projects, "Start with planning"):
   > Start from Step 0 (initial setup)

   The PM proposes tech stack defaults and asks you to confirm. After that, the PM builds the backend and frontend skeletons, tests and even the E2E environment on its own.

## What you do while the project runs

- **Say the feature to build in one line.** For example: "Let's build order cancellation". You do not need to write out the requirements.
- **Answer the PM's questions.** For medium or larger features, the PM first asks a few questions each about goal, users, scope, success criteria and constraints (reverse prompting). Options and a recommendation come together, so you can just pick. Your answers are saved as documents and passed to the planning agent.
- **Approve.** The PM stops and asks for confirmation on: confirming the plan, API and DB changes, running a deployment, paid actions, and payment or personal data decisions. The PM handles the rest (implementation, review, QA, commits).
- **Open a new session.** When a step or feature is done, the PM recommends a new session. In the new session, just say "Continue" and the PM reads the handoff document and picks up from there.

A feature flows through research -> planning -> design -> implementation -> team review -> QA -> deployment. A small fix goes through implementation and review only. The per-part reviewers prevent slop code (code that rebuilds what already exists, features nobody asked for, fixes that only hide the symptom) and approve only on evidence they checked themselves. Problems that were put off collect in the debt ledger, and every 3 features (or when there are more than 5 items) the PM proposes a cleanup task. Details are in `claude/project-template/CLAUDE.md` section 2.

## Organization

| Department | Agents |
|---|---|
| Development PM | Main session |
| Planning | planning-researcher, planning-spec |
| Backend | be-domain, be-api, be-reviewer |
| Frontend | fe-design-system, fe-feature, fe-reviewer |
| Mobile (optional) | mobile-feature, mobile-reviewer (the platform is specified at delegation; included only in projects that choose mobile) |
| QA / Infrastructure / DBA | qa, infra, dba |
| Security | security-reviewer (does not fix code; requests fixes from each owner) |

- Kit agents have no model hard-coded. When `/agent-template` sets up a project, it asks for the model for two groups: the **build & review group** (implementation, review, DB, infrastructure, security) and the **planning, research & QA group** (planning-researcher, planning-spec, qa, researcher, game-designer, narrative-writer). For Codex it also asks for the reasoning effort (`model_reasoning_effort`) per group. If you do not choose, the tool default (the session model) is used. The chosen values go only into that project's agent files.

## Stacks

| Area | Available stacks |
|---|---|
| Backend | Spring (Spring Boot + JPA/QueryDSL/MyBatis), Python (FastAPI + SQLAlchemy + Alembic), Node (standard library, no build) |
| DB | MySQL, PostgreSQL (Spring, Python), none (file/memory, Node) |
| Frontend | React, Vue (TypeScript + Vite), Vanilla (ES modules, no build) |
| Mobile (optional, multiple) | iOS (Swift + SwiftUI), Android (Kotlin + Jetpack Compose), Flutter (Dart, iOS and Android from one codebase) |

- Agents define only the role regardless of stack; stack instructions such as paths, commands and code patterns live only in the per-stack rule skills (`shared/project-template/skills/`). Agents use the skills of the chosen stack, preloaded.

- **Stacks not on the list**: if you type a stack name (for example Go, Svelte) under "Other" in `/agent-template`, it drafts a rule skill for that stack in the **my stack folder** (`~/.agents/dev-agent-kit/skills/`), based on official docs and existing code, and after confirmation and approval creates the project with that stack. From the next project on, it appears on the list as "(my stack)". My stacks exist only on this PC and are independent of the kit repository (Claude and Codex share them). If you later want one in the kit, move it to your own kit repository with `/agent-template move` (for Codex, `$agent-template move`). For an existing project, `/stack-check` proposes "create" candidates the same way. To make one yourself, see "Adding a new stack" in `shared/project-template/skills/README.md`. Agents are not modified.

## Adapting to your project

- Copied agents and rules are that project's files. Agents hold only the role; project-specific content is managed separately in that project's `docs/`. Commit your changes to that project; they do not follow kit changes automatically.
- For an agent only the project needs (for example a quant researcher), ask the PM to create it. For how, see project `CLAUDE.md` section 1.
- The kit and the project are independent. Instructions decided in a project stay in that project and do not go up to the kit. To change the kit, edit the kit repository directly.

## Commands

Setup gives you three commands that work in any folder. They only work when you type them yourself.

| Command | What it does |
|---|---|
| `/agent-template [path]` | Investigates the project, proposes fitting agents, and copies the approved ones plus the operating rules and `docs/` into the project. Without a path, the current folder. Existing files are not overwritten |
| `/harness-optimize [diagnose only]` | Refines the project instructions to the official guide (below) |
| `/stack-check [diagnose only]` | Checks whether the agents and stack skills this project has now are actually needed (below) |

### Refining instructions: `/harness-optimize`

When instructions grow long or duplicates pile up as the project goes on, enter `/harness-optimize` in that project. It diagnoses and tidies CLAUDE.md, rule documents, agents and skills against the official guide, and reports per file what it removed and changed. It does not change the structure. `/harness-optimize diagnose only` only reports.

### Agent and stack check: `/stack-check`

Run it in the project after it has settled or when its direction has changed. The basis is that project's code, plans and delegation records, not the common template. For each item it proposes keep, shrink, remove or replace, based on each agent's delegation record, related folders and per-delegation startup cost, differences between rule skills and the real code stack, skill sections that are preloaded but unused, and plugin instructions that are not enabled in this project. Removals and replacements are applied only after you approve.

## Using with Codex

The same organization, flow and stacks work in Codex. The agent, stack skill and `docs/` sources exist as a single copy in `shared/`, and are converted to the tool's format when put into a project.

| | Claude Code | Codex |
|---|---|---|
| Install | `./claude/install.sh` → `~/.claude` | `./codex/install.sh` → `~/.agents/skills`, `~/.codex/hooks.json` (trust the hook once in Codex `/hooks`) |
| New project | `/agent-template` | `$agent-template` |
| Operating rules | `CLAUDE.md` (loads `docs/rules/` with `@`) | `AGENTS.md` (the PM reads the `docs/rules/` files marked "Read:") |
| Agents | `.claude/agents/*.md` | `.codex/agents/*.toml` |
| Stack skills | `.claude/skills/` | `.agents/skills/` |
| Global personal instructions | `~/.claude/CLAUDE.md` | `~/.codex/AGENTS.md` (the kit does not touch it) |

In Codex, `/harness-optimize` and `/stack-check` are called `$harness-optimize` and `$stack-check`. The permission rules and external plugins that are Claude Code only are not installed in Codex.

## Kit updates and other PCs

The kit is a template, so there is no automatic sync. On install, the executable files are copied once into `~/.agents/dev-agent-kit/`, which both tools share, and after that they work even if you delete or move the kit folder (the kit repository is needed only when moving my stack into the kit). For a new version, run `git pull` in the kit folder and then `./claude/install.sh` (for Codex, `./codex/install.sh`); this updates the global settings (commands, permission rules, guard hook), and agents and rules apply from the next project you create. On another PC, clone the kit and do the same as the first setup. For details see SETUP.md "4. Kit update and other PCs".

## License

MIT

Third-party plugins: the optional plugins that `claude/plugins.sh` and `codex/plugins.sh` install are not bundled in this repository. They are downloaded from their own sources and keep their own licenses: modern-web-guidance (Apache-2.0), Security Guidance (Apache-2.0), Playwright CLI (Apache-2.0, Microsoft), Codex Security (OpenAI, installed from OpenAI's plugin marketplace under OpenAI's terms). Names are used only to describe them; the kit is not affiliated with or endorsed by their owners. The kit works without them.
