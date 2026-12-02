// Stages the connect page (connect.html + dist/connect.js) into one folder.
// Usage: node scripts/stage-connect.mjs [outDir]
// A relative outDir resolves against the current directory; the default is <repo root>/build/connect.
import { createHash } from "node:crypto";
import { existsSync, mkdirSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { basename, dirname, join, relative, resolve, sep } from "node:path";
import { fileURLToPath } from "node:url";

const jsDir = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const repoRoot = resolve(jsDir, "..");

function fail(message) {
  console.error(`stage-connect: ${message}`);
  process.exit(1);
}

// Resolves symlinks and junctions in the part of the path that already exists.
function canonical(path) {
  if (existsSync(path)) return realpathSync.native(path);
  const parent = dirname(path);
  return parent === path ? path : join(canonical(parent), basename(path));
}

// path.relative ignores case on Windows, so an empty result means "same folder".
function isSameDir(a, b) {
  return relative(canonical(a), canonical(b)) === "";
}

const args = process.argv.slice(2);
if (args.length > 1 || args[0] === "") fail("usage: node scripts/stage-connect.mjs [outDir]");

const outDir = args.length === 1 ? resolve(process.cwd(), args[0]) : join(repoRoot, "build", "connect");

if (isSameDir(outDir, jsDir)) fail(`refusing to stage into the js folder: ${outDir}`);
if (isSameDir(outDir, repoRoot)) fail(`refusing to stage into the repo root: ${outDir}`);
// Check the path as typed and as resolved, so a link cannot hide either folder name.
const segments = [outDir, canonical(outDir)].flatMap((p) => p.toLowerCase().split(sep));
for (const name of ["node_modules", ".git"]) {
  if (segments.includes(name)) fail(`refusing to stage inside ${name}: ${outDir}`);
}

const htmlPath = join(jsDir, "connect.html");
const bundlePath = join(jsDir, "dist", "connect.js");
if (!existsSync(bundlePath)) fail("js/dist/connect.js is missing: run npm run build:connect first");
if (!existsSync(htmlPath)) fail("js/connect.html is missing");

// Read both files before writing anything, so a failed check leaves no partial output.
const files = [htmlPath, bundlePath].map((path) => ({ name: basename(path), bytes: readFileSync(path) }));

const html = files[0].bytes.toString("utf8").replace(/<!--[\s\S]*?-->/g, "");
if (!/<script\s(?:[^>]*\s)?src\s*=\s*(["'])connect\.js\1[^>]*>/i.test(html)) {
  fail('js/connect.html has no <script src="connect.js"> tag');
}

try {
  mkdirSync(outDir, { recursive: true });
  for (const { name, bytes } of files) {
    writeFileSync(join(outDir, name), bytes);
    const sha256 = createHash("sha256").update(bytes).digest("hex");
    console.log(`copied ${name}  ${bytes.length} bytes  sha256 ${sha256}`);
  }
} catch (error) {
  fail(`could not write to ${outDir}: ${error.message}`);
}
console.log(`output folder: ${outDir}`);
