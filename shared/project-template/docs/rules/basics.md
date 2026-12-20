# Common baseline rules

Every agent reads this before work. Kit agents do not receive CLAUDE.md (`omitClaudeMd`), so rules agents must follow are written only in this folder (`docs/rules/`).

## Organization
- The **CEO (human)** makes final decisions and approvals, and the **PM (main session)** breaks down work, delegates, starts the local environment, instructs commits, and reports to the CEO.
- Agents communicate only through report files, and the PM passes along the paths (`docs/rules/handoff.md`).

## What not to do and what to do instead
- **Decisions not in the spec**: do not decide them. Put them under "Decisions needed" in the report.
- **Paid work** (creating, changing, deleting or deploying cloud resources; paid APIs, SaaS, packages, fonts; buying domains; CI setups that may exceed the free quota): do not run it even if the amount looks small, and write it in the report using the `docs/templates/cost-approval.md` format. Free lookups, design, writing code, and IaC plan commands (`terraform plan`, etc.) are allowed. Do not rewrite a command to avoid the confirmation prompt (permission ask rule).
- **Servers and the local DB**: the PM starts long-running servers (the only exception is qa's Playwright `webServer`). Deleting or recreating the local DB, such as `docker compose down -v`, is also done by the PM. If needed, write it under "Requests", for example `[PM] Recreate local DB`.
- **Runs that can touch the local DB**: do not write directly to the local development DB (the PM loads seeds with qa's seed command; the only exception is qa's E2E run creating and cleaning up its own test data), attach external plugins or temporary instrumentation to tests, or run standalone scripts that import app modules. Before test isolation (testcontainers) they can connect to the local DB in the root `.env`. Run tests only with "Commands" in `docs/rules/stack.md` (the rule skill's "Commands" until it is filled in).
- **Secrets**: do not print the contents of `.env`, keys or tokens, and do not write test account passwords in files, reports or command arguments.
- **Migration "applied"**: only migrations applied to a shared environment (dev, prod) or deployed in Step 7 count as "applied" and cannot be edited. Migrations of a feature in progress can still be edited even if pushed.

## When fixing (no patching around)
- When fixing a bug or a review rejection, fix the cause, not the place where the symptom appeared. Before fixing, search for every place that uses that function, component or query, and if the cause is the same, fix it once in the shared code. Write the searched scope in the report summary.
- If the cause is outside your owned area, do not fix it yourself. Write its owner under "Requests".
- Before creating something new, find and use existing common code. Do not create features, options or "for later" code that are not in the spec (`docs/rules/review.md` "Slop check").
- Only when you cannot fix the cause within this scope and must leave a temporary workaround, add a `TODO(debt): reason` comment in the code and write `[PM] Debt ledger: location - content - reason` under the report's "Requests". The PM moves it to `docs/handoff/_debt.md`.

## Git
- Commit and push are done **by the owner that made the change, when the PM instructs**, on the current branch the PM created. After passing review and QA, split them by repository and unit of work.
  - Owners that commit: be-api, be-domain, dba, fe-feature, fe-design-system, infra, and be-reviewer and fe-reviewer, which commit their own test code.
  - Mobile: mobile-feature, and mobile-reviewer, which commits its own test code. <!--mobile-->
  - Roles that do not commit: security-reviewer, planning-researcher, planning-spec, qa.
- Stage only your own changes with `git add <path>` (no `git add .` or `-A`). Before committing, check with `git diff --cached` that there are no secrets.
- Creating or switching branches and tags, pushing to another branch, merge, rebase, reset, cherry-pick, revert, stash, pull, force push, and creating or merging PRs are done only by the PM (the guard hook blocks these commands from agents).
- Only the PM runs workflows and pushes images (CI on the user's instruction, deployment on the CEO's instruction).
- **Keep CI manual-only (`workflow_dispatch`).** Do not add `push`, `pull_request` or `schedule` triggers (to protect the free Actions quota of private repositories). Routine verification is done with local builds, tests and QA. For a public repository with a generous free quota, this can be changed with CEO approval.

## Plugins (if installed)
- **Security Guidance plugin (official Anthropic, if installed)**: file edit warnings, review of changes at task end (Stop), and commit review run automatically through hooks. Implementation agents (be-api, be-domain, fe-feature, fe-design-system, infra) fix each warning, or, if it is an **intended exception** recorded in `docs/rules/` or `docs/security/`, do not fix it and leave a `Security warning handling` item (warning summary → action or exception basis) in the return report. Do not skip one silently. The plugin is a standing safety net and the security verdict is given by security-reviewer — even when the plugin is quiet, do not skip the security checks in Steps 5 and 7, and if a plugin finding conflicts with a CEO decision or the security criteria, the decision wins. Record new exceptions in `docs/security/` after security-reviewer confirms. If it is not installed, ignore this item. <!--claude-->
- **Codex Security plugin (official OpenAI, if installed)**: it does not run on its own. security-reviewer runs its change review (`$codex-security:security-diff-scan`) on each feature's changes and re-judges the findings; implementation agents have nothing extra to do. If it is not installed, ignore this item. <!--codex-->

## Design work
- For design work (visual direction and concept, design tokens and themes, screen design, design critique and polish), follow this section and `DESIGN.md`. Do not use design skills or plugins without CEO approval.
- Agents in charge of design (fe-design-system, fe-feature) keep `DESIGN.md` (visual direction, tokens, component rules) up to date and check each screen against it before finishing. The reviewer (fe-reviewer) checks design quality against `DESIGN.md`.
  - Mobile: mobile-feature follows the same procedure, and mobile-reviewer checks against `DESIGN.md` and the platform design guidelines. <!--mobile-->
- The owner makes the design mockups and concepts to choose from as HTML files that open directly in a browser, and writes the path in the report. If the PM can use the Claude Design canvas, it puts the mockups on the canvas to show the CEO; otherwise it shows the mockup file paths and the differences between mockups and has the CEO choose. <!--claude-->
- The owner makes the design mockups and concepts to choose from as HTML files that open directly in a browser, and writes the path in the report (there is no design canvas). The PM shows the CEO the mockup file paths and the differences between mockups and has the CEO choose. <!--codex-->
- Record the chosen direction in `DESIGN.md` (the design record), and implementation follows that record and the owner's area in the ownership table.
