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
 * crcsearch primitive: the parameter search of vocab/crcsearch.fth. The parsing of the input, the output records and
 * the choice of the primary catalogue name are FL; the search is the one private primitive `_search`.
 *
 * Method (the approach of Greg Cook's CRC RevEng). Write a message M as a polynomial over GF(2), first bit highest. The
 * Rocksoft register after M is init * x^(8n) + M * x^w mod P, with P = x^w + poly, when the bytes (refin) and the result
 * (refout) are put in the order that undoes the reflection; the CRC is that register xor xorout. So for two messages of
 * the same length n the init and the xorout cancel and P divides (Ma + Mb) * x^w + (ca + cb). The greatest common divisor
 * of that polynomial over all such pairs is a multiple of P: P is a divisor of it of degree w. The divisors are found
 * by factoring the gcd over GF(2) (distinct degree factorisation, then equal degree splitting, only for the factors of
 * degree up to w), and every product of factors of degree w is a candidate polynomial. For each candidate and for each
 * of the four settings of (refin, refout) the init and the xorout are solved from the messages (two messages of
 * different length give init, the xorout follows; with one length only, the pair is ambiguous and the catalogue
 * presets of the same polynomial and reflections that fit are listed too) and the CRC of every message is recomputed
 * with the forward model, which is the check that counts.
 *
 * Without two messages of one length there is no differential. Up to BRUTE_MAX bits the polynomial is then tried over
 * all odd polynomials (a CRC polynomial has the term 1), at least three messages being needed so that init and xorout
 * can be solved and checked; wider than that the search fails with a clear error.
 *
 * Bounds. The loops check the shared abort flag and the time limit of the run (ctx.limits.maxMillis) as they go, and the
 * work is bounded by the input (messages up to MAX_MESSAGES, MAX_BYTES bytes each) and by MAX_POLYS candidate polynomials.
 */
import { ForgeError, definePrimitive } from "@forge/lang";
import type { PrimitiveContext, PrimitiveDef } from "@forge/lang";
import { rangeFailure } from "@forge/ops/prims";
import { bitLen, crcOf, pdiv, pgcd, pmod, pmul, pmulmod, reflect } from "../crc-math.js";

/** The widest CRC searched over every polynomial when no two messages have one length (measured: see the report). */
export const BRUTE_MAX = 20;
const MAX_MESSAGES = 64;
const MAX_BYTES = 1024;
const MAX_POLYS = 20000;

interface Msg {
  readonly data: Uint8Array;
  readonly crc: bigint;
}
interface Known {
  readonly poly?: bigint;
  readonly init?: bigint;
  readonly xorout?: bigint;
  readonly refin?: boolean;
  readonly refout?: boolean;
}
interface Cand {
  readonly poly: bigint;
  readonly init: bigint;
  readonly refin: boolean;
  readonly refout: boolean;
  readonly xorout: bigint;
  readonly ambiguous: boolean;
  readonly names: readonly string[];
}
interface Preset {
  readonly name: string;
  readonly poly: bigint;
  readonly init: bigint;
  readonly refin: boolean;
  readonly refout: boolean;
  readonly xorout: bigint;
}

class Clock {
  private readonly end: number;
  private n = 0;
  constructor(private readonly ctx: PrimitiveContext | undefined) {
    const ms = ctx?.limits.maxMillis ?? 30000;
    this.end = Date.now() + ms * 0.9;
  }
  /** Throws when the run was aborted or its time is used up; cheap enough to call in a loop. */
  tick(every = 1): void {
    if (++this.n % every !== 0) return;
    if (this.ctx?.signal?.aborted === true)
      throw new ForgeError({ code: "E_ABORTED", message: "aborted" });
    if (Date.now() > this.end)
      throw new ForgeError({
        code: "E_LIMIT_TIME",
        message:
          "crcsearch: the search ran out of time: give more message pairs, the width, the polynomial or the reflections",
      });
  }
}

/** The message as a polynomial: first bit highest, each byte reflected first when refin. */
function poly8(data: Uint8Array, refin: boolean): bigint {
  let h = "";
  for (const b of data) h += (refin ? reflectByte(b) : b).toString(16).padStart(2, "0");
  return h === "" ? 0n : BigInt("0x" + h);
}
const REFLECT8 = Uint8Array.from({ length: 256 }, (_, i) => {
  let r = 0;
  for (let k = 0; k < 8; k++) r = (r << 1) | ((i >> k) & 1);
  return r;
});
function reflectByte(b: number): number {
  return REFLECT8[b] as number;
}

// ---- the preset table ----

function parsePresets(text: string, w: number): Preset[] {
  const out: Preset[] = [];
  for (const line of text.split("\n")) {
    const f = line.trim().split(" ");
    if (f.length !== 7 || Number(f[1]) !== w) continue;
    out.push({
      name: f[0] as string,
      poly: BigInt("0x" + (f[2] as string)),
      init: BigInt("0x" + (f[3] as string)),
      refin: f[4] === "T",
      refout: f[5] === "T",
      xorout: BigInt("0x" + (f[6] as string)),
    });
  }
  return out;
}

// ---- solving init and xorout for one polynomial and one reflection setting ----

/**
 * The equations I * D = delta (mod P) over GF(2) as rows of an integer system in the w bits of I: bit j of row is the
 * coefficient of I's bit k in bit j of I * D (k < w) and, at bit w, bit j of delta. Inserted into `basis` (indexed by the
 * leading bit of the row); false when the system is inconsistent.
 */
function addEquation(
  basis: (bigint | undefined)[],
  w: number,
  P: bigint,
  d: bigint,
  delta: bigint,
): boolean {
  const cols: bigint[] = [];
  let c = pmod(d, P, w);
  for (let k = 0; k < w; k++) {
    cols.push(c);
    c <<= 1n;
    if ((c >> BigInt(w)) & 1n) c ^= P;
  }
  const coefMask = (1n << BigInt(w)) - 1n;
  for (let j = 0; j < w; j++) {
    let row = ((delta >> BigInt(j)) & 1n) << BigInt(w);
    for (let k = 0; k < w; k++) if (((cols[k] as bigint) >> BigInt(j)) & 1n) row |= 1n << BigInt(k);
    for (;;) {
      const coef = row & coefMask;
      if (coef === 0n) {
        if (row !== 0n) return false;
        break;
      }
      const p = bitLen(coef) - 1;
      const have = basis[p];
      if (have === undefined) {
        basis[p] = row;
        break;
      }
      row ^= have;
    }
  }
  return true;
}

function solve(
  P: bigint,
  w: number,
  refin: boolean,
  refout: boolean,
  msgs: readonly Msg[],
  known: Known,
): Cand | undefined {
  const poly = P ^ (1n << BigInt(w));
  const rs: bigint[] = [];
  const es: bigint[] = [];
  for (const m of msgs) {
    const t = pmod(poly8(m.data, refin) << BigInt(w), P, w);
    es.push(pmod(1n << BigInt(8 * m.data.length), P, w));
    rs.push((refout ? reflect(m.crc, w) : m.crc) ^ t);
  }
  const fix = (v: bigint): bigint => (refout ? reflect(v, w) : v);
  const xk = known.xorout === undefined ? undefined : fix(known.xorout);
  let init: bigint;
  let ambiguous = false;
  if (known.init !== undefined) init = known.init;
  else {
    // r_i = init * E_i + x for every message: the differences with message 0 free the xorout (or, when it is known, the
    // equations are r_i + x = init * E_i), and what is left is a linear system in the bits of init. A system with free
    // variables (no length difference, or a polynomial with the factor x + 1, whose E_i all agree modulo x + 1) leaves
    // init and xorout ambiguous; the free bits are taken as 0.
    const basis: (bigint | undefined)[] = new Array<bigint | undefined>(w).fill(undefined);
    for (let i = xk === undefined ? 1 : 0; i < msgs.length; i++) {
      const ok =
        xk === undefined
          ? addEquation(
              basis,
              w,
              P,
              (es[0] as bigint) ^ (es[i] as bigint),
              (rs[0] as bigint) ^ (rs[i] as bigint),
            )
          : addEquation(basis, w, P, es[i] as bigint, (rs[i] as bigint) ^ xk);
      if (!ok) return undefined;
    }
    init = 0n;
    for (let p = 0; p < w; p++) {
      const row = basis[p];
      if (row === undefined) {
        ambiguous = true;
        continue;
      }
      let v = (row >> BigInt(w)) & 1n;
      let rest = row & ((1n << BigInt(p)) - 1n) & init;
      while (rest > 0n) {
        v ^= rest & 1n;
        rest >>= 1n;
      }
      if (v === 1n) init |= 1n << BigInt(p);
    }
  }
  const x = xk ?? (rs[0] as bigint) ^ pmulmod(init, es[0] as bigint, P, w);
  const xorout = fix(x);
  for (const m of msgs)
    if (crcOf(m.data, w, poly, init, refin, refout, xorout) !== m.crc) return undefined;
  return { poly, init, refin, refout, xorout, ambiguous, names: [] };
}

// ---- divisors of degree w of a polynomial over GF(2) ----

let seed = 0x2545f491;
function randomBelow(deg: number): bigint {
  let r = 0n;
  for (let i = 0; i < deg; i += 30) {
    seed ^= seed << 13;
    seed >>>= 0;
    seed ^= seed >>> 17;
    seed ^= seed << 5;
    seed >>>= 0;
    r = (r << 30n) | BigInt(seed & 0x3fffffff);
  }
  return r & ((1n << BigInt(deg)) - 1n);
}

function sqmod(a: bigint, f: bigint, df: number): bigint {
  // The square of a polynomial over GF(2): the bits spread apart.
  let r = 0n;
  const n = bitLen(a);
  for (let i = 0; i < n; i++) if ((a >> BigInt(i)) & 1n) r |= 1n << BigInt(2 * i);
  return pmod(r, f, df);
}

/** The irreducible factors of g, all of degree d. */
function splitEqual(g: bigint, d: number, clock: Clock): bigint[] {
  const dg = bitLen(g) - 1;
  if (dg === d) return [g];
  for (let tries = 0; tries < 400; tries++) {
    clock.tick();
    const a = randomBelow(dg);
    let s = a;
    let t = a;
    for (let i = 1; i < d; i++) {
      s = sqmod(s, g, dg);
      t ^= s;
    }
    const h = pgcd(g, t);
    const dh = bitLen(h) - 1;
    if (dh > 0 && dh < dg) return [...splitEqual(h, d, clock), ...splitEqual(pdiv(g, h), d, clock)];
  }
  throw new ForgeError({ code: "E_INTERNAL", message: "crcsearch: the factoring did not split" });
}

/** The monic polynomials of degree w that divide g (g has the term 1), as products of its irreducible factors. */
function divisorsOfDegree(g: bigint, w: number, clock: Clock): bigint[] {
  let f = g;
  const factors: { p: bigint; d: number; m: number }[] = [];
  let h = 2n;
  for (let d = 1; d <= w && 2 * d <= bitLen(f) - 1; d++) {
    clock.tick();
    const df = bitLen(f) - 1;
    h = sqmod(h, f, df);
    const gd = pgcd(f, h ^ 2n);
    if (bitLen(gd) - 1 < 1) continue;
    for (const p of splitEqual(gd, d, clock)) {
      let m = 0;
      for (let q = pdiv(f, p); pmul(q, p) === f; q = pdiv(f, p)) {
        f = q;
        m++;
      }
      factors.push({ p, d, m });
    }
    h = pmod(h, f, bitLen(f) - 1);
  }
  const rest = bitLen(f) - 1;
  if (rest >= 1 && rest <= w) factors.push({ p: f, d: rest, m: 1 });
  const out: bigint[] = [];
  const walk = (i: number, left: number, prod: bigint): void => {
    if (left === 0) {
      out.push(prod);
      if (out.length > MAX_POLYS)
        throw rangeFailure(
          `crcsearch: more than ${String(MAX_POLYS)} candidate polynomials: give more message pairs or the polynomial`,
        );
      return;
    }
    if (i >= factors.length) return;
    clock.tick(64);
    const fa = factors[i] as { p: bigint; d: number; m: number };
    let q = prod;
    for (let e = 0; e <= fa.m && e * fa.d <= left; e++) {
      walk(i + 1, left - e * fa.d, q);
      q = pmul(q, fa.p);
    }
  };
  walk(0, w, 1n);
  return out;
}

// ---- brute force over the polynomial (numbers; width up to BRUTE_MAX) ----

function reflectN(v: number, w: number): number {
  let r = 0;
  for (let i = 0; i < w; i++) r = (r << 1) | ((v >>> i) & 1);
  return r >>> 0;
}

/** Run the register over the bytes (MSB first within a byte). */
function runN(reg0: number, bytes: Uint8Array, poly: number, w: number, mask: number): number {
  let reg = reg0;
  const top = w - 1;
  for (let i = 0; i < bytes.length; i++) {
    const b = bytes[i] as number;
    for (let k = 7; k >= 0; k--) {
      const feed = ((reg >>> top) & 1) ^ ((b >>> k) & 1);
      reg = (reg << 1) & mask;
      if (feed) reg ^= poly;
    }
  }
  return reg >>> 0;
}

/**
 * Every (polynomial, refin, refout) for which init and xorout exist that give every CRC: the same linear system as
 * `solve`, only tested for consistency (the survivors go through `solve` for the values and the check).
 */
function brute(
  msgs: readonly Msg[],
  w: number,
  known: Known,
  clock: Clock,
): { P: bigint; refin: boolean; refout: boolean }[] {
  const mask = (1 << w) - 1;
  const n = msgs.length;
  const out: { P: bigint; refin: boolean; refout: boolean }[] = [];
  const ins = known.refin === undefined ? [false, true] : [known.refin];
  const outs = known.refout === undefined ? [false, true] : [known.refout];
  const bytes = ins.map((refin) => msgs.map((m) => (refin ? m.data.map(reflectByte) : m.data)));
  const zeros = msgs.map((m) => new Uint8Array(m.data.length));
  const cs = outs.map((refout) =>
    msgs.map((m) => (refout ? reflectN(Number(m.crc), w) : Number(m.crc))),
  );
  const e = new Array<number>(n);
  const r = new Array<number>(n);
  const cols = new Array<number>((n - 1) * w);
  const basis = new Array<number>(w);
  for (let poly = 1; poly <= mask; poly += 2) {
    clock.tick(256);
    if (known.poly !== undefined && poly !== Number(known.poly)) continue;
    const P = (1 << w) | poly;
    for (let i = 0; i < n; i++) e[i] = runN(1, zeros[i] as Uint8Array, poly, w, mask);
    // cols[(i - 1) * w + k] is x^k * (E_0 + E_i) mod P.
    for (let i = 1; i < n; i++) {
      let c = (e[0] as number) ^ (e[i] as number);
      for (let k = 0; k < w; k++) {
        cols[(i - 1) * w + k] = c;
        c <<= 1;
        if ((c >>> w) & 1) c ^= P;
      }
    }
    for (let ii = 0; ii < ins.length; ii++) {
      const bs = bytes[ii] as Uint8Array[];
      for (let i = 0; i < n; i++) r[i] = runN(0, bs[i] as Uint8Array, poly, w, mask);
      for (let oi = 0; oi < outs.length; oi++) {
        const c = cs[oi] as number[];
        basis.fill(0);
        let ok = true;
        for (let i = 1; i < n && ok; i++) {
          const delta = (c[0] as number) ^ (r[0] as number) ^ (c[i] as number) ^ (r[i] as number);
          for (let j = 0; j < w && ok; j++) {
            let row = ((delta >>> j) & 1) << w;
            for (let k = 0; k < w; k++) row |= (((cols[(i - 1) * w + k] as number) >>> j) & 1) << k;
            for (;;) {
              const coef = row & mask;
              if (coef === 0) {
                if (row !== 0) ok = false;
                break;
              }
              const p = 31 - Math.clz32(coef);
              if (basis[p] === 0) {
                basis[p] = row;
                break;
              }
              row ^= basis[p] as number;
            }
          }
        }
        if (ok) out.push({ P: BigInt(P), refin: ins[ii] as boolean, refout: outs[oi] as boolean });
      }
    }
  }
  return out;
}

// ---- the search ----

function search(
  msgs: readonly Msg[],
  w: number,
  known: Known,
  presets: readonly Preset[],
  limit: number,
  clock: Clock,
): Cand[] {
  const lens = new Map<number, Msg[]>();
  for (const m of msgs) lens.set(m.data.length, [...(lens.get(m.data.length) ?? []), m]);
  const hasPair = [...lens.values()].some((g) => g.length >= 2);
  if (!hasPair && known.poly === undefined) {
    if (w > BRUTE_MAX)
      throw rangeFailure(
        `crcsearch: no two messages have the same length, and a ${String(w)}-bit CRC is too wide to search without that (the polynomials are tried one by one only up to ${String(BRUTE_MAX)} bits): add a message of an equal length, or give the polynomial`,
      );
    if (msgs.length < 3)
      throw rangeFailure(
        "crcsearch: with no two messages of one length, at least 3 messages are needed",
      );
  }
  const combos: [boolean, boolean][] = [];
  for (const ri of known.refin === undefined ? [false, true] : [known.refin])
    for (const ro of known.refout === undefined ? [false, true] : [known.refout])
      combos.push([ri, ro]);

  const found = new Map<string, Cand>();
  const add = (c: Cand): void => {
    const key = [c.poly, c.init, c.refin, c.refout, c.xorout].join(":");
    if (!found.has(key)) found.set(key, c);
  };
  const tryP = (P: bigint, ri: boolean, ro: boolean): void => {
    clock.tick();
    const c = solve(P, w, ri, ro, msgs, known);
    if (c !== undefined) add(c);
  };

  if (known.poly !== undefined) {
    const P = known.poly | (1n << BigInt(w));
    for (const [ri, ro] of combos) tryP(P, ri, ro);
  } else if (hasPair) {
    for (const [ri, ro] of combos) {
      let g = 0n;
      for (const grp of lens.values()) {
        const base = grp[0] as Msg;
        for (const m of grp.slice(1)) {
          const dc = base.crc ^ m.crc;
          const q =
            ((poly8(base.data, ri) ^ poly8(m.data, ri)) << BigInt(w)) ^ (ro ? reflect(dc, w) : dc);
          if (q !== 0n) g = g === 0n ? q : pgcd(g, q);
        }
      }
      while (g !== 0n && (g & 1n) === 0n) g >>= 1n;
      if (g === 0n || bitLen(g) - 1 < w) continue;
      for (const P of divisorsOfDegree(g, w, clock)) tryP(P, ri, ro);
    }
  } else {
    for (const s of brute(msgs, w, known, clock)) tryP(s.P, s.refin, s.refout);
  }

  // The names of the catalogue, and for an ambiguous result the presets that fit.
  const named = (c: Cand, amb: boolean): Cand => ({
    ...c,
    ambiguous: amb,
    names: presets
      .filter(
        (p) =>
          p.poly === c.poly &&
          p.init === c.init &&
          p.refin === c.refin &&
          p.refout === c.refout &&
          p.xorout === c.xorout,
      )
      .map((p) => p.name),
  });
  const all = new Map<string, Cand>();
  const put = (c: Cand): void => {
    const key = [c.poly, c.init, c.refin, c.refout, c.xorout].join(":");
    if (!all.has(key)) all.set(key, c);
  };
  for (const c of found.values()) {
    put(named(c, c.ambiguous));
    if (c.ambiguous) {
      for (const p of presets) {
        if (p.poly !== c.poly || p.refin !== c.refin || p.refout !== c.refout) continue;
        if (known.init !== undefined && p.init !== known.init) continue;
        if (known.xorout !== undefined && p.xorout !== known.xorout) continue;
        let ok = true;
        for (const m of msgs)
          ok = ok && crcOf(m.data, w, p.poly, p.init, p.refin, p.refout, p.xorout) === m.crc;
        if (ok) put(named({ ...c, init: p.init, xorout: p.xorout }, true));
      }
    }
  }
  const mask = (1n << BigInt(w)) - 1n;
  const score = (c: Cand): number =>
    (c.names.length > 0 ? 100 : 0) +
    (c.ambiguous ? 0 : 20) +
    (c.refin === c.refout ? 10 : 0) +
    (c.init === 0n || c.init === mask ? 5 : 0) +
    (c.xorout === 0n || c.xorout === mask ? 5 : 0);
  return [...all.values()]
    .map((c, i) => ({ c, i }))
    .sort((a, b) => score(b.c) - score(a.c) || a.i - b.i)
    .map((x) => x.c)
    .slice(0, limit);
}

// ---- the primitive ----

const int = (v: bigint | number): { tag: "int"; v: bigint } => ({ tag: "int", v: BigInt(v) });
const list = (v: unknown[]): { tag: "list"; v: unknown[] } => ({ tag: "list", v });

function payload(x: unknown): unknown {
  return typeof x === "object" && x !== null && "v" in x ? (x as { v: unknown }).v : x;
}

function run(
  msgsIn: unknown[],
  crcsIn: unknown[],
  width: number | bigint,
  poly: number | bigint,
  init: number | bigint,
  refin: number | bigint,
  refout: number | bigint,
  xorout: number | bigint,
  presets: string,
  limit: number | bigint,
  ctx?: PrimitiveContext,
): unknown {
  const w = Number(width);
  if (!Number.isInteger(w) || w < 1 || w > 64)
    throw rangeFailure("crcsearch: the width must be 1 to 64");
  if (msgsIn.length !== crcsIn.length)
    throw rangeFailure("crcsearch: messages and CRCs differ in number");
  if (msgsIn.length < 2)
    throw rangeFailure("crcsearch: at least 2 pairs of message and CRC are needed");
  if (msgsIn.length > MAX_MESSAGES)
    throw rangeFailure(`crcsearch: at most ${String(MAX_MESSAGES)} pairs`);
  const limitW = 1n << BigInt(w);
  const msgs: Msg[] = msgsIn.map((m, i) => {
    const data = payload(m);
    const crc = BigInt(payload(crcsIn[i]) as bigint | number);
    if (!(data instanceof Uint8Array)) throw rangeFailure("crcsearch: a message is not bytes");
    if (data.length > MAX_BYTES)
      throw rangeFailure(`crcsearch: a message is longer than ${String(MAX_BYTES)} bytes`);
    if (crc < 0n || crc >= limitW)
      throw rangeFailure(
        `crcsearch: the CRC of pair ${String(i + 1)} does not fit in ${String(w)} bits`,
      );
    return { data, crc };
  });
  const opt = (v: number | bigint, name: string): bigint | undefined => {
    const b = BigInt(v);
    if (b < 0n) return undefined;
    if (b >= limitW)
      throw rangeFailure(`crcsearch: the known ${name} does not fit in ${String(w)} bits`);
    return b;
  };
  const flag = (v: number | bigint): boolean | undefined =>
    BigInt(v) < 0n ? undefined : BigInt(v) === 1n;
  const known: Known = {
    poly: opt(poly, "polynomial"),
    init: opt(init, "init"),
    xorout: opt(xorout, "xorout"),
    refin: flag(refin),
    refout: flag(refout),
  };
  const clock = new Clock(ctx);
  const cands = search(msgs, w, known, parsePresets(presets, w), Number(limit), clock);
  if (cands.length === 0)
    throw rangeFailure(
      `crcsearch: no ${String(w)}-bit CRC in the Rocksoft model fits these pairs (check the width, the messages and the CRCs)`,
    );
  return cands.map((c) =>
    list([
      int(w),
      int(c.poly),
      int(c.init),
      int(c.refin ? 1 : 0),
      int(c.refout ? 1 : 0),
      int(c.xorout),
      int(c.ambiguous ? 1 : 0),
      { tag: "str", v: c.names.join("\n") },
    ]),
  );
}

export const primitives: readonly PrimitiveDef[] = [
  definePrimitive(
    "crcsearch",
    "_search",
    "( msgs:list crcs:list width:int poly:int init:int refin:int refout:int xorout:int presets:str limit:int -- list )",
    run as PrimitiveDef["fn"],
    {
      doc: "Find the CRC parameters (poly, init, reflections, xorout) that give the CRC of each message, for a width of 1 to 64 bits; a known parameter is given, an unknown one is -1 (private helper of crcsearch:search).",
      category: "Analysis",
    },
  ),
];
