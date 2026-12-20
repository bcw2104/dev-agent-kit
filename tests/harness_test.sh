#!/usr/bin/env bash
# Harness consistency check: the names and sections that agents, skills and docs point to actually exist.
# Runs twice: on the English content (kit root) and on the Korean mirror (ko/), each with that language's headings and phrases.
# Usage: bash tests/harness_test.sh   (needs node. Does not change files)
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

node - "$ROOT" <<'EOF'
const fs = require("fs"), path = require("path");
const kit = process.argv[2];

// Phrases each language uses for the headings and markers this test looks for
const LANGS = {
  en: {
    root: kit, setup: "SETUP.md", readme: "README.md",
    readFirst: "Rules to read first",
    noClaude: /This agent does not receive CLAUDE\.md(?: \(`omitClaudeMd`\))?/g,
    ret: "## Return", evidence: "## Verification evidence",
    readMark: "Read: ",
    req: { backend: "Backend", db: "DB (`db-*`)", mobile: "Mobile (`mobile-*`)", frontend: "Frontend framework" },
    recommend: /^description: .*Recommended:/m, recommendWord: "Recommended:",
    review: "Review checklist", slop: /slop/i, slopWord: "slop",
    dbConn: "DB connection",
    chapter: /CLAUDE\.md[^\n]{0,3}?[Ss]ection (\d+)/g,
  },
  ko: {
    root: path.join(kit, "ko"), setup: "../SETUP.ko.md", readme: "../README.ko.md",
    readFirst: "먼저 읽을 규칙",
    noClaude: /이 에이전트는 CLAUDE\.md를 받지 않는다/g,
    ret: "## 반환", evidence: "## 검증 근거",
    readMark: "읽음: ",
    req: { backend: "백엔드", db: "DB (`db-*`)", mobile: "모바일 (`mobile-*`)", frontend: "프론트 프레임워크" },
    recommend: /^description: .*추천:/m, recommendWord: "추천:",
    review: "리뷰 점검", slop: /슬롭/, slopWord: "슬롭",
    dbConn: "DB 연결",
    chapter: /CLAUDE\.md[^\n]{0,3}?(\d+)장/g,
  },
};

let failed = 0;
for (const [lang, L] of Object.entries(LANGS)) {
const root = L.root;
const read = (p) => fs.readFileSync(path.join(root, p), "utf8");
const ls = (d) => fs.readdirSync(path.join(root, d));
const walk = (d) => ls(d).flatMap((f) => {
  const p = path.join(d, f);
  return fs.statSync(path.join(root, p)).isDirectory() ? walk(p) : p.endsWith(".md") ? [p] : [];
});
const errors = [];
const fail = (msg) => errors.push(msg);

const docs = [...walk("claude/global"), ...walk("codex/global"), ...walk("shared/project-template"), ...walk("claude/project-template"), ...walk("codex/project-template"), L.setup, L.readme];
// Common agents and rule skills live in shared/project-template/ and init-project.sh copies them into projects (converted for Codex). claude/global/skills are global skills
const AG = "shared/project-template/agents", PSK = "shared/project-template/skills", TPL = "shared/project-template";
const hasSkill = (d) => (x) => fs.existsSync(path.join(root, d, x, "SKILL.md"));
const globalSkills = ls("claude/global/skills").filter(hasSkill("claude/global/skills"));
const projectSkills = ls(PSK).filter(hasSkill(PSK));
const skills = [...globalSkills, ...projectSkills];
const agents = ls(AG).filter((f) => f.endsWith(".md"));

// 1. Agent frontmatter: name equals the file name, required keys exist, skills are real skills
for (const f of agents) {
  const m = read(`${AG}/${f}`).match(/^---\n([\s\S]*?)\n---/);
  if (!m) { fail(`${f}: no frontmatter`); continue; }
  const fm = Object.fromEntries(m[1].split("\n").map((l) => l.split(/:\s(.*)/s).slice(0, 2)));
  if (fm.name !== f.replace(/\.md$/, "")) fail(`${f}: name (${fm.name}) differs from the file name`);
  for (const k of ["description", "tools"]) if (!fm[k]) fail(`${f}: no ${k}`);
  if ("model" in fm) fail(`${f}: kit agents carry no model (set at project setup with init-project.sh --model-*)`);
  // skills: one line (comma separated) or a "  - name" list. init-project.sh replaces {{BACKEND}}, {{DB}}, {{FRONTEND}} with the chosen stack skills
  const listed = (m[1].match(/^skills:(.*)\n((?:\s+- .*\n?)*)/m) || [, "", ""]);
  const skillNames = [...listed[1].split(","), ...listed[2].split("\n").map((l) => l.replace(/^\s*-\s*/, ""))].map((x) => x.trim()).filter(Boolean);
  for (const s of skillNames)
    if (!/^\{\{(BACKEND|DB|FRONTEND|MOBILE)\}\}$/.test(s) && !projectSkills.includes(s)) fail(`${f}: skill ${s} is not in ${PSK} (it must be copied into the project with the agent)`);
}

// 1-1. Kit agents do not receive CLAUDE.md (omitClaudeMd). The docs/rules files of "Rules to read first" must exist in the template,
//      and the body must not rely on CLAUDE.md (the agent never sees those rules)
for (const f of agents) {
  const t = read(`${AG}/${f}`);
  if (!/^omitClaudeMd: true$/m.test(t.split(/\n---/)[0])) fail(`${f}: no omitClaudeMd: true in frontmatter`);
  const sec = (t.match(new RegExp(`## ${L.readFirst}\\n([^\\n]*)`)) || [, ""])[1];
  const list = [...sec.matchAll(/`(docs\/rules\/[a-z0-9-]+\.md)`/g)].map((m) => m[1]);
  if (!list.includes("docs/rules/basics.md")) fail(`${f}: "${L.readFirst}" does not list docs/rules/basics.md`);
  for (const p of list) if (!fs.existsSync(path.join(root, TPL, p))) fail(`${f}: ${p} is not in the template`);
  const body = t.replace(L.noClaude, "");
  for (const [m] of body.matchAll(/CLAUDE\.md[^\n]{0,20}/g)) fail(`${f}: refers to CLAUDE.md, which it does not receive: ${m}`);
}
// 1-1a. Reviewers (dba included) put "Verification evidence" in their return format (review.md. Without it, APPROVED without evidence comes back)
for (const f of ["be-reviewer.md", "fe-reviewer.md", "mobile-reviewer.md", "dba.md"]) {
  const t = agents.includes(f) ? read(`${AG}/${f}`) : null;
  if (t !== null && !(t.includes(L.ret) && t.indexOf(L.evidence, t.indexOf(L.ret)) > 0)) fail(`${f}: "${L.ret}" has no "${L.evidence}"`);
}
if (!read(`${TPL}/docs/rules/review.md`).includes(L.evidence)) fail(`review.md: no "${L.evidence}" section`);
// 1-1b. Guard hook messages to agents do not rely on CLAUDE.md either (the hook is shared by both languages, checked once)
if (lang === "en") for (const [m] of fs.readFileSync(path.join(kit, "shared/hooks/guard.js"), "utf8").matchAll(/CLAUDE\.md[^\n]{0,20}/g)) fail(`shared/hooks/guard.js: points agents to CLAUDE.md, which they do not receive: ${m}`);
// 1-2. CLAUDE.md @ imports exist (the PM gets all of docs/rules through them)
const claudeMd = read("claude/project-template/CLAUDE.md"), agentsMd = read("codex/project-template/AGENTS.md");
for (const [, p] of claudeMd.matchAll(/^@(\S+)$/gm)) if (!fs.existsSync(path.join(root, TPL, p))) fail(`CLAUDE.md: @${p} does not exist`);
for (const p of ls(`${TPL}/docs/rules`)) if (!claudeMd.includes(`@docs/rules/${p}`)) fail(`CLAUDE.md does not import docs/rules/${p} (the PM would not know it)`);
// 1-2a. The Codex AGENTS.md points to the same files with "Read:" instead of @, and its headings equal CLAUDE.md's (so the two versions do not drift)
for (const p of ls(`${TPL}/docs/rules`)) if (!agentsMd.includes(`${L.readMark}\`docs/rules/${p}\``)) fail(`AGENTS.md does not make the PM read docs/rules/${p}`);
const heads = (t) => [...t.matchAll(/^##+ (.+)$/gm)].map((m) => m[1]).join("|");
if (heads(claudeMd) !== heads(agentsMd)) fail("CLAUDE.md and AGENTS.md headings differ (only one was changed)");
if (heads(read("claude/project-template-light/CLAUDE.md")) !== heads(read("codex/project-template-light/AGENTS.md"))) fail("light: CLAUDE.md and AGENTS.md headings differ (only one was changed)");

// 2. The guard hook's kit agent list equals the shared/project-template agents (an agent missing there gets no guard)
const guardSrc = fs.readFileSync(path.join(kit, "shared/hooks/guard.js"), "utf8");
const guarded = [...((guardSrc.match(/KIT_AGENTS = new Set\(\[([\s\S]*?)\]\)/) || [, ""])[1]).matchAll(/"([a-z0-9-]+)"/g)].map((m) => m[1]);
const names = agents.map((f) => f.replace(/\.md$/, ""));
for (const a of names) if (!guarded.includes(a)) fail(`shared/hooks/guard.js KIT_AGENTS lacks ${a}`);
for (const a of guarded) if (!names.includes(a)) fail(`shared/hooks/guard.js KIT_AGENTS has ${a}, which is not in ${AG}`);

// 4. Stack skill contract (shared/project-template/skills/README.md "Required sections"): skills of one area have every required section with the same title,
//    and a recommendation in the description. Stack skill section titles quoted by agents and rule docs must exist in every skill of that area (so switching stacks finds the same section)
const contract = read(`${PSK}/README.md`);
const required = (title) => [...((contract.split(`### ${title}`)[1] || "").split("\n### ")[0]).matchAll(/^\| `([^`]+)` \|/gm)].map((m) => m[1]);
const headsOf = (s) => new Set([...read(`${PSK}/${s}/SKILL.md`).matchAll(/^##+ (.+)$/gm)].map((m) => m[1].trim()));
const areas = {
  backend: { req: required(L.req.backend), skills: projectSkills.filter((s) => s.startsWith("backend-")) },
  db: { req: required(L.req.db), skills: projectSkills.filter((s) => s.startsWith("db-")) },
  mobile: { req: required(L.req.mobile), skills: projectSkills.filter((s) => s.startsWith("mobile-")) },
  frontend: { req: required(L.req.frontend), skills: projectSkills.filter((s) => s.startsWith("frontend-") && s !== "frontend-common") },
};
if (!projectSkills.includes("frontend-common")) fail(`${PSK}/frontend-common is missing (the common frontend skill, always copied)`);
const reviewRe = new RegExp(`^## ${L.review}\\n([\\s\\S]*?)(?=^## |(?![\\s\\S]))`, "m");
for (const [area, { req, skills: list }] of Object.entries(areas)) {
  if (!req.length) fail(`${PSK}/README.md: could not read the ${area} required section table`);
  if (!list.length) fail(`${PSK}: no ${area} stack skill`);
  for (const s of list) {
    const h = headsOf(s);
    for (const r of req) if (!h.has(r)) fail(`${s}: required section "## ${r}" missing`);
    if (!L.recommend.test(read(`${PSK}/${s}/SKILL.md`))) fail(`${s}: no "${L.recommendWord}" in description (/agent-template uses it to recommend)`);
    // The review checklist section holds this stack's slop patterns (README required section table, review.md slop check)
    const review = (read(`${PSK}/${s}/SKILL.md`).match(reviewRe) || [])[1];
    if (review !== undefined && !L.slop.test(review)) fail(`${s}: "## ${L.review}" has no ${L.slopWord} line`);
  }
  const all = list.map(headsOf);
  const union = new Set(all.flatMap((h) => [...h]));
  for (const f of docs.filter((d) => /^(shared|claude|codex)\/project-template\//.test(d) && !d.startsWith(PSK)))
    for (const [, q] of read(f).matchAll(/['"]([^'"\n]{2,30})['"]/g))
      if (union.has(q) && !all.every((h) => h.has(q))) fail(`${f}: section "${q}" exists only in some ${area} skills (missing in ${list.filter((s, i) => !all[i].has(q)).join(", ")})`);
}
// 4-1. Rows of the "DB connection" table = DBs that backend supports. At least one per backend, rows only for existing DB skills, every DB skill supported by some backend
const supported = new Set();
for (const b of areas.backend.skills) {
  const sec = (read(`${PSK}/${b}/SKILL.md`).split(new RegExp(`^## ${L.dbConn}$`, "m"))[1] || "").split(/^## /m)[0];
  const rows = [...sec.matchAll(/^\| `(db-[a-z0-9-]+)` \|/gm)].map((m) => m[1]);
  if (!rows.length) fail(`${b}: "${L.dbConn}" table has no DB row`);
  for (const d of rows) { if (!areas.db.skills.includes(d)) fail(`${b}: ${d} in "${L.dbConn}" is not a skill`); supported.add(d); }
}
for (const d of areas.db.skills) if (!supported.has(d)) fail(`${d}: not in any backend's "${L.dbConn}" (a DB nobody can choose)`);
// 4-2. Only {{BACKEND}}, {{DB}}, {{FRONTEND}}, {{MOBILE}} placeholders (init-project.sh replaces only these)
for (const f of docs.filter((d) => /^(shared|claude|codex)\/project-template\//.test(d)))
  for (const [m] of read(f).matchAll(/\{\{[^}]*\}\}/g)) if (!["{{BACKEND}}", "{{DB}}", "{{FRONTEND}}", "{{MOBILE}}"].includes(m)) fail(`${f}: unknown placeholder ${m}`);

// 5. "CLAUDE.md section N" references and quoted CLAUDE.md section titles exist
const claude = read("claude/project-template/CLAUDE.md");
const chapters = new Set([...claude.matchAll(/^## (\d+)\./gm)].map((m) => m[1]));
for (const f of docs) {
  const t = read(f);
  for (const [, n] of t.matchAll(L.chapter)) if (!chapters.has(n)) fail(`${f}: CLAUDE.md section ${n} does not exist`);
  for (const [, q] of t.matchAll(/CLAUDE\.md[^"\n]{0,12}"([^"]+)"/g)) if (!claude.includes(q.replace(/^\d+\. /, ""))) fail(`${f}: CLAUDE.md section "${q}" does not exist`);
}

// 6. docs/templates/ files that docs point to exist
for (const f of docs) for (const [, p] of read(f).matchAll(/`?(docs\/templates\/[a-z0-9-]+\.md)`?/g))
  if (!fs.existsSync(path.join(root, TPL, p))) fail(`${f}: ${p} does not exist`);

// 7. SETUP.md "N. title" references exist as SETUP.md sections
const setup = read(L.setup);
const setupHeads = new Set([...setup.matchAll(/^## (.+)$/gm)].map((m) => m[1].trim()));
for (const f of docs) for (const [, q] of read(f).matchAll(/SETUP(?:\.ko)?\.md[^"\n]{0,6}"(\d+\. [^"]+)"/g))
  if (![...setupHeads].some((h) => h.startsWith(q))) fail(`${f}: SETUP.md section "${q}" does not exist`);

// 8. permissions.json is valid JSON and no rule is in both ask and allow (one file for both languages, checked once)
if (lang === "en") try {
  const p = JSON.parse(fs.readFileSync(path.join(kit, "claude/global/settings/permissions.json"), "utf8"));
  for (const r of p.ask || []) if ((p.allow || []).includes(r)) fail(`permissions.json: ${r} is in both ask and allow`);
} catch (e) { fail(`permissions.json: ${e.message}`); }

if (errors.length) { console.log(errors.map((e) => `FAIL: [${lang}] ` + e).join("\n")); failed++; }
else console.log(`ok - [${lang}] ${agents.length} agents, ${skills.length} skills, ${docs.length} docs consistent`);
}
process.exit(failed ? 1 : 0);
EOF
