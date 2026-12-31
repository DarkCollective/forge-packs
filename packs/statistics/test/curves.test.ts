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
/* Fitted curves: known values, the property that defines each method, and what is refused. */
import type { Baker } from "@forge/worker";
import { afterAll, beforeAll, describe, expect, test } from "vitest";
import { out, startBaker } from "./run.js";

let baker: Baker;
beforeAll(async () => {
  baker = await startBaker();
}, 60_000);
afterAll(async () => {
  await baker.dispose();
});

type Point = readonly [number, number];
const lines = (ps: readonly Point[]): string =>
  ps.map(([x, y]) => `${x} ${y}`).join("\n");
const fit = (
  ps: readonly Point[],
  params: Record<string, string> = {},
): Promise<string> => out(baker, "curve-fit", lines(ps), params);
const predict = (
  ps: readonly Point[],
  params: Record<string, string>,
): Promise<string> => out(baker, "curve-predict", lines(ps), params);

const NOISY: readonly Point[] = [
  [1, 2.1],
  [2, 3.9],
  [3, 9.2],
  [4, 15.8],
  [5, 25.3],
];

/** The curve of an equation such as y = 3*2^x, as { a b } and its values. */
function curve(report: string): {
  a: number;
  b: number;
  at: (x: number) => number;
} {
  const m = /y = (-?[\d.e-]+)\*(?:([\d.e-]+)\^x|x\^(-?[\d.e-]+))/.exec(report);
  if (m === null) throw new Error(report);
  const [, a, base, power] = m;
  const b = Number(base ?? power);
  const at = (x: number): number =>
    Number(a) * (base === undefined ? x ** b : b ** x);
  return { a: Number(a), b, at };
}

describe("curve-fit", () => {
  test.each(["exponential", "power"])(
    "%s, direct: no curve nearby comes closer",
    async (model) => {
      const { a, b } = curve(await fit(NOISY, { model }));
      const gaps = (p: number, q: number): number =>
        NOISY.reduce(
          (s, [x, y]) =>
            s + (y - p * (model === "power" ? x ** q : q ** x)) ** 2,
          0,
        );
      const least = gaps(a, b);
      for (const da of [-1e-3, 0, 1e-3])
        for (const db of [-1e-3, 0, 1e-3])
          if (da !== 0 || db !== 0)
            expect(gaps(a * (1 + da), b * (1 + db))).toBeGreaterThan(least);
    },
  );

  test("by logs: the straight line of ln(y)", async () => {
    const logs = NOISY.map(([x, y]): Point => [x, Math.log(y)]);
    const mx = 3;
    const my = logs.reduce((s, [, y]) => s + y, 0) / 5;
    const slope = logs.reduce((s, [x, y]) => s + (x - mx) * (y - my), 0) / 10;
    const { a, b } = curve(
      await fit(NOISY, { model: "exponential", method: "logs" }),
    );
    expect(b).toBeCloseTo(Math.exp(slope), 8);
    expect(a).toBeCloseTo(Math.exp(my - slope * mx), 8);
  });

  test("the two methods can find a different best model", async () => {
    expect(await fit(NOISY)).toMatch(/^model: power\n/);
    expect(await fit(NOISY, { method: "logs" })).toMatch(
      /^model: exponential\n/,
    );
  });

  test("values below 0 and a falling curve", async () => {
    const falling = [0, 1, 2, 3].map((x): Point => [x, -8 * 0.5 ** x]);
    expect(await fit(falling)).toContain(
      "model: exponential\ny = -8*0.5^x\nr-squared: 1\n",
    );
    expect(await fit(falling, { method: "logs" })).toContain(
      "needs every y above 0",
    );
  });

  test("calendar years: the power model is passed over with its reason", async () => {
    const years = [2000, 2005, 2010, 2015, 2020].map((x, i): Point => [
      x,
      [1.1, 1.9, 3.6, 7.7, 14.1][i] as number,
    ]);
    const report = await fit(years);
    expect(report).toMatch(
      /^model: exponential\ny = 5\.100176073e-114\*1\.139345807\^x\n/,
    );
    expect(report).toContain("power: its numbers are too large or small");
  });

  test("a constant y has no r-squared, and the simplest model stands for it", async () => {
    const flat: Point[] = [1, 2, 3].map((x) => [x, 5]);
    expect(await fit(flat)).toContain(
      "model: linear\ny = 5+0*x\nr-squared: undefined\n",
    );
    expect(await predict(flat, { at: "5", find: "x" })).toContain("E_RANGE");
  });

  test("one spike has no closest exponential", async () => {
    const spike: Point[] = [
      [0, 0],
      [1, 0],
      [2, 0],
      [3, 9],
    ];
    expect(await fit(spike, { model: "exponential" })).toContain("E_RANGE");
    expect(await fit(spike)).toContain(
      "exponential: no curve of this kind comes closest",
    );
  });

  test("a thousand points stay within the limits", async () => {
    const many = Array.from({ length: 1000 }, (_, i): Point => [
      i + 1,
      3 * 1.002 ** (i + 1),
    ]);
    expect(await fit(many)).toContain("model: exponential\ny = 3*1.002^x");
  }, 60_000);
});

describe("curve-predict", () => {
  const models: readonly (readonly [string, (x: number) => number])[] = [
    ["linear", (x) => 2 - 3 * x],
    ["logarithmic", (x) => 1 + 4 * Math.log(x)],
    ["exponential", (x) => 5 * 0.7 ** x],
    ["power", (x) => 2 * x ** 1.5],
  ];
  test.each(models)("%s: y from x and x from y", async (model, f) => {
    const ps = [1, 2, 4, 7].map((x): Point => [x, f(x)]);
    const there = /x = 5: y = (\S+)$/.exec(
      await predict(ps, { model, at: "5" }),
    );
    expect(Number(there?.[1])).toBeCloseTo(f(5), 7);
    const back = /: x = (\S+)$/.exec(
      await predict(ps, { model, find: "x", at: String(f(5)) }),
    );
    expect(Number(back?.[1])).toBeCloseTo(5, 7);
  });

  test("what lies outside the data is marked", async () => {
    const report = await predict(NOISY, { at: "0.5 1 5 6" });
    expect(
      report.split("\n").map((l) => l.includes("(outside the data)")),
    ).toEqual([false, true, false, false, true]);
  });

  test("a power curve has no value at x = 0", async () => {
    expect(await predict(NOISY, { model: "power", at: "0" })).toContain(
      "E_RANGE",
    );
  });
});
