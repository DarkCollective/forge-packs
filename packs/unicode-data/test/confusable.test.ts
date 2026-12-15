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
 * The confusable vocabulary and its data (vocab/ucdconf.fth): the generated table, read as text and decoded in
 * TypeScript apart from the FL words that use it (counts, order, notice, and the lines of confusables.txt that the refs of
 * the vectors cite), and the limits of an untrusted run that the documentation of the ops states. The full table is
 * checked against confusables.txt, which is not committed, by `node scripts/gen-tables.mjs <dir> --check`; the full
 * behaviour of the ops against an independent implementation was checked on a corpus outside the repository (see the
 * `ref` of the vectors).
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createPackLoader } from "@forge/packs";
import type { PackManifest, WorkerPackEntry } from "@forge/packs";
import { createNodeProvider } from "@forge/ops/node";
import { skeletonMap } from "../src/prims/confusable.js";
import { createBakerCore } from "@forge/worker";
import type { Baker, BakeResult } from "@forge/worker";
import { afterAll, beforeAll, describe, expect, test } from "vitest";

const root = fileURLToPath(new URL("..", import.meta.url)).replace(/\/$/, "");
const coreRoot = fileURLToPath(new URL("../../../packages/ops", import.meta.url)).replace(
  /\/$/,
  "",
);
const manifest = JSON.parse(readFileSync(`${root}/manifest.json`, "utf8")) as PackManifest;
const source = readFileSync(`${root}/vocab/ucdconf.fth`, "utf8");

/** The text of the string literal of the MEMO: word conf-text (the one after its doc string). */
function confText(): string {
  const at = source.indexOf("MEMO: conf-text (");
  expect(at).toBeGreaterThan(0);
  const doc = source.indexOf('" doc\n', at) + 6;
  const start = source.indexOf('"', doc) + 1;
  return source.slice(start, source.indexOf('"', start));
}
const lines = confText().split("\n").slice(1, -1); // the text starts and ends with a line break
const table = new Map(
  lines.map((l) => {
    const [s, t] = l.split(">") as [string, string];
    return [parseInt(s, 16), t.split(" ").map((x) => parseInt(x, 16))] as const;
  }),
);

describe("vocab/ucdconf.fth: the confusables of UTS #39 16.0.0", () => {
  test("keeps its source, version and licence notice and fits the FL source limit", () => {
    expect(source.startsWith("\\ Copyright 2026 Darkcollective, LLC.")).toBe(true);
    expect(source).toContain("https://www.unicode.org/Public/security/16.0.0/confusables.txt");
    expect(source).toContain("Unicode License v3");
    expect(source.length).toBeLessThan(1_048_576);
    const notice = readFileSync(`${root}/NOTICE`, "utf8");
    expect(notice).toContain("https://www.unicode.org/Public/security/16.0.0/confusables.txt");
  });

  test("the count of the header is the count of the lines, which are in ascending order of the source", () => {
    const m = /^\\ count mappings (\d+)$/m.exec(source);
    expect(Number(m?.[1])).toBe(lines.length);
    expect(table.size).toBe(lines.length);
    const sources = lines.map((l) => parseInt(l.split(">")[0]!, 16));
    expect(sources).toEqual([...sources].sort((a, b) => a - b));
    for (const l of lines) expect(l).toMatch(/^[0-9a-f]{1,6}>[0-9a-f]{1,6}( [0-9a-f]{1,6})*$/);
    // no line is the start of another: a line is found by "\n" + hex + ">"
    expect(new Set(sources).size).toBe(sources.length);
  });

  test("a sample of lines is what confusables.txt 16.0.0 says (the line numbers are in the refs of the vectors)", () => {
    const cases: [number, number[]][] = [
      [0x0430, [0x61]], // line 1721: CYRILLIC SMALL LETTER A -> LATIN SMALL LETTER A
      [0x0440, [0x70]], // line 3201
      [0x03bf, [0x6f]], // line 2947
      [0x0049, [0x6c]], // LATIN CAPITAL LETTER I -> LATIN SMALL LETTER L
      [0x0031, [0x6c]], // DIGIT ONE -> LATIN SMALL LETTER L
      [0x0030, [0x4f]], // DIGIT ZERO -> LATIN CAPITAL LETTER O
      [0x006d, [0x72, 0x6e]], // line 3372: m -> rn
      [0x2474, [0x28, 0x6c, 0x29]], // line 715: PARENTHESIZED DIGIT ONE -> (l)
      [0x30ab, [0x529b]], // line 7345: KATAKANA KA -> CJK 529B
      [0x3007, [0x4f]], // line 2994: IDEOGRAPHIC NUMBER ZERO -> O
      [0x1d41a, [0x61]], // line 1701: MATHEMATICAL BOLD SMALL A -> a
    ];
    for (const [cp, to] of cases) expect(table.get(cp)).toEqual(to);
    expect(table.has(0x61)).toBe(false); // the Latin a is only a prototype
    expect(table.has(0x301)).toBe(false);
  });

  test("the Default_Ignorable_Code_Point ranges are ascending and are those of DerivedCoreProperties.txt 16.0.0 (a sample)", () => {
    const list = (name: string): number[] => {
      const at = source.indexOf(`MEMO: ${name} (`);
      const start = source.indexOf('"', source.indexOf('" doc\n', at) + 6) + 1;
      return source
        .slice(start, source.indexOf('"', start))
        .split(" ")
        .map((x) => parseInt(x, 16));
    };
    const starts = list("dicp-starts");
    const ends = list("dicp-ends");
    expect(Number(/^\\ count defaultIgnorableRanges (\d+)$/m.exec(source)?.[1])).toBe(
      starts.length,
    );
    expect(ends).toHaveLength(starts.length);
    for (let i = 0; i < starts.length; i++) {
      expect(starts[i]!).toBeLessThanOrEqual(ends[i]!);
      if (i > 0) expect(starts[i]!).toBeGreaterThan(ends[i - 1]!);
    }
    const has = (cp: number): boolean => starts.some((a, i) => a <= cp && cp <= ends[i]!);
    // lines 10583 (00AD), 10591 (200B..200F) and 10597 (FE00..FE0F) of DerivedCoreProperties.txt
    for (const cp of [0xad, 0x200b, 0x200f, 0xfe00, 0xfe0f, 0xe0001]) expect(has(cp)).toBe(true);
    for (const cp of [0x20, 0x61, 0xac, 0x2010, 0xfe10]) expect(has(cp)).toBe(false);
  });
});

describe("src/prims/confusable.ts: the character loop of confusable:skeleton", () => {
  const dicp = (name: string): number[] => {
    const at = source.indexOf(`MEMO: ${name} (`);
    const start = source.indexOf('"', source.indexOf('" doc\n', at) + 6) + 1;
    return source
      .slice(start, source.indexOf('"', start))
      .split(" ")
      .map((x) => parseInt(x, 16));
  };
  const starts = dicp("dicp-starts");
  const ends = dicp("dicp-ends");
  const ranges = starts.map((a, i) => `${a.toString(16)}-${ends[i]!.toString(16)}`).join(" ");
  /** The loop as it was in FL: the ignorable code points dropped, each other one mapped through the table. */
  const reference = (text: string): string =>
    [...text]
      .map((c) => c.codePointAt(0)!)
      .filter((cp) => !starts.some((a, i) => a <= cp && cp <= ends[i]!))
      .map((cp) => String.fromCodePoint(...(table.get(cp) ?? [cp])))
      .join("");

  test("is the table lookup and the removal of the ranges, a character at a time", () => {
    const every = [...table.keys()].map((cp) => String.fromCodePoint(cp)).join("");
    expect(skeletonMap(every, confText(), ranges)).toBe(reference(every));
    const ignorable = starts.map((a, i) => String.fromCodePoint(a, ends[i]!)).join("");
    expect(skeletonMap(ignorable, confText(), ranges)).toBe("");
    for (const t of ["", "hello", "0Il1 O", "раypal", "a\u{1F600}b\u200bc\u00ade", "ǆ\u0301"]) {
      expect(skeletonMap(t, confText(), ranges)).toBe(reference(t));
    }
  });

  test("keeps the characters that no line or range names, and refuses a lone surrogate", () => {
    expect(skeletonMap("xyz\u{10FFFF}", confText(), ranges)).toBe("xyz\u{10FFFF}");
    expect(() => skeletonMap("a\ud800", confText(), ranges)).toThrow(/surrogate/);
  });
});

const entry: WorkerPackEntry = {
  requires: manifest.requires.packs ?? [],
  vocabularies: manifest.vocabularies.map((v) => v.name),
  internalVocabularies: manifest.vocabularies.filter((v) => v.internal === true).map((v) => v.name),
  kinds: [],
  effects: manifest.capabilities.effects,
  load: () => import("../src/worker.js"),
};
const bytes = (s: string): Uint8Array => new TextEncoder().encode(s);
const rep = (unit: string, chars: number): string =>
  [...unit.repeat(Math.ceil(chars / [...unit].length))].slice(0, chars).join("");

describe("the limits of an untrusted run, as the documentation of the ops states them", () => {
  let baker: Baker;
  beforeAll(async () => {
    baker = createBakerCore({
      packLoader: createPackLoader({
        core: createNodeProvider(coreRoot),
        packs: { "unicode-data": entry },
      }),
    });
    await baker.init({ packs: ["unicode-data"] });
  });
  afterAll(async () => {
    await baker.dispose();
  });
  const run = (
    op: string,
    text: string,
    params: Record<string, unknown> = {},
  ): Promise<BakeResult> =>
    baker.bake({ forge: 1, steps: [{ kind: "op", op, params }] }, bytes(text), {});

  // The limits of an untrusted run are 5,000,000 VM steps and 10 s (packages/worker/src/types.ts). The time is not asserted:
  // it depends on the load of the machine. The steps are the same on every run, and the character loop is a primitive,
  // so a text of 64 KiB costs a few hundred steps and a few milliseconds.
  test("skeleton fits 64 KiB of ASCII text and of non-ASCII text, in a few steps", async () => {
    const r = await run("confusable:skeleton", rep("hello world 0Il1 ", 65536));
    expect(r).toMatchObject({ ok: true });
    expect(r.ok && r.stats.vmSteps).toBeLessThan(5_000);
    const r2 = await run("confusable:skeleton", rep("привет мир ", 65536));
    expect(r2).toMatchObject({ ok: true });
    expect(r2.ok && r2.stats.vmSteps).toBeLessThan(5_000);
  }, 120_000);

  test("confusable? fits 64 KiB of each text, in a few steps", async () => {
    const t = rep("раypal hello 0Il1 ", 65536);
    const r = await run("confusable:confusable?", t, {
      other: t.replace("ра", "pa"),
    });
    expect(r).toMatchObject({ ok: true });
    expect(r.ok && r.stats.vmSteps).toBeLessThan(5_000);
  }, 120_000);

  test("detect fits 3000 characters in which every other character is listed", async () => {
    const r = await run("confusable:detect", rep("aо", 3000));
    expect(r).toMatchObject({ ok: true });
    const r2 = await run("confusable:detect", rep("аеорсхуοуx", 3000));
    expect(r2).toMatchObject({ ok: true });
  }, 120_000);

  test("mixed-script fits 5000 characters of non-ASCII text", async () => {
    const r = await run("confusable:mixed-script", rep("привет мир ", 5000));
    expect(r).toMatchObject({ ok: true });
  }, 120_000);

  test("a text too long for the step limit is E_LIMIT_STEPS", async () => {
    const r = await run("confusable:mixed-script", rep("привет мир ", 8000));
    expect(r).toMatchObject({ ok: false, error: { code: "E_LIMIT_STEPS" } });
  }, 120_000);
});
