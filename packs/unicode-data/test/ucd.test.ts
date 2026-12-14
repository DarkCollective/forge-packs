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
 * The generated tables (vocab/ucd.fth), read as text and decoded in TypeScript, apart from the FL words that use them:
 * the counts in the header of the file agree with the data, the runs are ordered and cover the code points, the file
 * keeps its source and licence notice, stays within the FL source limit, and a sample of rows is what the pinned
 * Unicode Character Database 16.0.0 says (the lines of UnicodeData.txt, Scripts.txt and Jamo.txt are in the refs).
 * The full file is checked against the UCD files, which are not committed, by `node scripts/gen-tables.mjs <dir> --check`.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { describe, expect, test } from "vitest";

const root = fileURLToPath(new URL("..", import.meta.url)).replace(/\/$/, "");
const source = readFileSync(`${root}/vocab/ucd.fth`, "utf8");

/** The text of the string literal that the MEMO: word `name` starts with (the last literal before `;` or `split`). */
function literal(name: string): string {
  const at = source.indexOf(`MEMO: ${name} (`);
  expect(at).toBeGreaterThan(0);
  const rest = source.slice(at);
  const docEnd = rest.includes('" doc\n') ? rest.indexOf('" doc\n') + 6 : 0;
  const start = rest.indexOf('"', docEnd) + 1;
  const end = rest.indexOf('"', start);
  return rest.slice(start, end);
}
const tokens = (name: string): string[] => literal(name).split(/[\n ]/);
const hexes = (name: string): number[] => tokens(name).map((t) => parseInt(t, 16));
const count = (key: string): number => {
  const m = new RegExp(`^\\\\ count ${key} (\\d+)$`, "m").exec(source);
  if (m === null) throw new Error(`no count ${key}`);
  return Number(m[1]);
};

/** The last index whose element is at most v. */
const lastLe = (xs: number[], v: number): number => {
  let lo = 0;
  let hi = xs.length - 1;
  let res = -1;
  while (lo <= hi) {
    const mid = (lo + hi) >> 1;
    if (xs[mid]! <= v) {
      res = mid;
      lo = mid + 1;
    } else hi = mid - 1;
  }
  return res;
};

const words = tokens("name-words");
const seps = tokens("name-seps").map((s) => s.replace(/_/g, " "));
const lines = literal("name-text").split("\n");
const decode = (line: string): string =>
  [...line]
    .map((c) =>
      c.charCodeAt(0) >= 0x4e00
        ? ` ${words[c.charCodeAt(0) - 0x4e00]}`
        : `${seps[c.charCodeAt(0) - 97]}~`,
    )
    .join("")
    .split("~ ")
    .join("")
    .slice(1);
const nameStarts = hexes("name-starts");
const nameOffsets = hexes("name-offsets");
const nameOf = (cp: number): string | undefined => {
  const b = lastLe(nameStarts, cp);
  if (b < 0) return undefined;
  const i = nameOffsets[b]! + cp - nameStarts[b]!;
  const end = b + 1 < nameOffsets.length ? nameOffsets[b + 1]! : lines.length;
  return i < end ? decode(lines[i]!) : undefined;
};

describe("vocab/ucd.fth: the Unicode 16.0.0 tables", () => {
  test("keeps its source, version and licence notice and fits the FL source limit", () => {
    expect(source.startsWith("\\ Copyright 2026 Darkcollective, LLC.")).toBe(true);
    expect(source).toContain("https://www.unicode.org/Public/16.0.0/ucd/");
    expect(source).toContain("Unicode License v3");
    for (const f of [
      "UnicodeData.txt",
      "Scripts.txt",
      "ScriptExtensions.txt",
      "PropertyValueAliases.txt",
      "Jamo.txt",
      "NameAliases.txt",
    ]) {
      expect(source).toContain(f);
    }
    expect(source.length).toBeLessThan(1_048_576); // limits.maxSourceChars, in UTF-16 units
    const notice = readFileSync(`${root}/NOTICE`, "utf8");
    expect(notice).toContain("UNICODE LICENSE V3");
    expect(notice).toContain("16.0.0");
  });

  test("the counts of the header are the counts of the data", () => {
    expect(lines).toHaveLength(count("names"));
    expect(words).toHaveLength(count("words"));
    expect(seps).toHaveLength(count("separators"));
    expect(nameStarts).toHaveLength(count("blocks"));
    expect(nameOffsets).toHaveLength(count("blocks"));
    expect(tokens("alg-starts")).toHaveLength(count("algorithmicRanges"));
    expect(tokens("alg-ends")).toHaveLength(count("algorithmicRanges"));
    expect(literal("alg-stubs").split("\n")).toHaveLength(count("algorithmicRanges"));
    expect(tokens("gc-starts")).toHaveLength(count("generalCategoryRuns"));
    expect(tokens("gc-values")).toHaveLength(count("generalCategoryRuns"));
    expect(tokens("sc-starts")).toHaveLength(count("scriptRuns"));
    expect(tokens("sc-values")).toHaveLength(count("scriptRuns"));
    expect(tokens("scx-starts")).toHaveLength(count("scriptExtensionRuns"));
    expect(tokens("scx-values")).toHaveLength(count("scriptExtensionRuns"));
    expect(tokens("script-codes")).toHaveLength(count("scripts"));
    expect(tokens("script-names")).toHaveLength(count("scripts"));
    expect(tokens("control-cps")).toHaveLength(count("controlNames"));
    expect(literal("control-names").split("\n")).toHaveLength(count("controlNames"));
    expect(tokens("alias-cps")).toHaveLength(count("aliases"));
    expect(literal("alias-names").split("\n")).toHaveLength(count("aliases"));
    expect([tokens("jamo-l").length, tokens("jamo-v").length, tokens("jamo-t").length]).toEqual([
      19, 21, 27,
    ]);
  });

  test("the runs are in order, start at U+0000 and end below U+110000", () => {
    for (const name of [
      "gc-starts",
      "sc-starts",
      "scx-starts",
      "alg-starts",
      "name-starts",
      "name-offsets",
    ]) {
      const xs = hexes(name);
      expect(xs.every((x, i) => i === 0 || x > xs[i - 1]!)).toBe(true);
      expect(xs.every((x) => x <= 0x10ffff)).toBe(true);
    }
    for (const name of ["gc-starts", "sc-starts", "scx-starts"]) expect(hexes(name)[0]).toBe(0);
    const starts = hexes("alg-starts");
    const ends = hexes("alg-ends");
    expect(starts.every((s, i) => s <= ends[i]! && (i === 0 || s > ends[i - 1]!))).toBe(true);
    expect(new Set(tokens("script-codes")).size).toBe(count("scripts"));
    for (const v of tokens("sc-values")) expect(tokens("script-codes")).toContain(v);
    let top = 0;
    for (const c of literal("name-text"))
      if (c >= "\u4e00") top = Math.max(top, c.charCodeAt(0) - 0x4e00);
    expect(top).toBe(words.length - 1); // every word is used
  });

  test("a sample of names, from UnicodeData.txt 16.0.0", () => {
    expect(nameOf(0x20)).toBe("SPACE"); // line 33
    expect(nameOf(0x41)).toBe("LATIN CAPITAL LETTER A"); // line 66
    expect(nameOf(0xe9)).toBe("LATIN SMALL LETTER E WITH ACUTE"); // line 234
    expect(nameOf(0x200e)).toBe("LEFT-TO-RIGHT MARK"); // line 7376
    expect(nameOf(0x0f02)).toBe("TIBETAN MARK GTER YIG MGO -UM RNAM BCAD MA"); // line 3361
    expect(nameOf(0x1180)).toBe("HANGUL JUNGSEONG O-E"); // line 3946
    expect(nameOf(0x1f600)).toBe("GRINNING FACE"); // line 37866
    // No listed name: controls (<control>), unassigned, the ranges that follow a rule.
    expect(nameOf(0x0)).toBeUndefined();
    expect(nameOf(0x378)).toBeUndefined();
    expect(nameOf(0x4e00)).toBeUndefined();
    expect(nameOf(0xac00)).toBeUndefined();
    expect(nameOf(0xe000)).toBeUndefined();
  });

  test("the names that follow a rule", () => {
    const starts = hexes("alg-starts");
    const ends = hexes("alg-ends");
    const stubs = literal("alg-stubs").split("\n");
    const at = (cp: number): string | undefined => {
      const a = lastLe(starts, cp);
      return a >= 0 && cp <= ends[a]! ? stubs[a] : undefined;
    };
    expect(at(0x4e00)).toBe("CJK UNIFIED IDEOGRAPH"); // lines 12317-12318, 4E00..9FFF
    expect(at(0x9fff)).toBe("CJK UNIFIED IDEOGRAPH");
    expect(at(0xa000)).toBeUndefined();
    expect(at(0x17000)).toBe("TANGUT IDEOGRAPH"); // lines 30283-30284
    expect(at(0xf900)).toBe("CJK COMPATIBILITY IDEOGRAPH"); // line 15283
    expect(at(0x1b170)).toBe("NUSHU CHARACTER"); // line 31839
    expect(at(0xac00)).toBeUndefined(); // Hangul syllables are computed from the jamo
  });

  test("a sample of general categories and scripts", () => {
    const gcStarts = hexes("gc-starts");
    const gcValues = tokens("gc-values");
    const gc = (cp: number): string => gcValues[lastLe(gcStarts, cp)]!;
    expect([0x0, 0x20, 0x41, 0x61, 0x301, 0x378, 0xe000, 0xffff, 0x1f600].map(gc)).toEqual([
      "Cc", // line 1
      "Zs", // line 33
      "Lu", // line 66
      "Ll",
      "Mn", // line 770
      "Cn", // no row
      "Co", // line 15281
      "Cn",
      "So", // line 37866
    ]);
    expect(gc(0xd800)).toBe("Cs"); // line 15275
    const scStarts = hexes("sc-starts");
    const scValues = tokens("sc-values");
    const sc = (cp: number): string => scValues[lastLe(scStarts, cp)]!;
    expect([0x20, 0x41, 0x301, 0x4e00, 0xd55c, 0x17000, 0x378, 0xffff].map(sc)).toEqual([
      "Zyyy", // Scripts.txt line 28
      "Latn", // line 640
      "Zinh", // line 1643
      "Hani", // line 1591
      "Hang", // line 1404
      "Tang", // line 2759
      "Zzzz", // not listed: Unknown
      "Zzzz",
    ]);
    const codes = tokens("script-codes");
    const names = tokens("script-names");
    expect(names[codes.indexOf("Latn")]).toBe("Latin");
    expect(names[codes.indexOf("Zzzz")]).toBe("Unknown");
    expect(names[codes.indexOf("Zyyy")]).toBe("Common");
    // Script_Extensions.txt line 36: U+0301 is used in these scripts.
    const scx = tokens("scx-values")[lastLe(hexes("scx-starts"), 0x301)]!;
    expect(scx).toBe("Cher,Cyrl,Grek,Latn,Osge,Sunu,Tale,Todr");
  });

  test("the jamo short names and the control aliases", () => {
    expect(tokens("jamo-l")[0]).toBe("G"); // Jamo.txt line 26
    expect(tokens("jamo-l")[11]).toBe(""); // line 37: the silent initial U+110B has no short name
    expect(tokens("jamo-l")[18]).toBe("H"); // line 44
    expect(tokens("jamo-v")[0]).toBe("A"); // line 45
    expect(tokens("jamo-t")[3]).toBe("N"); // line 69: U+11AB is the 4th of the finals from U+11A8
    const cps = hexes("control-cps");
    const names = literal("control-names").split("\n");
    expect(names[cps.indexOf(0x0)]).toBe("NULL"); // NameAliases.txt line 72
    expect(names[cps.indexOf(0xa)]).toBe("LINE FEED"); // line 100
    expect(cps).not.toContain(0x80); // line 171 is a figment, not a control alias
    expect(cps).toContain(0x7f); // line 157
  });
});
