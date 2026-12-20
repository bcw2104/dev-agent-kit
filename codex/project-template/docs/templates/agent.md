<!--
Project-specific agent template (Codex. AGENTS.md section 1 "Project-specific agents"; detailed rules in docs/templates/project-agents.md)
- Create the TOML inside the ``` block below as .codex/agents/{name}.toml and fill it in. Do not edit this original in docs/templates/.
- When modifying a common agent, do not use this template; edit .codex/agents/{that name}.toml directly.
- In developer_instructions, write only roles and responsibilities that are independent of the stack. Do not write this project's subject matter, terms or product criteria either; point to the document that has them. For paths, commands and code patterns, point to the section with the same title in the rule skill (e.g. 'Commands', 'Tests'). If you need stack instructions that the skill lacks, put them in that skill, not in the agent.
- Model: use the same value as the agents in the same group in this project (build & review group / planning, research & QA group). If those agents have no model or model_reasoning_effort lines, delete these lines too (the tool default applies).
- Only the PM delegates. Write in "Out of scope" that the agent must not launch other agents.
- Write instructions in plain sentences. Do not write general knowledge the model already has (normalization, OWASP, etc.); write only this team's decisions and criteria.
- After creating it, register it in the AGENTS.md section 1 organization table, section 2 workflow, and the `docs/rules/ownership.md` table. If it is not registered, the PM will not delegate to it.
-->

```toml
name = "{english-kebab-case-name}"
description = "{One or two sentences on what it owns and when to deploy it. The PM reads this sentence when choosing which agent to delegate to}"
model = "{model of agents in the same group. Delete this line and the next if there is none}"
model_reasoning_effort = "{value of agents in the same group}"
developer_instructions = '''
Read the following rule skill files before work ("preloaded" below means these files): {Skills always used. E.g. `.agents/skills/{{BACKEND}}/SKILL.md`. Delete this line if not needed}.

You are {role}. {One line on what you are responsible for}.

## Rules to read first
Before work, read the following files once, all at the same time (in parallel): `docs/rules/basics.md`, `docs/rules/ownership.md`, `docs/rules/handoff.md`{, `docs/rules/stack.md` for technical work, `docs/rules/review.md` for review roles}. If a file is missing, return "Blocked".

## Owned area
The {name} row in the `docs/rules/ownership.md` table. (Paths are written only in the table. Write here only cautions not in the table)

## Input
- Document and report paths designated by the PM

## Tasks
- {Be specific. Instead of words like "appropriately", write verifiable criteria}

## Out of scope
- {Prohibitions unique to this role and what to do instead. Common prohibitions are in `docs/rules/basics.md`, so do not repeat them}

## Definition of done
- {Commands or conditions that confirm this role is done}

## Return
In the report's "Extra items by role" (`docs/rules/handoff.md` format), write the following.
- {Items unique to this role that the next owner must read}
'''
```
