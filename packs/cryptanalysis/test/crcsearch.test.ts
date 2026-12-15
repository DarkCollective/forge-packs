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
 * The crcsearch primitive on its own (the vectors in vocab/crcsearch.test.json test the op): for parameters drawn at
 * random, the search over messages the CRCs of which come from the forward model gives a candidate with the polynomial
 * and the reflections that were used, every candidate reproduces every CRC, and the polynomial is found both by the
 * gcd (a pair of one length) and by trying every polynomial (no pair).
 */
import { describe, expect, test } from "vitest";
import { crcOf } from "../src/crc-math.js";
import { primitives } from "../src/prims/crcsearch.js";

type Row = { tag: "list"; v: { tag: string; v: bigint | string }[] };
const search = primitives[0]?.fn as (...a: unknown[]) => Row[];
const bytes = (b: Uint8Array) => ({ tag: "bytes", v: b });
const int = (n: bigint) => ({ tag: "int", v: n });

let seed = 12345;
const rnd = (n: number): number => {
  seed = (Math.imul(seed, 1103515245) + 12345) >>> 0;
  return (seed >>> 8) % n;
};
const message = (len: number): Uint8Array => Uint8Array.from({ length: len }, () => rnd(256));
const bigRandom = (w: number): bigint => {
  let r = 0n;
  for (let i = 0; i < w; i++) r = (r << 1n) | BigInt(rnd(2));
  return r;
};

function run(
  w: number,
  lens: number[],
  poly: bigint,
  init: bigint,
  ri: boolean,
  ro: boolean,
  xo: bigint,
) {
  const ms = lens.map(message);
  const crcs = ms.map((m) => crcOf(m, w, poly, init, ri, ro, xo));
  const rows = search(ms.map(bytes), crcs.map(int), w, -1, -1, -1, -1, -1, "", 100);
  const cands = rows.map((r) => r.v.map((x) => x.v));
  for (const c of cands) {
    for (let i = 0; i < ms.length; i++)
      expect(
        crcOf(
          ms[i] as Uint8Array,
          w,
          c[1] as bigint,
          c[2] as bigint,
          c[3] === 1n,
          c[4] === 1n,
          c[5] as bigint,
        ),
      ).toBe(crcs[i]);
  }
  return cands;
}

describe("crcsearch:_search", () => {
  test("a pair of one length: the polynomial and the reflections are found, whatever the width", () => {
    for (const w of [3, 8, 13, 16, 24, 31, 40, 64]) {
      const poly = (bigRandom(w) | 1n) & ((1n << BigInt(w)) - 1n);
      const ri = rnd(2) === 1;
      const ro = rnd(2) === 1;
      const cands = run(w, [9, 9, 9, 14], poly, bigRandom(w), ri, ro, bigRandom(w));
      expect(cands.some((c) => c[1] === poly && (c[3] === 1n) === ri && (c[4] === 1n) === ro)).toBe(
        true,
      );
    }
  }, 120_000);

  test("no pair of one length: every polynomial is tried, up to 16 bits here", () => {
    for (const w of [4, 9, 16]) {
      const poly = (bigRandom(w) | 1n) & ((1n << BigInt(w)) - 1n);
      const ri = rnd(2) === 1;
      const ro = rnd(2) === 1;
      const cands = run(w, [3, 7, 11, 16], poly, bigRandom(w), ri, ro, bigRandom(w));
      expect(cands.some((c) => c[1] === poly && (c[3] === 1n) === ri && (c[4] === 1n) === ro)).toBe(
        true,
      );
    }
  }, 120_000);

  test("the known parameters narrow the result", () => {
    const ms = [message(9), message(9), message(12)];
    const crcs = ms.map((m) => crcOf(m, 16, 0x1021n, 0xffffn, false, false, 0n));
    const rows = search(ms.map(bytes), crcs.map(int), 16, 0x1021, 0xffff, 0, 0, 0, "", 5);
    expect(rows.length).toBe(1);
    expect(rows[0]?.v[6]?.v).toBe(0n);
  });

  test("errors: a lone pair, a CRC wider than the width, a width too large without a pair", () => {
    const m = message(4);
    expect(() => search([bytes(m)], [int(1n)], 8, -1, -1, -1, -1, -1, "", 5)).toThrow(
      /at least 2 pairs/,
    );
    expect(() =>
      search([bytes(m), bytes(m)], [int(1n), int(256n)], 8, -1, -1, -1, -1, -1, "", 5),
    ).toThrow(/does not fit/);
    expect(() =>
      search(
        [bytes(message(4)), bytes(message(5)), bytes(message(6))],
        [int(1n), int(2n), int(3n)],
        32,
        -1,
        -1,
        -1,
        -1,
        -1,
        "",
        5,
      ),
    ).toThrow(/too wide/);
  });
});
