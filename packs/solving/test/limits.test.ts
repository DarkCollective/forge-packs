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
 * The limits of MATH.md section 10 that belong to `solving`: the sweeps of `roots` and the steps of `root`. They are
 * the ranges of the ops' parameters; the words `solve:roots` and `solve:root` take any count, under the step budget.
 * Held elsewhere, in solving.test (describe "limits"), and not repeated: the caps on degree, text, coefficients,
 * unknowns and equations; every op under the limits of an untrusted run; a step limit ending `roots`.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createPackLoader } from "@forge/packs";
import type { PackManifest, WorkerPackEntry } from "@forge/packs";
import { createNodeProvider } from "@forge/ops/node";
import { createBakerCore } from "@forge/worker";
import type { Baker, BakeOptions } from "@forge/worker";
import { afterAll, beforeAll, describe, expect, test, vi } from "vitest";

/** The registry entry of a pack as the generator writes it. */
function entry(pack: string, load: WorkerPackEntry["load"]): WorkerPackEntry {
  const path = fileURLToPath(new URL(`../../${pack}/manifest.json`, import.meta.url));
  const m = JSON.parse(readFileSync(path, "utf8")) as PackManifest;
  return {
    requires: m.requires.packs ?? [],
    vocabularies: m.vocabularies.map((v) => v.name),
    kinds: (m.kinds ?? []).map((k) => k.name),
    effects: m.capabilities.effects,
    conversions: m.conversions ?? [],
    load,
  };
}

const loader = () =>
  createPackLoader({
    core: createNodeProvider(fileURLToPath(new URL("../../../packages/ops", import.meta.url))),
    packs: {
      math: entry("math", () => import("@forge/pack-math/worker")),
      qty: entry("qty", () => import("@forge/pack-qty/worker")),
      symbolic: entry("symbolic", () => import("@forge/pack-symbolic/worker")),
      solving: entry("solving", () => import("../src/worker.js")),
    },
  });
const PACKS = ["math", "qty", "symbolic", "solving"];

let baker: Baker;

beforeAll(async () => {
  baker = createBakerCore({ packLoader: loader() });
  await baker.init({ packs: PACKS });
}, 60_000);

afterAll(async () => {
  await baker?.dispose();
});

const bake = (op: string, input: string, params: Record<string, unknown>, o: BakeOptions = {}) =>
  baker.bake({ forge: 1, steps: [{ kind: "op", op, params }] }, new TextEncoder().encode(input), o);

/**
 * An abort that arrives while the op is running. The shared flag is read by the VM every 1024 steps; it is made to read
 * as set from half way through the reads of a full run, so the run stops at the same place on every machine.
 */
async function abortHalfWay(op: string, input: string, params: Record<string, unknown>) {
  const flag = new Int32Array(1);
  const load = Atomics.load.bind(Atomics);
  let after = Infinity;
  let polls = 0;
  vi.spyOn(Atomics, "load").mockImplementation(((array: Int32Array, index: number) => {
    if (array !== flag) return load(array, index);
    return ++polls < after ? 0 : 1;
  }) as typeof Atomics.load);
  const full = await bake(op, input, params, { abortFlag: flag });
  const total = polls;
  [polls, after] = [0, Math.ceil(total / 2)];
  const cut = await bake(op, input, params, { abortFlag: flag });
  vi.restoreAllMocks();
  return { full, total, cut };
}

const roots = (x: string, sweeps: number, o: BakeOptions = {}) =>
  bake("solving:roots", x, { var: "x", sweeps }, o);
const root = (x: string, steps: number, o: BakeOptions = {}, lo = "0", hi = "2") =>
  bake("solving:root", x, { var: "x", lo, hi, steps }, o);

describe.each([
  ["solving:roots", 500, (n: number) => roots("x^2-2", n)],
  ["solving:root", 200, (n: number) => root("x^2-2", n)],
])("%s: at most %i iterations", (_op, max, run) => {
  test("the largest count is taken, one more makes an invalid pipeline", async () => {
    expect((await run(max)).ok).toBe(true);
    const over = await run(max + 1);
    expect(!over.ok && over.error.code).toBe("E_RECIPE_INVALID");
    expect(!over.ok && JSON.stringify(over.error)).toContain(`[1..${max}]`);
    expect((await run(max)).ok).toBe(true);
  });
});

describe("through the worker core, untrusted", () => {
  test("roots that do not converge in the sweeps given are E_RANGE", async () => {
    const res = await roots("x^12-x-1", 1);
    expect(!res.ok && res.error.code).toBe("E_RANGE");
    expect(!res.ok && res.error.message).toContain("did not converge in 1 sweeps");
  });

  test("a root not found in the steps given is E_RANGE", async () => {
    const res = await root("x^3-2", 2, {}, "0", "1000000");
    expect(!res.ok && res.error.code).toBe("E_RANGE");
    expect(!res.ok && res.error.message).toContain("did not converge in 2 steps");
    expect((await root("x^2-2", 200)).ok).toBe(true);
  });

  test("a small step budget ends both with E_LIMIT_STEPS", async () => {
    const limits = { maxSteps: 2_000 };
    const a = await roots("x^32-x-1", 500, { limits });
    const b = await root("x^2-2", 200, { limits });
    expect(!a.ok && a.error.code).toBe("E_LIMIT_STEPS");
    expect(!b.ok && b.error.code).toBe("E_LIMIT_STEPS");
  });

  test.each<[string, string, string, Record<string, unknown>]>([
    ["roots", "solving:roots", "x^32-x-1", { var: "x" }],
    ["root", "solving:root", "x^2-2", { var: "x", lo: "0", hi: "2" }],
  ])("an abort during %s ends the run with E_ABORTED", async (_what, op, x, params) => {
    const { full, total, cut } = await abortHalfWay(op, x, params);
    expect(full.ok ? "ok" : full.error.message).toBe("ok");
    expect(total).toBeGreaterThan(2);
    expect(cut.ok ? "ok" : cut.error.code).toBe("E_ABORTED");
    expect(cut.stats.vmSteps).toBeLessThan(full.stats.vmSteps);
    expect((await root("x^2-2", 200)).ok).toBe(true);
  });
});
