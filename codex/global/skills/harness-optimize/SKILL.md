---
name: harness-optimize
description: Diagnoses the current project's Codex harness (AGENTS.md, the rule documents it has agents read, .codex/agents, .agents/skills, delegation and reporting) against the official guide and cleans up duplicated and unnecessary wording. It only optimizes and does not change the structure.
---

# Harness optimization

Diagnose and clean up the current project's instructions. If the argument is "diagnose only", skip Step 4 (Apply) and only report.

## Criteria (summary of official docs)
- AGENTS.md is context, not an enforcement mechanism. The global (`~/.codex/AGENTS.md`) file and the AGENTS.md files from the repository root down to the current folder are concatenated and read, and if the total exceeds `project_doc_max_bytes` (default 32KiB), the tail is cut off. The longer it is, the lower the compliance.
- Enforce what must be obeyed (forbidden commands, write scope) with hooks (`hooks.json`), the sandbox, and rules, and write it in the instructions only once, with the reason.
- Recent models follow plain sentences well. Overusing emphasis such as bold, "must", and "never" makes them over-apply it. Write "what to do instead" rather than "what not to do".
- The fewest tokens that carry only the key signal. Leave out general knowledge the model already has (normalization, OWASP, framework basics) and lists of edge cases, and keep only the decisions and criteria specific to this team and project.
- Subagents (`.codex/agents/*.toml`): `description` is the criterion for deciding to delegate. `developer_instructions` holds the role instructions, and a skill file the first line says to read is read on every delegation. Rework can continue with the same agent through `send_input` and `followup_task`.
- Skills: keep SKILL.md under 500 lines and split details into reference files. Avoid facts that change over time (pricing plans, free quotas, "not supported yet").

## 1. Measure
1. Find the instruction files: `AGENTS.md` at the root and in subfolders (including `AGENTS.override.md`), the files it points to with "Read:", `.codex/agents/*.toml`, `.agents/skills/*/SKILL.md`, and the documents agents "read before starting".
2. Measure in bytes the per-session load (main session: AGENTS.md + "Read:" targets) and the **startup cost of one delegation per agent** (definition + preloaded skills + documents it is told to read before starting). Organize it in a table.
3. Find sentences repeated across several files:
   ```bash
   node -e 'const fs=require("fs"),p=process.argv.slice(1),m=new Map();for(const f of p)for(const l of fs.readFileSync(f,"utf8").split("\n")){const k=l.trim().replace(/\s+/g," ");if(k.length<40||k[0]=="|")continue;(m.get(k)||m.set(k,new Set()).get(k)).add(f)}for(const[k,s]of[...m].filter(([,s])=>s.size>2).sort((a,b)=>b[1].size-a[1].size).slice(0,30))console.log(s.size+"x",k.slice(0,140))' <files>
   ```
   Treat it as a duplicate even if the sentences differ slightly, when the rule is the same (git, CI, cost, server startup, secrets, and ownership are common).

## 2. Diagnostics
- **Duplication**: does the same rule appear several times in the main instructions, common rules, agent definitions, and skills? Choose one original and replace the rest with references.
- **Two sources of truth**: can owned paths, commands, or versions be written separately in an agent definition and a common document and drift apart?
- **Useless sentences**: sentences that restate default behavior, prohibitions about tools the agent does not have (prohibitions about tools it cannot use), and boilerplate where the same sentence repeats in every definition.
- **General knowledge**: textbook explanations, and skill content copied again into an agent definition.
- **Large startup cost**: does it make the agent read history or analysis documents, or another agent's definition file, in full at startup? Change it to read only the needed section, only when needed.
- **Communication inefficiency**:
  - Does the main session summarize report content and copy it into the next delegation (pass only the file path and the section to read)
  - Does it spin up a new agent for every rework and make it reread the rules (continue with `send_input`)
  - Does the delegation prompt repeat fixed rules
  - Are return messages long, or are required report sections useless
- **Time-bound information**: are dates, incident history, or pricing figures mixed into rule sentences? Keep the reason short and send the history to the decision log document.
- **Overused emphasis**: is there bold or "must" in every paragraph?

## 3. Invariants
- Do not change the structure (file layout, agent names and roles, steps, approval flow).
- Do not delete decisions and rules the user has made. If duplicated, keep it in one place; if long, shorten it while keeping the meaning.
- Do not open secret files (`*.csv` keys, `*CREDENTIALS*`, `.env`).
- If hooks, tests, or scripts check the titles or wording of instructions, keep that format. First grep `tests/`, `.codex/hooks.json`, `.codex/hooks/`, and scripts for instruction file names.
- Do not touch uncommitted changes you did not make.

## 4. Apply
- Keep only the one place chosen as the original and replace the rest with references. In agent definitions, keep only the decisions and criteria specific to that role.
- After the changes, check for broken references: places that point to a deleted section title, moved rules, and the project's consistency tests and hook tests (run them if present).
- Commit only when the user instructs.

## 5. Report
1. Diagnosis summary: a few lines per item on what the problem was.
2. Numbers: before and after of the per-session load and the per-agent startup cost.
3. **What was deleted and changed, per file**: what was deleted (and what it duplicated), and what was changed and how.
4. What was not done and the remaining risks: files left untouched, behavior that could not be verified.
