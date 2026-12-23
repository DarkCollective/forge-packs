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
 * The ops against oracles written here: a sieve, brute force and BigInt arithmetic, on exhaustive small ranges and on
 * seeded random inputs; then the largest inputs under the limits of an untrusted run.
 */
import type { Baker } from "@forge/worker";
import { afterAll, beforeAll, describe, expect, test } from "vitest";
import { out, startBaker } from "./run.js";

let baker: Baker;
beforeAll(async () => {
  baker = await startBaker();
}, 120_000);
afterAll(async () => {
  await baker.dispose();
});

const run = (op: string, input: unknown, params: Record<string, string> = {}): Promise<string> =>
  out(baker, op, String(input), params, { trust: "untrusted" });

/** xorshift32, so that a failure can be repeated. */
function random(seed: number): (n: number) => number {
  let s = seed >>> 0;
  return (n) => {
    s ^= s << 13;
    s >>>= 0;
    s ^= s >>> 17;
    s ^= s << 5;
    s >>>= 0;
    return s % n;
  };
}

const range = (from: number, to: number): number[] =>
  Array.from({ length: to - from + 1 }, (_, i) => from + i);
const abs = (a: bigint): bigint => (a < 0n ? -a : a);
const gcd = (a: bigint, b: bigint): bigint => (b === 0n ? abs(a) : gcd(b, a % b));
const mod = (a: bigint, m: bigint): bigint => ((a % m) + m) % m;
function powmod(b: bigint, e: bigint, m: bigint): bigint {
  let r = 1n % m;
  let x = mod(b, m);
  for (let k = e; k > 0n; k >>= 1n) {
    if (k & 1n) r = (r * x) % m;
    x = (x * x) % m;
  }
  return r;
}

const SIEVE = 20_000;
const composite = new Uint8Array(SIEVE);
for (let p = 2; p * p < SIEVE; p++) for (let m = p * p; m < SIEVE; m += p) composite[m] = 1;
const isPrime = (n: number): boolean => n >= 2 && composite[n] === 0;

/** Miller-Rabin with its own bases, for factors above the sieve. */
function probablyPrime(n: bigint): boolean {
  if (n < BigInt(SIEVE)) return isPrime(Number(n));
  let d = n - 1n;
  let s = 0;
  while (d % 2n === 0n) {
    d /= 2n;
    s++;
  }
  return [2n, 325n, 9375n, 28178n, 450775n, 9780504n, 1795265022n].every((a) => {
    if (a % n === 0n) return true;
    let x = powmod(a, d, n);
    if (x === 1n || x === n - 1n) return true;
    for (let i = 1; i < s; i++) {
      x = (x * x) % n;
      if (x === n - 1n) return true;
    }
    return false;
  });
}

/** The product of the printed factorisation, each base checked to be prime. */
function multiplyBack(text: string): bigint {
  return text.split(" * ").reduce((product, part) => {
    const [p = "", e = "1"] = part.replace(" (probable prime)", "").split("^");
    if (p !== "-1" && p !== "1") expect(probablyPrime(BigInt(p)), part).toBe(true);
    return product * BigInt(p) ** BigInt(e);
  }, 1n);
}

describe("primes and factors", () => {
  test("primality against a sieve from -3 to 1500 and on seeded larger numbers", async () => {
    const r = random(1);
    for (const n of [...range(-3, 1500), ...range(1, 200).map(() => r(SIEVE))]) {
      const expected = n < 2 ? "neither prime nor composite" : isPrime(n) ? "prime" : "composite";
      expect(await run("primality", n), String(n)).toBe(expected);
    }
  });

  test("Carmichael numbers and strong pseudoprimes are composite", async () => {
    for (const n of [
      561n,
      1105n,
      1729n,
      2465n,
      2821n,
      6601n,
      8911n,
      41041n,
      825265n,
      321197185n,
      5394826801n,
      232250619601n,
      9746347772161n,
      2047n,
      1373653n,
      25326001n,
      3215031751n,
      2152302898747n,
      3474749660383n,
      341550071728321n,
      3825123056546413051n,
    ]) {
      expect(await run("primality", n), String(n)).toBe("composite");
      expect(multiplyBack(await run("factor", n)), String(n)).toBe(n);
    }
  });

  test("next and previous prime against the sieve", async () => {
    for (const n of range(0, 300)) {
      let up = n + 1;
      while (!isPrime(up)) up++;
      let down = n - 1;
      while (down >= 2 && !isPrime(down)) down--;
      expect(await run("next-prime", n), `next ${n}`).toBe(String(up));
      expect(await run("prev-prime", n), `prev ${n}`).toBe(
        down >= 2 ? String(down) : "error E_RANGE",
      );
    }
  });

  test("factors multiply back and are primes", async () => {
    for (const n of range(1, 600)) expect(multiplyBack(await run("factor", n))).toBe(BigInt(n));
    const r = random(2);
    for (let i = 0; i < 80; i++) {
      const n = BigInt(r(1_000_000_000) + 1) * BigInt(r(1_000_000) + 1) * (i % 2 ? -1n : 1n);
      expect(multiplyBack(await run("factor", n)), String(n)).toBe(n);
    }
  });
});

describe("divisor functions against brute force", () => {
  test("1 to 200", async () => {
    for (const n of range(1, 200)) {
      const divisors = range(1, n).filter((d) => n % d === 0);
      const units = range(1, n).filter((a) => gcd(BigInt(a), BigInt(n)) === 1n);
      let lambda = 1;
      while (!units.every((a) => powmod(BigInt(a), BigInt(lambda), BigInt(n)) === 1n % BigInt(n)))
        lambda++;
      const primes = divisors.filter(isPrime);
      const squareFree = divisors.every((d) => d === 1 || n % (d * d) !== 0);
      const mu = squareFree ? (primes.length % 2 === 0 ? 1 : -1) : 0;
      expect(await run("divisors", n)).toBe(divisors.join("\n"));
      expect(await run("divisor-count", n)).toBe(String(divisors.length));
      expect(await run("divisor-sum", n)).toBe(String(divisors.reduce((a, b) => a + b, 0)));
      expect(await run("totient", n)).toBe(String(units.length));
      expect(await run("carmichael", n)).toBe(String(lambda));
      expect(await run("mobius", n), `mobius ${n}`).toBe(String(mu));
    }
  });
});

describe("congruences", () => {
  test("the Chinese remainder theorem against brute force, coprime or not", async () => {
    const r = random(3);
    for (let i = 0; i < 300; i++) {
      const system = range(1, 1 + r(4)).map(() => ({ a: r(61) - 30, m: 1 + r(12) }));
      let lcm = 1n;
      for (const { m } of system) lcm = (lcm * BigInt(m)) / gcd(lcm, BigInt(m));
      const x = range(0, Number(lcm) - 1).find((v) =>
        system.every(({ a, m }) => (v - a) % m === 0),
      );
      const input = system.map(({ a, m }) => `${a} ${m}`).join("\n");
      expect(await run("crt", input), input).toBe(
        x === undefined ? "error E_RANGE" : `x = ${x} mod ${lcm}`,
      );
    }
  });

  test("linear Diophantine equations: the general solution solves them and misses none", async () => {
    const r = random(4);
    const term = (text: string): [bigint, bigint] => {
      const m = /^(?:(-?\d+)(?: ([+-]) (\d*)t)?|(-?)(\d*)t)$/.exec(text);
      if (!m) throw new Error(`no term: ${text}`);
      if (m[1] !== undefined) return [BigInt(m[1]), m[2] ? BigInt(`${m[2]}${m[3] || "1"}`) : 0n];
      return [0n, BigInt(`${m[4] ?? ""}${m[5] || "1"}`)];
    };
    for (let i = 0; i < 300; i++) {
      const [a, b, c] = [BigInt(r(41) - 20), BigInt(r(41) - 20), BigInt(r(81) - 40)];
      const text = await run("diophantine", `${a} ${b} ${c}`);
      const g = gcd(a, b);
      if (g === 0n) {
        expect(text).toBe(c === 0n ? "every pair of integers x, y is a solution" : "error E_RANGE");
        continue;
      }
      if (c % g !== 0n) {
        expect(text, `${a} ${b} ${c}`).toBe("error E_RANGE");
        continue;
      }
      const [x = "", y = ""] = text.split("\n").map((line) => line.slice(4));
      const [x0, xk] = term(x);
      const [y0, yk] = term(y);
      for (const t of [0n, 1n, -7n]) expect(a * (x0 + xk * t) + b * (y0 + yk * t), text).toBe(c);
      // The step is the smallest there is: (xk, yk) is primitive for a x + b y = 0.
      expect(gcd(xk, yk), text).toBe(1n);
      if (b !== 0n)
        expect(x0 >= 0n && x0 < abs(xk === 0n ? 1n : xk) + (xk === 0n ? 1n : 0n)).toBe(true);
    }
  });

  test("order and primitive root against brute force, moduli 1 to 160", async () => {
    for (const m of range(1, 160)) {
      const units = range(1, m).filter((a) => gcd(BigInt(a), BigInt(m)) === 1n);
      const orderOf = (a: number): number => {
        let k = 1;
        while (powmod(BigInt(a), BigInt(k), BigInt(m)) !== 1n % BigInt(m)) k++;
        return k;
      };
      const generator = m === 1 ? 0 : units.find((a) => orderOf(a) === units.length);
      expect(await run("primitive-root", m), `root ${m}`).toBe(
        generator === undefined ? "error E_RANGE" : String(generator),
      );
      for (const a of [2, 3, m - 1, m + 5]) {
        const expected = gcd(BigInt(a), BigInt(m)) === 1n ? String(orderOf(a)) : "error E_RANGE";
        expect(await run("order", a, { modulus: String(m) }), `${a} mod ${m}`).toBe(expected);
      }
    }
  });

  test("the Jacobi symbol as a product of Legendre symbols", async () => {
    const legendre = (a: number, p: number): number => {
      if (mod(BigInt(a), BigInt(p)) === 0n) return 0;
      return powmod(BigInt(a), BigInt((p - 1) / 2), BigInt(p)) === 1n ? 1 : -1;
    };
    for (let n = 1; n <= 75; n += 2) {
      for (const a of range(-12, 40)) {
        let rest = n;
        let symbol = 1;
        for (let p = 3; rest > 1; p += 2)
          while (rest % p === 0) {
            symbol *= legendre(a, p);
            rest /= p;
          }
        expect(await run("jacobi", a, { n: String(n) }), `(${a}/${n})`).toBe(String(symbol + 0));
      }
    }
  });

  test("square roots modulo every prime below 100", async () => {
    for (const p of range(2, 100).filter(isPrime)) {
      for (const a of range(0, p - 1)) {
        const roots = range(0, p - 1).filter((x) => (x * x) % p === a);
        expect(await run("sqrt-mod", a, { p: String(p) }), `${a} mod ${p}`).toBe(
          roots.length ? roots.join(", ") : "error E_RANGE",
        );
      }
    }
  });

  test("square roots modulo large primes with a high power of 2 in p - 1", async () => {
    const r = random(5);
    // 998244353 = 119 * 2^23 + 1, 2013265921 = 15 * 2^27 + 1, and 2^61 - 1.
    for (const p of [998244353n, 2013265921n, 2305843009213693951n]) {
      for (let i = 0; i < 15; i++) {
        const x = BigInt(r(1_000_000_000) + 1) % p;
        const roots = [x, p - x].sort((a, b) => (a < b ? -1 : 1));
        expect(await run("sqrt-mod", (x * x) % p, { p: String(p) })).toBe(roots.join(", "));
      }
    }
  });
});

/** The terms of a printed continued fraction without a period. */
const terms = (text: string): bigint[] =>
  text
    .slice(1, -1)
    .split(/[;,] /)
    .map((t) => BigInt(t));

/** The terms of the square root of a non-square, by the recurrence on (m + sqrt(n)) / d. */
function surd(n: bigint): { a0: bigint; period: bigint[] } {
  let a0 = 0n;
  while ((a0 + 1n) * (a0 + 1n) <= n) a0++;
  const period: bigint[] = [];
  if (a0 * a0 === n) return { a0, period };
  let [m, d, a] = [0n, 1n, a0];
  while (a !== 2n * a0) {
    m = d * a - m;
    d = (n - m * m) / d;
    a = (a0 + m) / d;
    period.push(a);
  }
  return { a0, period };
}

/** The least solution of x^2 - n y^2 = 1 by the chakravala method: an algorithm unlike the one of the pack. */
function chakravala(n: bigint): [bigint, bigint] {
  let root = 1n;
  while ((root + 1n) * (root + 1n) <= n) root++;
  let [a, b, k] = [root, 1n, root * root - n];
  while (k !== 1n) {
    const size = abs(k);
    let best: bigint | undefined;
    for (let m = root > size ? root - size : 1n; m <= root + size + 1n; m++) {
      if (mod(a + b * m, size) !== 0n) continue;
      if (best === undefined || abs(m * m - n) < abs(best * best - n)) best = m;
    }
    const m = best as bigint;
    [a, b, k] = [abs(a * m + n * b) / size, abs(a + b * m) / size, (m * m - n) / k];
  }
  return [a, b];
}

describe("continued fractions and Pell", () => {
  test("a rational number is rebuilt from its terms", async () => {
    const r = random(6);
    for (let i = 0; i < 200; i++) {
      const p = BigInt(r(2_000_000) - 1_000_000);
      const q = BigInt(r(100_000) + 1);
      const ts = terms(await run("continued-fraction", `${p}/${q}`));
      let [h, k] = [ts.at(-1) as bigint, 1n];
      for (const a of ts.slice(0, -1).reverse()) [h, k] = [a * h + k, h];
      expect(h * q, `${p}/${q}`).toBe(p * k);
      ts.slice(1).forEach((a) => expect(a > 0n).toBe(true));
      if (ts.length > 1) expect(ts.at(-1) !== 1n).toBe(true);
    }
  });

  test("square roots up to 300", async () => {
    for (let n = 2n; n <= 300n; n++) {
      const { a0, period } = surd(n);
      const expected = a0 * a0 === n ? `[${a0}]` : `[${a0}; (${period.join(", ")})]`;
      expect(await run("sqrt-continued-fraction", n), String(n)).toBe(expected);
    }
  });

  test("Pell for every non-square n up to 100, 61 among them", async () => {
    for (let n = 2n; n <= 100n; n++) {
      if (range(2, 10).some((s) => BigInt(s * s) === n)) continue;
      const [x, y] = chakravala(n);
      expect(x * x - n * y * y).toBe(1n);
      expect(await run("pell", n), String(n)).toBe(`x = ${x}\ny = ${y}`);
    }
    expect(await run("pell", 61)).toBe("x = 1766319049\ny = 226153980");
  });

  test("convergents satisfy the determinant identity", async () => {
    const lines = (await run("convergents", "sqrt(94)", { count: "40" })).split("\n");
    expect(lines).toHaveLength(40);
    const fractions = lines.map((l) => l.split("/").map((t) => BigInt(t)) as [bigint, bigint]);
    fractions.slice(1).forEach(([p, q], i) => {
      const [p0, q0] = fractions[i] as [bigint, bigint];
      expect(p * q0 - p0 * q).toBe(i % 2 === 0 ? 1n : -1n);
    });
  });

  test("the best approximation against every denominator", async () => {
    const r = random(7);
    for (let i = 0; i < 200; i++) {
      const p = BigInt(r(200_001) - 100_000);
      const q = BigInt(r(9_999) + 1);
      const limit = BigInt(r(60) + 1);
      let best: [bigint, bigint] | undefined;
      for (let d = 1n; d <= limit; d++) {
        const floor = (p * d - mod(p * d, q)) / q;
        for (const n of [floor, floor + 1n]) {
          if (
            best === undefined ||
            abs(n * q - p * d) * best[1] < abs(best[0] * q - p * best[1]) * d
          )
            best = [n, d];
        }
      }
      expect(
        await run("best-approximation", `${p}/${q}`, { "max-denominator": String(limit) }),
        `${p}/${q} up to ${limit}`,
      ).toBe(`${best?.[0]}/${best?.[1]}`);
    }
  });
});

describe("the largest inputs end under the limits of an untrusted run", () => {
  const digits = (n: number, seed: number): string => {
    const r = random(seed);
    return (
      "1" +
      range(2, n)
        .map(() => r(10))
        .join("")
    );
  };
  const mersenne = String(2n ** 2203n - 1n);
  const p = 1000000000000000000000000000057n;
  const q = 1000000000000000000000000000099n;
  let fourteen = 1n;
  for (const prime of [2n, 3n, 5n, 7n, 11n, 13n, 17n, 19n, 23n, 29n, 31n, 37n, 41n])
    fourteen *= prime;

  const cases: [string, string, Record<string, string>, RegExp][] = [
    ["primality", mersenne, {}, /^probable prime$/],
    ["primality", digits(1000, 8), {}, /^(composite|probable prime)$/],
    ["next-prime", digits(300, 9), {}, /probable prime/],
    ["prev-prime", digits(300, 10), {}, /probable prime/],
    ["factor", String(p * q * 1009n), {}, /^error E_RANGE$/],
    ["factor", String(2n ** 332n), {}, /^2\^332$/],
    ["factor", String((2n ** 61n - 1n) * 1000003n ** 2n), {}, /probable prime|\^2/],
    ["divisors", String(fourteen), {}, /^1\n2\n3\n5\n6\n/],
    ["totient", digits(100, 11), {}, /^(\d+|error E_RANGE)$/],
    ["primitive-root", String(p), {}, /^(\d+|error E_RANGE)$/],
    ["order", "3", { modulus: String(2n ** 89n - 1n) }, /^(\d+|error E_RANGE)$/],
    ["sqrt-mod", "4", { p: String(2n ** 521n - 1n).slice(0, 100) }, /^error E_RANGE$/],
    ["jacobi", digits(100, 12), { n: digits(99, 13) + "1" }, /^(-1|0|1)$/],
    [
      "crt",
      range(1, 100)
        .map((i) => `${i} ${digits(100, 100 + i)}`)
        .join("\n"),
      {},
      /^error E_RANGE$/,
    ],
    [
      "crt",
      range(1, 100)
        .map((i) => `1 ${i}`)
        .join("\n"),
      {},
      /^x = 1 mod \d+$/,
    ],
    [
      "diophantine",
      `${digits(100, 14)} ${digits(100, 15)} ${digits(100, 16)}`,
      {},
      /^(x = |error E_RANGE)/,
    ],
    ["continued-fraction", `${digits(100, 17)}/${digits(99, 18)}`, {}, /^\[/],
    ["convergents", "sqrt(999999999999999999999999999989)", { count: "200" }, /\n/],
    [
      "best-approximation",
      `${digits(100, 19)}/${digits(100, 20)}`,
      { "max-denominator": digits(50, 21) },
      /\//,
    ],
    ["sqrt-continued-fraction", "12345678901234567890123456789", {}, /^error E_RANGE$/],
    ["pell", "12345678901234567890123456789", {}, /^error E_RANGE$/],
    ["pell", "1000099", {}, /^(x = \d+\ny = \d+|error E_RANGE)$/],
  ];

  test.each(cases)("%s #%#", async (op, input, params, expected) => {
    expect(await run(op, input, params)).toMatch(expected);
  });
});
