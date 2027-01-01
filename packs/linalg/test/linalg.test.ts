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
 * What a vector cannot show (it has no options field and compares text): the decimal results in `math.mode` approx, the
 * size limits, and that every eigenvector that is given satisfies a x = k x.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createPackLoader } from "@forge/packs";
import type { PackManifest, WorkerPackEntry } from "@forge/packs";
import { assembleRuntime } from "@forge/ops";
import { createNodeProvider } from "@forge/ops/node";
import type { ForgeRuntime } from "@forge/lang";
import { beforeAll, describe, expect, test } from "vitest";

const coreRoot = fileURLToPath(new URL("../../../packages/ops", import.meta.url)).replace(
  /\/$/,
  "",
);

function entry(id: string, load: WorkerPackEntry["load"]): WorkerPackEntry {
  const path = fileURLToPath(new URL(`../../${id}/manifest.json`, import.meta.url));
  const m = JSON.parse(readFileSync(path, "utf8")) as PackManifest;
  return {
    requires: m.requires.packs ?? [],
    vocabularies: m.vocabularies.map((v) => v.name),
    kinds: (m.kinds ?? []).map((k) => k.name),
    effects: m.capabilities.effects,
    load,
  };
}

const packs = {
  math: entry("math", () => import("@forge/pack-math/worker")),
  qty: entry("qty", () => import("@forge/pack-qty/worker")),
  symbolic: entry("symbolic", () => import("@forge/pack-symbolic/worker")),
  solving: entry("solving", () => import("@forge/pack-solving/worker")),
  linalg: entry("linalg", () => import("../src/worker.js")),
};

let rt: ForgeRuntime;

beforeAll(async () => {
  const loader = createPackLoader({ core: createNodeProvider(coreRoot), packs });
  rt = assembleRuntime(await loader.loadBundle("all", Object.keys(packs)));
});

/** The text an op gives for a matrix, or the error code. */
async function run(op: string, m: string, approx = false): Promise<string> {
  const options: Record<string, string> = approx ? { "math.mode": "approx" } : {};
  const r = await rt.run(`${JSON.stringify(m)} linalg:${op} .`, { options });
  return r.ok ? r.output.trim() : r.error.code;
}

const text = (m: number[][]): string => `[${m.map((r) => `[${r.join(", ")}]`).join(", ")}]`;

/** A repeatable stream of numbers from 0 to 1 (a linear congruential generator). */
function stream(seed: number): () => number {
  let s = seed;
  return () => (s = (s * 1103515245 + 12345) % 2147483648) / 2147483648;
}

/** `[re, im]` of a printed number such as 1.5, -2.0i or 1.0-0.5i. */
function complex(s: string): [number, number] {
  const m = /^(?:(-?[\d.]+(?:e[-+]?\d+)?)(?=[-+]|$))?(?:([-+]?[\d.]+(?:e[-+]?\d+)?)i)?$/.exec(s);
  if (m === null) throw new Error(`not a number: ${s}`);
  return [Number(m[1] ?? 0), Number(m[2] ?? 0)];
}

describe("decimals", () => {
  test("approx gives decimals where the exact mode has radicals or no answer", async () => {
    const golden = (await run("eigenvalues", "[[1, 1], [1, 0]]", true)).split("\n").map(Number);
    expect(golden[0]).toBeCloseTo((1 - Math.sqrt(5)) / 2, 12);
    expect(golden[1]).toBeCloseTo((1 + Math.sqrt(5)) / 2, 12);
    // numpy.linalg.eigvals (NumPy 2.5)
    const cubic = await run("eigenvalues", "[[1, 2, 3], [4, 5, 6], [7, 8, 10]]", true);
    const want = [-0.9057401795, 0.1982468634, 16.7074933161];
    cubic.split("\n").forEach((v, i) => expect(Number(v)).toBeCloseTo(want[i] ?? NaN, 9));
  });

  test("approx keeps an exact answer that is a number", async () => {
    expect(await run("eigenvalues", "[[2, 1], [1, 2]]", true)).toBe("1\n3");
  });

  test("a matrix that turns its axes round needs the exceptional shift and settles", async () => {
    const got = await run("eigenvalues", "[[0.0,0,0,1],[1,0,0,0],[0,1,0,0],[0,0,1,0]]");
    const sizes = got.split("\n").map((v) => Math.hypot(...complex(v)));
    expect(sizes).toHaveLength(4);
    for (const s of sizes) expect(s).toBeCloseTo(1, 12);
  });

  test("a zero matrix of decimals has every direction", async () => {
    expect(await run("eigenvectors", "[[0.0, 0], [0, 0]]")).toBe(
      "0.0 (multiplicity 2): [1.0 0.0], [0.0 1.0]",
    );
  });

  test.each([2, 3, 5, 8, 12])("random %i by %i: a x = k x, and the values add up", async (n) => {
    const next = stream(n * 7919);
    for (let round = 0; round < 4; round++) {
      const m = Array.from({ length: n }, () =>
        Array.from({ length: n }, () => Number((next() * 20 - 10).toFixed(4)) + 0.00001),
      );
      if (round % 2 === 1) {
        for (let i = 0; i < n; i++)
          for (let j = 0; j < i; j++) (m[i] as number[])[j] = (m[j] as number[])[i] as number;
      }
      const lines = (await run("eigenvectors", text(m))).split("\n");
      expect(lines).toHaveLength(n);
      let sum = 0;
      for (const line of lines) {
        const [value = "", rest = ""] = line.split(": ");
        const [a, b] = complex(value);
        sum += a;
        const x = rest.slice(1, rest.indexOf("]")).split(" ").map(complex);
        for (const row of m) {
          const re = row.reduce((t, c, j) => t + c * (x[j]?.[0] ?? NaN), 0);
          const im = row.reduce((t, c, j) => t + c * (x[j]?.[1] ?? NaN), 0);
          const [u, v] = x[m.indexOf(row)] ?? [NaN, NaN];
          expect(re).toBeCloseTo(a * u - b * v, 6);
          expect(im).toBeCloseTo(a * v + b * u, 6);
        }
      }
      expect(sum).toBeCloseTo(
        m.reduce((t, r, i) => t + (r[i] ?? NaN), 0),
        8,
      );
    }
  });
});

describe("limits", () => {
  const eye = (n: number): string =>
    text(Array.from({ length: n }, (_, i) => Array.from({ length: n }, (_, j) => +(i === j))));

  test("64 rows are reduced and 65 columns are refused", async () => {
    expect(await run("rank", eye(64))).toBe("64");
    expect(await run("rank", `[${"1 ".repeat(64)}1]`)).toBe("E_RANGE");
  });

  test("12 rows have eigenvalues and 13 are refused", async () => {
    expect(await run("eigenvalues", eye(12))).toBe("1 (multiplicity 12)");
    expect(await run("eigenvalues", eye(13))).toBe("E_RANGE");
  });
});

describe("coordinates", () => {
  const point = async (src: string, options: Record<string, string>): Promise<number[]> => {
    const r = await rt.run(`${src} .`, { options });
    if (!r.ok) throw new Error(`${r.error.code} ${r.error.message}`);
    return r.output.trim().slice(1, -1).split(" ").map(Number);
  };
  const go = (p: readonly number[], from: string, to: string, unit = "rad"): Promise<number[]> =>
    point(`"[${p.map((x) => x.toFixed(6)).join(" ")}]" "${from}" "${to}" linalg:coordinates`, {
      "math.angle": unit,
    });

  test("agree with atan2 and hypot, in every unit, and come back", async () => {
    let s = 1;
    const next = (): number => ((s = (s * 48271) % 2147483647) / 2147483647) * 20 - 10;
    for (let i = 0; i < 30; i++) {
      const p = [next(), next(), next()].map((x) => Number(x.toFixed(6)));
      const [x = 0, y = 0, z = 0] = p;
      const r = Math.hypot(x, y);
      const unit = (["rad", "deg", "grad"] as const)[i % 3] ?? "rad";
      const k = { rad: Math.PI, deg: 180, grad: 200 }[unit] / Math.PI;
      const want = {
        cylindrical: [r, Math.atan2(y, x) * k, z],
        spherical: [Math.hypot(x, y, z), Math.atan2(y, x) * k, Math.atan2(r, z) * k],
      };
      for (const to of ["cylindrical", "spherical"] as const) {
        (await go(p, "rectangular", to, unit)).forEach((v, j) =>
          expect(v).toBeCloseTo(want[to][j] ?? NaN, 11),
        );
        // the angles are written with six digits
        (await go(want[to], to, "rectangular", unit)).forEach((v, j) =>
          expect(v).toBeCloseTo(p[j] ?? NaN, 4),
        );
      }
      (await go(want.spherical, "spherical", "cylindrical", unit)).forEach((v, j) =>
        expect(v).toBeCloseTo(want.cylindrical[j] ?? NaN, 4),
      );
    }
  });

  test("points on the axes are exact in degrees", async () => {
    const exact = async (v: string, from: string, to: string): Promise<string> => {
      const r = await rt.run(`"${v}" "${from}" "${to}" linalg:coordinates .`, {
        options: { "math.angle": "deg" },
      });
      return r.ok ? r.output.trim() : r.error.code;
    };
    expect(await exact("[0 3 4]", "rectangular", "cylindrical")).toBe("[3 90 4]");
    expect(await exact("[0 0 -2]", "rectangular", "spherical")).toBe("[2 0 180]");
    expect(await exact("[5 90 90]", "spherical", "rectangular")).toBe("[0 5 0]");
    expect(await exact("[0 0 0]", "rectangular", "spherical")).toBe("[0 0 0]");
    expect(await exact("[-1 0 2]", "spherical", "rectangular")).toBe("E_RANGE");
    expect(await exact("[1 i 2]", "rectangular", "spherical")).toBe("E_RANGE");
  });
});

describe("random-matrix", () => {
  test("has its shape and limits, and uses all of them", async () => {
    const r = await rt.run('"seed" 20 30 -3 3 linalg:random-matrix .');
    const rows = JSON.parse(r.ok ? r.output : "null") as number[][];
    expect([rows.length, ...new Set(rows.map((x) => x.length))]).toEqual([20, 30]);
    expect([...new Set(rows.flat())].sort((a, b) => a - b)).toEqual([-3, -2, -1, 0, 1, 2, 3]);
  });
});
