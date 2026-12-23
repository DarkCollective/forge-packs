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
 * The finance pack against an oracle written here: fractions over BigInt for the exact results and bisection for the
 * rates, on seeded random cases, with the identities of the subject (present and future value undo each other, the
 * principal of a schedule adds up to the loan, the net present value at the internal rate of return is 0).
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { assembleRuntime } from "@forge/ops";
import { extText } from "@forge/lang";
import type { ForgeRuntime, Value } from "@forge/lang";
import { createBakerCore, UNTRUSTED_LIMITS } from "@forge/worker";
import type { Baker } from "@forge/worker";
import { beforeAll, describe, expect, test } from "vitest";
import { KERNEL, loader, outcome, source } from "./helpers/run.js";

const CALCULUS = readFileSync(
  fileURLToPath(new URL("../../calculus/vocab/calculus.fth", import.meta.url)),
  "utf8",
);
const HASH = "081255c6a84119ae139c30e045873a8f6096786dca5325e02bf1ef1f192f236f";

// ---- the oracle ----

type Q = readonly [bigint, bigint];
const gcd = (a: bigint, b: bigint): bigint => (b === 0n ? (a < 0n ? -a : a) : gcd(b, a % b));
const q = (n: bigint, d = 1n): Q => {
  const g = gcd(n, d) * (d < 0n ? -1n : 1n);
  return [n / g, d / g];
};
const add = (a: Q, b: Q): Q => q(a[0] * b[1] + b[0] * a[1], a[1] * b[1]);
const neg = (a: Q): Q => [-a[0], a[1]];
const sub = (a: Q, b: Q): Q => add(a, neg(b));
const mul = (a: Q, b: Q): Q => q(a[0] * b[0], a[1] * b[1]);
const div = (a: Q, b: Q): Q => q(a[0] * b[1], a[1] * b[0]);
const power = (a: Q, n: number): Q => [a[0] ** BigInt(n), a[1] ** BigInt(n)];
const ONE = q(1n);
const ZERO = q(0n);

/** The printed form of a fraction: an integer, a terminating decimal or n/d. */
function show([n, d]: Q): string {
  let rest = d;
  let two = 0;
  let five = 0;
  for (; rest % 2n === 0n; two++) rest /= 2n;
  for (; rest % 5n === 0n; five++) rest /= 5n;
  if (rest !== 1n) return `${n}/${d}`;
  const k = Math.max(two, five);
  return point((n * 10n ** BigInt(k)) / d, k);
}

/** The integer n over 10^k. */
function point(n: bigint, k: number): string {
  const digits = (n < 0n ? -n : n).toString().padStart(k + 1, "0");
  const body = k === 0 ? digits : `${digits.slice(0, -k)}.${digits.slice(-k)}`;
  return n < 0n ? `-${body}` : body;
}

/** x in units of 10^-p, rounded half away from zero. */
function units([n, d]: Q, p: number): bigint {
  const scaled = (n < 0n ? -n : n) * 10n ** BigInt(p);
  const r = (2n * scaled + d) / (2n * d);
  return n < 0n ? -r : r;
}

const series = (r: Q, n: number): Q =>
  r[0] === 0n ? q(BigInt(n)) : div(sub(power(add(ONE, r), n), ONE), r);
const annuity = (r: Q, n: number, due: number): Q =>
  mul(add(ONE, mul(r, q(BigInt(due)))), series(r, n));
const fvOf = (v: Q, p: Q, r: Q, n: number, due: number): Q =>
  neg(add(mul(v, power(add(ONE, r), n)), mul(p, annuity(r, n, due))));
const npv = (flows: readonly Q[], r: Q): Q =>
  flows.reduceRight((acc, c) => add(div(acc, add(ONE, r)), c), ZERO);

/** Roots of f on (lo, hi] by a fine grid and bisection (simple roots only). */
function roots(f: (x: number) => number, lo: number, hi: number, cells = 4000): number[] {
  const found: number[] = [];
  let a = lo;
  for (let i = 1; i <= cells; i++) {
    const b = lo + ((hi - lo) * i) / cells;
    if (Math.sign(f(a)) * Math.sign(f(b)) < 0) {
      let [x, y] = [a, b];
      for (let j = 0; j < 100; j++) {
        const m = (x + y) / 2;
        if (Math.sign(f(m)) === Math.sign(f(x))) x = m;
        else y = m;
      }
      found.push(x);
    } else if (f(b) === 0) found.push(b);
    a = b;
  }
  return found;
}

/** A seeded generator (mulberry32), so a failure can be run again. */
function rng(seed: number): (lo: number, hi: number) => number {
  let s = seed >>> 0;
  return (lo, hi) => {
    s = (s + 0x6d2b79f5) >>> 0;
    let t = Math.imul(s ^ (s >>> 15), 1 | s);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return lo + Math.floor((((t ^ (t >>> 14)) >>> 0) / 4294967296) * (hi - lo + 1));
  };
}

// ---- the pack ----

let baker: Baker;
beforeAll(async () => {
  baker = createBakerCore({ packLoader: loader(true) });
  await baker.init({ packs: [...KERNEL, "finance"] });
}, 120_000);

async function run(
  op: string,
  input: string,
  params: Record<string, string> = {},
  approx = false,
): Promise<string> {
  const r = await outcome(baker, `finance:${op}`, input, params, approx);
  return r.ok ? r.text : `error ${r.code}`;
}

const text = ([n, d]: Q): string => (d === 1n ? `${n}` : `${n}/${d}`);

describe("level payments against the oracle", () => {
  test("future value, present value and payment, exactly, and they undo each other", async () => {
    const rand = rng(1);
    for (let i = 0; i < 60; i++) {
      const r = i % 10 === 0 ? ZERO : q(BigInt(rand(-30, 40)), BigInt(rand(100, 400)));
      const n = rand(1, 40);
      const v = q(BigInt(rand(-100000, 100000)), 100n);
      const p = q(BigInt(rand(-5000, 5000)), 100n);
      const due = rand(0, 1);
      const w = fvOf(v, p, r, n, due);
      const params = {
        rate: text(r),
        nper: String(n),
        timing: due === 1 ? "begin" : "end",
      };
      const note = `case ${i}`;
      expect(await run("future-value", text(v), { ...params, pmt: text(p) }), note).toBe(show(w));
      const back = await run("present-value", text(w), { ...params, pmt: text(p) });
      expect(back, note).toBe(show(v));
      expect(await run("payment", text(v), { ...params, fv: text(w) }), note).toBe(show(p));
    }
  }, 120_000);

  test("the number of periods is found and proved when it is whole", async () => {
    const rand = rng(2);
    for (let i = 0; i < 25; i++) {
      const r = q(BigInt(rand(1, 20)), 100n);
      const n = rand(1, 60);
      const v = q(BigInt(-rand(100, 5000)));
      const p = q(BigInt(-rand(0, 100)));
      const w = fvOf(v, p, r, n, 0);
      const got = await run("number-of-periods", text(v), {
        rate: text(r),
        pmt: text(p),
        fv: text(w),
      });
      expect(got, `case ${i}`).toBe(String(n));
    }
  }, 120_000);

  test("a number of periods that is not whole, against the logarithm", async () => {
    const got = await run("number-of-periods", "10000", { rate: "1%", pmt: "-150" }, true);
    const want = Math.log(-150 / 0.01 / (10000 - 150 / 0.01)) / Math.log(1.01);
    expect(Number(got.slice(1))).toBeCloseTo(want, 9);
  });

  test("a simple rate is proved; any other agrees with bisection", async () => {
    const rand = rng(3);
    for (let i = 0; i < 20; i++) {
      const r = q(BigInt(rand(1, 30)), 100n);
      const n = rand(2, 36);
      const p = q(BigInt(-rand(10, 500)));
      // The present value that makes r the rate, so r is an exact root.
      const v = div(neg(mul(p, series(r, n))), power(add(ONE, r), n));
      const exact = await run("rate-per-period", text(v), { nper: String(n), pmt: text(p) });
      expect(exact, `case ${i}`).toBe(show(r));
    }
    for (let i = 0; i < 20; i++) {
      const [v, p, n] = [rand(1000, 100000), rand(10, 900), rand(12, 360)];
      if (p * n <= v) continue;
      const got = await run("rate-per-period", String(v), { nper: String(n), pmt: `-${p}` }, true);
      const f = (r: number): number => v - (p * (1 - (1 + r) ** -n)) / r;
      const [want] = roots(f, 1e-7, 2);
      expect(
        Math.abs(Number(got.replace("~", "")) - (want ?? NaN)),
        `case ${i}: ${got}`,
      ).toBeLessThan(1e-8);
    }
  }, 120_000);

  test("effective and nominal rates undo each other", async () => {
    const rand = rng(4);
    for (let i = 0; i < 15; i++) {
      const m = rand(1, 12);
      const j = q(BigInt(rand(-20, 30)), 100n);
      const e = sub(power(add(ONE, div(j, q(BigInt(m)))), m), ONE);
      const compounds = String(m);
      expect(await run("effective-rate", text(j), { compounds }), `case ${i}`).toBe(show(e));
      expect(await run("nominal-rate", text(e), { compounds }), `case ${i}`).toBe(show(j));
    }
  }, 120_000);
});

describe("cash flows against the oracle", () => {
  test("net present value, exactly", async () => {
    const rand = rng(5);
    for (let i = 0; i < 30; i++) {
      const flows = Array.from({ length: rand(1, 30) }, () => q(BigInt(rand(-999, 999)), 10n));
      const r = q(BigInt(rand(-50, 50)), 100n);
      const got = await run("net-present-value", flows.map(text).join(", "), { rate: text(r) });
      expect(got, `case ${i}`).toBe(show(npv(flows, r)));
    }
  }, 120_000);

  test("flows built from chosen rates give exactly those rates, and their present value there is 0", async () => {
    const rand = rng(6);
    for (let i = 0; i < 25; i++) {
      const rates = new Map<string, Q>();
      const count = rand(1, 4);
      for (let j = 0; j < count; j++) {
        const r = q(BigInt(rand(-18, 30)), BigInt([20, 40, 100][rand(0, 2)] ?? 20));
        rates.set(text(r), r);
      }
      // The product of (x - (1 + r)), highest power first, is the list of the flows.
      let flows: Q[] = [ONE];
      for (const r of rates.values()) {
        const x = add(ONE, r);
        flows = [...flows, ZERO].map((c, k) => sub(c, mul(x, flows[k - 1] ?? ZERO)));
      }
      const sorted = [...rates.values()].sort((a, b) => (a[0] * b[1] < b[0] * a[1] ? -1 : 1));
      const got = await run("internal-rate", flows.map(text).join(" "));
      const want =
        sorted.length === 1
          ? show(sorted[0] ?? ZERO)
          : [`several internal rates of return (${sorted.length}):`, ...sorted.map(show)].join(
              "\n",
            );
      expect(got, `case ${i}: ${flows.map(text).join(" ")}`).toBe(want);
      for (const r of sorted) expect(npv(flows, r)).toEqual(ZERO);
    }
  }, 120_000);

  test("random flows: the rates agree with bisection, one or several or none", async () => {
    const rand = rng(7);
    for (let i = 0; i < 40; i++) {
      const flows = Array.from({ length: rand(2, 8) }, () => rand(-500, 500));
      if (flows[0] === 0 || flows.at(-1) === 0) continue;
      const f = (x: number): number => flows.reduce((acc, c) => acc * x + c, 0);
      const want = roots(f, 1e-6, 40, 40000).map((x) => x - 1);
      const got = await run("internal-rate", flows.join(" "), {}, true);
      const note = `case ${i}: ${flows.join(" ")} -> ${got}`;
      // The grid does not see roots above 39; the cases here have none when Cauchy's bound allows them.
      const values = got.startsWith("error")
        ? []
        : got
            .split("\n")
            .filter((line) => !line.startsWith("several"))
            .map((line) => {
              const [n, d] = line.replace("~", "").split("/");
              return Number(n) / Number(d ?? 1);
            });
      const near = values.filter((v) => v < 39);
      expect(near.length, note).toBe(want.length);
      near.forEach((v, k) => expect(v, note).toBeCloseTo(want[k] ?? NaN, 7));
    }
  }, 120_000);

  test("the largest cases finish within the untrusted limits", async () => {
    // 31 flows with 30 changes of sign: the Sturm count.
    const flows = Array.from({ length: 31 }, (_, i) => (i % 2 === 0 ? -100 - i : 101 + i));
    expect(await run("internal-rate", flows.join(" "), {}, true)).not.toContain("E_LIMIT");
    expect(await run("rate-per-period", "-1000", { nper: "1200", pmt: "10" }, true)).toMatch(/^~/);
    const long = Array.from({ length: 600 }, (_, i) => (i === 0 ? "-1000" : "3")).join(" ");
    expect(await run("internal-rate", long, {}, true)).toMatch(/^~/);
    expect(await run("amortisation", "1000000", { rate: "5%/12", nper: "600" })).toContain(
      "\n600 ",
    );
  }, 120_000);
});

describe("amortisation", () => {
  test("the principal adds up to the loan, each line follows the rounding rule, the balance ends at 0", async () => {
    const rand = rng(8);
    for (let i = 0; i < 20; i++) {
      const places = rand(0, 3);
      const amount = BigInt(rand(1000, 1000000));
      const r = q(BigInt(rand(1, 20)), 1200n);
      const n = rand(1, 120);
      const params = { rate: text(r), nper: String(n), places: String(places) };
      const loan = point(amount, places);
      const got = await run("amortisation", loan, params);
      const exact = div(
        mul(mul(q(amount, 10n ** BigInt(places)), r), power(add(ONE, r), n)),
        sub(power(add(ONE, r), n), ONE),
      );
      const level = units(exact, places);
      const lines = got.split("\n").slice(1);
      let balance = amount;
      let principalSum = 0n;
      lines.forEach((line, k) => {
        const [t, payment, interest, principal, left] = line.split(" ");
        const due = units(q(balance * r[0], r[1]), 0);
        expect(t).toBe(String(k + 1));
        expect(interest).toBe(point(due, places));
        if (k < lines.length - 1) expect(payment).toBe(point(level, places));
        const paid = k < lines.length - 1 ? level - due : balance;
        expect(principal).toBe(point(paid, places));
        balance -= paid;
        principalSum += paid;
        expect(left).toBe(point(balance, places));
      });
      expect(balance, `case ${i}`).toBe(0n);
      expect(principalSum, `case ${i}`).toBe(amount);
      expect(await run("amortisation-totals", loan, params)).toContain(`total principal: ${loan}`);
    }
  }, 120_000);
});

describe("the policy for results with no exact form (MD10)", () => {
  test("exact mode names math.mode; approx mode marks the decimal", async () => {
    const r = await outcome(baker, "finance:internal-rate", "-1 0 2");
    expect(r).toMatchObject({ ok: false, code: "E_RANGE" });
    expect(!r.ok && r.message).toContain("math.mode");
    const got = await run("internal-rate", "-1 0 2", {}, true);
    expect(got.startsWith("~")).toBe(true);
    expect(Number(got.slice(1))).toBeCloseTo(Math.SQRT2 - 1, 12);
  });
});

// ---- the library ----

describe("finance:lib", () => {
  let rt: ForgeRuntime;
  const shown = (v: Value): string => (v.tag === "ext" ? extText(v.kind, v.v) : String(v.v));
  async function fl(code: string): Promise<string> {
    const r = await rt.run(`USING: finance calculus symlib sym math ; ${code}`, {
      options: { "math.mode": "approx" },
      limits: UNTRUSTED_LIMITS,
    });
    if (!r.ok) throw new Error(`${r.error.code}: ${r.error.message}`);
    return r.stack.map(shown).join(" ");
  }

  beforeAll(async () => {
    rt = assembleRuntime(await loader(false).loadBundle("all", KERNEL));
    rt.load(CALCULUS, { unit: "calculus.fth", trusted: false });
    rt.load(source, { unit: "finance.fth", trusted: false });
  }, 120_000);

  test("its content hash is pinned", async () => {
    expect(await fl("finance:lib symlib:hash")).toBe(HASH);
  });

  test("calculus differentiates the future value with respect to the rate: central difference", async () => {
    const value = (r: number): number => -(-1000 * (1 + r) ** 10 - 100 * (((1 + r) ** 10 - 1) / r));
    for (const rate of [0.01, 0.05, 0.2, -0.3]) {
      const got = await fl(
        `sym"fvalue(-1000, -100, r, 10)" "r" finance:lib calculus:lib symlib:merge calculus:deriv-with ` +
          `{ { "r" ${rate.toFixed(3)} } } >record sym:eval math:>num`,
      );
      const h = 1e-6;
      const difference = (value(rate + h) - value(rate - h)) / (2 * h);
      expect(Math.abs(Number(got) / difference - 1)).toBeLessThan(1e-6);
    }
  });

  test("the functions evaluate in sym:eval through finance:with-functions", async () => {
    const got = await fl(
      `sym"fvalue(-1000, -100, r, 2) + effrate(r, 2)" { { "r" rat"1/10" } } >record finance:with-functions sym:eval`,
    );
    expect(got).toBe("568041/400"); // 1000*1.21 + 100*2.1 + (1.05^2 - 1)
  });

  test("section tvm writes a call out as its formula", async () => {
    expect(await fl(`sym"growth(r, 3)" finance:lib "tvm" sym:rewrite sym:>str`)).toBe("(1+r)^3");
  });
});
