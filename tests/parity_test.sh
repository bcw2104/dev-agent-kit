#!/usr/bin/env bash
# Language parity check: every Korean file (ko/..., README.ko.md, SETUP.ko.md) has an English twin with the same structure,
# and no Korean text is left outside the Korean files (except the Korean strings the scripts keep on purpose).
# Usage: bash tests/parity_test.sh   (needs node and git. Does not change files)
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Files that will be tracked: tracked + untracked, minus .gitignore
FILES="$(cd "$ROOT" && git ls-files -co --exclude-standard)"

node - "$ROOT" <<'EOF' "$FILES"
const fs = require("fs"), path = require("path");
const root = process.argv[2], files = process.argv[3].split("\n").filter(Boolean);
const read = (p) => fs.readFileSync(path.join(root, p), "utf8");
const errors = [];
const fail = (m) => errors.push(m);
const HANGUL = /[가-힣]/;

// 1. Korean file -> English twin: exists, same heading count, same placeholder set, same line marker counts
const pairs = files.filter((f) => f.startsWith("ko/")).map((f) => [f, f.slice(3)]);
for (const [ko, en] of [["README.ko.md", "README.md"], ["SETUP.ko.md", "SETUP.md"]]) if (files.includes(ko)) pairs.push([ko, en]);
if (pairs.length < 10) fail(`only ${pairs.length} Korean files found (is ko/ there?)`);
const headings = (t) => t.split("\n").filter((l) => l.startsWith("#")).length;
const placeholders = (t) => [...new Set(t.match(/\{\{[A-Z_]+\}\}/g) || [])].sort().join(" ");
const count = (t, s) => t.split(s).length - 1;
for (const [ko, en] of pairs) {
  if (!fs.existsSync(path.join(root, en))) { fail(`${ko}: English twin ${en} missing`); continue; }
  const k = read(ko), e = read(en);
  if (headings(k) !== headings(e)) fail(`${ko}: ${headings(k)} heading lines, ${en} has ${headings(e)}`);
  if (placeholders(k) !== placeholders(e)) fail(`${ko}: placeholders [${placeholders(k)}] differ from ${en} [${placeholders(e)}]`);
  for (const m of ["<!--mobile-->", "<!--claude-->", "<!--codex-->"])
    if (count(k, m) !== count(e, m)) fail(`${ko}: ${count(k, m)} ${m}, ${en} has ${count(e, m)}`);
  if (!HANGUL.test(k) && /\.md$/.test(ko)) fail(`${ko}: Korean file without Korean text`);
}
// Every English template file has a Korean twin too (so --lang ko does not miss files)
const koSet = new Set(pairs.map(([k]) => k));
for (const f of files)
  if (/^(shared|claude|codex)\/(project-template(-light)?|global\/skills)\//.test(f) && !koSet.has("ko/" + f)) fail(`${f}: Korean twin ko/${f} missing`);

// 2. No Hangul outside the Korean files. Allowed on purpose:
//    shared/init-project.sh: the ko branch of the language case and the Korean tool_words sed rules
//    shared/stack-check/check.js: Korean alternatives in regexes ("|...")
//    tests/: Korean phrases the tests look for
const allowed = {
  "shared/init-project.sh": (l) => /^\s*ko\) /.test(l) || /^\s*-e 's/.test(l),
  "shared/stack-check/check.js": (l) => !HANGUL.test(l.replace(/\|(?:\\.|[^|/()\\])*/g, "")),
};
let scanned = 0;
for (const f of files) {
  if (f.startsWith("ko/") || f.startsWith("tests/") || f === "README.ko.md" || f === "SETUP.ko.md") continue;
  const p = path.join(root, f);
  if (!fs.existsSync(p)) continue;
  const buf = fs.readFileSync(p);
  if (buf.includes(0)) continue;   // binary
  scanned++;
  buf.toString("utf8").split("\n").forEach((l, i) => {
    if (HANGUL.test(l) && !(allowed[f] && allowed[f](l))) fail(`${f}:${i + 1}: Korean text outside ko/: ${l.trim().slice(0, 80)}`);
  });
}

if (errors.length) { console.log(errors.map((e) => "FAIL: " + e).join("\n")); process.exit(1); }
console.log(`ok - ${pairs.length} Korean files match their English twins (headings, placeholders, markers)`);
console.log(`ok - no Korean text in ${scanned} files outside ko/ (except the allowed script strings)`);
EOF
