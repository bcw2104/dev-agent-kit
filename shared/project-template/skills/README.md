# Stack rule skills

Agent bodies contain only stack-independent roles and responsibilities; every stack-specific instruction (paths, tools, commands, code patterns, forbidden patterns) goes in the stack skills in this folder. `init-project.sh` copies only the skills of the chosen stack into the project, and replaces `{{BACKEND}}`, `{{DB}}` and `{{FRONTEND}}` in agent frontmatter with the chosen skill names and `{{MOBILE}}` with the list of chosen mobile skills. Lines ending in `<!--mobile-->` are removed if mobile is not chosen (this README is not copied).

| Area | Skill folder | Copied |
|---|---|---|
| Backend | `backend-<stack>` (e.g. `backend-spring`, `backend-python`) | the chosen one |
| DB | `db-<engine>` (e.g. `db-mysql`, `db-postgresql`) | the chosen one |
| Frontend common | `frontend-common` (framework-independent rules) | always |
| Frontend framework | `frontend-<stack>` (e.g. `frontend-react`, `frontend-vue`) | the chosen one |
| Mobile (optional) | `mobile-<platform>` (e.g. `mobile-ios`, `mobile-android`) | all chosen ones (0 if none. In that case the mobile agents are not copied either) |

## Adding a new stack
Create a skill with this procedure when `/agent-template` is asked to pick a stack that is not on the list, or when `/stack-check` decides there is no matching skill. The same applies when a person creates one by hand.
- A stack created after installation goes in the **my stack folder** (`~/.agents/dev-agent-kit/skills/`, changeable with the environment variable `DEV_AGENT_KIT_LOCAL`). `init-project.sh` finds it together with the kit skills, and my stack wins when the names are the same. It is independent of the kit repository, so it survives a reinstall. For 6 (verify) below, use the checks in section 6 of `/agent-template` instead of the kit tests.
- Putting one in the kit repository is done directly by whoever is changing the kit, or when moving my stack with `/agent-template move`.
0. Mobile platforms follow the same procedure (`mobile-<platform>`).
1. **Evidence**: check the current stable version, project creation method, and standard test and migration tools in the stack's official documentation. When building from an existing project, that code's build files, config and tests come first (follow what is already decided).
2. **Starting point**: copy the closest existing skill in the same area to create one of `backend-<stack>/SKILL.md`, `db-<engine>/SKILL.md`, `frontend-<stack>/SKILL.md`. Make `name` the same as the folder name.
3. **frontmatter**: the first sentence of `description` is a one-line summary of the stack, and the second sentence starts with `Recommended:` and gives the situation where it is recommended (`/agent-template` shows it when choosing a stack).
4. **Required sections**: include all of the "Required sections" below with the same titles (`## Title`) in the same order, and write concretely, for that stack, what the "Read by" column says is looked up in that section (commands, paths, config keys, forbidden patterns). Do not write general knowledge. If a section does not apply, keep it and write "Not applicable" and what to do instead. Leave no content of the other stack from the starting-point skill.
5. **Combinations**: the rows of the "DB connection" table in a backend skill are the DBs that backend supports. `init-project.sh` rejects combinations not in the table. When adding a new DB, add a row to the backend skills that will use that DB; when adding a new backend, add rows for the DBs it supports (every DB skill must have at least one supporting backend).
6. **Verify**: `bash tests/harness_test.sh` and `bash tests/init_test.sh` must pass. Do not edit agents (only the section titles agents look for need to match).
7. **Approval**: show the draft to the user and write it after approval. Mark facts you could not verify (versions, config keys) in the draft and tell the user. Commit and push the kit when the user instructs.

## Required sections

### Backend (`backend-*`)
| Section title | Read by | Content |
|---|---|---|
| `Default decisions` | PM (Step 0) | Defaults to fill the `docs/rules/stack.md` table: language and framework versions, data access and migration tools, auth implementation, test tools (DB engine and charset are in the DB skill) |
| `Commands` | everyone | Build and static check, SmokeTest, full tests, local start, applying migrations, dependency list command |
| `DB connection` | be-api, be-reviewer, dba | One row per DB skill (`db-*`): driver, DB module of the migration tool, dialect and connection settings, time type mapping, test container module, session table schema |
| `Folder structure and ownership` | everyone | Table of paths under `backend/` and owning agent (be-api, be-domain, be-reviewer, dba) |
| `Skeleton` | be-api, be-reviewer, dba (Step 0) | Project creation, dependencies, config files, list of common code, default security settings, health check, test foundation, session table |
| `Layer responsibilities` | be-api, be-domain, be-reviewer | What each layer does and does not do |
| `Common responses and exceptions` | be-api, be-domain, be-reviewer | Common types such as ApiResponse, ErrorCode, exception handling, time serialization (UTC, `Z`) |
| `Queries and DB access` | be-domain, dba, be-reviewer | Criteria for choosing a query method, read-only result types, forbidden patterns |
| `Entities and models` | be-domain, dba | Rules for writing entities (models), state changes, timestamps |
| `Migrations` | dba | Tool, file location, name and numbering, authoring method, rollback, apply command (DDL dialect is in the DB skill) |
| `Transactions and concurrency` | be-api, be-domain, be-reviewer | Transaction boundaries, implementation of atomic updates, locks, unique constraints and idempotency keys |
| `Performance` | be-domain, be-reviewer, dba | Performance rules such as N+1 |
| `Validation, security and logging` | be-api, be-reviewer, security-reviewer | Input validation, auth, CSRF and authorization implementation, login implementation order, logging |
| `Tests` | be-reviewer | Tools, location, how to write integration, slice and concurrency tests, basic security tests |
| `Review checklist` | be-reviewer, security-reviewer | Patterns treated as Blocker or Major in this stack (injection, time types, transaction misuse, etc.) and what slop looks like in this stack ("Slop check" in `docs/rules/review.md`) |
| `Deployment` | infra, qa | Dockerfile criteria, CI commands, migration order before deploy, system tables tests must not touch |
| `Definition of done` | implementers, be-reviewer | Definition of done by role |

### DB (`db-*`)
| Section title | Read by | Content |
|---|---|---|
| `Default decisions` | PM (Step 0) | Engine and version, charset and collation, container image for local development |
| `DDL rules` | dba | PK, time, money, enum-like values, strings and JSON, table options, constraint and index names |
| `Indexes` | dba, be-domain | Index types of this engine and their characteristics, patterns that cannot use an index |
| `Execution plan` | dba | Execution plan command and the metrics to look at |
| `Concurrency and locking` | be-domain, be-reviewer, dba | Default isolation level, lock behavior characteristics, locking impact of large changes |
| `Local and test environment` | infra, be-reviewer | docker-compose service definition, test container image and version, health check |

### Frontend framework (`frontend-*`, excluding `frontend-common`)
| Section title | Read by | Content |
|---|---|---|
| `Default decisions` | PM (Step 0) | Versions of framework, router, state management, forms and test tools |
| `Commands` | everyone | Dev server, mock mode, build, lint, test, preview |
| `Skeleton` | fe-feature, fe-reviewer (Step 0) | Project creation, entry point, router and server state setup, test foundation |
| `Components` | fe-design-system, fe-feature, fe-reviewer | Component authoring rules and forbidden patterns |
| `State and forms` | fe-feature, fe-reviewer | Client state, forms and validation |
| `Server state and API calls` | fe-feature, fe-reviewer | Writing queries and mutations, cache invalidation |
| `Duplicate request prevention` | fe-feature, fe-reviewer | Code that implements the `frontend-common` policy in this framework |
| `Tests` | fe-reviewer | How to test components and hooks |
| `Review checklist` | fe-reviewer, security-reviewer | Patterns treated as Blocker or Major in this framework (XSS paths, etc.) and what slop looks like |
| `Deployment` | infra | `frontend/Dockerfile` criteria (serving the static build), CI commands, mock environment variables to keep out of the production build |

### Mobile (`mobile-*`)
The mobile agents (mobile-feature, mobile-reviewer) do not preload skills. When the PM specifies a platform in a delegation, only that platform's skill is loaded with the Skill tool.

| Section title | Read by | Content |
|---|---|---|
| `Default decisions` | PM (Step 0) | Language, UI framework, minimum OS version, build tool, test tools |
| `Commands` | everyone | Build, lint and static check, unit tests, UI tests, running the simulator or emulator (CLI-based) |
| `Folder structure and ownership` | everyone | Table of paths under `mobile/<platform>/` and owning agent (mobile-feature, mobile-reviewer) |
| `Skeleton` | mobile-feature, mobile-reviewer (Step 0) | Project creation, module layout, per-environment config (API address), network layer, test foundation |
| `Screens and components` | mobile-feature, mobile-reviewer | Screen composition, common components and design tokens, navigation, accessibility |
| `State and data` | mobile-feature, mobile-reviewer | Screen state, async handling, local storage, app lifecycle |
| `API calls and auth` | mobile-feature, mobile-reviewer, security-reviewer | Handling the backend's common response format, session cookie and CSRF header (or the method decided by ADR), handling 401, 403 and network errors |
| `Duplicate request prevention` | mobile-feature, mobile-reviewer | Implementation that sends the same request only once under button mashing and retries |
| `Storage and security` | mobile-feature, security-reviewer | Storage for tokens and sensitive data, transport security, what not to leave in logs |
| `Tests` | mobile-reviewer | Unit and UI test tools, location, API mocks, how to turn acceptance criteria into UI tests |
| `Review checklist` | mobile-reviewer, security-reviewer | Patterns treated as Blocker or Major on this platform, and what slop looks like |
| `Deployment` | infra, mobile-feature | Signing and certificate management, CI builds, internal test distribution (store accounts and paid items need cost approval) |
| `Definition of done` | mobile-feature, mobile-reviewer | Definition of done by role |
