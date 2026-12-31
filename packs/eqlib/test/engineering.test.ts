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
 * The functions of `engineering` against values made another way: the equation of Colebrook by its residual, the factor z
 * by the table that the R package zFactor prints for the same equation of state, and the share of the radiation by an
 * integration of Planck's law with Simpson's rule.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createPackLoader } from "@forge/packs";
import type { PackManifest, WorkerPackEntry } from "@forge/packs";
import { assembleRuntime } from "@forge/ops";
import { createNodeProvider } from "@forge/ops/node";
import type { ForgeRuntime, Value } from "@forge/lang";
import { beforeAll, describe, expect, test } from "vitest";

const here = (path: string): string => fileURLToPath(new URL(path, import.meta.url));
const manifest = (id: string): PackManifest =>
  JSON.parse(readFileSync(here(`../../${id}/manifest.json`), "utf8")) as PackManifest;
const entry = (m: PackManifest, load: WorkerPackEntry["load"]): WorkerPackEntry => ({
  requires: m.requires.packs ?? [],
  vocabularies: m.vocabularies.map((v) => v.name),
  kinds: (m.kinds ?? []).map((k) => k.name),
  effects: m.capabilities.effects,
  load,
});

let rt: ForgeRuntime;

beforeAll(async () => {
  const loader = createPackLoader({
    core: createNodeProvider(here("../../../packages/ops").replace(/\/$/, "")),
    packs: {
      math: entry(manifest("math"), () => import("@forge/pack-math/worker")),
      qty: entry(manifest("qty"), () => import("@forge/pack-qty/worker")),
      symbolic: entry(manifest("symbolic"), () => import("@forge/pack-symbolic/worker")),
      solving: entry(manifest("solving"), () => import("@forge/pack-solving/worker")),
      constants: entry(manifest("constants"), () => import("@forge/pack-constants/worker")),
      eqlib: entry(manifest("eqlib"), () => import("../src/worker.js")),
    },
  });
  rt = assembleRuntime(
    await loader.loadBundle("all", ["math", "qty", "symbolic", "solving", "constants", "eqlib"]),
  );
}, 60_000);

const op = async (name: string, ...args: string[]): Promise<string> => {
  const r = await rt.run(`${args.map((a) => JSON.stringify(a)).join(" ")} engineering:${name}`);
  if (!r.ok) return r.error.code;
  return String((r.stack[0] as Value & { v: unknown }).v);
};

describe("pipe-friction", () => {
  test("solves the equation of Colebrook over its whole range", async () => {
    for (const re of [2300, 4000, 1e5, 1e8, 1e12]) {
      for (const e of [0, 1e-6, 1e-3, 0.05]) {
        const f = Number(await op("pipe-friction", String(re), String(e), "darcy"));
        const side = -2 * Math.log10(e / 3.7 + 2.51 / (re * Math.sqrt(f)));
        expect(1 / Math.sqrt(f) / side, `${re} ${e}`).toBeCloseTo(1, 12);
        expect(4 * Number(await op("pipe-friction", String(re), String(e), "fanning"))).toBeCloseTo(
          f,
          14,
        );
      }
    }
  });

  test("is 64/Re where the flow is laminar", async () => {
    expect(Number(await op("pipe-friction", "2299", "0.05", "darcy"))).toBeCloseTo(64 / 2299, 14);
  });
});

describe("gas-compressibility", () => {
  test("agrees with zFactor", async () => {
    const z = [0.9824731, 0.9551087, 0.9400752, 0.9385273, 0.9497137, 0.9715388, 1.001556];
    for (const [i, want] of z.entries())
      expect(Number(await op("gas-compressibility", "2", String(i + 0.5)))).toBeCloseTo(want, 6);
    expect(Number(await op("gas-compressibility", "1.1", "1.5"))).toBeCloseTo(0.4463987, 6);
  });

  test("reaches the four corners of the range, and nothing past them", async () => {
    for (const t of ["1.05", "3"])
      for (const p of ["0", "30"]) expect(await op("gas-compressibility", t, p)).toMatch(/^\d/);
    expect(await op("gas-compressibility", "1.049", "1")).toBe("E_RANGE");
    expect(await op("gas-compressibility", "3.01", "1")).toBe("E_RANGE");
    expect(await op("gas-compressibility", "2", "30.1")).toBe("E_RANGE");
    expect(await op("gas-compressibility", "2", "-1")).toBe("E_RANGE");
  });
});

/** The share of the radiation up to a wavelength times temperature of `lt` metre kelvins. */
function planck(lt: number): number {
  const x = 0.014387768775039339 / lt;
  const n = 40_000;
  const h = 60 / n;
  const f = (t: number): number => t ** 3 / Math.expm1(t);
  let sum = f(x) + f(x + 60);
  for (let i = 1; i < n; i++) sum += (i % 2 === 1 ? 4 : 2) * f(x + i * h);
  return ((15 / Math.PI ** 4) * h * sum) / 3;
}

describe("black-body-fraction", () => {
  test("agrees with an integration, on both sides of the change of series", async () => {
    // 0.0287755 m K is x = 1/2, where one series takes over from the other
    for (const lt of [0.0005, 0.002898, 0.005, 0.02, 0.02877, 0.02878, 0.1, 5])
      expect(Number(await op("black-body-fraction", String(lt), "1", "0")), String(lt)).toBeCloseTo(
        planck(lt),
        11,
      );
  });

  test("a band is the difference of its ends, and a temperature may be in degC", async () => {
    const band = Number(await op("black-body-fraction", "14[um]", "26.85[degC]", "8[um]"));
    expect(band).toBeCloseTo(planck(14e-6 * 300) - planck(8e-6 * 300), 11);
    expect(await op("black-body-fraction", "1[um]", "300[K]", "1[um]")).toBe("0.0");
  });

  test("refuses what is no wavelength or no temperature", async () => {
    expect(await op("black-body-fraction", "1[s]", "300[K]", "0")).toBe("E_RANGE");
    expect(await op("black-body-fraction", "0[m]", "300[K]", "0")).toBe("E_RANGE");
    expect(await op("black-body-fraction", "1[um]", "-300[degC]", "0")).toBe("E_RANGE");
    expect(await op("black-body-fraction", "1[um]", "300[m]", "0")).toBe("E_RANGE");
  });
});

describe("silicon-density", () => {
  test("is the measured value at 300 K and grows with the temperature up to the end of the range", async () => {
    const at = async (t: string) => Number.parseFloat(await op("silicon-density", t));
    expect(Math.abs((await at("300[K]")) / 9.7e9 - 1)).toBeLessThan(0.01);
    expect(await at("26.85[degC]")).toBeCloseTo(await at("300"), -3);
    let last = 0;
    for (const t of ["78", "150", "250", "300", "340"]) {
      const n = await at(t);
      expect(n).toBeGreaterThan(last);
      last = n;
    }
    expect(await op("silicon-density", "77.9")).toBe("E_RANGE");
    expect(await op("silicon-density", "341[K]")).toBe("E_RANGE");
  });
});
