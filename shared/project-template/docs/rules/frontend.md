# Frontend department rules

Followed by the owners who build and verify web screens (fe-design-system, fe-feature, fe-reviewer, qa), and by be-api and infra, who handle settings tied to browser behavior such as cookies, CSRF and security headers.

## Web platform criteria
- Follow the **Baseline target** in the "Web Baseline target" row of the `docs/rules/stack.md` table.
- Priority:
  - **Which web API/HTML/CSS features to use** → native features within the Baseline target first (if the plugin skill `modern-web-guidance` is installed, use it to check web features and Baseline status)
  - **Folder structure, state management, API client, naming** → `frontend-common`, and for framework code the framework skill (`frontend-<stack>`)
  - Example: put the Modal in `shared/ui` at the location `frontend-common` specifies, but implement it with the native `<dialog>`.
- Before implementing with custom JS, first check whether a native feature that does the same job (dialog, popover, details, container queries, form validation, etc.) is within the Baseline target.

## Check screens with scripts (saves tokens)
- Checks that open a screen (visual checks, integration checks, screenshots) are done with a **Playwright script**: the script opens the screen, saves screenshots as files, and **prints the check results in a few lines** (element presence, text, horizontal overflow, console error count, etc.). Keep scripts outside the working folder (scratchpad) or use existing helpers in `e2e/` (owned by qa).
- Use the **Playwright CLI** (`playwright-cli`, the `playwright-cli` skill if installed) only when you must operate the screen step by step to find a cause. Snapshots (accessibility trees) are large, so do not read them whole; view only the needed part with `playwright-cli find "<text>"` or `playwright-cli snapshot <target>`. Add a session name (`-s=<owner>`) so you do not mix browsers with other owners, and write one line in the report on why you used it. Use it only on the local environment (production is view-only, no login or submit) and close the browser when done.
- Save screenshots under `e2e/screenshots/…` and write the paths in the report (the PM views them directly as files).
