#!/usr/bin/env node
// 에이전트·스택 점검용 사실 수집. 판단은 하지 않고 근거만 표로 출력한다 (파일을 고치지 않는다).
// 사용법: node check.js <프로젝트 경로> [키트 경로]
const fs = require("fs"), path = require("path"), os = require("os");
const [proj = ".", kit] = process.argv.slice(2);
const P = (...a) => path.join(proj, ...a), K = (...a) => path.join(kit || "", ...a);
const exists = (p) => fs.existsSync(p);
const read = (p) => (exists(p) ? fs.readFileSync(p, "utf8") : "");
const size = (p) => (exists(p) ? fs.statSync(p).size : 0);
const walk = (d, ok = () => true) => (exists(d) ? fs.readdirSync(d).flatMap((x) => {
  if (["node_modules", ".git", "build", "dist", ".venv", "graphify-out"].includes(x)) return [];
  const p = path.join(d, x); return fs.statSync(p).isDirectory() ? walk(p, ok) : ok(p) ? [p] : [];
}) : []);
const issues = [];

// 1. 규칙 스킬과 실제 코드 스택
const skillDir = P(".claude/skills"), agentDir = P(".claude/agents");
const skills = exists(skillDir) ? fs.readdirSync(skillDir).filter((d) => exists(path.join(skillDir, d, "SKILL.md"))) : [];
const pick = (re) => skills.filter((s) => re.test(s)).join(", ") || "-";
const gradle = read(P("backend/build.gradle")) + read(P("backend/build.gradle.kts"));
const pyproject = read(P("backend/pyproject.toml"));
const pkg = read(P("frontend/package.json"));
const compose = walk(proj, (p) => /docker-compose[^/]*\.ya?ml$/.test(p) && !p.includes("/e2e/")).map(read).join("\n");
const dbCode = (gradle + pyproject + compose).toLowerCase();
const real = {
  backend: gradle ? "spring(gradle)" : pyproject ? "python(pyproject)" : exists(P("backend")) ? "backend/ 있음(빌드 파일 없음)" : "없음",
  db: [/mysql|mariadb/.test(dbCode) && "mysql", /postgres/.test(dbCode) && "postgresql"].filter(Boolean).join("+") || "없음",
  frontend: /"react"/.test(pkg) ? "react" : /"vue"/.test(pkg) ? "vue" : exists(P("frontend")) ? "frontend/ 있음(package.json 없음)" : "없음",
};
console.log("## 스택: 규칙 스킬 ↔ 실제 코드");
console.log("| 영역 | 규칙 스킬 | 실제 코드 |\n|---|---|---|");
console.log(`| 백엔드 | ${pick(/^backend-|^(spring|python)-conventions$/)} | ${real.backend} |`);
console.log(`| DB | ${pick(/^db-/)} | ${real.db} |`);
console.log(`| 프론트 | ${pick(/^frontend-|^frontend-conventions$/)} | ${real.frontend} |`);
console.log(`| 그 외 스킬 | ${skills.filter((s) => !/^(backend|db|frontend)-|-conventions$/.test(s)).join(", ") || "-"} | |`);
if (skills.some((s) => /-conventions$/.test(s))) issues.push("예전 구조의 규칙 스킬(*-conventions)이 있다. 키트 스택 스킬 구조로 옮길지 판단한다");

// 2. 에이전트: 위임 흔적, 관련 폴더, 위임 1회 시작 비용
const reports = walk(P("docs/handoff"), (p) => /\/\d+[a-z]?-[a-z0-9-]+\.md$/.test(p));
const lastOf = {}, countOf = {};
for (const r of reports) {
  const name = path.basename(r).replace(/^\d+[a-z]?-/, "").replace(/\.md$/, "");
  countOf[name] = (countOf[name] || 0) + 1;
  const t = fs.statSync(r).mtime; if (!lastOf[name] || t > lastOf[name].t) lastOf[name] = { t, f: path.basename(path.dirname(r)) };
}
const area = (n) => /^(be-|dba)/.test(n) ? "backend/" : /^fe-/.test(n) ? "frontend/" : n === "qa" ? "e2e/" : n === "infra" ? "infra/·docker-compose·.github/" : /^planning-/.test(n) ? "docs/prd/" : "-";
const areaExists = (n) => ({ "backend/": exists(P("backend")), "frontend/": exists(P("frontend")), "e2e/": exists(P("e2e")), "docs/prd/": exists(P("docs/prd")) && fs.readdirSync(P("docs/prd")).some((f) => f.endsWith(".md")),
  "infra/·docker-compose·.github/": exists(P("infra")) || !!compose || exists(P(".github/workflows")) })[area(n)];
const userSkills = path.join(process.env.CLAUDE_CONFIG_DIR || path.join(os.homedir(), ".claude"), "skills");
const agents = exists(agentDir) ? fs.readdirSync(agentDir).filter((f) => f.endsWith(".md")) : [];
const pluginRefs = {};
console.log("\n## 에이전트");
console.log("| 에이전트 | 리포트 수 | 마지막 기능 | 관련 영역 | 영역 있음 | 미리 로드 스킬 | 위임 1회 시작 비용(KB) |\n|---|---|---|---|---|---|---|");
for (const f of agents) {
  const n = f.replace(/\.md$/, ""), t = read(path.join(agentDir, f));
  const fm = (t.match(/^---\n([\s\S]*?)\n---/) || [, ""])[1];
  const m = fm.match(/^skills:(.*)\n((?:\s+- .*\n?)*)/m) || [, "", ""];
  const pre = [...m[1].split(","), ...m[2].split("\n").map((l) => l.replace(/^\s*-\s*/, ""))].map((x) => x.trim()).filter(Boolean);
  for (const s of pre) if (!skills.includes(s) && !s.includes(":") && !exists(path.join(userSkills, s, "SKILL.md"))) issues.push(`${f}: skills의 ${s}가 없다`);
  const rules = [...((t.match(/## 먼저 읽을 규칙\n([^\n]*)/) || [, ""])[1]).matchAll(/`(docs\/rules\/[a-z0-9-]+\.md)`/g)].map((x) => x[1]);
  const kb = (size(path.join(agentDir, f)) + pre.reduce((a, s) => a + size(path.join(skillDir, s, "SKILL.md")), 0) + rules.reduce((a, r) => a + size(P(r)), 0)) / 1024;
  for (const [, s] of t.matchAll(/`([a-z0-9-]+):([a-z0-9-]+)`/g)) (pluginRefs[s] = pluginRefs[s] || new Set()).add(n);
  console.log(`| ${n} | ${countOf[n] || 0} | ${lastOf[n] ? lastOf[n].f : "-"} | ${area(n)} | ${areaExists(n) === undefined ? "-" : areaExists(n) ? "예" : "아니오"} | ${pre.join(", ") || "-"} | ${kb.toFixed(1)} |`);
}
const unknownReports = Object.keys(countOf).filter((n) => !agents.includes(`${n}.md`));
if (unknownReports.length) issues.push(`정의가 없는 에이전트 이름의 리포트: ${unknownReports.join(", ")}`);

// 3. 에이전트가 가리키는 플러그인 스킬과 설치 상태
let installed = [];
try { const j = JSON.parse(read(path.join(process.env.CLAUDE_CONFIG_DIR || path.join(os.homedir(), ".claude"), "plugins/installed_plugins.json"))); installed = Object.keys(j.plugins || j).map((k) => k.split("@")[0]); } catch {}
const plugins = Object.keys(pluginRefs).filter((p) => !["dev", "update"].includes(p));
if (plugins.length) {
  console.log("\n## 에이전트가 가리키는 플러그인");
  console.log("| 플러그인 | 이 PC에 설치 | 가리키는 에이전트 |\n|---|---|---|");
  for (const p of plugins) console.log(`| ${p} | ${installed.includes(p) ? "예" : "아니오"} | ${[...pluginRefs[p]].join(", ")} |`);
}

// 4. 남은 자리표시자, 키트 최신본과 다른 파일
for (const f of [...walk(P(".claude"), (p) => p.endsWith(".md")), ...walk(P("docs/rules")), P("CLAUDE.md")].filter(exists))
  for (const [x] of read(f).matchAll(/\{\{(BACKEND|DB|FRONTEND|KIT_DIR)\}\}/g)) issues.push(`${path.relative(proj, f)}: 자리표시자 ${x}가 남았다`);
if (kit && exists(K("project-template"))) {
  const one = (re) => skills.find((s) => re.test(s));
  const sub = (t) => t.replace(/\{\{BACKEND\}\}/g, one(/^backend-/) || "{{BACKEND}}").replace(/\{\{DB\}\}/g, one(/^db-/) || "{{DB}}").replace(/\{\{FRONTEND\}\}/g, one(/^frontend-(?!common$)/) || "{{FRONTEND}}");
  const rels = [...agents.map((f) => `.claude/agents/${f}`), ...skills.map((s) => `.claude/skills/${s}/SKILL.md`), "CLAUDE.md", ...walk(P("docs/rules")).map((f) => path.relative(proj, f))];
  const diff = [], only = [];
  for (const r of rels) { if (!exists(P(r))) continue; if (!exists(K("project-template", r))) { only.push(r); continue; } if (sub(read(K("project-template", r))).trim() !== read(P(r)).trim()) diff.push(r); }
  console.log(`\n## 키트 최신본과 비교\n- 다름 ${diff.length}개: ${diff.join(", ") || "-"}\n- 프로젝트 전용 ${only.length}개: ${only.join(", ") || "-"}`);
}
console.log(`\n## 기계 점검 문제 ${issues.length}건`); for (const i of issues) console.log(`- ${i}`);
