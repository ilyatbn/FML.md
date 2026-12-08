import { copyFile, mkdir, readFile, rm, writeFile } from "node:fs/promises";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const out = resolve(root, "public/fml");
const skill = ".claude/skills/fml/SKILL.md";

const files = [
  [skill, "SKILL.md"],
  ["assets/commands/fml.opencode.md", "fml.opencode.md"],
];

await rm(out, { recursive: true, force: true });
await mkdir(out, { recursive: true });

for (const [from, to] of files) {
  await copyFile(resolve(root, from), resolve(out, to));
  console.log(`${from} -> public/fml/${to}`);
}

const src = (await readFile(resolve(root, skill), "utf8")).replace(/\r\n/g, "\n");
const body = src.match(/^---\n[\s\S]*?\n---\n([\s\S]*)$/)?.[1];
if (!body) throw new Error(`${skill}: no frontmatter`);

const description = "Burnt-out senior engineer. Brutally short, no preamble, no code comments.";

const styles = {
  "fml.output-style.md": `---
name: fml
description: ${description}
keep-coding-instructions: true
---
${body}`,
  "fml.opencode-style.md": `---
name: fml
description: "${description}"
turn-reminder: "fml: one or two sentences, file:line, no preamble, no recap, no comments in code."
---
${body}`,
};

for (const [to, text] of Object.entries(styles)) {
  await writeFile(resolve(out, to), text);
  console.log(`${skill} -> public/fml/${to}`);
}
