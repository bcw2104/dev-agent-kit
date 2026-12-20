#!/usr/bin/env node
// Collects facts for the agent and stack check. Prints evidence tables only, makes no judgement (changes no files).
// Usage: node check.js <project path>   (looks only at this project's code, records, agents and skills; does not compare with kit templates)
// Reads both Claude projects (.claude/agents/*.md, .claude/skills/) and Codex projects (.codex/agents/*.toml, .agents/skills/). Matches English and Korean kit wording
const fs = require("fs"), path = require("path"), os = require("os");
const [proj = "."] = process.argv.slice(2);
const P = (...a) => path.join(proj, ...a);
const exists = (p) => fs.existsSync(p);
const read = (p) => (exists(p) ? fs.readFileSync(p, "utf8") : "");
const size = (p) => (exists(p) ? fs.statSync(p).size : 0);
const walk = (d, ok = () => true) => (exists(d) ? fs.readdirSync(d).flatMap((x) => {
  if (["node_modules", ".git", "build", "dist", ".venv"].includes(x)) return [];
  const p = path.join(d, x); return fs.lstatSync(p).isDirectory() ? walk(p, ok) : ok(p) ? [p] : [];
}) : []);
const issues = [];

// 1. Rule skills vs the actual code stack
const CODEX = !exists(P(".claude/agents")) && exists(P(".codex/agents"));
const MAIN = CODEX ? "AGENTS.md" : "CLAUDE.md";
const skillDir = P(CODEX ? ".agents/skills" : ".claude/skills"), agentDir = P(CODEX ? ".codex/agents" : ".claude/agents");
const skills = exists(skillDir) ? fs.readdirSync(skillDir).filter((d) => exists(path.join(skillDir, d, "SKILL.md"))) : [];
const pick = (re) => skills.filter((s) => re.test(s)).join(", ") || "-";
// Guess the actual stack: look at backend/ and frontend/ first, else the repo root (small projects keep server and static files at the root)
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
const KIT = path.resolve(__dirname, "../..");  // runs from the kit repo or the bundle (~/.agents/dev-agent-kit). Used only to see whether a replacement skill exists
const LOCAL = path.join(process.env.DEV_AGENT_KIT_LOCAL || path.join(os.homedir(), ".agents", "dev-agent-kit"), "skills");  // my stacks (same place as init-project.sh)
const kitHas = (name) => [path.join(KIT, "shared/project-template/skills"), LOCAL].some((d) => exists(path.join(d, name, "SKILL.md")));
const skillFor = (areaName, stack) => {
  if (!stack) return "-";
  const name = `${areaName}-${stack}`;
  if (skills.includes(name)) return name;
  const legacy = skills.find((x) => x === `${stack}-conventions` || (areaName === "frontend" && x === "frontend-conventions"));
  if (legacy) return `${legacy} (old layout)`;
  return kitHas(name) ? `missing · ${name} exists in the kit or my stacks (replace candidate)` : "missing · not in the kit or my stacks either (create candidate)";
};
console.log("## Stack: rule skills vs actual code");
console.log("| Area | Rule skills in this project | Stack found in the code | Matching rule skill |\n|---|---|---|---|");
console.log(`| Backend | ${pick(/^backend-|^(spring|python)-conventions$/)} | ${backendReal || (exists(P("backend")) ? "backend/ exists (unidentified)" : "none")} | ${skillFor("backend", backendReal)} |`);
console.log(`| DB | ${pick(/^db-/)} | ${dbReal.join("+") || "not found"} | ${dbReal.length ? dbReal.map((d) => skillFor("db", d)).join(", ") : "-"} |`);
console.log(`| Frontend | ${pick(/^frontend-|^frontend-conventions$/)} | ${feReal || (exists(P("frontend")) ? "frontend/ exists (unidentified)" : "none")} | ${skillFor("frontend", feReal)} |`);
const mobDir = (pl) => [P("mobile", pl), P(pl)].find((d) => exists(d));
const isIos = (d) => d && fs.readdirSync(d).some((f) => f.endsWith(".xcodeproj") || f.endsWith(".xcworkspace") || f === "Package.swift");
const isAndroid = (d) => d && /com\.android\.(application|library)/.test(read(path.join(d, "app/build.gradle.kts")) + read(path.join(d, "app/build.gradle")) + read(path.join(d, "build.gradle.kts")) + read(path.join(d, "build.gradle")));
// Flutter projects also contain ios/ and android/ folders, so check pubspec.yaml first
const isFlutter = [P("mobile"), proj].some((d) => /^\s*flutter:/m.test(read(path.join(d, "pubspec.yaml"))));
const mobileReal = isFlutter ? ["flutter"] : [isIos(mobDir("ios")) && "ios", isAndroid(mobDir("android")) && "android"].filter(Boolean);
console.log(`| Mobile | ${pick(/^mobile-/)} | ${mobileReal.join("+") || (exists(P("mobile")) ? "mobile/ exists (unidentified)" : "none")} | ${mobileReal.length ? mobileReal.map((m) => skillFor("mobile", m)).join(", ") : "-"} |`);
console.log(`| Other skills | ${skills.filter((s) => !/^(backend|db|frontend|mobile)-|-conventions$/.test(s)).join(", ") || "-"} | | |`);
if (skills.some((s) => /-conventions$/.test(s))) issues.push("One rule skill covers several areas (*-conventions). Judge by startup cost whether roles preload areas they do not use");

// 2. Agents: delegation traces, related folders, startup cost per delegation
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
const userSkills = CODEX ? path.join(os.homedir(), ".agents", "skills") : path.join(process.env.CLAUDE_CONFIG_DIR || path.join(os.homedir(), ".claude"), "skills");
const agents = exists(agentDir) ? fs.readdirSync(agentDir).filter((f) => f.endsWith(CODEX ? ".toml" : ".md")) : [];
const bare = (f) => f.replace(/\.(md|toml)$/, "");
const pluginRefs = {}, preloadOf = {};
console.log("\n## Agents");
console.log("| Agent | Reports | Last feature | Area | Area exists | Preloaded skills | Startup cost per delegation (KB) |\n|---|---|---|---|---|---|---|");
for (const f of agents) {
  const n = bare(f), t = read(path.join(agentDir, f));
  // Claude: frontmatter skills:, Codex: paths on the first developer_instructions line (the preload line, English or Korean)
  const fm = (t.match(/^---\n([\s\S]*?)\n---/) || [, ""])[1];
  const m = fm.match(/^skills:(.*)\n((?:\s+- .*\n?)*)/m) || [, "", ""];
  const pre = CODEX
    ? [...((t.match(/^(?:Read the following rule skill files before work|작업 전에 다음 규칙 스킬 파일을 읽는다)[^\n]*/m) || [""])[0]).matchAll(/\.agents\/skills\/([a-z0-9-]+)\/SKILL\.md/g)].map((x) => x[1])
    : [...m[1].split(","), ...m[2].split("\n").map((l) => l.replace(/^\s*-\s*/, ""))].map((x) => x.trim()).filter(Boolean);
  preloadOf[n] = pre;
  for (const s of pre) if (!skills.includes(s) && !s.includes(":") && !exists(path.join(userSkills, s, "SKILL.md"))) issues.push(`${f}: skill ${s} in skills is missing`);
  const rules = [...((t.match(/## (?:Rules to read first|먼저 읽을 규칙)\n([^\n]*)/) || [, ""])[1]).matchAll(/`(docs\/rules\/[a-z0-9-]+\.md)`/g)].map((x) => x[1]);
  const kb = (size(path.join(agentDir, f)) + pre.reduce((a, s) => a + size(path.join(skillDir, s, "SKILL.md")), 0) + rules.reduce((a, r) => a + size(P(r)), 0)) / 1024;
  for (const [, s, k] of t.matchAll(/`([a-z0-9-]+):([a-z0-9-]+)`/g)) { const r = (pluginRefs[s] = pluginRefs[s] || { agents: new Set(), skills: new Set() }); r.agents.add(n); r.skills.add(k); }
  console.log(`| ${n} | ${countOf[n] || 0} | ${lastOf[n] ? lastOf[n].f : "-"} | ${area(n)} | ${areaExists(n) === undefined ? "-" : areaExists(n) ? "yes" : "no"} | ${pre.join(", ") || "-"} | ${kb.toFixed(1)} |`);
}
const unknownReports = Object.keys(countOf).filter((n) => !agents.map(bare).includes(n));
if (unknownReports.length) issues.push(`Reports from agents with no definition: ${unknownReports.join(", ")}`);

// 3. Plugin skills the agents point to and their state in this project
//    Evidence from several places: `claude plugin list --json` (cwd=project, user and project scope), installed_plugins.json,
//    enabledPlugins in settings*.json (explicit true/false), claude.ai account sync (plugins/synced), cache folder (plugins/cache)
const plug = {};  // name -> { state, dirs: [] }
if (!CODEX) {  // the plugin table is Claude-only, so Codex projects skip the slow claude plugin list call
  const CFG = process.env.CLAUDE_CONFIG_DIR || path.join(os.homedir(), ".claude");
  const absProj = path.resolve(proj);
  const note = (name, state, dir) => { const e = (plug[name] = plug[name] || { state: new Set(), dirs: [] }); e.state.add(state); if (dir) e.dirs.push(dir); };
  const fromEntries = (list) => { for (const e of list) {
    const name = String(e.id || "").split("@")[0]; if (!name) continue;
    const here = e.scope === "user" || path.resolve(e.projectPath || "") === absProj;
    if (here) note(name, e.enabled === false ? "disabled" : `installed (${e.scope})`, e.installPath);
  } };
  try { fromEntries(JSON.parse(require("child_process").execFileSync("claude", ["plugin", "list", "--json"], { cwd: absProj, timeout: 20000, stdio: ["ignore", "pipe", "ignore"] }).toString())); } catch {}
  try { const j = JSON.parse(read(path.join(CFG, "plugins/installed_plugins.json"))); for (const [id, arr] of Object.entries(j.plugins || {})) fromEntries((Array.isArray(arr) ? arr : [arr]).map((x) => ({ id, enabled: true, ...x }))); } catch {}
  for (const f of [path.join(CFG, "settings.json"), P(".claude/settings.json"), P(".claude/settings.local.json")]) {
    try { for (const [id, on] of Object.entries(JSON.parse(read(f)).enabledPlugins || {})) note(id.split("@")[0], on ? `enabled (${path.basename(path.dirname(f)) === ".claude" && f.startsWith(absProj) ? "project settings" : "user settings"})` : "disabled (settings)"); } catch {}
  }
  for (const base of [path.join(CFG, "plugins/synced"), path.join(CFG, "plugins/cache")]) {
    for (const pj of walk(base, (p) => p.endsWith(path.join(".claude-plugin", "plugin.json")))) {
      let name; try { name = JSON.parse(read(pj)).name; } catch {}
      const dir = path.dirname(path.dirname(pj));
      if (name) note(name, base.endsWith("synced") ? "account sync" : "in cache", dir);
    }
  }
}
const hasSkill = (name, skill) => (plug[name] ? plug[name].dirs : []).some((d) => exists(path.join(d, "skills", skill, "SKILL.md")));
// shortcut: plugin state reads only Claude Code records; read [plugins] in ~/.codex/config.toml when Codex plugin checks are needed
const plugins = CODEX ? [] : Object.keys(pluginRefs).filter((p) => !["dev", "update"].includes(p));
if (plugins.length) {
  console.log("\n## Plugins the agents point to");
  console.log("| Plugin | State (evidence) | Skills pointed to (skill file found) | Agents pointing to it |\n|---|---|---|---|");
  for (const p of plugins) {
    const st = plug[p] ? [...plug[p].state].join(", ") : "none";
    const sk = [...pluginRefs[p].skills].map((k) => `${k} ${hasSkill(p, k) ? "found" : "missing"}`).join(", ");
    console.log(`| ${p} | ${st} | ${sk} | ${[...pluginRefs[p].agents].join(", ")} |`);
  }
  console.log("- \"in cache\" alone means files remain without an install record (removed, or another project scope). Check the session skill list to see whether it is usable in this session.");
}

// 4. Leftover placeholders
for (const f of [...walk(agentDir), ...walk(skillDir, (p) => p.endsWith(".md")), ...walk(P("docs/rules")), P(MAIN)].filter(exists))
  for (const [x] of read(f).matchAll(/\{\{(BACKEND|DB|FRONTEND|KIT_DIR)\}\}/g)) issues.push(`${path.relative(proj, f)}: placeholder ${x} is left`);
// 5. Skill section use in this project: size of each section and how often agents and rule docs point to its title (preloaded skills only)
const refDocs = [...agents.map((f) => path.join(agentDir, f)), ...walk(P("docs/rules")), P(MAIN)].filter(exists).map(read).join("\n");
const preloaded = new Set(Object.values(preloadOf).flat());
console.log("\n## Sections of preloaded skills (size, references)");
console.log("| Skill | Section | KB | References | Agents preloading it |\n|---|---|---|---|---|");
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
// 6. Do the sections agents quote exist in this project's skills?
const allHeads = new Map(skills.map((sk) => [sk, new Set([...read(path.join(skillDir, sk, "SKILL.md")).matchAll(/^##+ (.+)$/gm)].map((m) => m[1].trim()))]));
const anyHead = new Set([...allHeads.values()].flatMap((h) => [...h]));
for (const f of agents) {
  const body = read(path.join(agentDir, f)).replace(/^---\n[\s\S]*?\n---/, "");
  for (const [, q] of body.matchAll(/'([^'\n]{2,30})'/g)) {
    const inLoaded = (preloadOf[bare(f)] || []).some((sk) => allHeads.get(sk)?.has(q));
    if (!inLoaded && anyHead.has(q) && !/Skill tool|Skill 도구|by reading the skill file|SKILL\.md\)을 읽어/.test(body)) issues.push(`${f}: section '${q}' exists only in skills this agent does not preload (check that it says to load the skill)`);
  }
}

console.log(`\n## Mechanical check issues: ${issues.length}`); for (const i of issues) console.log(`- ${i}`);
