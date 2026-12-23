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
 * The proof of work package M5.4 (MATH.md section 12): vocab/finance.fth, the whole of the pack's FL, loads unchanged as
 * an untrusted user unit (no manifest, no pack wrapper) and as the pack, and every vector gives the same answer in both
 * under UNTRUSTED_LIMITS.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createBakerCore } from "@forge/worker";
import type { Baker, OpTestVector } from "@forge/worker";
import { beforeAll, describe, expect, test } from "vitest";
import { APPROX, KERNEL, loader, outcome, source } from "./helpers/run.js";

const root = fileURLToPath(new URL("..", import.meta.url)).replace(/\/$/, "");
const vectors = JSON.parse(
  readFileSync(`${root}/vocab/finance.test.json`, "utf8"),
) as OpTestVector[];

let asUnit: Baker;
let asPack: Baker;

beforeAll(async () => {
  asUnit = createBakerCore({ packLoader: loader(false) });
  await asUnit.init({ packs: KERNEL, units: [{ name: "finance.fth", source }] });
  asPack = createBakerCore({ packLoader: loader(true) });
  await asPack.init({ packs: [...KERNEL, "finance"] });
}, 120_000);

const want = (v: OpTestVector): string => {
  const e = v.expect as { error?: string; value?: string };
  return e.error ?? e.value ?? "";
};

describe("the same source as an untrusted unit and as a pack", () => {
  test("every vector gives the expected and the same result under the untrusted limits", async () => {
    const wrong: string[] = [];
    for (const v of vectors) {
      const run = (b: Baker) => outcome(b, v.op, v.input.value, v.params as Record<string, string>);
      const [unit, pack] = [await run(asUnit), await run(asPack)];
      expect(unit, `${v.op} ${v.name}`).toEqual(pack);
      const got = unit.ok ? unit.text : unit.code;
      if (got !== want(v)) wrong.push(`${v.op} ${v.name}: ${got}`);
    }
    expect(wrong).toEqual([]);
    expect(vectors.length).toBeGreaterThan(150);
  }, 120_000);

  test("approximate results are the same too", async () => {
    for (const [op, input, params] of APPROX) {
      const run = (b: Baker) => outcome(b, op, input, params, true);
      const [unit, pack] = [await run(asUnit), await run(asPack)];
      expect(unit, `${op} ${input}`).toEqual(pack);
      expect(unit.ok && unit.text, `${op} ${input}`).toContain("~");
    }
  }, 120_000);

  test("the source needs the symbolic pack: finance:lib is read from text by symlib", async () => {
    const bare = createBakerCore({ packLoader: loader(false) });
    await expect(
      bare.init({ packs: ["math"], units: [{ name: "finance.fth", source }] }),
    ).rejects.toThrow(/symlib/);
  });

  test("the source declares and binds nothing that needs a manifest", () => {
    const code = source.replace(/\\ .*$/gm, "").replace(/"[^"]*"/g, '""');
    expect(code).not.toMatch(/\b(PRIMITIVE|KIND)\b/);
    expect(code).not.toMatch(/\b(rat|math|finance):_/);
    expect(code).not.toMatch(/\b(symlib|sym):_/);
  });
});
