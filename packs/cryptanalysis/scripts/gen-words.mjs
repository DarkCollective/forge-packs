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
 * Generates src/words.ts, the English word-frequency table of the wordseg vocabulary, from the same six Project
 * Gutenberg books as the quadgram table of subsolve (a separate script, because the counting rule differs: words, not
 * letter runs).
 *
 *   node scripts/gen-words.mjs <dir>            write src/words.ts from <dir>/pg<n>.txt
 *   node scripts/gen-words.mjs <dir> --check    exit 1 unless the committed src/words.ts is what <dir> gives
 *   options: --min-count K  keep the words seen at least K times (default 1: every word)
 *            --step S       the quantisation step of the log10 count (default 0.2)
 *            --out FILE     write there instead (not with --check)
 *
 * The books are not part of the pack: download them from https://www.gutenberg.org/cache/epub/<n>/pg<n>.txt (the
 * plain-text UTF-8 files) into <dir>. The counting rule: the text between the "*** START OF" and the "*** END OF"
 * lines; a word is a maximal run of the letters A to Z and a to z, lower-cased, in which one apostrophe (' or U+2019)
 * between two letters is dropped and joins them ("don't" is dont, "John's" is johns), the way a solved cipher spells
 * them; every other character (digits, hyphens, underscores, accented letters, punctuation, white space) ends a word.
 * The single-letter words other than "a" and "i" (initials, stray letters) are not counted at all. The table keeps the
 * words seen at least K times; K = 1 keeps every word (a cut among the words seen once, a third of the distinct words,
 * would be arbitrary). The unknown words, the new words of a text, are the tokens of the words left out plus one token
 * for each kept word seen once (the Good-Turing estimate: the share of the words that are new is the number of words
 * seen once over the number of words); their share and their mean length are what the unknown-word model of the
 * wordseg primitive uses.
 *
 * The table is stored as text: the kept words in alphabetical order, each as a level letter (A to Z; the log10 of the
 * word's count is LOW + level * STEP), a digit (the number of leading letters it shares with the previous word, at
 * most 9) and the rest of its letters.
 */
/* global URL, console, process */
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

/** The words of a book between the Project Gutenberg start and end lines, by the counting rule above. */
export function words(text) {
  const a = text.indexOf("*** START OF");
  const e = text.indexOf("*** END OF");
  if (a < 0 || e < a) throw new Error("no start and end lines");
  const body = text.slice(text.indexOf("\n", a) + 1, e);
  const out = [];
  for (const m of body.matchAll(/[A-Za-z]+(?:['’][A-Za-z]+)*/g)) {
    const w = m[0].replace(/['’]/g, "").toLowerCase();
    if (w.length === 1 && w !== "a" && w !== "i") continue;
    out.push(w);
  }
  return out;
}

/** The word counts of the books of `dir` (or of the books listed in `only`), and the number of tokens of each. */
export function count(dir, only = BOOKS.map(([n]) => n)) {
  const counts = new Map();
  const per = [];
  for (const [n] of BOOKS) {
    if (!only.includes(n)) {
      per.push(0);
      continue;
    }
    const file = `${dir}/pg${String(n)}.txt`;
    if (!existsSync(file)) throw new Error(`missing ${file}`);
    const ws = words(readFileSync(file, "utf8"));
    for (const w of ws) counts.set(w, (counts.get(w) ?? 0) + 1);
    per.push(ws.length);
  }
  return { counts, per };
}

export function build(dir, opt) {
  const { counts, per } = count(dir);
  const total = per.reduce((s, x) => s + x, 0);
  const all = [...counts];
  const kept = all.filter(([, c]) => c >= opt.minCount).sort((x, y) => (x[0] < y[0] ? -1 : 1));
  const left = all.filter(([, c]) => c < opt.minCount);
  // The tokens of the unknown words: those of the words left out, and one for each kept word seen once.
  const unknown = [...left.map(([w, c]) => [w, c]), ...kept.filter(([, c]) => c === 1)];
  const unknownTokens = unknown.reduce((s, [, c]) => s + c, 0);
  const unknownLetters = unknown.reduce((s, [w, c]) => s + w.length * c, 0);
  const lo = Math.floor(Math.log10(Math.min(...kept.map(([, c]) => c))) / opt.step) * opt.step;
  const levels = kept.map(([, c]) => Math.round((Math.log10(c) - lo) / opt.step));
  const top = Math.max(...levels);
  if (top > 25)
    throw new Error(`${String(top + 1)} levels do not fit the letters A to Z: raise --step`);
  let text = "";
  let prev = "";
  kept.forEach(([w], i) => {
    let p = 0;
    while (p < 9 && p < w.length && p < prev.length && w[p] === prev[p]) p++;
    text += String.fromCharCode(65 + levels[i]) + String(p) + w.slice(p);
    prev = w;
  });
  return {
    text,
    total,
    per,
    distinct: counts.size,
    kept: kept.length,
    maxLen: Math.max(...kept.map(([w]) => w.length)),
    lo,
    unknown: unknownTokens / total,
    unknownMean: unknownLetters / unknownTokens,
    minCount: Math.min(...kept.map(([, c]) => c)),
  };
}

export function render(r, opt) {
  const chunks = r.text.match(/.{1,100}/g) ?? [];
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
 * GENERATED by scripts/gen-words.mjs: do not edit. The English word-frequency table of the wordseg vocabulary.
 *
 * Source: six Project Gutenberg plain-text UTF-8 books, public domain in the United States:
${BOOKS.map(([n, t], i) => ` *   #${String(n)} ${t} (${String(r.per[i])} words)`).join("\n")}
 * Stripping rule: the text between the "*** START OF" and the "*** END OF" lines is kept; the Project Gutenberg header and
 * footer are dropped.
 * Counting rule: a word is a maximal run of the letters A to Z and a to z, lower-cased, in which one apostrophe between
 * two letters is dropped and joins them; every other character ends a word. The single-letter words other than "a" and
 * "i" are not counted. ${String(r.total)} words were counted, ${String(r.distinct)} distinct; the ${String(r.kept)} words seen at least
 * ${String(opt.minCount)} time${opt.minCount === 1 ? "" : "s"} are kept. The unknown words are the tokens of the words left out plus one token for each kept
 * word seen once (the Good-Turing estimate of the share of new words): WORD_UNKNOWN is their share of the words
 * counted and WORD_UNKNOWN_MEAN their mean length in letters.
 * Encoding of WORD_DATA: the kept words in alphabetical order, each as a level letter (A to Z; log10 of its count is
 * WORD_LOW + level * WORD_STEP), a digit (the leading letters it shares with the previous word, at most 9) and its
 * remaining letters.
 */
export const WORD_COUNT = ${String(r.kept)};
export const WORD_TOTAL = ${String(r.total)};
export const WORD_MAX_LENGTH = ${String(r.maxLen)};
export const WORD_LOW = ${num(r.lo)};
export const WORD_STEP = ${String(opt.step)};
export const WORD_UNKNOWN = ${num(r.unknown)};
export const WORD_UNKNOWN_MEAN = ${num(r.unknownMean)};
export const WORD_DATA = [
${chunks.map((c) => `  "${c}",`).join("\n")}
].join("");
`;
}

function main() {
  const args = process.argv.slice(2);
  const opt = { minCount: 1, step: 0.2 };
  let dir;
  let check = false;
  let out = fileURLToPath(new URL("../src/words.ts", import.meta.url));
  for (let i = 0; i < args.length; i++) {
    const a = args[i];
    if (a === "--check") check = true;
    else if (a === "--min-count") opt.minCount = Number(args[++i]);
    else if (a === "--step") opt.step = Number(args[++i]);
    else if (a === "--out") out = args[++i];
    else dir = a;
  }
  if (dir === undefined) {
    console.error("usage: gen-words.mjs <dir> [--check] [--min-count K] [--step S] [--out FILE]");
    process.exit(2);
  }
  const text = render(build(dir, opt), opt);
  if (check) {
    const have = existsSync(out) ? readFileSync(out, "utf8") : "";
    if (have !== text) {
      console.error(`${out} is not up to date with the books in ${dir}`);
      process.exit(1);
    }
    console.log("words.ts is up to date");
  } else {
    writeFileSync(out, text);
    console.log(`wrote ${out}`);
  }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) main();
