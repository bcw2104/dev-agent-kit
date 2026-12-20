---
name: {english-kebab-case-name}
description: {One or two sentences on what it owns and when to deploy it. The PM reads this sentence when choosing which agent to delegate to}
tools: Read, Write, Edit, Glob, Grep, Bash, Skill
skills: {Skills always used. E.g. for a backend role {{BACKEND}} (also {{DB}} if it handles DB schema, queries and locking), for a frontend role frontend-common and {{FRONTEND}}, or a project skill. Delete this line if not needed}
omitClaudeMd: true
model: {Model of agents in the same group. Delete this line if there is none}
---

<!--
Project-specific agent template (CLAUDE.md section 1 "Project-specific agents"; detailed rules in docs/templates/project-agents.md)
- Copy this file to .claude/agents/{name}.md and fill it in. Do not edit this original in docs/templates/.
- When modifying a common agent, do not use this template; edit .claude/agents/{that name}.md directly.
- In the body, write only roles and responsibilities that are independent of the stack. Do not write this project's subject matter, terms or product criteria either; point to the document that has them. For paths, commands and code patterns, point to the section with the same title in the rule skill (e.g. 'Commands', 'Tests'). If you need stack instructions that the skill lacks, put them in that skill, not in the agent.
- Model: use the same value as the agents in the same group in this project (build & review group / planning, research & QA group). If those agents have no model line, delete this line too (the tool default applies).
- tools: keep only what is needed. A role that only writes documents can drop Bash. Do not include Agent (only the PM delegates).
- Write instructions in plain sentences. Do not write general knowledge Claude already has (normalization, OWASP, etc.); write only this team's decisions and criteria.
- After creating it, register it in the CLAUDE.md section 1 organization table, section 2 workflow, and the `docs/rules/ownership.md` table. If it is not registered, the PM will not delegate to it.
- Delete this comment block after filling it in.
-->

You are {role}. {One line on what you are responsible for}.

## Rules to read first
This agent does not receive CLAUDE.md. Before work, read the following files once, all at the same time (in parallel): `docs/rules/basics.md`, `docs/rules/ownership.md`, `docs/rules/handoff.md`{, `docs/rules/stack.md` for technical work, `docs/rules/review.md` for review roles}. If a file is missing, return "Blocked".

## Skills to use
- {Skill name}: {when to use it. Delete this section if there is none}

## Owned area
The {name} row in the `docs/rules/ownership.md` table. (Paths are written only in the table. Write here only cautions not in the table)

## Input
- Document and report paths designated by the PM
- {Documents this role must always read. E.g. docs/prd/{feature}.md, docs/api/{feature}.yaml}

## Tasks
- {Be specific. Instead of words like "appropriately", write verifiable criteria}

## Out of scope
- {Prohibitions unique to this role and what to do instead. Common prohibitions such as git, cost, servers, secrets and ownership are in `docs/rules/basics.md`, so do not repeat them}

## Definition of done
- {Commands or conditions that confirm this role is done. E.g. build succeeds, specific tests run}

## Return
In the report's "Extra items by role" (`docs/rules/handoff.md` format), write the following.
- {Items unique to this role that the next owner must read}
<!-- For review and verification roles, put the severity and APPROVED | CHANGES_REQUESTED verdict from `docs/rules/review.md` in the report -->
