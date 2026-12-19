#!/usr/bin/env node
// SPDX-License-Identifier: MIT
// Checks every <library>/<version>/library.toml below this folder: the version folder matches
// the manifest, and every exported file is there with the SHA-256 the manifest gives.
//
//   node check-libraries.mjs [folder]
//
// Uses only Node.
import { createHash } from "node:crypto";
import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { join, relative } from "node:path";
import { fileURLToPath } from "node:url";

const root = process.argv[2] ?? fileURLToPath(new URL(".", import.meta.url));
const problems = [];
let libraries = 0;
let files = 0;

for (const name of readdirSync(root)) {
    const library = join(root, name);
    if (name.startsWith(".") || !statSync(library).isDirectory()) continue;
    for (const version of readdirSync(library)) {
        const folder = join(library, version);
        const manifest = join(folder, "library.toml");
        if (!statSync(folder).isDirectory() || !existsSync(manifest)) continue;
        libraries += 1;
        const text = readFileSync(manifest, "utf8");
        const declared = text.match(/^version\s*=\s*"([^"]+)"/m)?.[1];
        if (declared !== version) problems.push(`${relative(root, manifest)}: version ${declared} in the folder ${version}`);
        for (const block of text.split(/^\[\[exports\]\]\s*$/m).slice(1)) {
            const file = block.match(/^file\s*=\s*"([^"]+)"/m)?.[1];
            const sha = block.match(/^sha256\s*=\s*"([0-9a-f]{64})"/m)?.[1];
            if (!file || !sha) {
                problems.push(`${relative(root, manifest)}: an export without file or sha256`);
                continue;
            }
            const path = join(folder, file);
            if (!existsSync(path)) {
                problems.push(`${relative(root, path)}: missing`);
                continue;
            }
            files += 1;
            const actual = createHash("sha256").update(readFileSync(path)).digest("hex");
            if (actual !== sha) problems.push(`${relative(root, path)}: SHA-256 ${actual}, the manifest says ${sha}`);
        }
    }
}

for (const problem of problems) console.error(problem);
console.log(`${libraries} library versions, ${files} exported files, ${problems.length} problem(s).`);
process.exit(problems.length === 0 && libraries > 0 ? 0 : 1);
