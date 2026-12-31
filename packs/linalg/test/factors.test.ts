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
 * The factorisations, least squares and the Fourier transform on random matrices: every answer is put back together, or
 * held to what defines it. Exact answers are compared as fractions.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createPackLoader } from "@forge/packs";
import type { PackManifest, WorkerPackEntry } from "@forge/packs";
import { assembleRuntime } from "@forge/ops";
import { createNodeProvider } from "@forge/ops/node";
import type { ForgeRuntime } from "@forge/lang";
import { beforeAll, describe, expect, test } from "vitest";

const coreRoot = fileURLToPath(
  new URL("../../../packages/ops", import.meta.url),
).replace(/\/$/, "");

function entry(id: string, load: WorkerPackEntry["load"]): WorkerPackEntry {
  const path = fileURLToPath(
    new URL(`../../${id}/manifest.json`, import.meta.url),
  );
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
  const loader = createPackLoader({
    core: createNodeProvider(coreRoot),
    packs,
  });
  rt = assembleRuntime(await loader.loadBundle("all", Object.keys(packs)));
});

/** The text an op gives, or the error code. `args` is FL between the matrix and the op. */
async function run(
  m: string,
  args: string,
  op: string,
  approx = false,
): Promise<string> {
  const options: Record<string, string> = approx
    ? { "math.mode": "approx" }
    : {};
  const r = await rt.run(`${JSON.stringify(m)} ${args} linalg:${op} .`, {
    options,
  });
  return r.ok ? r.output.trim() : r.error.code;
}

type Complex = readonly [number, number];
type Rows = readonly (readonly Complex[])[];

const mul = (a: Complex, b: Complex): Complex => [
  a[0] * b[0] - a[1] * b[1],
  a[0] * b[1] + a[1] * b[0],
];
const add = (a: Complex, b: Complex): Complex => [a[0] + b[0], a[1] + b[1]];
const at = (m: Rows, i: number, j: number): Complex => m[i]?.[j] ?? [NaN, NaN];
const product = (a: Rows, b: Rows): Rows =>
  a.map((row) =>
    (b[0] ?? []).map((_, j) =>
      row.reduce<Complex>((t, x, k) => add(t, mul(x, at(b, k, j))), [0, 0]),
    ),
  );
const adjoint = (a: Rows): Rows =>
  (a[0] ?? []).map((_, j) =>
    a.map((row): Complex => [row[j]?.[0] ?? NaN, -(row[j]?.[1] ?? NaN)]),
  );
const distance = (a: Rows, b: Rows): number =>
  Math.max(
    ...a.map((r, i) =>
      Math.max(
        ...r.map((x, j) =>
          Math.hypot(x[0] - at(b, i, j)[0], x[1] - at(b, i, j)[1]),
        ),
      ),
    ),
  );
const eye = (n: number): Rows =>
  Array.from({ length: n }, (_, i) =>
    Array.from({ length: n }, (__, j): Complex => [+(i === j), 0]),
  );

/** `[re, im]` of a printed number such as 1.5, -2.0i or 1.0-0.5i. */
function complex(s: string): Complex {
  const m =
    /^(?:(-?[\d.]+(?:e[-+]?\d+)?)(?=[-+]|$))?(?:([-+]?[\d.]+(?:e[-+]?\d+)?)i)?$/.exec(
      s,
    );
  if (m === null) throw new Error(`not a number: ${s}`);
  return [Number(m[1] ?? 0), Number(m[2] ?? 0)];
}
function parse(t: string): Rows {
  if (!t.startsWith("[")) throw new Error(t);
  if (!t.startsWith("[[")) return [t.slice(1, -1).split(" ").map(complex)];
  return t
    .slice(2, -2)
    .split("], [")
    .map((r) => r.split(", ").map(complex));
}
const factors = (t: string): Record<string, Rows> =>
  Object.fromEntries(
    t.split("\n").map((l) => [l.slice(0, 1), parse(l.slice(3))]),
  );

const cell = ([a, b]: Complex): string =>
  b === 0
    ? a.toFixed(4)
    : `${a.toFixed(4)}${b < 0 ? "-" : "+"}${Math.abs(b).toFixed(4)}i`;
const text = (m: Rows): string =>
  `[${m.map((r) => `[${r.map(cell).join(", ")}]`).join(", ")}]`;

/** A repeatable stream of numbers from 0 to 1 (a linear congruential generator). */
function stream(seed: number): () => number {
  let s = seed;
  return () => (s = (s * 1103515245 + 12345) % 2147483648) / 2147483648;
}
function random(
  m: number,
  n: number,
  seed: number,
  withImaginary: boolean,
): Rows {
  const next = stream(seed);
  const part = (): number => Number((next() * 20 - 10).toFixed(4));
  return Array.from({ length: m }, () =>
    Array.from({ length: n }, (): Complex => [
      part(),
      withImaginary ? part() : 0,
    ]),
  );
}

const SHAPES = [
  [1, 1],
  [1, 5],
  [5, 1],
  [3, 3],
  [6, 4],
  [4, 6],
  [8, 8],
  [30, 3],
] as const;

describe.each([false, true])(
  "random matrices, with imaginary parts: %s",
  (withImaginary) => {
    test.each(SHAPES)("%i by %i", async (m, n) => {
      const a = random(m, n, m * 100 + n, withImaginary);
      const t = text(a);
      const lu = factors(await run(t, '"all"', "lu"));
      expect(
        distance(
          product(lu["p"] ?? [], a),
          product(lu["l"] ?? [], lu["u"] ?? []),
        ),
      ).toBeLessThan(1e-13);
      lu["l"]?.forEach((r, i) =>
        r.forEach((x, j) =>
          expect(Math.hypot(...x)).toBeLessThanOrEqual(j > i ? 0 : 1 + 1e-15),
        ),
      );

      const qr = factors(await run(t, '"all"', "qr"));
      const q = qr["q"] ?? [];
      expect(distance(product(q, qr["r"] ?? []), a)).toBeLessThan(1e-13);
      expect(distance(product(adjoint(q), q), eye(m))).toBeLessThan(1e-14);
      qr["r"]?.forEach((r, i) =>
        r.forEach((x, j) => j < i && expect(x).toEqual([0, 0])),
      );

      const lq = factors(await run(t, '"all"', "lq"));
      const rowsOf = lq["q"] ?? [];
      expect(distance(product(lq["l"] ?? [], rowsOf), a)).toBeLessThan(1e-13);
      expect(distance(product(rowsOf, adjoint(rowsOf)), eye(n))).toBeLessThan(
        1e-14,
      );
      lq["l"]?.forEach((r, i) =>
        r.forEach((x, j) => j > i && expect(x).toEqual([0, 0])),
      );

      const all = factors(await run(t, '"all"', "singular-values"));
      const [u = [], s = [], v = []] = [all["u"], all["s"]?.[0], all["v"]];
      const diagonal = s.map((x, i) =>
        s.map((_, j): Complex => (i === j ? x : [0, 0])),
      );
      expect(
        distance(product(product(u, diagonal), adjoint(v)), a),
      ).toBeLessThan(1e-13);
      expect(distance(product(adjoint(u), u), eye(s.length))).toBeLessThan(
        1e-14,
      );
      expect(distance(product(adjoint(v), v), eye(s.length))).toBeLessThan(
        1e-14,
      );
      s.forEach(
        (x, i) =>
          i > 0 && expect(x[0]).toBeLessThanOrEqual(s[i - 1]?.[0] ?? NaN),
      );

      // What is left of b is at right angles to every column, and the transform there and back is the matrix.
      const b = random(m, 1, m + n, withImaginary);
      const left = parse(
        await run(t, `matrix"${text(b)}" "residual"`, "least-squares"),
      );
      for (const [x] of product(adjoint(a), left))
        expect(Math.hypot(...(x ?? [NaN, NaN]))).toBeLessThan(1e-11);
      const there = await run(t, '"forward"', "fourier");
      expect(
        distance(parse(await run(there, '"inverse"', "fourier")), a),
      ).toBeLessThan(1e-13);
    });
  },
);

test("the transform is the sum that defines it, at lengths with every kind of factor", async () => {
  for (const n of [2, 3, 7, 12, 25, 32, 45]) {
    const [x = []] = random(1, n, n, true);
    const got = parse(
      await run(`[${x.map(cell).join(" ")}]`, '"forward"', "fourier"),
    );
    const want = [
      x.map((_, k) =>
        x.reduce<Complex>(
          (t, c, j) => {
            const turn = (-2 * Math.PI * ((j * k) % n)) / n;
            return add(t, mul(c, [Math.cos(turn), Math.sin(turn)]));
          },
          [0, 0],
        ),
      ),
    ];
    expect(distance(got, want), String(n)).toBeLessThan(1e-12);
  }
});

/** A cell of `t` that must be 0: below the diagonal, but for a block of two real rows with a complex pair of eigenvalues. */
function checkTriangle(t: Rows, real: boolean): void {
  t.forEach((r, i) =>
    r.forEach((x, j) => {
      if (j > i - 1) return;
      if (j < i - 1 || !real) return expect(x).toEqual([0, 0]);
      if (x[0] === 0) return;
      const [a, b, d] = [at(t, j, j)[0], at(t, j, i)[0], at(t, i, i)[0]];
      expect(
        ((a - d) / 2) ** 2 + b * x[0],
        "only a complex pair keeps its block",
      ).toBeLessThan(0);
      if (i > 1)
        expect(at(t, i - 1, i - 2), "blocks do not touch").toEqual([0, 0]);
    }),
  );
}
async function schur(
  a: Rows,
  real: boolean,
  name: string,
  near = 1e-13,
): Promise<Rows> {
  const { u = [], t = [] } = factors(await run(text(a), '"all"', "schur"));
  const size = Math.max(...a.flat().map((x) => Math.hypot(...x)), 1);
  expect(
    distance(product(product(u, t), adjoint(u)), a) / size,
    name,
  ).toBeLessThan(near);
  expect(distance(product(adjoint(u), u), eye(a.length)), name).toBeLessThan(
    1e-13,
  );
  if (real) for (const x of [...u, ...t].flat()) expect(x[1], name).toBe(0);
  checkTriangle(t, real);
  return t;
}

describe("the Schur form", () => {
  test.each([false, true])(
    "random matrices, with imaginary parts: %s",
    async (imaginary) => {
      for (const n of [1, 2, 3, 4, 5, 7, 9, 12])
        for (const seed of [1, 2, 3]) {
          const a = random(n, n, n * 1000 + seed, imaginary);
          const t = await schur(a, !imaginary, `${n}, ${seed}`);
          const trace = (m: Rows): number =>
            m.reduce((sum, r, i) => sum + (r[i]?.[0] ?? NaN), 0);
          expect(Math.abs(trace(t) - trace(a))).toBeLessThan(1e-11);
        }
    },
    120_000,
  );

  test("matrices that are hard to settle", async () => {
    const real = (rows: number[][]): Rows =>
      rows.map((r) => r.map((x): Complex => [x, 0]));
    const cases: Record<string, number[][]> = {
      zero: [
        [0, 0],
        [0, 0],
      ],
      "a cycle of three": [
        [0, 0, 1],
        [1, 0, 0],
        [0, 1, 0],
      ],
      "a cycle of four": [
        [0, 0, 0, 1],
        [1, 0, 0, 0],
        [0, 1, 0, 0],
        [0, 0, 1, 0],
      ],
      "one eigenvector": [
        [2, 1, 0],
        [0, 2, 1],
        [0, 0, 2],
      ],
      "one eigenvector, from below": [
        [2, 0, 0],
        [1, 2, 0],
        [0, 1, 2],
      ],
      "equal eigenvalues in a full block": [
        [3, 1],
        [-1, 1],
      ],
      symmetric: [
        [4, 1, 2],
        [1, 3, 0],
        [2, 0, 1],
      ],
      "a large and a small scale": [
        [10000, 1, 0],
        [1, 0.001, 0.002],
        [0, 0.002, 0.0001],
      ],
      "two equal complex pairs": [
        [0, -1, 1, 0],
        [1, 0, 0, 1],
        [0, 0, 0, -1],
        [0, 0, 1, 0],
      ],
    };
    for (const [name, rows] of Object.entries(cases)) {
      const t = await schur(real(rows), true, name);
      if (name === "symmetric")
        t.forEach((r, i) =>
          r.forEach((x, j) => i !== j && expect(x, name).toEqual([0, 0])),
        );
    }
  }, 60_000);

  test("takes at most 12 rows", async () => {
    expect(await run(text(eye(13)), '"t"', "schur")).toBe("E_RANGE");
  });
});

describe("the edges", () => {
  test("a real wave has clean zeros", async () => {
    const wave = Array.from({ length: 16 }, (_, i) =>
      Math.cos((Math.PI * i) / 4).toFixed(17),
    );
    const got = parse(await run(`[${wave.join(" ")}]`, '"forward"', "fourier"));
    got[0]?.forEach((x, k) => {
      if (k === 2 || k === 14) expect(x[0]).toBeCloseTo(8, 13);
      else expect(x).toEqual([0, 0]);
    });
  });
  test("very large and very small cells", async () => {
    for (const e of ["e200", "e-200"]) {
      const s = (
        await run(`[[3${e}, 0.0], [4${e}, 0]]`, '"values"', "singular-values")
      ).split("\n");
      expect(Number(s[0]) / Number(`5${e}`)).toBeCloseTo(1, 14);
      expect(s[1]).toBe("0.0");
      const r = factors(await run(`[[3${e}, 0.0], [4${e}, 0]]`, '"all"', "qr"))[
        "r"
      ];
      expect((r?.[0]?.[0]?.[0] ?? NaN) / Number(`5${e}`)).toBeCloseTo(1, 14);
    }
  });
  test("the condition number of the Hilbert matrix of 6 rows", async () => {
    const h = `[${Array.from({ length: 6 }, (_, i) => `[${Array.from({ length: 6 }, (__, j) => `1/${i + j + 1}`).join(", ")}]`).join(", ")}]`;
    // Published values: 29070279 in the 1-norm, 1.495106e7 in the 2-norm (Higham, Accuracy and Stability, table 28.1).
    expect(await run(h, '"column"', "condition-number")).toBe("29070279");
    expect(
      Number(await run(h, '"spectral"', "condition-number", true)) /
        1.4951058642254665e7,
    ).toBeCloseTo(1, 8);
  });
  test("noise hides the lost rank from exact elimination, not from the singular values", async () => {
    const s = await run(
      "[[0.1, 0.2, 0.3], [0.4, 0.5, 0.6], [0.7, 0.8, 0.9]]",
      '"values"',
      "singular-values",
    );
    expect(Number(s.split("\n")[2])).toBeLessThan(1e-15);
  });
  test("decimals and exact cells give the same least squares, for lost rank and for few equations too", async () => {
    for (const [a, b] of [
      ["[[1, 1], [1, 2], [1, 3]]", "[1 2 2]"],
      ["[[1, 2], [2, 4]]", "[1 1]"],
      ["[[1, 2, 3], [4, 5, 6]]", "[1 2]"],
      ["[[0, 0], [0, 0]]", "[1 2]"],
    ] as const) {
      const exact = await run(a, `matrix"${b}" "solution"`, "least-squares");
      const near = await run(
        a.replace(/\d/, "$&.0"),
        `matrix"${b}" "solution"`,
        "least-squares",
      );
      const value = (t: string): number => {
        const [p, q = "1"] = t.split("/");
        return Number(p) / Number(q);
      };
      const cells = (t: string): number[] =>
        t.slice(1, -1).split(" ").map(value);
      cells(exact).forEach((x, i) => expect(cells(near)[i]).toBeCloseTo(x, 13));
    }
  });
  test("the largest sizes run, and one more is refused", async () => {
    const big = (m: number, n: number): string => text(random(m, n, 9, false));
    expect(await run(big(64, 64), '"p"', "lu")).toMatch(/^\[\[/);
    expect(await run(big(65, 1), '"p"', "lu")).toBe("E_RANGE");
    expect(await run(big(32, 32), '"r"', "qr")).toMatch(/^\[\[/);
    expect(await run(big(33, 1), '"r"', "qr")).toBe("E_RANGE");
    expect(
      (await run(big(16, 256), '"values"', "singular-values")).split("\n"),
    ).toHaveLength(16);
    expect(await run(big(17, 17), '"values"', "singular-values")).toBe(
      "E_RANGE",
    );
    expect(await run(big(32, 32), '"column"', "condition-number")).toMatch(
      /^[\d.]+$/,
    );
    expect(await run(big(33, 33), '"column"', "condition-number")).toBe(
      "E_RANGE",
    );
    expect(
      (await run(`[${"1.5 ".repeat(255)}2]`, '"forward"', "fourier")).split(
        " ",
      ),
    ).toHaveLength(256);
  }, 60_000);
});
