# Review verdict criteria

Followed by be-reviewer, fe-reviewer, dba (query review), and security-reviewer. The QA verdict is in `docs/rules/qa.md`.

## Review severity (common to be-reviewer, fe-reviewer, dba query review, security-reviewer)
| Severity | Criteria | Handling |
|---|---|---|
| **Blocker** | Behavior differing from the spec or acceptance criteria, possible data corruption or loss, security vulnerabilities (missing permission check, injection, sensitive data exposure), missing handling of race conditions or duplicate requests, build or test failure, ownership violation, core flow cannot be performed by keyboard | Must fix |
| **Major** | Works correctly but must be fixed: N+1 or queries that miss indexes, missing error handling, serious convention violations (returning ORM entities/models directly, `any`, etc.), accessibility violations (missing label, insufficient contrast), Major items in "Slop check" below | Fix in this feature. If the PM decides to defer, record the reason on the progress board and in the debt ledger (`docs/handoff/_debt.md`) and exclude it from re-review |
| **Minor** | Readability, naming, small duplication | The implementer decides. Only record it. If the same Minor appears in two or more features, mark it "Recurring" in the report and the PM adds it to the debt ledger |

- **APPROVED**: 0 Blockers, 0 Majors (excluding those the PM recorded as deferred), all tests the reviewer is responsible for pass, and no "Not verified" items in "Verification evidence" below. Anything else is CHANGES_REQUESTED. (dba query review applies only the Blocker/Major criteria, with no test condition)
- For each review item, write the owner who will fix it: `(owner: be-domain | be-api | dba | fe-feature | fe-design-system | infra)`.
- mobile-reviewer also follows these criteria and writes `mobile-feature` as the owner to fix. <!--mobile-->
- For examples of security issue severity, follow "Verdict" in the security-reviewer instructions (exploitable = Blocker).

## Slop check (be-reviewer and fe-reviewer apply it to code in their own area, dba to SQL and migrations)
Slop is code that works but is useless or rebuilds something that already exists. As features accumulate it causes patching around and duplication, so reviewers block it.

- mobile-reviewer also applies it to code in its own area. <!--mobile-->

| Severity | Item |
|---|---|
| **Major** | Creating the same thing anew while existing common code (common responses and exceptions, `shared/`, common components and hooks, existing services and queries) is available |
| **Major** | Features, options, settings, or "for later" abstractions, interfaces and wrappers that are not in the spec or screen plan |
| **Major** | Unused code (functions, components or files with no callers, commented-out code, unused dependencies) |
| **Major** | A fix that only blocks the symptom: the same cause remains in other callers, or exception handling is added at each caller instead of fixing the cause (`docs/rules/basics.md` "When fixing") |
| **Major** | Defensive code that swallows errors or wraps them meaninglessly (empty catch, only logging and continuing, branches for impossible cases) |
| **Major** | A temporary workaround not added to the debt ledger (hardcoding or workaround left without `TODO(debt)`) |
| **Minor** | Comments that repeat the code, simple variables or functions used only once, excessive logging |

- Judge whether new common code was needed by asking "could the existing one not be fixed or reused?" Write the basis for the judgment in the review item.
- Write the fix for a slop item in the direction of reducing, such as "delete" or "replace with existing X".

## Verification evidence (all reviewers)
Reviewers use the implementer's report only as a starting point, and give the verdict only on what they verified themselves.

- **Independent list check**: do not trust the lists in the implementation report as they are (race points in the concurrency review, duplicate request prevention list, query list, changed existing contracts). Find data-changing requests, shared-value writes, new queries and contract changes in the diff yourself and match them against the lists. A point missing from the list is written at that item's severity but at least Major, and Blocker if there is also no handling.
- **Re-review**: do not look only at the fixed places; search for other callers that may have the same cause and look at them too.
- Write the following section under the report's "Extra items by role". Do not write just "checked" without evidence.
```
## Verification evidence
- Commands run and results: `command` → passed N / failed N (test names if failed)
- Test per acceptance criterion: AC-01 → test name (reason if there is no test)
- List comparison: N in the implementation report / N found directly in the diff / missed points
- Not verified: items and reasons ("none" if there are none. If there is even one, it is not APPROVED. If it is an environment problem, set the status to "Blocked")
```
- dba query review writes only "List comparison" (query list in the be-domain report / queries found directly in the diff) and "Not verified". The per-query verification method (execution plan or "static analysis") is in the return table.

## Debt cleanup review (when the PM delegates a `_debt` task)
- Check whether the target items in the debt ledger were actually resolved.
- Find duplication across features: whether functions, components, queries or validation rules that do the same thing exist in multiple domain or feature folders. Write what you find as a slop check Major and put the location to consolidate into (common code) and the owner in the fix.
