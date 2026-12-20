# Ownership

Every agent follows this. **This table is the single source for owned areas** (agent definitions do not repeat paths. If the repository structure differs, edit only this table).

- Edit only the areas in your own row and read everything else. If a change in another area is needed, hand it over in the report's "Requests" as `[owner] content`. If a file is not in the table, the PM decides the owner and records it on the progress board.
- If another owner requests a dependency or config addition in your area, review it and apply it.
- The guard hook blocks Edit/Write by security-reviewer, planning-researcher and planning-spec outside their areas.

| Area | Owner |
|---|---|
| `docs/research/` | planning-researcher |
| `docs/security/` (threat model, check history) | security-reviewer (read only for any other file) |
| `docs/prd/`, `docs/screens/` | planning-spec |
| `docs/api/` | be-api |
| `docs/db/` | dba (migration file location is in the `backend/` row below) |
| `docs/adr/{NNNN}-{topic}.md` | The agent for whom the PM specified the number and file name when delegating (the Step 0 ADR is the PM's). Rules are in "ADR" in `docs/rules/handoff.md` |
| Project root `README.md` (project intro, how to run) | PM |
| `docs/rules/` (department rules), `.claude/agents/`, `.claude/skills/` (agent definitions, rule skills) | PM (part of these operating rules, so changing them needs CEO approval) |
| `docs/handoff/{feature}/README.md` (progress board) | PM |
| `docs/handoff/README.md` (handoff map, new sessions start here), `docs/handoff/_archive.md` (archive of finished records, for retrospectives — do not read during work) | PM |
| `docs/handoff/{feature}/{NN}-{agent}.md` | The agent that wrote the report (every agent writes its own report) |
| `backend/` (build, config, common code, API, domain, tests, migration files) | The owner in the `{{BACKEND}}` "Folder structure and ownership" table (be-api, be-domain, be-reviewer, dba). `backend/` files not in that table go to be-api |
| `frontend/` config and entry points (`package.json`, lockfile, `vite.config.ts`, `tsconfig*`, ESLint, `index.html`, `src/main.ts(x)`, `.env.development`, `.env.example`, frontend `.gitignore`), `frontend/public/` | fe-feature (fe-reviewer adds test tool devDependencies directly. `msw` is also used for dev mocks, so fe-feature installs it) |
| `frontend/src/app/`, `features/`, `shared/api/`, `shared/hooks/` (`shared/composables/` for Vue), `shared/lib/`, `mocks/` | fe-feature |
| `frontend/src/shared/ui/` (including `layout/`), `shared/styles/`, design tokens | fe-design-system (exception: in Step 0 0-3, fe-feature creates only an **empty** `shared/styles/global.css` and imports it from `main.ts(x)`. After that, its contents and the file are owned by fe-design-system) |
| `frontend/**/*.test.ts(x)`, `frontend/src/test/`, `frontend/vitest.config.ts` | fe-reviewer |
| `mobile/<platform>/` (app code, config, resources) | mobile-feature. Test folders and test dependencies belong to mobile-reviewer. Detailed paths are in the platform skill "Folder structure and ownership" | <!--mobile-->
| `e2e/` (own `package.json`, `playwright.config.ts`, including seeds and test accounts) | qa |
| `docker-compose*.yml`, root `.env.example`, root `.gitignore`, `backend/Dockerfile`/`.dockerignore`, `frontend/Dockerfile`/`.dockerignore`, `.github/workflows/`, `infra/`, reverse proxy config | infra |

- QA checks tests written by reviewers for missing scenarios (to prevent self-grading).
- Choose the query approach by the `{{BACKEND}}` "Queries and DB access" criteria. be-domain writes complex queries and dba reviews their performance.
- Security headers: only infra (reverse proxy) sets CSP, HSTS and cache headers. be-api handles CORS, cookie attributes, CSRF, and authentication/authorization, and does not set CSP.
