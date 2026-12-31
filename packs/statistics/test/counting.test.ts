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
 * The F distribution and gamma against reference values computed independently (test/reference/generate_f_gamma.py:
 * mpmath), what the F distribution must share with t and chi-square, and the counts against plain BigInt sums.
 */
import { readFileSync } from "node:fs";
import type { Baker } from "@forge/worker";
import { afterAll, beforeAll, describe, expect, test } from "vitest";
import { out, startBaker } from "./run.js";

type Params = Record<string, string>;
const reference = JSON.parse(
  readFileSync(new URL("reference/f-gamma.json", import.meta.url), "utf8"),
) as { readonly values: readonly [string, string, string, Params, string][] };

let baker: Baker;
beforeAll(async () => {
  baker = await startBaker();
}, 60_000);
afterAll(async () => {
  await baker.dispose();
});

const UNTRUSTED = { approx: true, trust: "untrusted" } as const;

async function value(
  op: string,
  input: string,
  params: Params = {},
): Promise<number> {
  const text = await out(baker, op, input, params, UNTRUSTED);
  const x = Number(text);
  if (!Number.isFinite(x))
    throw new Error(`${op} ${input} ${JSON.stringify(params)}: ${text}`);
  return x;
}

/** The largest relative error allowed in each family; the op docs quote these. For ln gamma it is of 1 at least. */
const BOUNDS: Record<string, number> = {
  "F tail (df <= 100)": 2e-13,
  "F tail (df > 100)": 1e-10,
  "F pdf (df <= 100)": 2e-13,
  "F pdf (df > 100)": 1e-10,
  "F quantile": 2e-13,
  gamma: 2e-13,
  "ln gamma": 1e-12,
};

test("every reference value is within the bound of its family, under the untrusted limits", async () => {
  const over: string[] = [];
  for (const [family, op, input, params, expected] of reference.values) {
    const want = Number(expected);
    const got = await value(op, input, params);
    const scale =
      family === "ln gamma" ? Math.max(1, Math.abs(want)) : Math.abs(want);
    // Below the normal floats a relative error means nothing.
    if (Math.abs(want) < 1e-300) continue;
    const error = Math.abs(got - want) / scale;
    if (!(error <= (BOUNDS[family] ?? 0)))
      over.push(`${family} ${input} ${JSON.stringify(params)} ${error}`);
  }
  expect(over).toEqual([]);
}, 120_000);

describe("the F distribution beside the others", () => {
  test("with 1 degree of freedom above it is the square of t", async () => {
    for (const [t, df] of [
      ["1.5", "7"],
      ["2.5", "30"],
    ] as const) {
      const both = 2 * (await value("student-t", t, { what: "sf", df }));
      const f = await value("f-distribution", String(Number(t) ** 2), {
        what: "sf",
        df1: "1",
        df2: df,
      });
      expect(f / both).toBeCloseTo(1, 11);
    }
  });
  test("the upper tail at x is the lower one at 1 / x with the two exchanged", async () => {
    const a = await value("f-distribution", "4", {
      what: "sf",
      df1: "3",
      df2: "10",
    });
    const b = await value("f-distribution", "1/4", {
      what: "cdf",
      df1: "10",
      df2: "3",
    });
    expect(a / b).toBeCloseTo(1, 13);
  });
  test("a quantile goes back to its probability, far out too", async () => {
    for (const p of ["1e-12", "0.025", "0.5", "0.999999"]) {
      for (const [df1, df2] of [
        ["1/10", "1/2"],
        ["2", "3"],
        ["40", "900000"],
      ] as const) {
        const x = await out(
          baker,
          "f-distribution",
          p,
          { what: "quantile", df1, df2 },
          UNTRUSTED,
        );
        const back = await value("f-distribution", x, {
          what: "cdf",
          df1,
          df2,
        });
        expect(Math.abs(back - Number(p)), `${p} ${df1} ${df2}`).toBeLessThan(
          1e-11 * Number(p) + 1e-15,
        );
      }
    }
  });
  test("the ends", async () => {
    const f = (x: string, params: Params): Promise<string> =>
      out(baker, "f-distribution", x, params, UNTRUSTED);
    expect(await f("0", { what: "pdf", df1: "2", df2: "5" })).toBe("1");
    expect(await f("0", { what: "pdf", df1: "3", df2: "5" })).toBe("0");
    expect(await f("0", { what: "pdf", df1: "1", df2: "5" })).toBe(
      "error E_RANGE",
    );
    expect(await f("1", { what: "quantile" })).toBe("error E_RANGE");
    expect(await f("1e-200", { what: "quantile", df1: "1/10", df2: "5" })).toBe(
      "0.0",
    );
    expect(await f("1e400", { what: "sf", df1: "5", df2: "5" })).toMatch(
      /e-\d+$|^0\.0$/,
    );
  });
});

describe("counts", () => {
  const choose = (n: bigint, k: bigint): bigint => {
    let c = 1n;
    for (let i = 1n; i <= k; i++) c = (c * (n - k + i)) / i;
    return c;
  };
  test("against BigInt", async () => {
    for (const [n, k] of [
      [10, 4],
      [100, 97],
      [1000, 500],
      [1_000_000_000_000, 7],
      [6000, 5990],
    ] as const) {
      const N = BigInt(n);
      const K = BigInt(k);
      const call = (op: string, repeats: boolean): Promise<string> =>
        out(baker, op, String(n), { chosen: k, repeats } as unknown as Params);
      expect(await call("combinations", false)).toBe(String(choose(N, K)));
      if (k < 1000)
        expect(await call("combinations", true)).toBe(
          String(choose(N + K - 1n, K)),
        );
      if (k < 100) {
        let p = 1n;
        for (let i = 0n; i < K; i++) p *= N - i;
        expect(await call("permutations", false)).toBe(String(p));
        expect(await call("permutations", true)).toBe(String(N ** K));
      }
    }
  });
  test("factorials up to the limit, and gamma one step behind", async () => {
    let f = 1n;
    for (let i = 2n; i <= 5000n; i++) f *= i;
    expect(await out(baker, "factorial", "5000")).toBe(String(f));
    expect(await out(baker, "gamma", "5001")).toBe(String(f));
    expect(await out(baker, "factorial", "5001")).toBe("error E_RANGE");
    expect(await out(baker, "gamma", "5002", {}, UNTRUSTED)).toBe(
      "error E_RANGE",
    );
    expect(await value("gamma", "5002", { what: "log" })).toBeCloseTo(
      37599.6609020482,
      9,
    );
  });
  test("between the whole numbers", async () => {
    expect(
      (await value("factorial", "1/2")) / (Math.sqrt(Math.PI) / 2),
    ).toBeCloseTo(1, 13);
    expect(
      (await value("gamma", "-1/2")) / (-2 * Math.sqrt(Math.PI)),
    ).toBeCloseTo(1, 13);
    expect(await out(baker, "gamma", "-180.5", {}, UNTRUSTED)).toBe("0.0");
    expect(await out(baker, "gamma", "171.7", {}, UNTRUSTED)).toBe(
      "error E_RANGE",
    );
  });
});
