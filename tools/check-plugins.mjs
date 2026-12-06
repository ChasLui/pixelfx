#!/usr/bin/env node
// Check what the hosts load: each plugin manifest parses, every host agrees on one version, the
// skill each manifest points at exists with a matching name, and the .agents/skills copy stays identical.

import { readFileSync, existsSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const PLUGIN_MANIFESTS = [".claude-plugin/plugin.json", ".codex-plugin/plugin.json", ".antigravity-plugin/plugin.json"];
const MARKETPLACE_PLUGINS = [".claude-plugin/plugin.json", ".codex-plugin/plugin.json"];
const VERSIONED = ["package.json", ...PLUGIN_MANIFESTS];
const MARKETPLACES = [".claude-plugin/marketplace.json", ".agents/plugins/marketplace.json"];

let fails = 0;
const fail = (msg) => { console.error(`fail: ${msg}`); fails++; };
const read = (rel) => readFileSync(join(ROOT, rel), "utf8").replace(/^\uFEFF/, "");

const json = {};
for (const rel of [...VERSIONED, ...MARKETPLACES]) {
  try { json[rel] = JSON.parse(read(rel)); }
  catch (e) { fail(`${rel}: ${e.message}`); }
}

const versions = [];
for (const rel of VERSIONED) {
  const m = json[rel];
  if (!m) continue;
  if (typeof m.version !== "string" || !/^\d+\.\d+\.\d+$/.test(m.version)) fail(`${rel}: version must be X.Y.Z, got ${JSON.stringify(m.version)}`);
  else versions.push([rel, m.version]);
}
if (new Set(versions.map(([, v]) => v)).size > 1)
  for (const [rel, v] of versions) fail(`${rel}: version ${v} differs from the others`);

const hasLocalSkills = existsSync(join(ROOT, "skills")) || existsSync(join(ROOT, ".agents/skills"));
if (hasLocalSkills) {
  for (const rel of PLUGIN_MANIFESTS) {
    const m = json[rel];
    if (!m) continue;
    if (typeof m.name !== "string" || !m.name) { fail(`${rel}: no name`); continue; }
    const skills = join(ROOT, String(m.skills ?? "./skills/").replace(/^\.\//, ""), m.name);
    const skill = join(skills, "SKILL.md");
    if (!existsSync(skill)) { fail(`${rel}: no skills/${m.name}/SKILL.md`); continue; }
    const name = /^---\n([\s\S]*?)\n---/.exec(readFileSync(skill, "utf8"))?.[1].match(/^name:\s*(.+)$/m)?.[1].trim();
    if (name !== m.name) fail(`skills/${m.name}/SKILL.md names itself ${JSON.stringify(name)}, not ${JSON.stringify(m.name)}`);
  }

  const agentsSkill = join(ROOT, ".agents/skills/pixelfx/SKILL.md");
  const canonicalSkill = join(ROOT, "skills/pixelfx/SKILL.md");
  if (!existsSync(agentsSkill)) fail(".agents/skills/pixelfx/SKILL.md: missing, hosts that read it get no skill");
  else if (readFileSync(agentsSkill, "utf8") !== readFileSync(canonicalSkill, "utf8"))
    fail(".agents/skills/pixelfx/SKILL.md: differs from skills/pixelfx/SKILL.md");
}

const names = new Set(MARKETPLACE_PLUGINS.map((rel) => json[rel]?.name).filter(Boolean));
for (const rel of MARKETPLACES) {
  const listed = new Set((json[rel]?.plugins ?? []).map((p) => p?.name));
  for (const name of names) if (!listed.has(name)) fail(`${rel}: no plugin entry named ${JSON.stringify(name)}`);
}

if (fails) { console.error(`${fails} problem(s)`); process.exit(1); }
console.log(`plugin manifests ok: version ${versions[0][1]}, ${hasLocalSkills ? "skills found" : "no local skills"}`);
