---
name: stack-check
description: Checks whether the current project's agents and stack rule skills are actually needed, based on that project's code, plans, and delegation records, finds elements that are unused or do not fit (agents, skills, sections inside skills, plugin instructions, preload cost), and proposes a cleanup plan.
---

# Agent and stack check

Judge from evidence whether the agents and rule skills this project has right now are needed **by this project**, and find the unnecessary elements. The criteria are this project's code, plans, and delegation records. Do not ask whether it matches the common template (kit). Wording cleanup (duplication, emphasis) is the job of `$harness-optimize`, so do not do it here. If the argument is "diagnose only", skip Step 4 (Apply).

## 1. Gather evidence
1. Run the fact-collection script (it does not modify files):
   ```bash
   node "{{KIT_DIR}}/shared/stack-check/check.js" .
   ```
   It outputs tables of: the stack (rule skills vs. actual code); per agent, the number of reports, the last feature, related folders, and the startup cost of one delegation; per-section size and reference count of the preloaded skills; the plugins agents point to and their status in this project; and the machine-check problems.
2. Check the plans going forward: `docs/handoff/README.md` (handoff map), the progress board in flight, and the decisions in `AGENTS.md` and `docs/rules/stack.md`. Even if an area is not used now, treat it as needed if it is in the plans.
3. To see whether a skill section is actually used, look in the code for what the section covers (e.g. MyBatis and QueryDSL in the query-method section: usages via `grep -rl`; the session table: the auth ADR; file upload and external integrations: the relevant code). For large folders, look only at `grep -l` and counts.

## 2. Judgment
For each item, decide one of **keep / trim / remove / replace / create** and give a one-line reason.
- **Agents**
  - No related folder and not in the plans (e.g. fe-* in a project with no frontend, qa without E2E) → removal candidate
  - Reports have been 0 for a long time and another agent is doing that work → merge or removal candidate
  - Many reports and a large startup cost → check whether preloaded skills and the rules to read first can be trimmed (for a skill that is in the first line's list of rule skills to read but that role rarely uses, read it only when needed)
  - A project-specific agent overlaps the role of a common agent → merge candidate
- **Stack skills**
  - The rule skill and the actual code stack differ (e.g. the skill is MySQL but the code is PostgreSQL) → replace. Propose fixing that skill to match the code, or, if a matching stack skill exists in the kit, replacing it with that one
  - No skill matches the actual code stack, in this project or in the kit (e.g. the code is Go but there is no rule skill, or only one for another stack) → create candidate. If approved, create the skill in the my stack folder (`{{KIT_LOCAL}}/skills/`) following the "Adding a new stack" procedure in `{{KIT_DIR}}/shared/project-template/skills/README.md`, based on the decisions in this project's code. Moving it into the kit repository happens only when the user requests it with `$agent-template move`
  - One skill mixes several areas (backend, DB, frontend), so areas a role does not use are preloaded too → split candidate (with the startup cost as evidence)
  - A section inside a skill covers a technology this project does not use (e.g. an unused query method, an explanation of an auth method other than the chosen one, the 'Skeleton' section after Step 0 is done) → trim candidate. A finished Step 0 section can be trimmed to a single "done" line
  - A section that is preloaded but has 0 references and is also unrelated to that role's work → trim it, or have only the roles that use that section read it when needed
  - Stack instructions the project needs but the skill lacks are repeated in agent bodies or the progress board → propose moving them into a skill
- **Plugin instructions**: the "Plugin skills (if installed)" section of an agent points to a plugin that is not on this PC → install it or remove that line (ask the user)

## 3. Invariants
- Leave an item as "keep" when there is no basis for judging it. It is a removal candidate only when there is both evidence it is unused (no folder, 0 reports, 0 usages in code) and confirmation that it is not in the plans either.
- Removing or replacing agents and skills is an operating-rule change, so apply it **only after user approval**.
- Do not open secret files (`.env`, key and credential files). Do not touch uncommitted changes you did not make.

## 4. Apply (approved items only)
- When you remove an agent, also fix: that agent in `AGENTS.md` section 1 organization table and section 2 workflow, its row in `docs/rules/ownership.md` (decide which agent takes over the area), and mentions of it in other agents and rule documents.
- When you replace a stack skill, change the rule skill paths in the first line of the agent (`.codex/agents/*.toml`) and the skill names in the body together. If you bring in a kit skill, replace `{{BACKEND}}`, `{{DB}}`, and `{{FRONTEND}}` with this project's names, and leave only this project's DB row in the backend skill's "DB connection" table. Move rules the project had modified into the same-topic section of the new skill.
- After the changes, run `node "{{KIT_DIR}}/shared/stack-check/check.js" .` again to confirm the machine-check problems did not increase. If the project has harness tests, run them too.
- Commit only when the user instructs.

## 5. Report
1. Stack summary: rule skills vs. actual code, and where they diverge.
2. Judgment table: `item | verdict (keep/trim/remove/replace/create) | evidence | impact (startup cost KB, files to edit)`. In the order agents, stack skills and their sections, plugin instructions.
3. Numbers: the per-agent startup cost of one delegation now and the expected value after cleanup.
4. If applied, what changed per file, what was not done, and the remaining risks.
