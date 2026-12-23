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
 * The arithmetic of the pack against an independent oracle written here with BigInt (schoolbook polynomials and brute
 * force), the field axioms and group laws on seeded samples and exhaustively for tiny fields and curves, and the known
 * values of FIPS 197 and of the curves secp256k1 and P-256, whose domain parameters come from @noble/curves.
 */
import { p256 } from "@noble/curves/nist.js";
import { secp256k1 } from "@noble/curves/secp256k1.js";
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

const run = (op: string, input: string, params: Record<string, string> = {}): Promise<string> =>
  out(baker, op, input, params, { trust: "untrusted" });

/** A seeded generator (splitmix64), so that every run tests the same samples. */
function seeded(seed: bigint): (below: bigint) => bigint {
  let state = seed;
  const mask = (1n << 64n) - 1n;
  const next = (): bigint => {
    state = (state + 0x9e3779b97f4a7c15n) & mask;
    let z = state;
    z = ((z ^ (z >> 30n)) * 0xbf58476d1ce4e5b9n) & mask;
    z = ((z ^ (z >> 27n)) * 0x94d049bb133111ebn) & mask;
    return z ^ (z >> 31n);
  };
  return (below) => {
    let v = 0n;
    for (let i = 0; i <= below.toString(2).length / 64 + 1; i++) v = (v << 64n) | next();
    return v % below;
  };
}

// ---- the oracle ----

const mod = (a: bigint, p: bigint): bigint => ((a % p) + p) % p;
function power(a: bigint, e: bigint, p: bigint): bigint {
  let r = 1n;
  for (let b = mod(a, p); e > 0n; e >>= 1n, b = (b * b) % p) if (e & 1n) r = (r * b) % p;
  return r;
}
const invert = (a: bigint, p: bigint): bigint => power(a, p - 2n, p);

/** A polynomial: coefficients, the constant term first, no zeros at the high end. */
type Poly = bigint[];
const trim = (a: Poly): Poly => {
  const r = a.slice();
  while (r.length > 0 && r[r.length - 1] === 0n) r.pop();
  return r;
};
const padd = (a: Poly, b: Poly, p: bigint, sign = 1n): Poly =>
  trim(
    Array.from({ length: Math.max(a.length, b.length) }, (_, i) =>
      mod((a[i] ?? 0n) + sign * (b[i] ?? 0n), p),
    ),
  );
function pmul(a: Poly, b: Poly, p: bigint): Poly {
  if (a.length === 0 || b.length === 0) return [];
  const r = new Array<bigint>(a.length + b.length - 1).fill(0n);
  a.forEach((x, i) => b.forEach((y, j) => (r[i + j] = mod((r[i + j] as bigint) + x * y, p))));
  return trim(r);
}
function pmod(a: Poly, f: Poly, p: bigint): Poly {
  let r = trim(a);
  const lead = invert(f[f.length - 1] as bigint, p);
  while (r.length >= f.length) {
    const c = mod((r[r.length - 1] as bigint) * lead, p);
    const shift = r.length - f.length;
    r = trim(r.map((x, i) => (i < shift ? x : mod(x - c * (f[i - shift] as bigint), p))));
  }
  return r;
}
/** The polynomial of the base-p digits of k. */
function digits(k: number, p: number, n: number): Poly {
  return trim(Array.from({ length: n }, (_, i) => BigInt(Math.floor(k / p ** i) % p)));
}
/** Irreducible by trial division by every monic polynomial of degree 1 to n / 2. */
function irreducible(f: Poly, p: number): boolean {
  const n = f.length - 1;
  for (let d = 1; 2 * d <= n; d++)
    for (let k = 0; k < p ** d; k++) {
      const low = digits(k, p, d);
      const g = [...low, ...new Array<bigint>(d - low.length).fill(0n), 1n];
      if (pmod(f, g, BigInt(p)).length === 0) return false;
    }
  return true;
}
function smallestModulus(p: number, n: number): Poly {
  for (let k = 0; ; k++) {
    const low = digits(k, p, n);
    const f = [...low, ...new Array<bigint>(n - low.length).fill(0n), 1n];
    if (irreducible(f, p)) return f;
  }
}
const list = (a: Poly): string => (a.length === 0 ? "[0]" : `[${[...a].reverse().join(" ")}]`);
const show = (a: Poly): string =>
  a.length === 0
    ? "0"
    : a
        .map((c, i) => {
          if (c === 0n) return "";
          if (i === 0) return String(c);
          return `${c === 1n ? "" : String(c)}x${i === 1 ? "" : `^${i}`}`;
        })
        .reverse()
        .filter((s) => s !== "")
        .join(" + ");

// ---- GF(p) ----

describe("GF(p)", () => {
  const primes = [2n, 3n, 101n, 65521n, 2n ** 61n - 1n, 2n ** 255n - 19n, 2n ** 521n - 1n];

  test("seeded operations agree with the oracle and keep the field axioms", async () => {
    const next = seeded(1n);
    for (const p of primes) {
      const q = String(p);
      for (let i = 0; i < 4; i++) {
        const [a, b, c] = [next(p), next(p), next(p)];
        expect(await run("gfp", `${a} + ${b} * ${c} - ${a * 3n}`, { p: q })).toBe(
          String(mod(a + b * c - a * 3n, p)),
        );
        expect(await run("gfp", `(${a} * ${b}) * ${c} - ${a} * (${b} * ${c})`, { p: q })).toBe("0");
        expect(await run("gfp", `${a} * (${b} + ${c}) - ${a} * ${b} - ${a} * ${c}`, { p: q })).toBe(
          "0",
        );
        const e = next(1n << 300n);
        expect(await run("gfp-calc", `${a} ${e}`, { op: "power", p: q })).toBe(
          String(power(a, e, p)),
        );
        if (a !== 0n) {
          expect(await run("gfp-calc", `${a}`, { op: "inverse", p: q })).toBe(String(invert(a, p)));
          expect(await run("gfp", `${a} * ${a}^-1`, { p: q })).toBe("1");
        }
      }
    }
  });

  test("the primality test agrees with trial division below 2000", async () => {
    for (let n = 2; n < 2000; n += n < 300 ? 1 : 7) {
      let prime = true;
      for (let d = 2; d * d <= n; d++) if (n % d === 0) prime = false;
      expect(await run("gfp", "1", { p: String(n) }), String(n)).toBe(
        prime ? "1" : "error E_RANGE",
      );
    }
  });
});

// ---- GF(p^n) ----

describe("GF(p^n)", () => {
  test("the AES examples of FIPS 197 section 4.2", async () => {
    const products: [string, string][] = [
      ["83", "{c1}"],
      ["02", "{ae}"],
      ["04", "{47}"],
      ["08", "{8e}"],
      ["10", "{07}"],
      ["13", "{fe}"],
    ];
    for (const [b, c] of products) expect(await run("gfpn", `{57} * {${b}}`)).toBe(c);
    expect(await run("gfpn", "{57}·{83}", { modulus: "0x11b" })).toBe("{c1}");
  });

  test("the default modulus is the smallest irreducible polynomial", async () => {
    for (const [p, max] of [
      [2, 8],
      [3, 5],
      [5, 4],
      [7, 3],
      [13, 3],
    ] as const)
      for (let n = 2; n <= max; n++) {
        const answer = await run("gfpn-field", "", { p: String(p), n: String(n) });
        expect(answer.split("\n")[2], `${p}^${n}`).toBe(
          `reducing polynomial: ${show(smallestModulus(p, n))}`,
        );
      }
  });

  test("seeded products, inverses and powers agree with the oracle", async () => {
    const next = seeded(2n);
    for (const [p, n] of [
      [2, 8],
      [2, 16],
      [3, 5],
      [251, 4],
      [65521, 3],
    ] as const) {
      const q = BigInt(p);
      const described = await run("gfpn-field", "", { p: String(p), n: String(n) });
      const modulus = (described.split("\n")[2] as string).replace("reducing polynomial: ", "");
      const f = new Array<bigint>(n + 1).fill(0n);
      for (const term of modulus.split(" + ")) {
        const m = /^(\d*)(x?)(?:\^(\d+))?$/.exec(term) as RegExpExecArray;
        f[m[2] === "" ? 0 : Number(m[3] ?? 1)] = BigInt(m[1] === "" ? 1 : (m[1] as string));
      }
      const params = { p: String(p), n: String(n), format: "list" };
      const element = (): Poly => trim(Array.from({ length: n }, () => next(q)));
      for (let i = 0; i < 4; i++) {
        const [a, b, c] = [element(), element(), element()];
        const ab = pmod(pmul(a, b, q), f, q);
        expect(await run("gfpn", `${list(a)} * ${list(b)}`, params)).toBe(list(ab));
        expect(await run("gfpn", `${list(a)} + ${list(b)} - ${list(c)}`, params)).toBe(
          list(padd(padd(a, b, q), c, q, -1n)),
        );
        const [x, y, z] = [list(a), list(b), list(c)];
        expect(await run("gfpn", `(${x} * ${y}) * ${z} - ${x} * (${y} * ${z})`, params)).toBe(
          "[0]",
        );
        expect(await run("gfpn", `${x} * (${y} + ${z}) - ${x}*${y} - ${x}*${z}`, params)).toBe(
          "[0]",
        );
        let fifth: Poly = [1n];
        for (let k = 0; k < 5; k++) fifth = pmod(pmul(fifth, a, q), f, q);
        expect(await run("gfpn", `${x}^5`, params)).toBe(list(fifth));
        if (a.length > 0) {
          expect(await run("gfpn", `${x} * ${x}^-1`, params)).toBe("[1]");
          expect(await run("gfpn", `${x}^${q ** BigInt(n) - 1n}`, params)).toBe("[1]");
        }
      }
    }
  });

  test("the orders agree with repeated multiplication in GF(3^4)", async () => {
    const f = smallestModulus(3, 4);
    for (let k = 1; k < 81; k++) {
      const a = digits(k, 3, 4);
      let order = 1;
      for (let v = a; !(v.length === 1 && v[0] === 1n); v = pmod(pmul(v, a, 3n), f, 3n)) order++;
      expect(await run("gfpn-order", list(a), { p: "3", n: "4" })).toBe(String(order));
    }
  });

  test("the tables of the tiny fields are fields, checked on every triple", async () => {
    const rows = async (op: string, p: number, n: number): Promise<number[][]> =>
      (await run("gfpn-table", "", { op, p: String(p), n: String(n) }))
        .split("\n")
        .slice(2)
        .map((line) => (line.split("|")[1] as string).trim().split(/\s+/).map(Number));
    for (const [p, n] of [
      [2, 2],
      [2, 3],
      [3, 2],
      [2, 4],
      [5, 2],
    ] as const) {
      const q = p ** n;
      const sum = await rows("add", p, n);
      const product = await rows("mul", p, n);
      const at = (t: number[][], a: number, b: number): number => (t[a] as number[])[b] as number;
      expect(sum.length).toBe(q);
      expect(product.length).toBe(q);
      const bad: string[] = [];
      for (let a = 0; a < q; a++) {
        if (at(sum, a, 0) !== a || at(product, a, 1) !== a) bad.push(`identity ${a}`);
        if (!(sum[a] as number[]).includes(0)) bad.push(`negative ${a}`);
        if (a !== 0 && !(product[a] as number[]).includes(1)) bad.push(`inverse ${a}`);
        for (let b = 0; b < q; b++) {
          if (at(sum, a, b) !== at(sum, b, a)) bad.push(`a+b ${a} ${b}`);
          if (at(product, a, b) !== at(product, b, a)) bad.push(`ab ${a} ${b}`);
          for (let c = 0; c < q; c++) {
            if (at(sum, at(sum, a, b), c) !== at(sum, a, at(sum, b, c))) bad.push("sum assoc");
            if (at(product, at(product, a, b), c) !== at(product, a, at(product, b, c)))
              bad.push("product assoc");
            if (at(product, a, at(sum, b, c)) !== at(sum, at(product, a, b), at(product, a, c)))
              bad.push("distributivity");
          }
        }
      }
      expect(bad, `GF(${p}^${n})`).toEqual([]);
    }
  });
});

// ---- polynomials ----

describe("polynomials over GF(p)", () => {
  test("irreducibility agrees with trial division for every small monic polynomial", async () => {
    for (const [p, max] of [
      [2, 6],
      [3, 3],
      [5, 2],
    ] as const)
      for (let n = 1; n <= max; n++)
        for (let k = 0; k < p ** n; k++) {
          const low = digits(k, p, n);
          const f = [...low, ...new Array<bigint>(n - low.length).fill(0n), 1n];
          expect(await run("poly-irreducible", list(f), { p: String(p) }), list(f)).toBe(
            irreducible(f, p) ? "irreducible" : "reducible",
          );
        }
  });

  test("seeded division, gcd and roots agree with the oracle", async () => {
    const next = seeded(3n);
    for (const p of [2n, 7n, 101n, 2n ** 127n - 1n]) {
      const q = String(p);
      const poly = (n: number): Poly => trim(Array.from({ length: n }, () => next(p)));
      for (let i = 0; i < 6; i++) {
        const a = poly(9);
        const b = padd(poly(3), [0n, 0n, 0n, 1n], p);
        const answer = await run("poly-divmod", `${list(a)}\n${list(b)}`, { p: q });
        const [quotient, remainder] = answer.split("\n").map((l) => l.split(": ")[1] as string);
        expect(remainder).toBe(show(pmod(a, b, p)));
        const back = await run("poly", `(${quotient}) * (${list(b)}) + ${remainder}`, { p: q });
        expect(back).toBe(show(a));
        let [g, h] = [pmul(a, b, p), pmul(poly(4), b, p)];
        const input = `${list(g)}\n${list(h)}`;
        while (h.length > 0) [g, h] = [h, pmod(g, h, p)];
        const lead = invert(g[g.length - 1] as bigint, p);
        expect(await run("poly-gcd", input, { p: q })).toBe(show(g.map((c) => mod(c * lead, p))));
        if (p < 1000n && a.length > 0) {
          const roots: string[] = [];
          for (let x = 0n; x < p; x++)
            if (
              mod(
                a.reduceRight((v, c) => v * x + c, 0n),
                p,
              ) === 0n
            )
              roots.push(String(x));
          expect(await run("poly-roots", list(a), { p: q })).toBe(roots.join(", ") || "none");
        }
      }
    }
  });
});

// ---- elliptic curves ----

type Point = [bigint, bigint] | null;
const spell = (pt: Point): string => (pt === null ? "O" : `(${pt[0]}, ${pt[1]})`);
function brute(p: number, a: number, b: number): Point[] {
  const points: Point[] = [null];
  for (let x = 0; x < p; x++)
    for (let y = 0; y < p; y++)
      if ((y * y - (x * x * x + a * x + b)) % p === 0) points.push([BigInt(x), BigInt(y)]);
  return points;
}

describe("elliptic curves", () => {
  test("the points and their number agree with brute force and keep Hasse's bound", async () => {
    const next = seeded(4n);
    let curves = 0;
    for (const p of [5, 7, 11, 13, 17, 23, 31, 101, 257, 509]) {
      for (let i = 0; i < 3; i++) {
        const a = Number(next(BigInt(p)));
        const b = Number(next(BigInt(p)));
        if ((4 * a ** 3 + 27 * b ** 2) % p === 0) continue;
        curves++;
        const params = { p: String(p), a: String(a), b: String(b) };
        const points = brute(p, a, b);
        expect(await run("ec-points", "", params)).toBe(points.map(spell).join("\n"));
        expect(await run("ec-count", "", params)).toBe(String(points.length));
        expect((points.length - p - 1) ** 2).toBeLessThanOrEqual(4 * p);
      }
    }
    expect(curves).toBeGreaterThan(20);
  });

  test("the group laws on every triple of a small curve, and order and multiple", async () => {
    for (const [p, a, b] of [
      [13, 1, 6],
      [11, 10, 0],
    ] as const) {
      const params = { p: String(p), a: String(a), b: String(b) };
      const names = brute(p, a, b).map(spell);
      const n = names.length;
      const table: number[][] = [];
      for (const x of names) {
        const row: number[] = [];
        for (const y of names) row.push(names.indexOf(await run("ec-add", `${x} ${y}`, params)));
        table.push(row);
      }
      const add = (i: number, j: number): number => (table[i] as number[])[j] as number;
      const bad: string[] = [];
      for (let i = 0; i < n; i++) {
        const opposite = names.indexOf(await run("ec-negate", names[i] as string, params));
        if (add(i, 0) !== i) bad.push(`identity ${i}`);
        if (add(i, opposite) !== 0) bad.push(`inverse ${i}`);
        for (let j = 0; j < n; j++) {
          if (add(i, j) < 0 || add(i, j) !== add(j, i)) bad.push(`closed, commutative ${i} ${j}`);
          for (let k = 0; k < n; k++)
            if (add(add(i, j), k) !== add(i, add(j, k))) bad.push(`associative ${i} ${j} ${k}`);
        }
        const P = names[i] as string;
        expect(await run("ec-double", P, params)).toBe(names[add(i, i)]);
        let order = 1;
        for (let v = i; v !== 0; v = add(v, i)) order++;
        expect(await run("ec-order", P, params)).toBe(String(order));
        let v = 0;
        for (let k = 0; k <= 5; k++, v = add(v, i))
          expect(await run("ec-multiply", P, { ...params, k: String(k) })).toBe(names[v]);
      }
      expect(bad).toEqual([]);
    }
  });

  for (const [name, curve] of [
    ["secp256k1", secp256k1],
    ["P-256", p256],
  ] as const) {
    test(`multiples of the base point of ${name}`, async () => {
      const c = curve.Point.CURVE();
      const params = { p: String(c.p), a: String(mod(c.a, c.p)), b: String(c.b) };
      const G = spell([c.Gx, c.Gy]);
      const multiply = (k: bigint, point = G): Promise<string> =>
        run("ec-multiply", point, { ...params, k: String(k) });
      expect(await run("ec-check", G, params)).toBe("true");
      expect(await multiply(c.n)).toBe("O");
      expect(await multiply(c.n - 1n)).toBe(spell([c.Gx, c.p - c.Gy]));
      expect(await multiply(c.n + 1n)).toBe(G);
      const next = seeded(5n);
      for (const k of [2n, 3n, next(c.n), next(c.n), next(c.n)]) {
        const expected = curve.Point.BASE.multiply(k).toAffine();
        expect(await multiply(k)).toBe(spell([expected.x, expected.y]));
      }
      const [j, k] = [next(c.n), next(c.n)];
      const sum = await run("ec-add", `${await multiply(j)} ${await multiply(k)}`, params);
      expect(sum).toBe(await multiply(mod(j + k, c.n)));
    });
  }
});

// ---- limits ----

describe("limits under the untrusted limits", () => {
  test("the largest sizes the docs allow end with a result or a clear error", async () => {
    expect(await run("ec-count", "", { p: "49999" })).toMatch(/^\d+$/);
    expect(await run("ec-order", "O", { p: "49999" })).toBe("1");
    expect((await run("ec-points", "", { p: "997" })).split("\n").length).toBeGreaterThan(900);
    expect(await run("gfpn-order", "x", { p: "65521", n: "2" })).toMatch(/^\d+$/);
    expect(await run("gfpn-table", "", { op: "add", n: "6" })).toContain("GF(2^6)");
    expect(await run("gfpn-field", "", { p: "31", n: "11" })).toContain("GF(31^11)");
    expect(await run("poly-roots", "x + 1", { p: "49999" })).toBe("49998");
    const huge = String(2n ** 4097n);
    expect(await run("gfp", `3^${huge}`)).toBe("error E_RANGE");
    expect(await run("gfp", "1 + ".repeat(300) + "1")).toBe("error E_RANGE");
    expect(await run("gfp", `${"(".repeat(2000)}1${")".repeat(2000)}`)).toBe("error E_RANGE");
    expect(await run("ec-multiply", "5 1", { k: String(2n ** 2048n) })).toBe("error E_RANGE");
  });
});
