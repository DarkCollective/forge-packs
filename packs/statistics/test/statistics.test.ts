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
 * The descriptive statistics and regression against an oracle written here (rational arithmetic on bigints), for seeded
 * random fractions, and their behaviour on large inputs under the untrusted limits.
 */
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

interface Q {
  readonly n: bigint;
  readonly d: bigint;
}
const gcd = (a: bigint, b: bigint): bigint => (b === 0n ? (a < 0n ? -a : a) : gcd(b, a % b));
const q = (n: bigint, d = 1n): Q => {
  const g = gcd(n, d) * (d < 0n ? -1n : 1n);
  return { n: n / g, d: d / g };
};
const add = (a: Q, b: Q): Q => q(a.n * b.d + b.n * a.d, a.d * b.d);
const sub = (a: Q, b: Q): Q => q(a.n * b.d - b.n * a.d, a.d * b.d);
const mul = (a: Q, b: Q): Q => q(a.n * b.n, a.d * b.d);
const div = (a: Q, b: Q): Q => q(a.n * b.d, a.d * b.n);
const text = (a: Q): string => (a.d === 1n ? String(a.n) : `${a.n}/${a.d}`);
const cmp = (a: Q, b: Q): number => Number(sub(a, b).n > 0n) - Number(sub(a, b).n < 0n);
const sum = (xs: readonly Q[]): Q => xs.reduce(add, q(0n));
const mean = (xs: readonly Q[]): Q => div(sum(xs), q(BigInt(xs.length)));
/** The sum of the products of the deviations from the means. */
const co = (xs: readonly Q[], ys: readonly Q[]): Q => {
  const mx = mean(xs);
  const my = mean(ys);
  return sum(xs.map((x, i) => mul(sub(x, mx), sub(ys[i] as Q, my))));
};

/** A seeded generator, so that a failure reproduces. */
function generator(seed: number): () => Q {
  let s = seed;
  const next = (bound: number): number => {
    s = (s * 48271) % 2147483647;
    return s % bound;
  };
  return () => q(BigInt(next(2001) - 1000), BigInt(next(12) + 1));
}

describe("exactness over fractions", () => {
  test("mean, median, variance, covariance and the line agree with the oracle", async () => {
    const draw = generator(7);
    for (let round = 0; round < 40; round++) {
      const n = 3 + (round % 17);
      const xs = Array.from({ length: n }, draw);
      const ys = Array.from({ length: n }, draw);
      const list = xs.map(text).join(" ");
      const pairs = xs.map((x, i) => `${text(x)} ${text(ys[i] as Q)}`).join("\n");
      const sorted = [...xs].sort(cmp);
      const half = Math.floor(n / 2);
      const median =
        n % 2 === 1
          ? (sorted[half] as Q)
          : div(add(sorted[half - 1] as Q, sorted[half] as Q), q(2n));
      expect(await out(baker, "mean", list)).toBe(text(mean(xs)));
      expect(await out(baker, "median", list)).toBe(text(median));
      expect(await out(baker, "variance", list)).toBe(text(div(co(xs, xs), q(BigInt(n - 1)))));
      expect(await out(baker, "covariance", pairs, { kind: "population" })).toBe(
        text(div(co(xs, ys), q(BigInt(n)))),
      );
      const slope = div(co(xs, ys), co(xs, xs));
      const intercept = sub(mean(ys), mul(slope, mean(xs)));
      const r2 = div(mul(co(xs, ys), co(xs, ys)), mul(co(xs, xs), co(ys, ys)));
      expect(await out(baker, "regression", pairs)).toBe(
        `slope: ${text(slope)}\nintercept: ${text(intercept)}\nr-squared: ${text(r2)}`,
      );
      const residuals = xs.map((x, i) => sub(ys[i] as Q, add(intercept, mul(slope, x))));
      expect(await out(baker, "residuals", pairs)).toBe(residuals.map(text).join("\n"));
    }
  }, 60_000);

  test("a polynomial fit recovers the polynomial that made the data", async () => {
    const coefficients = [q(1n, 3n), q(-5n, 7n), q(2n), q(1n, 11n)];
    const lines = [-2n, -1n, 0n, 1n, 3n, 5n, 8n].map((i) => {
      const x = q(i, 2n);
      let y = q(0n);
      for (let k = coefficients.length - 1; k >= 0; k--) y = add(mul(y, x), coefficients[k] as Q);
      return `${text(x)} ${text(y)}`;
    });
    expect(await out(baker, "polynomial-fit", lines.join("\n"), { degree: "3" })).toBe(
      coefficients.map((c, i) => `c${i}: ${text(c)}`).join("\n"),
    );
  });

  test("approx mode gives the standard deviation and r to the last digits", async () => {
    const got = await out(baker, "standard-deviation", "1 2 3 4", {}, { approx: true });
    expect(Number(got)).toBeCloseTo(Math.sqrt(5 / 3), 15);
    const r = await out(baker, "correlation", "1 2\n2 3\n3 5", {}, { approx: true });
    expect(Number(r)).toBeCloseTo(Math.sqrt(27 / 28), 15);
  });
});

describe("histogram", () => {
  const rows = (t: string): string[][] => t.split("\n").map((l) => l.split(" "));
  const read = (t = ""): Q => {
    const [n = "", d = "1"] = t.split("/");
    return q(BigInt(n), BigInt(d));
  };
  test("random fractions are each in the one bin that holds them", async () => {
    let seed = 7;
    const next = (n: number): number => (seed = (seed * 48271) % 2147483647) % n;
    for (let round = 0; round < 40; round++) {
      const xs = Array.from({ length: 1 + next(60) }, () =>
        q(BigInt(next(2000) - 1000), BigInt(1 + next(12))),
      );
      const top = xs.reduce((a, b) => (cmp(a, b) < 0 ? b : a));
      const bins = round % 2 === 0 ? 0 : 1 + next(12);
      const got = rows(
        await out(baker, "histogram", xs.map(text).join(" "), { bins: String(bins) }),
      );
      if (bins > 0) expect(got).toHaveLength(bins);
      got.forEach(([low, high, count, share], i) => {
        const closed = bins > 0 && i === bins - 1 && cmp(read(high), top) === 0;
        const inside = xs.filter(
          (x) => cmp(x, read(low)) >= 0 && cmp(x, read(high)) < (closed ? 1 : 0),
        );
        expect([round, i, count]).toEqual([round, i, String(inside.length)]);
        expect(share).toBe(text(q(BigInt(inside.length), BigInt(xs.length))));
        if (i > 0) expect(low).toBe(got[i - 1]?.[1]);
      });
      expect(got.reduce((n, r) => n + Number(r[2]), 0)).toBe(xs.length);
    }
  }, 60_000);
});

describe("large inputs under the untrusted limits", () => {
  const LIMITS = { trust: "untrusted" } as const;
  const count = 5000;
  const list = Array.from({ length: count }, (_, i) => String((i * 7919) % 10007)).join("\n");
  const pairs = Array.from({ length: count }, (_, i) => `${i},${(i * 7919) % 10007}`).join("\n");

  test("every descriptive op finishes on 5000 values", async () => {
    for (const op of ["summary", "mode", "frequencies", "histogram", "quantile", "variance"]) {
      const got = await out(baker, op, list, {}, LIMITS);
      expect([op, got.startsWith("error")]).toEqual([op, false]);
    }
    for (const op of ["correlation", "regression", "residuals", "polynomial-fit"]) {
      const options = op === "correlation" ? { ...LIMITS, approx: true } : LIMITS;
      const got = await out(baker, op, pairs, {}, options);
      expect([op, got.startsWith("error")]).toEqual([op, false]);
    }
  }, 120_000);

  test("fractions whose common denominator grows without bound are stopped by a limit", async () => {
    const primes: number[] = [];
    for (let i = 2; primes.length < 3000; i++) {
      if (primes.every((p) => i % p !== 0)) primes.push(i);
    }
    const got = await out(baker, "total", primes.map((p) => `1/${p}`).join(" "), {}, LIMITS);
    expect(got).toMatch(/^error E_LIMIT_/);
  }, 60_000);
});

describe("sums", () => {
  test("are those of rational arithmetic, for one column and two", async () => {
    let s = 5n;
    const next = (): Q => {
      s = (s * 48271n) % 2147483647n;
      return q((s % 41n) - 20n, (s % 7n) + 1n);
    };
    const plus = (a: Q, b: Q): Q => q(a.n * b.d + b.n * a.d, a.d * b.d);
    const product = (a: Q, b: Q): Q => q(a.n * b.n, a.d * b.d);
    const show = (x: Q): string => (x.d === 1n ? `${x.n}` : `${x.n}/${x.d}`);
    const total = (l: Q[]): string => show(l.reduce(plus, q(0n)));
    for (let n = 1; n <= 40; n += 3) {
      const xs = Array.from({ length: n }, next);
      const ys = Array.from({ length: n }, next);
      const x2 = total(xs.map((x) => product(x, x)));
      const pairs = xs.map((x, i) => `${show(x)} ${show(ys[i] as Q)}`).join("\n");
      expect(await out(baker, "sums", xs.map(show).join(", "))).toBe(
        `count: ${n}\nsum x: ${total(xs)}\nsum x^2: ${x2}`,
      );
      expect(await out(baker, "sums", pairs, { columns: "two" })).toBe(
        [
          `count: ${n}`,
          `sum x: ${total(xs)}`,
          `sum y: ${total(ys)}`,
          `sum x^2: ${x2}`,
          `sum y^2: ${total(ys.map((y) => product(y, y)))}`,
          `sum x*y: ${total(xs.map((x, i) => product(x, ys[i] as Q)))}`,
        ].join("\n"),
      );
    }
  });
});
