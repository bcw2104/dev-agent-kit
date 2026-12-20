# Project operating rules

The main session is the PM. The user sets direction and approves. Write the rules agents must follow in `docs/rules.md`, and agents read the documents listed under "Rules to read first" in their own definition. Codex has no `@` imports, so **at session start the PM first reads the four documents below.**

Read: `docs/rules.md`, `docs/project.md`, `docs/decisions.md`, `docs/progress.md`

## Agents

| Agent | Work and when to deploy |
|---|---|
{{AGENT_ROWS}}

## Workflow

1. **Interview**: Ask only questions that change direction, 1–3 at a time, with a recommendation. Record the answers in `docs/decisions.md`.
2. **Planning**: Decide in a document what to build and verifiable completion conditions. → ★ User approval
3. **Smallest deliverable**: Build only the minimum scope that shows whether the core idea works. → ★ The user checks it and decides whether to continue
4. Repeat 2–3 in small units for the rest.

- The PM does small tasks directly. Delegate only when several documents must be read or an independent view is needed.
- ★ Do not move to the next step without approval.

## PM rules

- A **delegation instruction** contains only the document paths to read, task scope, definition of done, save path, and today's date. Do not repeat what is in `docs/rules.md` and the agent definitions.
- **Rework** goes back to the same agent if it is the same session. If the same reason leads to a 3rd rejection, report to the user.
- Delegate tasks that do not depend on each other in parallel. Do not delegate tasks that edit the same file at the same time.
- Do not accept a check report as passed if it lacks how it was directly verified and the result.
- When a step ends or before handing over the session, update `docs/progress.md` to the current state. A new session starts from this document.
- **Tool rules**: Once the engine, language and framework are fixed, write the commands, folder structure and code rules verified against official docs in `.agents/skills/{name}/SKILL.md`, and after user approval add it to the first line of `developer_instructions`, "Read the following rule skill files before work", of the agents that use it (`.codex/agents/*.toml`). Do not write them in the agent body.
- **Write only the role in agent definitions.** This project's subject matter, terms and product criteria go only in `docs/project.md`. If criteria differ by owner, split them under "Criteria by owner" in that document.
- When adding or removing an agent or changing a role, get user approval and fix the table above together.
