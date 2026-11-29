#!/usr/bin/env node
// 에이전트·스택 점검용 사실 수집. 판단은 하지 않고 근거만 표로 출력한다 (파일을 고치지 않는다).
// 사용법: node check.js <프로젝트 경로>   (이 프로젝트의 코드·기록·에이전트·스킬만 본다. 키트 템플릿과 비교하지 않는다)
const fs = require("fs"), path = require("path"), os = require("os");
const [proj = "."] = process.argv.slice(2);
const P = (...a) => path.join(proj, ...a);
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
// 실제 코드 스택 추정: backend/·frontend/ 폴더를 먼저 보고, 없으면 저장소 루트를 본다 (루트에 서버·정적 파일을 두는 작은 프로젝트)
const be = exists(P("backend")) ? "backend" : ".", fe = exists(P("frontend")) ? "frontend" : ".";
const has = (dir, f) => exists(P(dir, f));
const pkgOf = (dir) => { try { const j = JSON.parse(read(P(dir, "package.json"))); return { ...j.dependencies, ...j.devDependencies }; } catch { return null; } };
const bePkg = pkgOf(be), fePkg = pkgOf(fe);
const backendReal =
  has(be, "build.gradle") || has(be, "build.gradle.kts") || has(be, "pom.xml") ? "spring" :
  has(be, "pyproject.toml") ? "python" : has(be, "go.mod") ? "go" : has(be, "Cargo.toml") ? "rust" :
  has(be, "composer.json") ? "php" : has(be, "Gemfile") ? "ruby" :
  bePkg && (be === "backend" || ["server.js", "server.mjs", "src/server.js", "app.js"].some((f) => has(be, f))) ? "node" : "";
const feReal = fePkg && fePkg.react ? "react" : fePkg && fePkg.vue ? "vue" : fePkg && fePkg.svelte ? "svelte" : fePkg && fePkg["@angular/core"] ? "angular" : fePkg && fePkg["solid-js"] ? "solid" :
  [P(fe, "index.html"), P(fe, "public/index.html"), P("public/index.html")].some(exists) ? "vanilla" : "";
const compose = walk(proj, (p) => /docker-compose[^/]*\.ya?ml$/.test(p) && !p.includes("/e2e/")).map(read).join("\n").toLowerCase();
const depText = (read(P(be, "build.gradle")) + read(P(be, "build.gradle.kts")) + read(P(be, "pyproject.toml")) + read(P(be, "go.mod")) + JSON.stringify(bePkg || {}) + compose).toLowerCase();
const dbReal = [/mysql|mariadb/.test(depText) && "mysql", /postgres|asyncpg|psycopg|"pg"/.test(depText) && "postgresql", /sqlite/.test(depText) && "sqlite", /mongo/.test(depText) && "mongodb"].filter(Boolean);
const KIT = "{{KIT_DIR}}".startsWith("{{") ? path.resolve(__dirname, "../../..") : "{{KIT_DIR}}";  // install.sh가 키트 경로로 바꾼다(키트 저장소에서 바로 돌리면 이 파일 위치로 찾는다). "바꿈" 때 가져올 스킬이 있는지 보는 데만 쓴다
const kitHas = (name) => exists(path.join(KIT, "project-template/.claude/skills", name, "SKILL.md"));
const skillFor = (areaName, stack) => {
  if (!stack) return "-";
  const name = `${areaName}-${stack}`;
  if (skills.includes(name)) return name;
  const legacy = skills.find((x) => x === `${stack}-conventions` || (areaName === "frontend" && x === "frontend-conventions"));
  if (legacy) return `${legacy} (예전 구조)`;
  return kitHas(name) ? `없음 · 키트에 ${name} 있음 (바꿈 후보)` : "없음 · 키트에도 없음 (만듦 후보)";
};
console.log("## 스택: 규칙 스킬 ↔ 실제 코드");
console.log("| 영역 | 이 프로젝트의 규칙 스킬 | 실제 코드에서 찾은 스택 | 맞는 규칙 스킬 |\n|---|---|---|---|");
console.log(`| 백엔드 | ${pick(/^backend-|^(spring|python)-conventions$/)} | ${backendReal || (exists(P("backend")) ? "backend/ 있음(판별 못 함)" : "없음")} | ${skillFor("backend", backendReal)} |`);
console.log(`| DB | ${pick(/^db-/)} | ${dbReal.join("+") || "찾지 못함"} | ${dbReal.length ? dbReal.map((d) => skillFor("db", d)).join(", ") : "-"} |`);
console.log(`| 프론트 | ${pick(/^frontend-|^frontend-conventions$/)} | ${feReal || (exists(P("frontend")) ? "frontend/ 있음(판별 못 함)" : "없음")} | ${skillFor("frontend", feReal)} |`);
const mobDir = (pl) => [P("mobile", pl), P(pl)].find((d) => exists(d));
const isIos = (d) => d && fs.readdirSync(d).some((f) => f.endsWith(".xcodeproj") || f.endsWith(".xcworkspace") || f === "Package.swift");
const isAndroid = (d) => d && /com\.android\.(application|library)/.test(read(path.join(d, "app/build.gradle.kts")) + read(path.join(d, "app/build.gradle")) + read(path.join(d, "build.gradle.kts")) + read(path.join(d, "build.gradle")));
const mobileReal = [isIos(mobDir("ios")) && "ios", isAndroid(mobDir("android")) && "android"].filter(Boolean);
console.log(`| 모바일 | ${pick(/^mobile-/)} | ${mobileReal.join("+") || (exists(P("mobile")) ? "mobile/ 있음(판별 못 함)" : "없음")} | ${mobileReal.length ? mobileReal.map((m) => skillFor("mobile", m)).join(", ") : "-"} |`);
console.log(`| 그 외 스킬 | ${skills.filter((s) => !/^(backend|db|frontend|mobile)-|-conventions$/.test(s)).join(", ") || "-"} | | |`);
if (skills.some((s) => /-conventions$/.test(s))) issues.push("규칙 스킬 하나가 여러 영역을 담는 구조(*-conventions)다. 역할마다 안 쓰는 영역까지 미리 로드되는지 시작 비용으로 판단한다");

// 2. 에이전트: 위임 흔적, 관련 폴더, 위임 1회 시작 비용
const reports = walk(P("docs/handoff"), (p) => /\/\d+[a-z]?-[a-z0-9-]+\.md$/.test(p));
const lastOf = {}, countOf = {};
for (const r of reports) {
  const name = path.basename(r).replace(/^\d+[a-z]?-/, "").replace(/\.md$/, "");
  countOf[name] = (countOf[name] || 0) + 1;
  const t = fs.statSync(r).mtime; if (!lastOf[name] || t > lastOf[name].t) lastOf[name] = { t, f: path.basename(path.dirname(r)) };
}
const area = (n) => /^(be-|dba)/.test(n) ? "backend/" : /^fe-/.test(n) ? "frontend/" : /^mobile-/.test(n) ? "mobile/" : n === "qa" ? "e2e/" : n === "infra" ? "infra/·docker-compose·.github/" : /^planning-/.test(n) ? "docs/prd/" : "-";
const areaExists = (n) => ({ "backend/": exists(P("backend")), "frontend/": exists(P("frontend")), "mobile/": exists(P("mobile")) || exists(P("ios")) || exists(P("android")), "e2e/": exists(P("e2e")), "docs/prd/": exists(P("docs/prd")) && fs.readdirSync(P("docs/prd")).some((f) => f.endsWith(".md")),
  "infra/·docker-compose·.github/": exists(P("infra")) || !!compose || exists(P(".github/workflows")) })[area(n)];
const userSkills = path.join(process.env.CLAUDE_CONFIG_DIR || path.join(os.homedir(), ".claude"), "skills");
const agents = exists(agentDir) ? fs.readdirSync(agentDir).filter((f) => f.endsWith(".md")) : [];
const pluginRefs = {}, preloadOf = {};
console.log("\n## 에이전트");
console.log("| 에이전트 | 리포트 수 | 마지막 기능 | 관련 영역 | 영역 있음 | 미리 로드 스킬 | 위임 1회 시작 비용(KB) |\n|---|---|---|---|---|---|---|");
for (const f of agents) {
  const n = f.replace(/\.md$/, ""), t = read(path.join(agentDir, f));
  const fm = (t.match(/^---\n([\s\S]*?)\n---/) || [, ""])[1];
  const m = fm.match(/^skills:(.*)\n((?:\s+- .*\n?)*)/m) || [, "", ""];
  const pre = [...m[1].split(","), ...m[2].split("\n").map((l) => l.replace(/^\s*-\s*/, ""))].map((x) => x.trim()).filter(Boolean);
  preloadOf[n] = pre;
  for (const s of pre) if (!skills.includes(s) && !s.includes(":") && !exists(path.join(userSkills, s, "SKILL.md"))) issues.push(`${f}: skills의 ${s}가 없다`);
  const rules = [...((t.match(/## 먼저 읽을 규칙\n([^\n]*)/) || [, ""])[1]).matchAll(/`(docs\/rules\/[a-z0-9-]+\.md)`/g)].map((x) => x[1]);
  const kb = (size(path.join(agentDir, f)) + pre.reduce((a, s) => a + size(path.join(skillDir, s, "SKILL.md")), 0) + rules.reduce((a, r) => a + size(P(r)), 0)) / 1024;
  for (const [, s, k] of t.matchAll(/`([a-z0-9-]+):([a-z0-9-]+)`/g)) { const r = (pluginRefs[s] = pluginRefs[s] || { agents: new Set(), skills: new Set() }); r.agents.add(n); r.skills.add(k); }
  console.log(`| ${n} | ${countOf[n] || 0} | ${lastOf[n] ? lastOf[n].f : "-"} | ${area(n)} | ${areaExists(n) === undefined ? "-" : areaExists(n) ? "예" : "아니오"} | ${pre.join(", ") || "-"} | ${kb.toFixed(1)} |`);
}
const unknownReports = Object.keys(countOf).filter((n) => !agents.includes(`${n}.md`));
if (unknownReports.length) issues.push(`정의가 없는 에이전트 이름의 리포트: ${unknownReports.join(", ")}`);

// 3. 에이전트가 가리키는 플러그인 스킬과 이 프로젝트에서의 상태
//    근거를 여러 곳에서 모은다: `claude plugin list --json`(cwd=프로젝트, 사용자·프로젝트 범위), installed_plugins.json,
//    settings*.json의 enabledPlugins(명시적 true/false), claude.ai 계정 동기화(plugins/synced), 캐시 폴더(plugins/cache)
const CFG = process.env.CLAUDE_CONFIG_DIR || path.join(os.homedir(), ".claude");
const absProj = path.resolve(proj);
const plug = {};  // 이름 -> { state, dirs: [] }
const note = (name, state, dir) => { const e = (plug[name] = plug[name] || { state: new Set(), dirs: [] }); e.state.add(state); if (dir) e.dirs.push(dir); };
const fromEntries = (list) => { for (const e of list) {
  const name = String(e.id || "").split("@")[0]; if (!name) continue;
  const here = e.scope === "user" || path.resolve(e.projectPath || "") === absProj;
  if (here) note(name, e.enabled === false ? "꺼짐" : `설치(${e.scope})`, e.installPath);
} };
try { fromEntries(JSON.parse(require("child_process").execFileSync("claude", ["plugin", "list", "--json"], { cwd: absProj, timeout: 20000, stdio: ["ignore", "pipe", "ignore"] }).toString())); } catch {}
try { const j = JSON.parse(read(path.join(CFG, "plugins/installed_plugins.json"))); for (const [id, arr] of Object.entries(j.plugins || {})) fromEntries((Array.isArray(arr) ? arr : [arr]).map((x) => ({ id, enabled: true, ...x }))); } catch {}
for (const f of [path.join(CFG, "settings.json"), P(".claude/settings.json"), P(".claude/settings.local.json")]) {
  try { for (const [id, on] of Object.entries(JSON.parse(read(f)).enabledPlugins || {})) note(id.split("@")[0], on ? `켜짐(${path.basename(path.dirname(f)) === ".claude" && f.startsWith(absProj) ? "프로젝트 설정" : "사용자 설정"})` : "꺼짐(설정)"); } catch {}
}
for (const base of [path.join(CFG, "plugins/synced"), path.join(CFG, "plugins/cache")]) {
  for (const pj of walk(base, (p) => p.endsWith(path.join(".claude-plugin", "plugin.json")))) {
    let name; try { name = JSON.parse(read(pj)).name; } catch {}
    const dir = path.dirname(path.dirname(pj));
    if (name) note(name, base.endsWith("synced") ? "계정 동기화" : "캐시에 있음", dir);
  }
}
const hasSkill = (name, skill) => (plug[name] ? plug[name].dirs : []).some((d) => exists(path.join(d, "skills", skill, "SKILL.md")));
const plugins = Object.keys(pluginRefs).filter((p) => !["dev", "update"].includes(p));
if (plugins.length) {
  console.log("\n## 에이전트가 가리키는 플러그인");
  console.log("| 플러그인 | 상태 (근거) | 가리키는 스킬 (스킬 파일 확인) | 가리키는 에이전트 |\n|---|---|---|---|");
  for (const p of plugins) {
    const st = plug[p] ? [...plug[p].state].join(", ") : "없음";
    const sk = [...pluginRefs[p].skills].map((k) => `${k} ${hasSkill(p, k) ? "있음" : "없음"}`).join(", ");
    console.log(`| ${p} | ${st} | ${sk} | ${[...pluginRefs[p].agents].join(", ")} |`);
  }
  console.log("- \"캐시에 있음\"만 있으면 설치 기록 없이 파일만 남은 것이다 (지웠거나 다른 프로젝트 범위). 이 세션에서 실제로 쓸 수 있는지는 세션의 스킬 목록으로 확인한다.");
}

// 4. 남은 자리표시자, 키트 최신본과 다른 파일
for (const f of [...walk(P(".claude"), (p) => p.endsWith(".md")), ...walk(P("docs/rules")), P("CLAUDE.md")].filter(exists))
  for (const [x] of read(f).matchAll(/\{\{(BACKEND|DB|FRONTEND|KIT_DIR)\}\}/g)) issues.push(`${path.relative(proj, f)}: 자리표시자 ${x}가 남았다`);
// 5. 이 프로젝트의 스킬 절 사용: 절마다 크기와, 에이전트·규칙 문서가 그 절 제목을 가리키는 횟수 (미리 로드 스킬만)
const refDocs = [...agents.map((f) => path.join(agentDir, f)), ...walk(P("docs/rules")), P("CLAUDE.md")].filter(exists).map(read).join("\n");
const preloaded = new Set(Object.values(preloadOf).flat());
console.log("\n## 미리 로드되는 스킬의 절 (크기, 가리키는 곳)");
console.log("| 스킬 | 절 | KB | 가리키는 횟수 | 미리 로드하는 에이전트 |\n|---|---|---|---|---|");
for (const sk of skills.filter((x) => preloaded.has(x))) {
  const t = read(path.join(skillDir, sk, "SKILL.md"));
  const parts = t.split(/^(?=## )/m).filter((x) => x.startsWith("## "));
  const who = Object.entries(preloadOf).filter(([, v]) => v.includes(sk)).map(([k]) => k).join(", ");
  for (const part of parts) {
    const title = part.split("\n")[0].slice(3).trim();
    const refs = [...refDocs.matchAll(new RegExp(`['"“]${title.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}['"”]`, "g"))].length;
    console.log(`| ${sk} | ${title} | ${(Buffer.byteLength(part) / 1024).toFixed(1)} | ${refs} | ${who} |`);
  }
}
// 6. 에이전트가 따옴표로 가리킨 절이 이 프로젝트의 스킬에 있는가
const allHeads = new Map(skills.map((sk) => [sk, new Set([...read(path.join(skillDir, sk, "SKILL.md")).matchAll(/^##+ (.+)$/gm)].map((m) => m[1].trim()))]));
const anyHead = new Set([...allHeads.values()].flatMap((h) => [...h]));
for (const f of agents) {
  const body = read(path.join(agentDir, f)).replace(/^---\n[\s\S]*?\n---/, "");
  for (const [, q] of body.matchAll(/'([^'\n]{2,30})'/g)) {
    const inLoaded = (preloadOf[f.replace(/\.md$/, "")] || []).some((sk) => allHeads.get(sk)?.has(q));
    if (!inLoaded && anyHead.has(q) && !/Skill 도구/.test(body)) issues.push(`${f}: 절 '${q}'는 이 에이전트가 미리 로드하지 않은 스킬에만 있다 (Skill 도구로 불러온다는 말이 있는지 확인)`);
  }
}

console.log(`\n## 기계 점검 문제 ${issues.length}건`); for (const i of issues) console.log(`- ${i}`);
