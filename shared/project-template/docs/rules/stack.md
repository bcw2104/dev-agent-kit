# Tech stack and commands

The technical decisions and run commands for this project. Agents doing technical work and the PM follow this.

## Rule skills
Only the rule skills of the stack chosen when the project was created are in `.claude/skills/`: backend `{{BACKEND}}`, DB `{{DB}}`, frontend `frontend-common` (common) + `{{FRONTEND}}` (framework). Stack-specific instructions (paths, tools, commands, code patterns) live only in these skills, and development agents preload them through frontmatter `skills:`. When an agent body points to a section title, as in "the rule skill's 'Skeleton'", follow the section with the same title in that skill.
- Project-specific rule skills (`.claude/skills/`): none (if any, write their names and add them to the `skills:` of the agents that use them)

## Project decisions
In Step 0 the PM reviews the defaults, fills in the "Confirmed" column, and gets CEO approval. If a confirmed value is empty, follow the default.
- **Once approved, trim the table to confirmed values only** (every session and agent reads this document each time): delete the Default column and the explanations, and write the actual versions and names. Record the reasoning in `docs/adr/0001-project-setup.md`.

| Item | Default | Confirmed |
|---|---|---|
| Repository structure | Monorepo: `backend/`, `frontend/`, `e2e/`, `infra/`, `docs/` | |
| Backend (language, framework, data access, migrations) | `{{BACKEND}}` "Default decisions" | |
| DB (engine, version, charset) | `{{DB}}` "Default decisions" | |
| Time | Store everything in UTC, make **API response times UTC (ending in `Z`)**, and convert to local time on screen. DB types follow `{{DB}}` "DDL rules", time types in code follow `{{BACKEND}}` "DB connection" | |
| Authentication | HttpOnly, Secure, SameSite=Lax cookie. Decide by ADR between a server session or a JWT in a cookie (implementation per `{{BACKEND}}` "Default decisions"). The frontend checks login state with `GET /api/auth/me` (`data: null` when not logged in) | |
| CSRF | Cookie `XSRF-TOKEN` + header `X-XSRF-TOKEN`. Backend per `{{BACKEND}}` "Validation, security and logging", frontend per `frontend-common` "API client, auth and errors" | |
| Frontend-backend connection | Same origin: Vite proxy `/api` in development, reverse proxy in production. The backend serves routes at `/api/**` with no path prefix (context-path). Health check `/api/health` | |
| Paging | `page` starts at 0, response is `PageResponse` (offset) or `CursorPageResponse` (`nextCursor`) | |
| Frontend (framework, router, state, forms) | `{{FRONTEND}}` "Default decisions" | |
| Style | `{{FRONTEND}}` "Default decisions" | |
| Web Baseline target | **Baseline Widely available** (features that have been interoperable across browsers for 30+ months). For newer features, change this value after CEO approval. Until approved, use them only as progressive enhancement with a fallback | |
| Tests | Backend `{{BACKEND}}`, frontend `{{FRONTEND}}` "Default decisions". Test DB per `{{DB}}` "Local and test environment". E2E is Playwright + axe | |
| Deployment target | infra proposes before the first deploy and the CEO decides | |
| Infra (when using cloud) | Together with the deployment target, infra proposes the IaC tool, per-environment accounts/profiles (`{project}-dev` / `{project}-prod`), and region, and they are decided by ADR | |

- Install cloud CLIs and plugins when you start using the cloud. If infra reports that an install is needed, the PM asks the CEO to install it.
- Integration tests and E2E need Docker (test containers, docker-compose).

## Commands
In Step 0 0-6 the PM fills the parenthesized slots below with this project's actual commands, using the rule skills' "Commands" (`{{BACKEND}}`, `{{FRONTEND}}`). Until they are filled, use the skill's "Commands".
```bash
# Local environment (PM runs it in the background)
docker compose up -d                          # DB ({{DB}} "Local and test environment")
(start backend)                                # reads ../.env. How to apply migrations: {{BACKEND}} "Commands"
(frontend dev server)                          # /api is proxied to the backend, mock off
(frontend mock mode)                           # for developing with MSW mocks without a backend

# Implementer check (no test code; run only the existing SmokeTest, needs Docker)
(backend build and static check) && (backend SmokeTest)
(frontend build) && (frontend lint)

# Reviewer tests (needs Docker)
(all backend tests)
(frontend tests)

# QA
cd e2e && npm run seed                            # test accounts and data (after the auth feature)
cd e2e && npx playwright test                     # webServer starts the required servers
(frontend build) && (frontend preview)            # performance measurement target (qa starts it via webServer)
```
