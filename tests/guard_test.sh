#!/usr/bin/env bash
# shared/hooks/guard.js check: blocks forbidden actions of kit subagents and lets the main session and allowed actions through.
# Usage: bash tests/guard_test.sh   (needs node)
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

node - "$ROOT/shared/hooks/guard.js" <<'EOF'
const { execFileSync } = require("child_process");
const guard = process.argv[2];
const reasons = [];
const run = (input, projectDir = "") => {
  const env = { ...process.env, CLAUDE_PROJECT_DIR: projectDir };
  const out = execFileSync("node", [guard], { input: JSON.stringify(input), env }).toString();
  if (!out) return "pass";
  const o = JSON.parse(out).hookSpecificOutput;
  reasons.push(o.permissionDecisionReason || "");
  return o.permissionDecision;
};
const bash = (agent, command) => ({ agent_type: agent, tool_name: "Bash", tool_input: { command }, cwd: "/p" });
const patch = (agent, command) => ({ agent_type: agent, tool_name: "apply_patch", tool_input: { command }, cwd: "/p" });
const write = (agent, file_path) => ({ agent_type: agent, tool_name: "Write", tool_input: { file_path }, cwd: "/p" });
const cases = [
  ["implementer git commit", bash("be-api", "git add backend/src && git commit -m x"), "pass"],
  ["implementer git -C path push", bash("infra", "git -C /p push origin main"), "pass"],
  ["reviewer test commit", bash("be-reviewer", "git commit -m test"), "pass"],
  ["qa git commit", bash("qa", "git commit -m x"), "deny"],
  ["security-reviewer git push", bash("security-reviewer", "git push"), "deny"],
  ["planning-spec git -C path commit", bash("planning-spec", "git -C /p commit -m x"), "deny"],
  ["implementer git push --force", bash("be-api", "git push --force"), "deny"],
  ["implementer git push -f", bash("fe-feature", "git push origin main -f"), "deny"],
  ["implementer git push -uf bundled flags", bash("dba", "git push -uf origin main"), "deny"],
  ["implementer --force-with-lease", bash("infra", "git -C /p push --force-with-lease"), "deny"],
  ["implementer +refspec push", bash("be-domain", "git push origin +main"), "deny"],
  ["implementer normal push flags", bash("be-api", "git push -u origin feat/x --follow-tags"), "pass"],
  ["implementer git merge", bash("be-api", "git merge main"), "deny"],
  ["implementer git rebase", bash("fe-feature", "git rebase main"), "deny"],
  ["implementer git reset", bash("dba", "git reset --hard HEAD~1"), "deny"],
  ["implementer gh pr create", bash("be-api", "gh pr create --fill"), "deny"],
  ["subagent switches branch", bash("fe-feature", "git switch -c feat"), "deny"],
  ["implementer creates branch", bash("be-api", "git branch feat-x"), "deny"],
  ["qa commit with full git path", bash("qa", "/usr/bin/git commit -m x"), "deny"],
  ["security-reviewer escapes its folder with ..", write("security-reviewer", "/p/docs/security/../../src/auth.js"), "deny"],
  ["implementer deletes branch", bash("be-api", "git branch -D feat-x"), "deny"],
  ["implementer creates tag", bash("infra", "git tag v1.0"), "deny"],
  ["implementer pushes to another branch", bash("be-api", "git push origin HEAD:main"), "deny"],
  ["implementer deletes remote branch", bash("be-api", "git push origin :feat-x"), "deny"],
  ["implementer push --tags", bash("infra", "git push --tags"), "deny"],
  ["list branches", bash("be-reviewer", "git branch -a | grep feat"), "pass"],
  ["show current branch", bash("be-api", "git branch --show-current"), "pass"],
  ["list tags", bash("infra", "git tag -l 'v*'"), "pass"],
  ["push to an https remote", bash("be-api", "git push https://github.com/o/r.git"), "pass"],
  ["subagent git queries", bash("be-reviewer", "git diff HEAD~1 && git log --oneline"), "pass"],
  ["the word commit in a non-git command", bash("qa", "echo 'commit message'"), "pass"],
  ["main session git push", { tool_name: "Bash", tool_input: { command: "git push" }, cwd: "/p" }, "pass"],
  ["non-kit agent git commit", bash("general-purpose", "git commit -m x"), "pass"],
  ["security-reviewer edits threat model", write("security-reviewer", "/p/docs/security/threat-model.md"), "pass"],
  ["security-reviewer writes report", write("security-reviewer", "/p/docs/handoff/auth/09-security-reviewer.md"), "pass"],
  ["security-reviewer edits code", write("security-reviewer", "/p/backend/src/main/App.java"), "deny"],
  ["planning-spec writes PRD", write("planning-spec", "/p/docs/prd/auth.md"), "pass"],
  ["planning-spec edits API spec", write("planning-spec", "/p/docs/api/auth.yaml"), "deny"],
  ["implementer edits code", write("be-api", "/p/backend/src/main/App.java"), "pass"],
  ["git push inside quotes (role that does not commit)", bash("qa", 'bash -c "git push"'), "deny"],
  ["git commit inside $( ) (role that does not commit)", bash("security-reviewer", "x=$(git commit -m y)"), "deny"],
  ["force push inside quotes", bash("be-api", 'bash -c "git push -f"'), "deny"],
  ["gh pr create", bash("infra", "gh pr create --fill"), "deny"],
  ["gh pr merge", bash("infra", "gh pr merge 3 --squash"), "deny"],
  ["gh pr view (read)", bash("infra", "gh pr view 3"), "pass"],
  ["git stash list (read)", bash("qa", "git stash list"), "pass"],
  ["git stash (write)", bash("qa", "git stash"), "deny"],
  ["write to an allowed path from a subfolder", { ...write("security-reviewer", "/p/docs/security/t.md"), cwd: "/p/backend" }, "pass"],
  ["write to an allowed path by relative path", write("security-reviewer", "docs/handoff/auth/10-security-reviewer.md"), "pass"],
  ["write to an allowed path by Windows path", write("planning-spec", "C:\\p\\docs\\prd\\auth.md"), "pass"],
  ["write outside the owned area from a subfolder", { ...write("security-reviewer", "/p/backend/src/App.java"), cwd: "/p/backend" }, "deny"],
  // Codex: file edits come as apply_patch, and one patch can touch several files
  ["Codex apply_patch allowed path", patch("security-reviewer", "*** Begin Patch\n*** Add File: docs/security/t.md\n+x\n*** End Patch"), "pass"],
  ["Codex apply_patch mixes in a file outside the owned area", patch("security-reviewer", "*** Begin Patch\n*** Update File: docs/security/t.md\n@@\n-a\n+b\n*** Update File: backend/App.java\n@@\n-a\n+b\n*** End Patch"), "deny"],
  ["Codex apply_patch move target outside the owned area", patch("planning-spec", "*** Begin Patch\n*** Update File: docs/prd/a.md\n*** Move to: docs/api/a.yaml\n*** End Patch"), "deny"],
  ["Codex apply_patch implementer", patch("be-api", "*** Begin Patch\n*** Update File: backend/App.java\n*** End Patch"), "pass"],
];
// Project detection: projects without docs/rules/basics.md are left alone; with it, kit rules apply
const fs = require("fs"), os = require("os"), path = require("path");
const plain = fs.mkdtempSync(path.join(os.tmpdir(), "guard-plain-"));
const kit = fs.mkdtempSync(path.join(os.tmpdir(), "guard-kit-"));
fs.mkdirSync(path.join(kit, "docs", "rules"), { recursive: true });
fs.writeFileSync(path.join(kit, "docs", "rules", "basics.md"), "x");
process.on("exit", () => { fs.rmSync(plain, { recursive: true, force: true }); fs.rmSync(kit, { recursive: true, force: true }); });
cases.push(
  ["infra push in a non-kit project", bash("infra", "git push --force"), "pass", plain],
  ["qa commit in a non-kit project", bash("qa", "git commit -m x"), "pass", plain],
  ["qa commit in a kit project", bash("qa", "git commit -m x"), "deny", kit],
  ["be-api commit in a kit project", bash("be-api", "git commit -m x"), "pass", kit],
  ["be-api switch in a kit project", bash("be-api", "git switch -c x"), "deny", kit],
  // Codex has no project path environment variable, so the guard searches upward from cwd
  ["Codex: qa commit in a subfolder of a non-kit project", { ...bash("qa", "git commit -m x"), cwd: plain }, "pass"],
  ["Codex: qa commit in a subfolder of a kit project", { ...bash("qa", "git commit -m x"), cwd: path.join(kit, "docs") }, "deny"],
);
let failed = 0;
for (const [name, input, want, projectDir] of cases) {
  const got = run(input, projectDir);
  if (got === want) console.log(`ok - ${name}`); else { console.log(`FAIL: ${name}: ${got} (expected ${want})`); failed++; }
}
// Deny reasons are English and say something (agents act on them)
const hangul = reasons.filter((r) => /[\uAC00-\uD7A3]/.test(r) || !r.trim());
if (hangul.length) { console.log(`FAIL: deny reasons must be non-empty English: ${hangul[0]}`); failed++; } else console.log(`ok - ${reasons.length} deny reasons are English`);
const bad = execFileSync("node", [guard], { input: "not json" }).toString();
if (bad) { console.log("FAIL: blocked on invalid input"); failed++; } else console.log("ok - invalid input passes (does not break the session)");
process.exit(failed ? 1 : 0);
EOF
