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
 * Writes `vocab/ucd.fth` and `vocab/ucdconf.fth`, the data vocabularies of the unicode-data pack, from the Unicode
 * Character Database 16.0.0 and the UTS #39 confusables of the same release.
 *
 *   node scripts/gen-tables.mjs <dir>            <dir> holds the eight input files below
 *   node scripts/gen-tables.mjs <dir> --check    exit 1 if vocab/ucd.fth or vocab/ucdconf.fth differs from what the inputs give
 *
 * The inputs are not committed. Download exactly these eight files into one empty directory outside the repository (the
 * release is pinned; do not use "latest"):
 *
 *   https://www.unicode.org/Public/16.0.0/ucd/UnicodeData.txt
 *   https://www.unicode.org/Public/16.0.0/ucd/Scripts.txt
 *   https://www.unicode.org/Public/16.0.0/ucd/ScriptExtensions.txt
 *   https://www.unicode.org/Public/16.0.0/ucd/PropertyValueAliases.txt
 *   https://www.unicode.org/Public/16.0.0/ucd/Jamo.txt
 *   https://www.unicode.org/Public/16.0.0/ucd/NameAliases.txt
 *   https://www.unicode.org/Public/16.0.0/ucd/DerivedCoreProperties.txt
 *   https://www.unicode.org/Public/security/16.0.0/confusables.txt
 *
 * The script is deterministic: the same inputs give the same file. Its output is committed. What it writes (the
 * encoding is described in the header of the generated file):
 *   - the character names that UnicodeData.txt lists one by one, as lines of word numbers (a word dictionary), in
 *     blocks of consecutive code points;
 *   - the names that follow a rule (the `<..., First>` / `<..., Last>` ranges of UnicodeData.txt for CJK and Tangut
 *     ideographs, and every run of names of the form "PREFIX-XXXX" where XXXX is the code point in hexadecimal: CJK
 *     compatibility ideographs, Khitan small script, Nushu, Egyptian hieroglyph extended-A) as ranges and a prefix;
 *   - the general category and the Script of every code point, as runs; Script_Extensions as runs;
 *   - the first "control" alias of each control character, and every alias of NameAliases.txt;
 *   - the short names of the Hangul jamo (Jamo.txt) for the Hangul syllable names (Unicode section 3.12).
 * Unassigned code points are general category Cn and script Unknown, as UnicodeData.txt and Scripts.txt define.
 * `vocab/ucdconf.fth` holds the MA (any-case, multiple-character) mappings of confusables.txt, one line to a source code
 * point, and the ranges of the property Default_Ignorable_Code_Point (DerivedCoreProperties.txt), which the skeleton of
 * UTS #39 removes (see its header for the encoding). The output of `vocab/ucd.fth` does not depend on these two files.
 */
/* global console, process, URL */
import { readFileSync, writeFileSync, existsSync } from "node:fs";
import { fileURLToPath } from "node:url";

const VERSION = "16.0.0";
const MAX = 0x10ffff;
const WORD_BASE = 0x4e00; // word number n is the character U+4E00 + n (CJK unified ideographs, all assigned)

const args = process.argv.slice(2);
const check = args.includes("--check");
const dir = args.find((a) => !a.startsWith("--"));
if (dir === undefined) {
  console.error(
    "usage: node scripts/gen-tables.mjs <directory with the seven UCD files and confusables.txt> [--check]",
  );
  process.exit(2);
}
const out = fileURLToPath(new URL("../vocab/ucd.fth", import.meta.url));
const outConf = fileURLToPath(new URL("../vocab/ucdconf.fth", import.meta.url));
const read = (f) => {
  const p = `${dir}/${f}`;
  if (!existsSync(p)) {
    console.error(`missing ${p}`);
    process.exit(2);
  }
  return readFileSync(p, "utf8");
};
const lines = (f) =>
  read(f)
    .split("\n")
    .map((l) => l.replace(/\r$/, ""))
    .filter((l) => l !== "" && l[0] !== "#");
const hex = (n, w = 4) => n.toString(16).toUpperCase().padStart(w, "0");
const die = (m) => {
  console.error(`gen-tables: ${m}`);
  process.exit(1);
};

// ---- UnicodeData.txt ----
const rows = lines("UnicodeData.txt").map((l) => l.split(";"));
const entries = []; // { s, e, gc, name, range }
for (let i = 0; i < rows.length; i++) {
  const [cps, name, gc] = rows[i];
  const cp = parseInt(cps, 16);
  if (name.endsWith(", First>")) {
    const nx = rows[++i];
    if (nx[1] !== name.replace(", First>", ", Last>")) die(`range ${name} is not closed`);
    entries.push({ s: cp, e: parseInt(nx[0], 16), gc, name: name.slice(1, -8), range: true });
  } else entries.push({ s: cp, e: cp, gc, name, range: false });
}
for (let i = 1; i < entries.length; i++) {
  if (entries[i].s <= entries[i - 1].e) die("UnicodeData.txt is not in order");
}

// A partition of 0..10FFFF into runs: items are sorted { s, e, v }; what they leave out gets dflt; equal neighbours merge.
function partition(items, dflt) {
  const runs = [];
  const push = (s, v) => {
    if (runs.length === 0 || runs[runs.length - 1][1] !== v) runs.push([s, v]);
  };
  let next = 0;
  for (const it of items) {
    if (it.s > next) push(next, dflt);
    push(it.s, it.v);
    next = it.e + 1;
  }
  if (next <= MAX) push(next, dflt);
  return runs;
}
const gcRuns = partition(
  entries.map((e) => ({ s: e.s, e: e.e, v: e.gc })),
  "Cn",
);

// ---- names ----
const ALG_STUB = new Map([
  ["CJK Ideograph", "CJK UNIFIED IDEOGRAPH"],
  ["CJK Ideograph Extension A", "CJK UNIFIED IDEOGRAPH"],
  ["CJK Ideograph Extension B", "CJK UNIFIED IDEOGRAPH"],
  ["CJK Ideograph Extension C", "CJK UNIFIED IDEOGRAPH"],
  ["CJK Ideograph Extension D", "CJK UNIFIED IDEOGRAPH"],
  ["CJK Ideograph Extension E", "CJK UNIFIED IDEOGRAPH"],
  ["CJK Ideograph Extension F", "CJK UNIFIED IDEOGRAPH"],
  ["CJK Ideograph Extension G", "CJK UNIFIED IDEOGRAPH"],
  ["CJK Ideograph Extension H", "CJK UNIFIED IDEOGRAPH"],
  ["CJK Ideograph Extension I", "CJK UNIFIED IDEOGRAPH"],
  ["Tangut Ideograph", "TANGUT IDEOGRAPH"],
  ["Tangut Ideograph Supplement", "TANGUT IDEOGRAPH"],
]);
const NO_NAME = new Set([
  "Non Private Use High Surrogate",
  "Private Use High Surrogate",
  "Low Surrogate",
  "Private Use",
  "Plane 15 Private Use",
  "Plane 16 Private Use",
]);
const alg = []; // { s, e, stub, run }
const explicit = []; // { cp, name }
for (const en of entries) {
  if (en.range) {
    if (en.name === "Hangul Syllable") {
      if (en.s !== 0xac00 || en.e !== 0xd7a3) die("the Hangul syllable range is not AC00..D7A3");
    } else if (ALG_STUB.has(en.name))
      alg.push({ s: en.s, e: en.e, stub: ALG_STUB.get(en.name), run: false });
    else if (!NO_NAME.has(en.name)) die(`unknown range ${en.name}`);
  } else if (en.name === "<control>") {
    if (en.gc !== "Cc") die("<control> that is not Cc");
  } else if (en.name.startsWith("<")) die(`unexpected name ${en.name}`);
  else {
    const m = /^(.*)-([0-9A-F]{4,6})$/.exec(en.name);
    if (m && m[2] === hex(en.s)) {
      const last = alg[alg.length - 1];
      if (last && last.run && last.stub === m[1] && last.e + 1 === en.s) last.e = en.s;
      else alg.push({ s: en.s, e: en.s, stub: m[1], run: true });
    } else explicit.push({ cp: en.s, name: en.name });
  }
}
alg.sort((a, b) => a.s - b.s);
for (let i = 1; i < alg.length; i++)
  if (alg[i].s <= alg[i - 1].e) die("algorithmic ranges overlap");

// The word dictionary. A name is words and the runs of spaces and hyphens between them. A run of one space is implied;
// any other run (a hyphen, a space and a hyphen, ...) is one of the separators, written as a letter a, b, c, ...
const PIECE = /[^ -]+|[ -]+/g;
const freq = new Map();
const seps = []; // the separator runs other than one space, in order of first use
for (const { name } of explicit) {
  if (/[\\"~_a-z]/.test(name)) die(`unsafe character in ${name}`);
  const ps = name.match(PIECE);
  if (ps.join("") !== name || /^[ -]|[ -]$/.test(name)) die(`odd spacing in ${name}`);
  for (const p of ps) {
    if (/^[ -]/.test(p)) {
      if (p !== " " && !seps.includes(p)) seps.push(p);
    } else freq.set(p, (freq.get(p) ?? 0) + 1);
  }
}
if (seps.length > 20) die("too many separators");
const words = [...freq.keys()].sort((a, b) => (a < b ? -1 : a > b ? 1 : 0));
if (words.length > 20000) die("too many words for one character each");
const wordId = new Map(words.map((w, i) => [w, i]));
const sepChar = (p) => String.fromCharCode(97 + seps.indexOf(p));
const enc = (name) =>
  name
    .match(PIECE)
    .map((p) =>
      /^[ -]/.test(p)
        ? p === " "
          ? ""
          : sepChar(p)
        : String.fromCharCode(WORD_BASE + wordId.get(p)),
    )
    .join("");
// What the FL word _decode does: a word is a space and the word, a separator is the run and a ~, then the ~ and the
// space after it go.
const dec = (s) =>
  [...s]
    .map((c) =>
      c.charCodeAt(0) >= WORD_BASE
        ? ` ${words[c.charCodeAt(0) - WORD_BASE]}`
        : `${seps[c.charCodeAt(0) - 97]}~`,
    )
    .join("")
    .split("~ ")
    .join("")
    .slice(1);
const nameLines = explicit.map((x) => enc(x.name));
for (let i = 0; i < explicit.length; i++) {
  if (dec(nameLines[i]) !== explicit[i].name) die(`round trip of ${explicit[i].name}`);
}
const blocks = []; // { s, off }
explicit.forEach((x, i) => {
  if (i === 0 || x.cp !== explicit[i - 1].cp + 1) blocks.push({ s: x.cp, off: i });
});

// ---- aliases and Jamo ----
const aliases = lines("NameAliases.txt").map((l) => {
  const [c, a, t] = l.split(";");
  return { cp: parseInt(c, 16), alias: a, type: t };
});
for (const a of aliases) if (/[\\"\n]/.test(a.alias)) die("unsafe alias");
const control = []; // the first "control" alias of each code point
for (const a of aliases) {
  if (a.type === "control" && !control.some((c) => c.cp === a.cp)) control.push(a);
}
const jamo = { L: [], V: [], T: [] };
for (const l of lines("Jamo.txt")) {
  const m = /^([0-9A-F]+);\s*([A-Z]*)\s*#/.exec(l);
  if (!m) die(`Jamo.txt line ${l}`);
  const cp = parseInt(m[1], 16);
  if (cp >= 0x1100 && cp <= 0x1112) jamo.L.push(m[2]);
  else if (cp >= 0x1161 && cp <= 0x1175) jamo.V.push(m[2]);
  else if (cp >= 0x11a8 && cp <= 0x11c2) jamo.T.push(m[2]);
}
if (jamo.L.length !== 19 || jamo.V.length !== 21 || jamo.T.length !== 27)
  die("Jamo.txt: wrong number of jamo");

// ---- scripts ----
const scLong = new Map(); // long name -> short code
const scList = []; // [short, long], in the order of the file
for (const l of lines("PropertyValueAliases.txt")) {
  if (!l.startsWith("sc ")) continue;
  const f = l
    .replace(/#.*$/, "")
    .split(";")
    .map((x) => x.trim());
  scLong.set(f[2], f[1]);
  scList.push([f[1], f[2]]);
}
const rangeOf = (s) => {
  const [a, b] = s.trim().split("..");
  return [parseInt(a, 16), parseInt(b ?? a, 16)];
};
const scItems = lines("Scripts.txt").map((l) => {
  const [r, v] = l.replace(/#.*$/, "").split(";");
  const [s, e] = rangeOf(r);
  const short = scLong.get(v.trim());
  if (short === undefined) die(`unknown script ${v}`);
  return { s, e, v: short };
});
scItems.sort((a, b) => a.s - b.s);
const scRuns = partition(scItems, "Zzzz");
const scxItems = lines("ScriptExtensions.txt").map((l) => {
  const [r, v] = l.replace(/#.*$/, "").split(";");
  const [s, e] = rangeOf(r);
  const codes = v.trim().split(/\s+/);
  for (const c of codes) if (!scList.some((x) => x[0] === c)) die(`unknown script code ${c}`);
  return { s, e, v: codes.join(",") };
});
scxItems.sort((a, b) => a.s - b.s);
const scxRuns = partition(scxItems, "=");

// ---- output ----
const wrap = (list, width = 110) => {
  const ls = [];
  let cur = "";
  for (const t of list) {
    if (cur !== "" && cur.length + 1 + t.length > width) {
      ls.push(cur);
      cur = t;
    } else cur = cur === "" ? t : `${cur} ${t}`;
  }
  if (cur !== "") ls.push(cur);
  return ls.join("\n");
};
// A list of tokens that hold no space, as text split at white space; convert says what to do with each one.
const tokenList = (name, doc, list, convert) =>
  `\\ ${doc}\nMEMO: ${name} ( -- list )\n  "${wrap(list)}" "\\n" split " " join " " split${convert} ;\n`;
const hexList = (name, doc, nums) =>
  tokenList(
    name,
    doc,
    nums.map((n) => n.toString(16)),
    " [ 16 str>int-radix ] map",
  );
const textList = (name, doc, list) => tokenList(name, doc, list, "");
// A list of texts that may hold spaces, one to a line.
const lineList = (name, doc, list) =>
  `\\ ${doc}\nMEMO: ${name} ( -- list )\n  "${list.join("\n")}" "\\n" split ;\n`;

const counts = {
  names: explicit.length,
  words: words.length,
  separators: seps.length,
  blocks: blocks.length,
  algorithmicRanges: alg.length,
  generalCategoryRuns: gcRuns.length,
  scriptRuns: scRuns.length,
  scriptExtensionRuns: scxRuns.length,
  scripts: scList.length,
  aliases: aliases.length,
  controlNames: control.length,
};

let o = `\\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\\ ucd: the Unicode Character Database ${VERSION} tables of the unicode-data pack. GENERATED by scripts/gen-tables.mjs from the
\\ files listed below: do not edit by hand. This vocabulary is internal (the manifest marks it \`internal\`), so its
\\ words are never in the catalogue; the words of ucdlib read them.
\\
\\ Source: the Unicode Character Database, version ${VERSION} (https://www.unicode.org/Public/${VERSION}/ucd/):
\\   UnicodeData.txt  Scripts.txt  ScriptExtensions.txt  PropertyValueAliases.txt  Jamo.txt  NameAliases.txt
\\ Licence: the Unicode License v3 (https://www.unicode.org/license.txt), Copyright (c) 1991-2026 Unicode, Inc.
\\ The full notice is in the NOTICE file of the pack and must stay with any copy of this file.
\\
\\ Encoding. Everything is text in string literals, split when a word is first used (the cache of a MEMO: word keeps
\\ the result).
\\   - Lists of numbers are lower-case hex numbers separated by spaces or line breaks.
\\   - A run table is two parallel lists: the first code point of each run, and its value; a run goes to the next start,
\\     and the last one to U+10FFFF. The runs cover every code point (general category Cn, script Zzzz and the
\\     script-extensions value "=" stand for what the files leave unlisted).
\\   - Names. name-words is the word dictionary: word n is written as the character U+4E00 + n (a CJK unified
\\     ideograph, so the file holds no control or special character). A name is one line of name-text: its words as such
\\     characters, in order, with a space between two words implied. Any other run of spaces and hyphens between two
\\     words (the hyphen of LEFT-TO-RIGHT MARK, the space and hyphen of TIBETAN MARK GTER YIG MGO -UM RNAM BCAD MA) is
\\     one of the separators of name-seps (in the file an underscore stands for a space), written as the letter a, b, ...
\\     of its place there. The names are those that UnicodeData.txt lists one by one, in code point order, in blocks of
\\     consecutive code points: block b starts at code point name-starts[b] with line name-offsets[b]. Names that follow
\\     a rule are not in the lines: alg-starts, alg-ends and alg-stubs give their ranges and the start of the name (the
\\     name is the stub, a hyphen and the code point in upper-case hex, at least 4 digits). Hangul syllable names
\\     (U+AC00 to U+D7A3) are computed from the jamo-* lists.
${Object.entries(counts)
  .map(([k, v]) => `\\ count ${k} ${v}`)
  .join("\n")}
IN: ucd

`;
o += `
\\ The names, one line each, as described in the header of this file.
MEMO: name-text ( -- str )
  "The encoded names, one line each." doc
  "${nameLines.join("\n")}" ;

MEMO: name-lines ( -- list )
  "The encoded names, one string each, in code point order." doc
  name-text "\\n" split ;

MEMO: name-keys ( -- list )
  "The encoded names without their separators, one string each, in the order of name-lines: the keys of a loose search." doc
  name-text${seps.map((_, i) => ` "${String.fromCharCode(97 + i)}" split "" join`).join("")} "\\n" split ;

`;
const doc = (s) => s; // the documentation of each list is its comment; the doc string repeats it for the loader
function withDoc(block) {
  // put the leading comment line into a doc string, as a word of a vocabulary without META: needs one
  const m = /^\\ (.*)\nMEMO: (\S+) \( -- list \)\n/.exec(block);
  if (!m) return block;
  return block.replace(m[0], `${m[0]}  "${doc(m[1]).replace(/"/g, "")}" doc\n`);
}
const parts = [
  tokenList(
    "name-seps",
    "The separators between words of the names other than a single space; the first is the letter a in name-text.",
    seps.map((x) => x.replace(/ /g, "_")),
    ' [ "_" split " " join ] map',
  ),
  textList(
    "name-words",
    "The words of the character names, in alphabetical order: word n is the character U+4E00 + n in name-text.",
    words,
  ),
  hexList(
    "name-starts",
    "The first code point of each block of consecutive named code points.",
    blocks.map((b) => b.s),
  ),
  hexList(
    "name-offsets",
    "The index in name-lines of the first name of each block.",
    blocks.map((b) => b.off),
  ),
  hexList(
    "alg-starts",
    "The first code point of each range of names that follow a rule.",
    alg.map((a) => a.s),
  ),
  hexList(
    "alg-ends",
    "The last code point of each range of names that follow a rule.",
    alg.map((a) => a.e),
  ),
  lineList(
    "alg-stubs",
    "The start of the name in each range: the name is the stub, a hyphen and the code point in hex.",
    alg.map((a) => a.stub),
  ),
  hexList(
    "gc-starts",
    "The first code point of each run of one general category.",
    gcRuns.map((r) => r[0]),
  ),
  textList(
    "gc-values",
    "The general category of each run of gc-starts.",
    gcRuns.map((r) => r[1]),
  ),
  hexList(
    "sc-starts",
    "The first code point of each run of one Script.",
    scRuns.map((r) => r[0]),
  ),
  textList(
    "sc-values",
    "The Script of each run of sc-starts, as its four-letter ISO 15924 code (Zzzz is Unknown).",
    scRuns.map((r) => r[1]),
  ),
  hexList(
    "scx-starts",
    "The first code point of each run of one Script_Extensions value.",
    scxRuns.map((r) => r[0]),
  ),
  textList(
    "scx-values",
    "The Script_Extensions of each run of scx-starts: script codes joined by commas, or = when it is the Script.",
    scxRuns.map((r) => r[1]),
  ),
  textList(
    "script-codes",
    "The ISO 15924 codes of the scripts of PropertyValueAliases.txt.",
    scList.map((x) => x[0]),
  ),
  textList(
    "script-names",
    "The long names of the scripts, in the order of script-codes, as Scripts.txt writes them.",
    scList.map((x) => x[1]),
  ),
  hexList(
    "control-cps",
    "The code points that have a control alias in NameAliases.txt.",
    control.map((c) => c.cp),
  ),
  lineList(
    "control-names",
    "The first control alias of each code point of control-cps.",
    control.map((c) => c.alias),
  ),
  hexList(
    "alias-cps",
    "The code point of each alias of NameAliases.txt.",
    aliases.map((a) => a.cp),
  ),
  lineList(
    "alias-names",
    "The aliases of NameAliases.txt, in the order of the file, of every type.",
    aliases.map((a) => a.alias),
  ),
  textList("jamo-l", "The short names of the leading consonants (U+1100 to U+1112).", jamo.L),
  textList("jamo-v", "The short names of the vowels (U+1161 to U+1175).", jamo.V),
  textList(
    "jamo-t",
    "The short names of the trailing consonants (U+11A8 to U+11C2); the first final, none, is not listed.",
    jamo.T,
  ),
];
o += parts.map(withDoc).join("\n");

// ---- confusables.txt: vocab/ucdconf.fth ----
// A line is `SOURCE ;<tab>TARGET TARGET ... ;<tab>MA<tab># ...`: the source code point and the prototype it maps to.
const confusables = [];
for (const l of lines("confusables.txt")) {
  const m = /^([0-9A-F]{4,6}) ;\t((?:[0-9A-F]{4,6} )+);\tMA\t#/.exec(l);
  if (!m) die(`confusables.txt line ${l}`);
  confusables.push({
    s: parseInt(m[1], 16),
    t: m[2]
      .trim()
      .split(" ")
      .map((x) => parseInt(x, 16)),
  });
}
confusables.sort((a, b) => a.s - b.s);
for (let i = 1; i < confusables.length; i++)
  if (confusables[i].s === confusables[i - 1].s)
    die(`confusables.txt maps ${hex(confusables[i].s)} twice`);
// The ranges of Default_Ignorable_Code_Point: lines `XXXX..YYYY ; Default_Ignorable_Code_Point # ...` of DerivedCoreProperties.txt.
const dicp = [];
for (const l of lines("DerivedCoreProperties.txt")) {
  const m = /^([0-9A-F]{4,6})(?:\.\.([0-9A-F]{4,6}))? *; Default_Ignorable_Code_Point *#/.exec(l);
  if (m) dicp.push([parseInt(m[1], 16), parseInt(m[2] ?? m[1], 16)]);
}
if (dicp.length === 0) die("DerivedCoreProperties.txt has no Default_Ignorable_Code_Point");
for (let i = 1; i < dicp.length; i++)
  if (dicp[i][0] <= dicp[i - 1][1]) die("Default_Ignorable_Code_Point is not in order");
const confLines = confusables.map(
  (c) => `${c.s.toString(16)}>${c.t.map((x) => x.toString(16)).join(" ")}`,
);
const oc = `\\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\\ ucdconf: the confusable-character mappings and the Default_Ignorable_Code_Point ranges of the unicode-data pack. GENERATED
\\ by scripts/gen-tables.mjs from the files listed below: do not edit by hand. This vocabulary is internal (the manifest marks it \`internal\`), so its words are
\\ never in the catalogue; the words of confusable read them.
\\
\\ Source: Unicode Security Mechanisms (UTS #39), data file confusables.txt, version ${VERSION}
\\ (https://www.unicode.org/Public/security/${VERSION}/confusables.txt), and the property Default_Ignorable_Code_Point of the
\\ Unicode Character Database ${VERSION} (https://www.unicode.org/Public/${VERSION}/ucd/DerivedCoreProperties.txt).
\\ Licence: the Unicode License v3 (https://www.unicode.org/license.txt), Copyright (c) 1991-2026 Unicode, Inc.
\\ The full notice is in the NOTICE file of the pack and must stay with any copy of this file.
\\
\\ Encoding. conf-text is one text: a line break, then one line for each source code point of the file in ascending order,
\\ each ended by a line break. A line is the source in lower-case hex, a ">" and the code points of its prototype in
\\ lower-case hex, separated by spaces, so the line of a code point c is found by searching "\\n" + hex(c) + ">". Only
\\ the MA (any-case, multiple-character) table of the file exists in this release, so no table field is kept.
\\ dicp-starts and dicp-ends are the first and the last code point of each range of Default_Ignorable_Code_Point, in lower-case
\\ hex, ascending; the skeleton removes these characters (UTS #39 section 4, step 2).
\\ count mappings ${confLines.length}
\\ count defaultIgnorableRanges ${dicp.length}
IN: ucdconf

\\ The mappings of confusables.txt, as described in the header of this file.
MEMO: conf-text ( -- str )
  "The confusable mappings: a line break, then the lines source>prototype (hex), each ended by a line break." doc
  "
${confLines.join("\n")}
" ;

MEMO: dicp-starts ( -- list )
  "The first code point of each range of Default_Ignorable_Code_Point." doc
  "${dicp.map((r) => r[0].toString(16)).join(" ")}" " " split [ 16 str>int-radix ] map ;

MEMO: dicp-ends ( -- list )
  "The last code point of each range of Default_Ignorable_Code_Point." doc
  "${dicp.map((r) => r[1].toString(16)).join(" ")}" " " split [ 16 str>int-radix ] map ;
`;

if (check) {
  const cur = existsSync(out) ? readFileSync(out, "utf8") : "";
  if (cur !== o) die("vocab/ucd.fth is out of date: run the script");
  const curConf = existsSync(outConf) ? readFileSync(outConf, "utf8") : "";
  if (curConf !== oc) die("vocab/ucdconf.fth is out of date: run the script");
  console.log("vocab/ucd.fth and vocab/ucdconf.fth are up to date");
} else {
  writeFileSync(out, o);
  writeFileSync(outConf, oc);
  console.log(`wrote ${out} (${o.length} UTF-16 units)`, counts);
  console.log(`wrote ${outConf} (${oc.length} UTF-16 units, ${confLines.length} mappings)`);
}
