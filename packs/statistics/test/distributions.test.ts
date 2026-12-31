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
 * The distributions and intervals against reference values computed independently (test/reference/generate.py: Python's
 * `decimal` alone), their inverse, symmetry and monotonicity properties, and their limits.
 */
import { readFileSync } from "node:fs";
import type { Baker } from "@forge/worker";
import { afterAll, beforeAll, describe, expect, test } from "vitest";
import { bake, out, startBaker } from "./run.js";

type Params = Record<string, string>;
interface Reference {
  readonly values: readonly [string, string, string, Params, string][];
  readonly intervals: readonly [string, string, Params, string, string][];
}
const reference = JSON.parse(
  readFileSync(new URL("reference/values.json", import.meta.url), "utf8"),
) as Reference;

let baker: Baker;
beforeAll(async () => {
  baker = await startBaker();
}, 60_000);
afterAll(async () => {
  await baker.dispose();
});

const APPROX = { approx: true } as const;
const UNTRUSTED = { approx: true, trust: "untrusted" } as const;

async function value(
  op: string,
  input: string,
  params: Params,
): Promise<number> {
  const text = await out(baker, op, input, params, UNTRUSTED);
  const [n, d] = text.split("/");
  const x = d === undefined ? Number(n) : Number(n) / Number(d);
  if (!Number.isFinite(x))
    throw new Error(`${op} ${input} ${JSON.stringify(params)}: ${text}`);
  return x;
}

const relative = (got: number, want: number): number =>
  Math.abs(got - want) / Math.abs(want);

/** The largest relative error allowed in each family; the op docs and the report quote these. */
const BOUNDS: Record<string, number> = {
  "normal tail": 2e-14,
  "normal pdf": 2e-15,
  "normal quantile": 1e-12,
  "t tail (df <= 100)": 5e-13,
  "t tail (df > 100)": 1e-10,
  "t pdf": 3e-13,
  "t quantile": 1e-11,
  "chi-square tail (df <= 100)": 2e-13,
  "chi-square tail (df > 100)": 2e-12,
  "chi-square pdf": 2e-12,
  "chi-square quantile": 1e-13,
  "binomial (n > 1000)": 2e-10,
  poisson: 5e-13,
};

describe("the reference values", () => {
  test("every value is within the bound of its family, under the untrusted limits", async () => {
    const worst = new Map<string, { error: number; at: string }>();
    for (const [family, op, input, params, expected] of reference.values) {
      const got = await value(op, input, params);
      const error = relative(got, Number(expected));
      if (error >= (worst.get(family)?.error ?? -1)) {
        worst.set(family, { error, at: `${input} ${JSON.stringify(params)}` });
      }
    }
    for (const [family, w] of worst) {
      process.stdout.write(
        `${family}: worst relative error ${w.error.toExponential(1)} at ${w.at}\n`,
      );
    }
    for (const [family, w] of worst) {
      expect([family, w.error <= (BOUNDS[family] ?? 0)]).toEqual([
        family,
        true,
      ]);
    }
  }, 300_000);

  test("the confidence intervals agree with the reference", async () => {
    let worst = 0;
    for (const [op, input, params, lower, upper] of reference.intervals) {
      const text = await out(baker, op, input, params, UNTRUSTED);
      const found = /^lower: (.*)\nupper: (.*)$/.exec(text);
      if (found === null)
        throw new Error(`${op} ${input} ${JSON.stringify(params)}: ${text}`);
      for (const [got, want] of [
        [Number(found[1]), Number(lower)],
        [Number(found[2]), Number(upper)],
      ] as const) {
        const error = want === 0 ? Math.abs(got) : relative(got, want);
        worst = Math.max(worst, error);
      }
    }
    process.stdout.write(
      `intervals: worst relative error ${worst.toExponential(1)}\n`,
    );
    expect(worst).toBeLessThan(1e-13);
  }, 120_000);
});

const CONTINUOUS: readonly [string, Params, readonly string[]][] = [
  ["normal", {}, ["-20", "-3", "-0.5", "0.25", "1", "2.5", "6"]],
  ["student-t", { df: "0.5" }, ["-30", "-2", "-0.1", "0.5", "3", "200"]],
  ["student-t", { df: "7" }, ["-30", "-2", "-0.1", "0.5", "3", "20"]],
  ["student-t", { df: "5000" }, ["-10", "-2", "0.5", "3"]],
  ["chi-square", { df: "0.5" }, ["0.000001", "0.1", "1", "5", "40"]],
  ["chi-square", { df: "9" }, ["0.1", "3", "9", "20", "80"]],
  ["chi-square", { df: "20000" }, ["19000", "20000", "20500", "21500"]],
];

describe("properties", () => {
  test("the quantile inverts the cdf, and the upper tail quantile the sf", async () => {
    let worst = 0;
    for (const [op, params, points] of CONTINUOUS) {
      for (const x of points) {
        const p = await value(op, x, params);
        // Only where p itself holds the information: a probability near 1 has lost the digits of its tail.
        if (p > 0.999) continue;
        const text = p.toExponential(17);
        const back = await value(op, text, { ...params, what: "quantile" });
        const again = await value(op, back.toExponential(17), params);
        worst = Math.max(worst, relative(again, p));
      }
    }
    process.stdout.write(
      `cdf(quantile(p)): worst relative error ${worst.toExponential(1)}\n`,
    );
    expect(worst).toBeLessThan(1e-9);
  }, 120_000);

  test("cdf + sf is 1, and the normal and t distributions are symmetric", async () => {
    for (const [op, params, points] of CONTINUOUS) {
      for (const x of points) {
        const cdf = await value(op, x, params);
        const sf = await value(op, x, { ...params, what: "sf" });
        expect(Math.abs(cdf + sf - 1)).toBeLessThan(1e-13);
        if (op === "chi-square") continue;
        const mirrored = x.startsWith("-") ? x.slice(1) : `-${x}`;
        expect(await value(op, mirrored, params)).toBe(sf);
      }
    }
  }, 60_000);

  test("the cdf never decreases, across the joins of the algorithms", async () => {
    const sweeps: [string, Params, number, number][] = [
      ["normal", {}, -8, 8],
      ["normal", {}, 2.115, 2.128],
      ["student-t", { df: "3" }, -4, 4],
      ["chi-square", { df: "4" }, 0.01, 20],
      ["chi-square", { df: "1" }, 1.4, 1.6],
    ];
    for (const [op, params, from, to] of sweeps) {
      let last = 0;
      for (let i = 0; i <= 120; i++) {
        const x = (from + ((to - from) * i) / 120).toFixed(6);
        const p = await value(op, x, params);
        expect([op, x, p >= last]).toEqual([op, x, true]);
        last = p;
      }
    }
  }, 60_000);

  test("the binomial cdf is the running sum of the pmf, exactly", async () => {
    let sum: readonly [bigint, bigint] = [0n, 1n];
    for (let k = 0; k <= 12; k++) {
      const params = { n: "12", p: "3/7" };
      const [n, d = "1"] = (
        await out(baker, "binomial", String(k), params)
      ).split("/");
      sum = [
        sum[0] * BigInt(d) + BigInt(n as string) * sum[1],
        sum[1] * BigInt(d),
      ];
      const [cn, cd = "1"] = (
        await out(baker, "binomial", String(k), { ...params, what: "cdf" })
      ).split("/");
      expect(BigInt(cn as string) * sum[1]).toBe(sum[0] * BigInt(cd));
    }
    expect(sum[0]).toBe(sum[1]);
  });

  test("the discrete quantile is the least count that reaches the probability", async () => {
    for (const [op, params] of [
      ["binomial", { n: "5000", p: "0.2" }],
      ["binomial", { n: "40", p: "1/3" }],
      ["poisson", { mean: "3.5" }],
      ["poisson", { mean: "20000" }],
    ] as [string, Params][]) {
      for (const p of ["0.001", "0.3", "0.5", "0.9", "0.999999"]) {
        const k = await value(op, p, { ...params, what: "quantile" });
        expect(
          await value(op, String(k), { ...params, what: "cdf" }),
        ).toBeGreaterThanOrEqual(Number(p));
        if (k > 0) {
          expect(
            await value(op, String(k - 1), { ...params, what: "cdf" }),
          ).toBeLessThan(Number(p));
        }
      }
    }
  }, 60_000);

  test("limits of the distributions: huge arguments, far tails and tiny ones", async () => {
    expect(await value("normal", "1e300", {})).toBe(1);
    expect(await value("normal", "-1e300", {})).toBe(0);
    expect(await value("normal", "1e300", { what: "pdf" })).toBe(0);
    expect(await value("student-t", "1e300", { df: "3" })).toBe(1);
    expect(await value("student-t", "0.00000000001", { df: "3" })).toBeCloseTo(
      0.5,
      9,
    );
    expect(await value("chi-square", "1e200", { df: "3" })).toBe(1);
    expect(await value("chi-square", "1e-200", { df: "3" })).toBeLessThan(
      1e-200,
    );
    expect(await value("normal", "1e-299", { what: "quantile" })).toBeLessThan(
      -36,
    );
    expect(
      await out(baker, "normal", "1e-400", { what: "quantile" }, APPROX),
    ).toBe("error E_RANGE");
    expect(
      await value("chi-square", "0.000001", { df: "0.1", what: "quantile" }),
    ).toBeGreaterThan(0);
  });
});

describe("the exactness rule and the untrusted limits", () => {
  test("a result with no exact form is E_RANGE naming math.mode", async () => {
    for (const [op, input] of [
      ["normal", "1"],
      ["student-t", "1"],
      ["chi-square", "1"],
      ["poisson", "1"],
      ["mean-interval", "1 2"],
      ["proportion-interval", "1"],
      ["standard-deviation", "1 2"],
    ] as const) {
      const r = await bake(baker, op, input);
      expect(r.ok).toBe(false);
      if (!r.ok) {
        expect(r.error.code).toBe("E_RANGE");
        expect(r.error.message).toContain(
          '"Exact or approximate" (math.mode) to approx',
        );
      }
    }
  });

  test("exact results stay exact in approx mode", async () => {
    expect(await out(baker, "mean", "1 2 4", {}, APPROX)).toBe("7/3");
    expect(await out(baker, "binomial", "3", {}, APPROX)).toBe("15/128");
    expect(await out(baker, "correlation", "1 2\n2 4", {}, APPROX)).toBe("1");
    expect(await out(baker, "normal", "0", {}, APPROX)).toBe("1/2");
  });

  test("the hardest parameters of each distribution finish within the untrusted limits", async () => {
    const hard: [string, string, Params][] = [
      ["student-t", "0.9999", { df: "1000000", what: "quantile" }],
      ["student-t", "0.000001", { df: "0.1", what: "quantile" }],
      ["student-t", "1.7", { df: "1000000" }],
      ["chi-square", "1000000", { df: "1000000" }],
      ["chi-square", "0.999999", { df: "1000000", what: "quantile" }],
      ["binomial", "500000", { n: "1000000", p: "0.5", what: "cdf" }],
      ["binomial", "0.999", { n: "1000000", p: "0.5", what: "quantile" }],
      ["binomial", "500", { n: "1000", p: "1/3", what: "cdf" }],
      ["binomial", "0.999", { n: "1000", p: "0.3333", what: "quantile" }],
      ["poisson", "1000000", { mean: "1000000", what: "cdf" }],
      ["poisson", "0.999999", { mean: "1000000", what: "quantile" }],
      [
        "proportion-interval",
        "500000",
        { trials: "1000000", method: "clopper-pearson" },
      ],
    ];
    for (const [op, input, params] of hard) {
      const text = await out(baker, op, input, params, UNTRUSTED);
      expect([op, input, text.startsWith("error")]).toEqual([op, input, false]);
    }
  }, 120_000);

  test("an exact binomial whose integers pass maxIntBits is stopped", async () => {
    const params = { n: "1000", p: "12345678/100000007" };
    expect(await out(baker, "binomial", "500", params, UNTRUSTED)).toBe(
      "error E_LIMIT_VALUE",
    );
  });
});
