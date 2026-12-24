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
 * The limits of MATH.md section 10 that belong to `calculus`: the terms of a numeric sum and the unbounded work of the
 * numeric integral. Held elsewhere, in calculus.test, and not repeated:
 *
 *   an integral that does not converge in 200 intervals is E_RANGE
 *       "an integrand that oscillates too fast for 200 intervals is refused with its estimate"
 *   operations that stop at a limit, or run within it, under the limits of an untrusted run    describe "limits"
 *
 * The 200 intervals have no count a test can read, so no integral is pinned at exactly 200.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createPackLoader } from "@forge/packs";
import type { PackManifest, WorkerPackEntry } from "@forge/packs";
import { createNodeProvider } from "@forge/ops/node";
import { createBakerCore, UNTRUSTED_LIMITS } from "@forge/worker";
import type { Baker, BakeOptions, BakeResult } from "@forge/worker";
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
      calculus: entry("calculus", () => import("../src/worker.js")),
    },
  });
const PACKS = ["math", "qty", "symbolic", "calculus"];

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

const textOf = (res: BakeResult): string =>
  res.ok && res.output.kind === "str" ? res.output.text : res.ok ? res.output.kind : res.error.code;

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

/** A summand with no closed form, so it is added term by term. */
const sum = (from: number, to: number) =>
  bake("calculus:summation", "1/(k^2+1)", { var: "k", from: String(from), to: String(to) });

describe("a numeric sum without a closed form, added term by term", () => {
  test("bounds 1000 apart are added term by term", async () => {
    const res = await sum(0, 1000);
    expect(res.ok ? "ok" : res.error.message).toBe("ok");
  });

  test("bounds 1001 apart are refused, and the next run works", async () => {
    const res = await sum(0, 1001);
    expect(!res.ok && res.error.code).toBe("E_RANGE");
    expect(!res.ok && res.error.message).toContain("at most 1000 apart");
    expect(textOf(await sum(1, 2))).toBe("7/10");
  });
});

describe("through the worker core, untrusted", () => {
  const integral = (x: string, to = "10") =>
    bake("calculus:numeric-integral", x, { var: "x", from: "0", to });

  test("a divergent integral ends in E_RANGE inside the step limit, and the next run works", async () => {
    const res = await integral("sin(100*x)");
    expect(!res.ok && res.error.code).toBe("E_RANGE");
    expect(!res.ok && res.error.message).toContain("200 intervals");
    expect(res.stats.vmSteps).toBeLessThan(UNTRUSTED_LIMITS.maxSteps ?? 0);
    expect((await integral("x", "1")).ok).toBe(true);
  });

  test("a small step budget ends the integral with E_LIMIT_STEPS", async () => {
    const res = await bake(
      "calculus:numeric-integral",
      "sin(100*x)",
      { var: "x", from: "0", to: "10" },
      { limits: { maxSteps: 50_000 } },
    );
    expect(!res.ok && res.error.code).toBe("E_LIMIT_STEPS");
  });

  test.each<[string, string, string, Record<string, unknown>]>([
    ["a numeric integral", "calculus:numeric-integral", "sin(30*x)", { to: "10" }],
    ["a term by term sum", "calculus:summation", "1/(k^2+1)", { from: "1", to: "300" }],
  ])("an abort during %s ends the run with E_ABORTED", async (_what, op, x, params) => {
    const { full, total, cut } = await abortHalfWay(op, x, params);
    expect(full.ok ? "ok" : full.error.message).toBe("ok");
    expect(total).toBeGreaterThan(2);
    expect(cut.ok ? "ok" : cut.error.code).toBe("E_ABORTED");
    expect(cut.stats.vmSteps).toBeLessThan(full.stats.vmSteps);
    expect((await integral("x", "1")).ok).toBe(true);
  });
});
