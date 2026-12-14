#!/usr/bin/env node
/*
 * Copyright 2026 Darkcollective, LLC
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

/*
 * Generates src/quadgrams.ts, the English quadgram table of the subsolve vocabulary, from six Project Gutenberg books.
 *
 *   node scripts/gen-ngrams.mjs <dir>            write src/quadgrams.ts from <dir>/pg<n>.txt
 *   node scripts/gen-ngrams.mjs <dir> --check    exit 1 unless the committed src/quadgrams.ts is what <dir> gives
 *   options: --threshold N   keep the quadgrams seen at least N times (default 20)
 *            --step S        the quantisation step of the log10 probability (default 0.2)
 *            --floor-count F the count whose log10 probability scores every quadgram not kept (default 5)
 *            --out FILE      write there instead (not with --check)
 *
 * The books are not part of the pack: download them from https://www.gutenberg.org/cache/epub/<n>/pg<n>.txt (the
 * plain-text UTF-8 files) into <dir>. The counting rule: the text between the "*** START OF" and the "*** END OF"
 * lines, upper-cased; only the letters A to Z are kept and every other character is dropped, so the letters of the
 * book run together as one stream (a ciphertext in groups of five is scored in the same way); a quadgram is every
 * run of four successive letters of that stream. The table keeps the quadgrams seen at least THRESHOLD times, as
 * quantised log10(count / total); every other quadgram scores the floor.
 *
 * The table is stored as the sorted indexes of the quadgrams (index = ((a * 26 + b) * 26 + c) * 26 + d) as
 * differences, each a variable-length integer (7 bits per byte, low group first, the high bit set while more follow),
 * followed by one byte per quadgram, its score level, all in base64.
 */
/* global Buffer, URL, console, process */
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

export const BOOKS = [
  [1342, "Pride and Prejudice"],
  [2701, "Moby-Dick; or, The Whale"],
  [98, "A Tale of Two Cities"],
  [1661, "The Adventures of Sherlock Holmes"],
  [84, "Frankenstein; or, The Modern Prometheus"],
  [2600, "War and Peace"],
];

/** The letters of the book between the Project Gutenberg start and end lines, as codes 0..25. */
export function letters(text) {
  const a = text.indexOf("*** START OF");
  const e = text.indexOf("*** END OF");
  if (a < 0 || e < a) throw new Error("no start and end lines");
  const body = text.slice(text.indexOf("\n", a) + 1, e).toUpperCase();
  const out = [];
  for (let i = 0; i < body.length; i++) {
    const c = body.charCodeAt(i);
    if (c >= 65 && c <= 90) out.push(c - 65);
  }
  return out;
}

export function build(dir, opt) {
  const counts = new Uint32Array(26 ** 4);
  let total = 0;
  const per = [];
  for (const [n] of BOOKS) {
    const file = `${dir}/pg${String(n)}.txt`;
    if (!existsSync(file)) throw new Error(`missing ${file}`);
    const ls = letters(readFileSync(file, "utf8"));
    let idx = 0;
    let q = 0;
    for (const l of ls) {
      idx = (idx * 26 + l) % 456976;
      if (++q >= 4) {
        counts[idx]++;
        total++;
      }
    }
    per.push(ls.length);
  }
  const kept = [];
  for (let i = 0; i < counts.length; i++) if (counts[i] >= opt.threshold) kept.push(i);
  const score = (c) => Math.log10(c / total);
  const lo = Math.floor(score(opt.threshold) / opt.step) * opt.step;
  const floorLevel = score(opt.floorCount);
  const levels = kept.map((i) => Math.round((score(counts[i]) - lo) / opt.step));
  const top = Math.max(...levels);
  const bytes = [];
  let prev = 0;
  for (const i of kept) {
    let d = i - prev;
    prev = i;
    while (d >= 128) {
      bytes.push((d & 127) | 128);
      d >>>= 7;
    }
    bytes.push(d);
  }
  const deltaBytes = bytes.length;
  for (const l of levels) bytes.push(l);
  const raw = Uint8Array.from(bytes);
  return {
    raw,
    total,
    per,
    kept: kept.length,
    lo,
    top,
    deltaBytes,
    floorLevel,
    seen: counts.filter((c) => c > 0).length,
  };
}

export function render(r, opt) {
  const b64 = Buffer.from(r.raw).toString("base64");
  const chunks = b64.match(/.{1,100}/g) ?? [];
  const num = (x) => String(Number(x.toFixed(6)));
  return `/*
 * Copyright 2026 Darkcollective, LLC
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

/*
 * GENERATED by scripts/gen-ngrams.mjs: do not edit. The English quadgram table of the subsolve vocabulary.
 *
 * Source: six Project Gutenberg plain-text UTF-8 books, public domain in the United States:
${BOOKS.map(([n, t], i) => ` *   #${String(n)} ${t} (${String(r.per[i])} letters)`).join("\n")}
 * Stripping rule: the text between the "*** START OF" and the "*** END OF" lines is kept; the Project Gutenberg header and
 * footer are dropped.
 * Counting rule: the text is upper-cased, only the letters A to Z are kept and every other character is dropped, so the
 * letters run together as one stream; every run of four successive letters is a quadgram (${String(r.total)} of them, ${String(r.seen)}
 * distinct). The ${String(r.kept)} quadgrams seen at least ${String(opt.threshold)} times are kept, with the score
 * log10(count / ${String(r.total)}) quantised in steps of ${String(opt.step)}; every other quadgram scores QUAD_FLOOR, the score of a
 * count of ${String(opt.floorCount)}.
 * Encoding of QUAD_DATA (base64): the sorted quadgram indexes (((a * 26 + b) * 26 + c) * 26 + d, letters 0 to 25) as
 * differences, each a variable-length integer (7 bits a byte, low group first, high bit set while more follow;
 * QUAD_DELTA_BYTES bytes in all), then one byte for each quadgram: its level, the score being QUAD_LOW + level * QUAD_STEP.
 */
export const QUAD_COUNT = ${String(r.kept)};
export const QUAD_DELTA_BYTES = ${String(r.deltaBytes)};
export const QUAD_LOW = ${num(r.lo)};
export const QUAD_STEP = ${String(opt.step)};
export const QUAD_FLOOR = ${num(r.floorLevel)};
export const QUAD_DATA = [
${chunks.map((c) => `  "${c}",`).join("\n")}
].join("");
`;
}

function main() {
  const args = process.argv.slice(2);
  const opt = { threshold: 20, step: 0.2, floorCount: 5 };
  let dir;
  let check = false;
  let out = fileURLToPath(new URL("../src/quadgrams.ts", import.meta.url));
  for (let i = 0; i < args.length; i++) {
    const a = args[i];
    if (a === "--check") check = true;
    else if (a === "--threshold") opt.threshold = Number(args[++i]);
    else if (a === "--step") opt.step = Number(args[++i]);
    else if (a === "--floor-count") opt.floorCount = Number(args[++i]);
    else if (a === "--out") out = args[++i];
    else dir = a;
  }
  if (dir === undefined) {
    console.error(
      "usage: gen-ngrams.mjs <dir> [--check] [--threshold N] [--step S] [--floor-count F] [--out FILE]",
    );
    process.exit(2);
  }
  const text = render(build(dir, opt), opt);
  if (check) {
    const have = existsSync(out) ? readFileSync(out, "utf8") : "";
    if (have !== text) {
      console.error(`${out} is not up to date with the books in ${dir}`);
      process.exit(1);
    }
    console.log("quadgrams.ts is up to date");
  } else {
    writeFileSync(out, text);
    console.log(`wrote ${out}`);
  }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) main();
