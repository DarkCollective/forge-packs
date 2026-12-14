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
 * Every code point through codepoint:inspect, against an independent reading of the Unicode Character Database files
 * (not committed), when UCD_DIR names a directory that holds the six files of scripts/gen-tables.mjs:
 *
 *   UCD_DIR=/path/to/ucd16 npx vitest run --project pack-unicode-data test/ucd-full.test.ts
 *
 * It checks the name, general category, script, character cell and encodings of all 1,112,064 scalar values (about
 * 3.5 minutes). Skipped without UCD_DIR. Run it when the tables are regenerated for a new Unicode version.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createPackLoader } from "@forge/packs";
import type { WorkerPackEntry } from "@forge/packs";
import { createNodeProvider } from "@forge/ops/node";
import { createBakerCore } from "@forge/worker";
import { describe, expect, test } from "vitest";

const dir = process.env.UCD_DIR;
const coreRoot = fileURLToPath(new URL("../../../packages/ops", import.meta.url)).replace(
  /\/$/,
  "",
);
const entry: WorkerPackEntry = {
  requires: [],
  vocabularies: ["codepoint", "ucd", "ucdlib"],
  internalVocabularies: ["ucd", "ucdlib"],
  kinds: [],
  effects: [],
  load: () => import("../src/worker.js"),
};

const hex = (n: number, w = 4): string => n.toString(16).toUpperCase().padStart(w, "0");

describe.skipIf(dir === undefined)("every code point against the UCD files", () => {
  test("names, categories, scripts, cells and encodings", async () => {
    const lines = (f: string): string[] =>
      readFileSync(`${dir}/${f}`, "utf8")
        .split("\n")
        .filter((l) => l !== "" && !l.startsWith("#"));
    const gcOf = new Array<string>(0x110000).fill("Cn");
    const names = new Map<number, string>();
    const ranges: [number, number, string][] = [];
    const rows = lines("UnicodeData.txt").map((l) => l.split(";"));
    for (let i = 0; i < rows.length; i++) {
      const cp = parseInt(rows[i]![0]!, 16);
      if (rows[i]![1]!.endsWith(", First>")) {
        const e = parseInt(rows[++i]![0]!, 16);
        for (let c = cp; c <= e; c++) gcOf[c] = rows[i]![2]!;
        ranges.push([cp, e, rows[i - 1]![1]!.slice(1, -8)]);
      } else {
        gcOf[cp] = rows[i]![2]!;
        names.set(cp, rows[i]![1]!);
      }
    }
    const control = new Map<number, string>();
    for (const l of lines("NameAliases.txt")) {
      const [c, a, t] = l.split(";");
      if (t === "control" && !control.has(parseInt(c!, 16))) control.set(parseInt(c!, 16), a!);
    }
    const script = new Array<string>(0x110000).fill("Unknown");
    for (const l of lines("Scripts.txt")) {
      const [r, v] = l.replace(/#.*/, "").split(";");
      const [a, b] = r!.trim().split("..");
      for (let c = parseInt(a!, 16); c <= parseInt(b ?? a!, 16); c++) script[c] = v!.trim();
    }
    const jamo: string[][] = [[], [], []];
    for (const l of lines("Jamo.txt")) {
      const m = /^([0-9A-F]+);\s*([A-Z]*)\s*#/.exec(l)!;
      const c = parseInt(m[1]!, 16);
      if (c >= 0x1100 && c <= 0x1112) jamo[0]!.push(m[2]!);
      else if (c >= 0x1161 && c <= 0x1175) jamo[1]!.push(m[2]!);
      else if (c >= 0x11a8 && c <= 0x11c2) jamo[2]!.push(m[2]!);
    }
    const nameOf = (c: number): string => {
      const listed = names.get(c);
      if (listed !== undefined && listed !== "<control>") return listed;
      const r = ranges.find(([a, b]) => c >= a && c <= b);
      if (r !== undefined) {
        const s = c - 0xac00;
        if (r[2] === "Hangul Syllable") {
          return `HANGUL SYLLABLE ${jamo[0]![Math.floor(s / 588)]}${jamo[1]![Math.floor((s % 588) / 28)]}${s % 28 === 0 ? "" : jamo[2]![(s % 28) - 1]}`;
        }
        if (r[2].startsWith("CJK Ideograph")) return `CJK UNIFIED IDEOGRAPH-${hex(c)}`;
        if (r[2].startsWith("Tangut Ideograph")) return `TANGUT IDEOGRAPH-${hex(c)}`;
        return r[2].includes("Private Use") ? "<private-use>" : "<surrogate>";
      }
      if (gcOf[c] === "Cc") return control.get(c) ?? "<control>";
      if ((c >= 0xfdd0 && c <= 0xfdef) || (c & 0xfffe) === 0xfffe) return "<noncharacter>";
      return "<unassigned>";
    };
    const glyph = (c: number, g: string): string => {
      if (c < 32) return String.fromCodePoint(0x2400 + c);
      if (c === 127) return "\u2421";
      if (["Cc", "Cs", "Co", "Cn"].includes(g)) return "\ufffd";
      return ["Mn", "Mc", "Me"].includes(g)
        ? `\u25cc${String.fromCodePoint(c)}`
        : String.fromCodePoint(c);
    };
    const utf8 = (c: number): string =>
      [...Buffer.from(String.fromCodePoint(c), "utf8")].map((b) => hex(b, 2)).join(" ");
    const utf16 = (c: number): string => {
      const s = String.fromCodePoint(c);
      return [...Array(s.length).keys()].map((i) => hex(s.charCodeAt(i))).join(" ");
    };

    const baker = createBakerCore({
      packLoader: createPackLoader({
        core: createNodeProvider(coreRoot),
        packs: { "unicode-data": entry },
      }),
    });
    await baker.init({ packs: ["unicode-data"] });
    const recipe = {
      forge: 1,
      steps: [
        { kind: "op" as const, op: "codepoint:inspect", params: {} },
        { kind: "op" as const, op: "table:to-json", params: { indent: 0 } },
      ],
    };
    const mismatches: string[] = [];
    const chunk = 2000;
    for (let start = 0; start < 0x110000; start += chunk) {
      const cps: number[] = [];
      for (let c = start; c < Math.min(start + chunk, 0x110000); c++) {
        if (c < 0xd800 || c > 0xdfff) cps.push(c);
      }
      if (cps.length === 0) continue;
      const r = await baker.bake(recipe, new TextEncoder().encode(String.fromCodePoint(...cps)), {
        trust: "trusted",
      });
      if (!r.ok) throw new Error(`bake at U+${hex(start)}: ${JSON.stringify(r.error)}`);
      const out = r.output as { text: string };
      const got = JSON.parse(out.text) as Record<string, string>[];
      expect(got).toHaveLength(cps.length);
      got.forEach((row, i) => {
        const c = cps[i]!;
        const g = gcOf[c]!;
        const want = [`U+${hex(c)}`, glyph(c, g), nameOf(c), g, script[c]!, utf8(c), utf16(c)];
        const have = [row.cp, row.char, row.name, row.gc, row.script, row.utf8, row.utf16];
        if (want.join("\u0001") !== have.join("\u0001")) {
          mismatches.push(`U+${hex(c)}: ${JSON.stringify(have)} <> ${JSON.stringify(want)}`);
        }
      });
    }
    await baker.dispose();
    expect(mismatches.slice(0, 10)).toEqual([]);
  }, 900_000);
});
