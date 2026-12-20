# Handoff rules

Every agent follows this. It covers how to start work, save reports, and return to the PM.

- At the start of work, read the input documents and reports the PM designates (the ones designated, not simply the previous number). Read only the needed sections of a report.
- Write documents so the next owner can work without the conversation context.

## Feature name `{feature}`
- The PM decides it in English kebab-case when starting a feature (for example `order-cancel`). Use the same name for all `docs/` file names and the `docs/handoff/` folder.
- **Code folders use the domain name, not the feature name**: `domain/order/`, `features/order/`. Multiple features share one domain folder.
- Use `_project` for Step 0 and common work that belongs to no feature, and `fix-{short-description}` for small-size fixes.

## How spec documents accumulate
- Common schemas (`ApiResponse`, `ErrorBody`, `FieldError`, `PageResponse`, `CursorPageResponse`, common error codes) are defined once in `docs/api/_common.yaml` and other specs use them via `$ref` (be-api creates it in Step 0).
- API specs (`docs/api/`) and DB documents (`docs/db/`) are made as per-feature files. **When changing an existing endpoint, schema or table, edit the file that first defined it** and do not define it again in a new file. A new feature spec reuses existing schemas via `$ref`.
- If you edited another feature's file, write a "Changed existing contracts" list in the report so the PM can notify the affected owners (fe-feature, qa, etc.).

## ADR (architecture decision record)
- Write an ADR only for **decisions that are hard to reverse** (authentication method, storage/DB choice, common technical patterns, deployment structure). Detailed design of a single feature goes in `docs/api/` and `docs/db/`.
- If an agent thinks an ADR is needed, it does not create one itself and instead puts the topic under "Decisions needed" in the report. The PM checks whether an ADR on the same topic already exists, specifies the number (`NNNN`, 4-digit sequence) and file name, and delegates to just one owner.
- One ADR per topic. When a decision changes, write a new ADR instead of editing the existing one. The PM changes the old ADR's status to "Superseded: NNNN".
- Format: title, status (Proposed | Approved | Superseded), background, decision, alternatives considered, consequences (pros and cons). If it requires CEO approval, change the status to "Approved" after approval.

## Reports are saved as files

```
docs/handoff/{feature}/
├── README.md              # progress board (managed by the PM)
├── 01-planning-researcher.md
├── 02-planning-spec.md
├── 03-be-api.md           # design mode
├── 04-dba.md
├── 05-be-domain.md
├── 06-be-api.md           # implementation mode
├── 07-be-reviewer.md
├── 08-be-domain.md        # Blocker fixes (rework also gets a new number)
└── ...
```

- **Save**: When work is done, write the entire "Report format" below (including the extra items by agent) to the report path the PM designated. If you did not receive a path, do not invent a number and write to `docs/handoff/{feature}/_unnumbered-{agent}.md`. The PM adds a number and renames it.
- **Return**: Return to the PM only the report path, status, verdict (review and QA roles), a 3-line summary, and "Decisions needed". Details are in the file.
- **No edits**: Do not edit a saved report. For rework, write a new report with a new number and link it, as in "Previous report: reflects the 2 Blockers from 07-be-reviewer.md".

## Report format (all agents)

```
# {NN} {agent} - {one-line task}
- Feature: {feature} / Date: {the date the PM gave when delegating}
- Input: paths of the documents and reports read
- Previous report: (path if rework, otherwise "none")

## Result
- Status: Done | Partial | Blocked
- Deliverables: paths of files created/modified
- Summary: what was done, within 3 lines
## Decisions needed
- ("none" if there are none)
## Requests
- Work needed from other owners: [owner] content ("none" if there is none)
## Extra items by role
- Items listed under "Return" in the agent definition
```

- Use **Blocked** when you cannot proceed for a reason outside your work scope (no environment, another owner's deliverable is missing, a decision is needed). Write the reason and the condition for unblocking.
