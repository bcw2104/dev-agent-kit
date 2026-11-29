#!/usr/bin/env bash
# 하네스 정합성 검사: 에이전트·스킬·문서가 서로 가리키는 이름과 절이 실제로 있는지 본다.
# 사용법: bash tests/harness_test.sh   (node 필요. 파일을 고치지 않는다)
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

node - "$ROOT" <<'EOF'
const fs = require("fs"), path = require("path");
const root = process.argv[2];
const read = (p) => fs.readFileSync(path.join(root, p), "utf8");
const ls = (d) => fs.readdirSync(path.join(root, d));
const walk = (d) => ls(d).flatMap((f) => {
  const p = path.join(d, f);
  return fs.statSync(path.join(root, p)).isDirectory() ? walk(p) : p.endsWith(".md") ? [p] : [];
});
const errors = [];
const fail = (msg) => errors.push(msg);

const docs = [...walk("global"), ...walk("project-template"), "SETUP.md", "README.md"];
// 공통 에이전트·규칙 스킬은 project-template/.claude/에 두고 init-project.sh가 프로젝트로 복사한다. global/skills는 전역에 두는 스킬
const AG = "project-template/.claude/agents", PSK = "project-template/.claude/skills";
const hasSkill = (d) => (x) => fs.existsSync(path.join(root, d, x, "SKILL.md"));
const globalSkills = ls("global/skills").filter(hasSkill("global/skills"));
const projectSkills = ls(PSK).filter(hasSkill(PSK));
const skills = [...globalSkills, ...projectSkills];
const skillPath = (s) => (globalSkills.includes(s) ? "global/skills" : PSK) + `/${s}/SKILL.md`;
const agents = ls(AG).filter((f) => f.endsWith(".md"));

// 1. 에이전트 frontmatter: 이름이 파일명과 같고, 필수 키가 있고, skills가 실제 스킬이다
for (const f of agents) {
  const m = read(`${AG}/${f}`).match(/^---\n([\s\S]*?)\n---/);
  if (!m) { fail(`${f}: frontmatter 없음`); continue; }
  const fm = Object.fromEntries(m[1].split("\n").map((l) => l.split(/:\s(.*)/s).slice(0, 2)));
  if (fm.name !== f.replace(/\.md$/, "")) fail(`${f}: name(${fm.name})이 파일 이름과 다름`);
  for (const k of ["description", "tools", "model"]) if (!fm[k]) fail(`${f}: ${k} 없음`);
  // skills: 한 줄(쉼표) 또는 "  - 이름" 목록. {{BACKEND}}·{{DB}}·{{FRONTEND}}는 init-project.sh가 고른 스택 스킬로 바꾼다
  const listed = (m[1].match(/^skills:(.*)\n((?:\s+- .*\n?)*)/m) || [, "", ""]);
  const skillNames = [...listed[1].split(","), ...listed[2].split("\n").map((l) => l.replace(/^\s*-\s*/, ""))].map((x) => x.trim()).filter(Boolean);
  for (const s of skillNames)
    if (!/^\{\{(BACKEND|DB|FRONTEND|MOBILE)\}\}$/.test(s) && !projectSkills.includes(s)) fail(`${f}: skills의 ${s}가 ${PSK}에 없음 (프로젝트로 함께 복사돼야 한다)`);
}

// 1-1. 키트 에이전트는 CLAUDE.md를 받지 않는다(omitClaudeMd). 대신 "먼저 읽을 규칙"의 docs/rules 파일이 템플릿에 있어야 하고,
//      본문이 CLAUDE.md를 근거로 삼으면 안 된다 (받지 않는 파일이라 그 규칙을 모른다)
for (const f of agents) {
  const t = read(`${AG}/${f}`);
  if (!/^omitClaudeMd: true$/m.test(t.split(/\n---/)[0])) fail(`${f}: frontmatter에 omitClaudeMd: true 없음`);
  const sec = (t.match(/## 먼저 읽을 규칙\n([^\n]*)/) || [, ""])[1];
  const list = [...sec.matchAll(/`(docs\/rules\/[a-z0-9-]+\.md)`/g)].map((m) => m[1]);
  if (!list.includes("docs/rules/basics.md")) fail(`${f}: "먼저 읽을 규칙"에 docs/rules/basics.md 없음`);
  for (const p of list) if (!fs.existsSync(path.join(root, "project-template", p))) fail(`${f}: ${p}가 템플릿에 없음`);
  const body = t.replace(/이 에이전트는 CLAUDE\.md를 받지 않는다/g, "");
  for (const [m] of body.matchAll(/CLAUDE\.md[^\n]{0,20}/g)) fail(`${f}: 받지 않는 CLAUDE.md를 참조함: ${m}`);
}
// 1-1a. 리뷰어(dba 포함)는 반환 형식에 "검증 근거"를 쓴다 (review.md "검증 근거". 빠지면 근거 없는 APPROVED가 다시 생긴다)
for (const f of ["be-reviewer.md", "fe-reviewer.md", "mobile-reviewer.md", "dba.md"])
  if (agents.includes(f) && !/## 반환[\s\S]*## 검증 근거/.test(read(`${AG}/${f}`))) fail(`${f}: "## 반환"에 "## 검증 근거"가 없음`);
if (!read("project-template/docs/rules/review.md").includes("## 검증 근거")) fail(`review.md: "## 검증 근거" 절이 없음`);
// 1-1b. 가드 훅이 에이전트에게 보내는 메시지도 CLAUDE.md를 근거로 삼지 않는다
for (const [m] of read("hooks/guard.js").matchAll(/CLAUDE\.md[^\n]{0,20}/g)) fail(`hooks/guard.js: 에이전트가 받지 않는 CLAUDE.md를 가리킴: ${m}`);
// 1-2. CLAUDE.md의 @ 불러오기 대상이 있다 (PM은 이것으로 docs/rules를 모두 받는다)
const claudeMd = read("project-template/CLAUDE.md");
for (const [, p] of claudeMd.matchAll(/^@(\S+)$/gm)) if (!fs.existsSync(path.join(root, "project-template", p))) fail(`CLAUDE.md: @${p} 파일이 없음`);
for (const p of ls("project-template/docs/rules")) if (!claudeMd.includes(`@docs/rules/${p}`)) fail(`CLAUDE.md가 docs/rules/${p}를 불러오지 않음 (PM이 모름)`);

// 2. 가드 훅의 키트 에이전트 목록이 project-template 에이전트와 같다 (빠지면 그 에이전트는 가드를 받지 않는다)
const guardSrc = read("hooks/guard.js");
const guarded = [...((guardSrc.match(/KIT_AGENTS = new Set\(\[([\s\S]*?)\]\)/) || [, ""])[1]).matchAll(/"([a-z0-9-]+)"/g)].map((m) => m[1]);
const names = agents.map((f) => f.replace(/\.md$/, ""));
for (const a of names) if (!guarded.includes(a)) fail(`hooks/guard.js KIT_AGENTS에 ${a} 없음`);
for (const a of guarded) if (!names.includes(a)) fail(`hooks/guard.js KIT_AGENTS의 ${a}가 ${AG}에 없음`);

// 4. 스택 스킬 계약(project-template/.claude/skills/README.md "필수 절"): 같은 영역의 스킬은 필수 절을 모두 같은 제목으로 갖고,
//    description에 "추천:"이 있다. 에이전트·규칙 문서가 따옴표로 가리킨 스택 스킬 절 제목은 그 영역의 모든 스킬에 있어야 한다 (스택을 바꿔도 같은 절을 찾게)
const contract = read(`${PSK}/README.md`);
const required = (title) => [...((contract.split(`### ${title}`)[1] || "").split("\n### ")[0]).matchAll(/^\| `([^`]+)` \|/gm)].map((m) => m[1]);
const headsOf = (s) => new Set([...read(`${PSK}/${s}/SKILL.md`).matchAll(/^##+ (.+)$/gm)].map((m) => m[1].trim()));
const areas = {
  backend: { req: required("백엔드"), skills: projectSkills.filter((s) => s.startsWith("backend-")) },
  db: { req: required("DB (`db-*`)"), skills: projectSkills.filter((s) => s.startsWith("db-")) },
  mobile: { req: required("모바일 (`mobile-*`)"), skills: projectSkills.filter((s) => s.startsWith("mobile-")) },
  frontend: { req: required("프론트 프레임워크"), skills: projectSkills.filter((s) => s.startsWith("frontend-") && s !== "frontend-common") },
};
if (!projectSkills.includes("frontend-common")) fail(`${PSK}/frontend-common 없음 (항상 복사하는 프론트 공통 스킬)`);
for (const [area, { req, skills: list }] of Object.entries(areas)) {
  if (!req.length) fail(`${PSK}/README.md: ${area} 필수 절 표를 읽지 못함`);
  if (!list.length) fail(`${PSK}: ${area} 스택 스킬이 하나도 없음`);
  for (const s of list) {
    const h = headsOf(s);
    for (const r of req) if (!h.has(r)) fail(`${s}: 필수 절 "## ${r}" 없음`);
    if (!/^description: .*추천:/m.test(read(`${PSK}/${s}/SKILL.md`))) fail(`${s}: description에 "추천:" 없음 (/agent-template이 추천에 쓴다)`);
    // 리뷰 점검 절에는 이 스택의 슬롭 모습을 둔다 (README 필수 절 표, review.md "슬롭 점검")
    const review = (read(`${PSK}/${s}/SKILL.md`).match(/^## 리뷰 점검\n([\s\S]*?)(?=^## |(?![\s\S]))/m) || [])[1];
    if (review !== undefined && !review.includes("슬롭")) fail(`${s}: "## 리뷰 점검"에 슬롭 줄이 없음`);
  }
  const all = list.map(headsOf);
  const union = new Set(all.flatMap((h) => [...h]));
  for (const f of docs.filter((d) => d.startsWith("project-template/") && !d.startsWith(PSK)))
    for (const [, q] of read(f).matchAll(/['"]([^'"\n]{2,30})['"]/g))
      if (union.has(q) && !all.every((h) => h.has(q))) fail(`${f}: 절 "${q}"가 ${area} 스킬 일부에만 있음 (${list.filter((s, i) => !all[i].has(q)).join(", ")}에 없음)`);
}
// 4-1. "DB 연결" 표의 행 = 그 백엔드가 지원하는 DB. 백엔드마다 1개 이상, 행은 있는 DB 스킬만, 모든 DB 스킬은 어느 백엔드든 지원한다
const supported = new Set();
for (const b of areas.backend.skills) {
  const sec = (read(`${PSK}/${b}/SKILL.md`).split(/^## DB 연결$/m)[1] || "").split(/^## /m)[0];
  const rows = [...sec.matchAll(/^\| `(db-[a-z0-9-]+)` \|/gm)].map((m) => m[1]);
  if (!rows.length) fail(`${b}: "DB 연결" 표에 DB 행이 없음`);
  for (const d of rows) { if (!areas.db.skills.includes(d)) fail(`${b}: "DB 연결"의 ${d}가 스킬로 없음`); supported.add(d); }
}
for (const d of areas.db.skills) if (!supported.has(d)) fail(`${d}: 어느 백엔드의 "DB 연결"에도 없음 (고를 수 없는 DB)`);
// 4-2. 자리표시자는 {{BACKEND}}·{{DB}}·{{FRONTEND}}만 쓴다 (init-project.sh가 이것만 바꾼다)
for (const f of docs.filter((d) => d.startsWith("project-template/")))
  for (const [m] of read(f).matchAll(/\{\{[^}]*\}\}/g)) if (!["{{BACKEND}}", "{{DB}}", "{{FRONTEND}}", "{{MOBILE}}"].includes(m)) fail(`${f}: 알 수 없는 자리표시자 ${m}`);

// 5. CLAUDE.md의 "N장"과 따옴표로 가리킨 절 제목이 있다
const claude = read("project-template/CLAUDE.md");
const chapters = new Set([...claude.matchAll(/^## (\d+)\./gm)].map((m) => m[1]));
for (const f of docs) {
  const t = read(f);
  for (const [, n] of t.matchAll(/CLAUDE\.md[^\n]{0,3}?(\d+)장/g)) if (!chapters.has(n)) fail(`${f}: CLAUDE.md ${n}장이 없음`);
  for (const [, q] of t.matchAll(/CLAUDE\.md[^"\n]{0,12}"([^"]+)"/g)) if (!claude.includes(q.replace(/^\d+\. /, ""))) fail(`${f}: CLAUDE.md "${q}" 절이 없음`);
}

// 6. 문서가 가리키는 docs/templates/ 파일이 있다
for (const f of docs) for (const [, p] of read(f).matchAll(/`?(docs\/templates\/[a-z0-9-]+\.md)`?/g))
  if (!fs.existsSync(path.join(root, "project-template", p))) fail(`${f}: ${p} 없음`);

// 7. SETUP.md "N. 제목" 참조가 SETUP.md 절로 있다
const setup = read("SETUP.md");
const setupHeads = new Set([...setup.matchAll(/^## (.+)$/gm)].map((m) => m[1].trim()));
for (const f of docs) for (const [, q] of read(f).matchAll(/SETUP\.md[^"\n]{0,6}"(\d+\. [^"]+)"/g))
  if (![...setupHeads].some((h) => h.startsWith(q))) fail(`${f}: SETUP.md "${q}" 절이 없음`);

// 8. permissions.json은 올바른 JSON이고, 같은 규칙이 ask와 allow에 함께 있지 않다
try {
  const p = JSON.parse(read("global/settings/permissions.json"));
  for (const r of p.ask || []) if ((p.allow || []).includes(r)) fail(`permissions.json: ${r}가 ask와 allow에 모두 있음`);
} catch (e) { fail(`permissions.json: ${e.message}`); }

if (errors.length) { console.log(errors.map((e) => "FAIL: " + e).join("\n")); process.exit(1); }
console.log(`ok - 에이전트 ${agents.length}개, 스킬 ${skills.length}개, 문서 ${docs.length}개 정합성 확인`);
EOF
