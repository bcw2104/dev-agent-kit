#!/usr/bin/env node
// Dev Agent Kit guard hook (PreToolUse). claude/install.sh registers it in ~/.claude/settings.json, codex/install.sh in ~/.codex/hooks.json.
// Both tools send the same input shape (agent_type, tool_name, tool_input). Codex sends shell as Bash and file edits as apply_patch (tool_input.command = the patch).
// Blocks tool calls by kit subagents that break the bans in docs/rules. The main session (PM) and non-kit agents are left alone.
// - every kit agent: no branch/tag creation, switch, merge, rebase, reset, push to another branch, force push, PR creation (docs/rules/basics.md "Git")
// - roles that do not commit (outside COMMIT_AGENTS): no commit or push either. Implementers and reviewers commit and push when the PM says so
// - read-mostly roles: cannot edit files outside their owned area with Edit/Write/apply_patch (docs/rules/ownership.md)
// shortcut: write scope checks only Edit/Write/apply_patch; Bash redirects (>) are not blocked. The full ownership table varies per project, so it is not hardcoded.
"use strict";

const fs = require("fs");
const path = require("path");

const KIT_AGENTS = new Set([
  "planning-researcher", "planning-spec", "be-api", "be-domain", "be-reviewer", "dba",
  "fe-feature", "fe-design-system", "fe-reviewer", "mobile-feature", "mobile-reviewer", "qa", "infra", "security-reviewer",
]);

// Roles that commit and push when the PM says so. Other kit agents (security-reviewer, planning-*, qa) never commit or push
const COMMIT_AGENTS = new Set([
  "be-api", "be-domain", "dba", "fe-feature", "fe-design-system", "infra", "be-reviewer", "fe-reviewer", "mobile-feature", "mobile-reviewer",
]);

// Paths each role may Edit/Write (relative to the project root). Agents not listed are not scope-checked
const WRITE_SCOPE = {
  "security-reviewer": ["docs/security/", "docs/handoff/"],
  "planning-researcher": ["docs/research/", "docs/handoff/"],
  "planning-spec": ["docs/prd/", "docs/screens/", "docs/handoff/"],
};

// Skip git global options (-C path, -c key=value, ...) and look at the subcommand. Also catches commands inside quotes or $( (bash -c "git push")
const GIT = String.raw`(?:^|[\s;&|(\`"'/])git(?:\s+-[Cc]\s+\S+|\s+--?[\w-]+(?:=\S+)?)*\s+`;
// Banned for every kit agent: commands that change branches or history
const GIT_BRANCH = new RegExp(GIT + String.raw`(?:merge|rebase|switch|checkout|reset|cherry-pick|revert|am|pull|stash(?!\s+(?:list|show)\b))\b`);
// Banned for every kit agent: creating, deleting or renaming branches and tags. Listing (git branch, -a, --list, git tag -l) is allowed
const GIT_REF = new RegExp(GIT + String.raw`(?:branch|tag)\b(?![^;&|\n]*\s(?:-l|--list|--show-current)\b)(?=[^;&|\n]*\s(?:[^-\s;&|]|-[dDmMcCf]\b|--(?:delete|move|copy|force)\b))`);
// Banned for every kit agent: pushing anywhere but the current branch (src:dst refspec, :delete, --all, --mirror, --tags, --delete)
// shortcut: scp-style remotes (git@host:repo) also look like a refspec and are blocked; agents push by the origin name, so this is left as is
const GIT_PUSH_OTHER = new RegExp(GIT + String.raw`push\b[^;&|\n]*?\s(?:[^\s:]*:[^\s/]\S*|--all|--mirror|--tags|--delete|-d)(?=\s|$)`);
// Banned for roles that do not commit
const GIT_COMMIT = new RegExp(GIT + String.raw`(?:commit|push)\b`);
// Banned for every kit agent: force push (--force, --force-with-lease, -f, bundled flags like -uf, +refspec)
const GIT_FORCE = new RegExp(GIT + String.raw`push\b[^;&|\n]*?\s(?:--force|-[a-zA-Z]*f|\+\S)`);
// Creating or merging a PR also changes repository state
const GH_WRITE = /(?:^|[\s;&|(`"'])gh\s+pr\s+(?:create|merge)\b/;

function decide(input) {
  const agent = input.agent_type;
  if (!agent || !KIT_AGENTS.has(agent)) return null;
  // Leave projects alone that do not use the kit rules (docs/rules/basics.md); they may have agents with the same names (qa, infra)
  if (!usesKitRules(process.env.CLAUDE_PROJECT_DIR || findRoot(input.cwd))) return null;
  const tool = input.tool_name;
  const ti = input.tool_input || {};

  if (tool === "Bash" || tool === "PowerShell") {
    const cmd = ti.command || "";
    if (GIT_BRANCH.test(cmd) || GIT_REF.test(cmd) || GIT_PUSH_OTHER.test(cmd) || GH_WRITE.test(cmd)) {
      return `${agent} does not create or switch branches or tags, merge, rebase, reset, cherry-pick, revert, stash, pull, push to another branch, or create or merge PRs. The PM manages branches; agents commit and push only to the current branch the PM prepared (docs/rules/basics.md "Git"). If needed, write it under "Requests" in the report.`;
    }
    if (GIT_FORCE.test(cmd)) {
      return `${agent} does not force push (--force, -f, --force-with-lease, +refspec) (docs/rules/basics.md "Git"). If a push is rejected, stop and write it under "Requests" in the report.`;
    }
    if (!COMMIT_AGENTS.has(agent) && GIT_COMMIT.test(cmd)) {
      return `${agent} writes only reports and documents, so it does not commit or push (docs/rules/basics.md "Git"). The owner who made a change commits it when the PM says so. If needed, write it under "Requests" in the report.`;
    }
  }

  const scope = WRITE_SCOPE[agent];
  // Codex apply_patch edits several files in one patch: "*** Add/Update/Delete File: path", "*** Move to: path"
  const files = tool === "apply_patch"
    ? [...String(ti.command || ti.input || "").matchAll(/^\*\*\* (?:Add File|Update File|Delete File|Move to): (.+)$/gm)].map((m) => m[1].trim())
    : /^(Edit|Write|MultiEdit|NotebookEdit)$/.test(tool) ? [ti.file_path || ti.notebook_path].filter(Boolean) : [];
  for (const file of scope ? files : []) {
    const rel = toRel(file, input.cwd || process.cwd());
    // Works from subfolders too: passes if an allowed folder appears in the path (e.g. cwd=backend/, file=../docs/security/x)
    const norm = "/" + path.posix.normalize(file.replace(/\\/g, "/"));  // resolves .. so docs/security/../../src is caught
    if (!scope.some((p) => norm.includes("/" + p))) {
      return `${agent} does not edit files outside ${scope.join(", ")} (docs/rules/ownership.md). If ${rel} needs a change, hand it to its owner under "Requests" in the report.`;
    }
  }
  return null;
}

// Without a project path (no environment variable) treat it as a kit project and block
function usesKitRules(projectDir) {
  if (!projectDir || !fs.existsSync(projectDir)) return true;
  return fs.existsSync(path.join(projectDir, "docs", "rules", "basics.md"));
}

// Codex has no project path variable: walk up from cwd to the folder that has docs/rules/basics.md.
// If none, return cwd (outside the kit); if cwd is unknown or missing, undefined (treated as a kit project)
function findRoot(cwd) {
  if (!cwd || !fs.existsSync(cwd)) return undefined;
  for (let d = cwd; d !== path.dirname(d); d = path.dirname(d))
    if (fs.existsSync(path.join(d, "docs", "rules", "basics.md"))) return d;
  return cwd;
}

function toRel(file, cwd) {
  const norm = (p) => p.replace(/\\/g, "/");
  const f = norm(file), c = norm(cwd).replace(/\/$/, "");
  return f.startsWith(c + "/") ? f.slice(c.length + 1) : f.replace(/^\.\//, "");
}

module.exports = { decide };

if (require.main === module) {
  let raw = "";
  process.stdin.on("data", (d) => (raw += d));
  process.stdin.on("end", () => {
    let input;
    try { input = JSON.parse(raw); } catch { process.exit(0); } // unreadable input is not blocked (so the session does not break)
    const reason = decide(input);
    if (reason) {
      process.stdout.write(JSON.stringify({
        hookSpecificOutput: { hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: reason },
      }));
    }
    process.exit(0);
  });
}
