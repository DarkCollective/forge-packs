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
 * subsolve primitives: the hill-climbing search of vocab/subsolve.fth and the quadgram score. The records of the result
 * and the documentation are FL; the search is the private primitive `_solve`.
 *
 * Method. The text is a monoalphabetic substitution of the letters A to Z (case kept, other bytes kept). Its letters
 * run together as one stream and the fitness of a key is the sum of log10 probabilities of the quadgrams of the
 * deciphered stream, from the table of src/quadgrams.ts (counted from six books). Each restart climbs from a start key
 * by swapping the plain letters of two cipher letters and keeping the swap when the fitness rises; the first restart
 * starts from the key that maps the cipher letters, most frequent first, to English letters in order of frequency, the
 * others from a random key. The best key of all the restarts is returned (the earliest on a tie). The run is determined
 * by the seed: the random numbers come from a seeded generator (mulberry32), never Math.random. Only the first
 * SEARCH_LETTERS letters are used in the climb, the whole text is deciphered with the key found.
 *
 * Bounds. The loop checks the shared abort flag and the time limit of the run (0.9 of ctx.limits.maxMillis).
 */
import { ForgeError, definePrimitive } from "@forge/lang";
import type { PrimitiveContext, PrimitiveDef } from "@forge/lang";
import { rangeFailure } from "@forge/ops/prims";
import {
  QUAD_COUNT,
  QUAD_DATA,
  QUAD_DELTA_BYTES,
  QUAD_FLOOR,
  QUAD_LOW,
  QUAD_STEP,
} from "../quadgrams.js";

/** The fewest letters a text must have: below this the quadgram statistics say too little for a key. */
export const MIN_LETTERS = 40;
/** The most letters used in the climb (the whole text is deciphered with the key that results). */
export const SEARCH_LETTERS = 3000;
/** English letters from the most frequent to the least (the order of the ETAOIN SHRDLU frequency table). */
const FREQ_ORDER = "ETAOINSHRDLCUMWFGYPBVKJXQZ";
const N4 = 26 * 26 * 26 * 26;

let table: Float32Array | undefined;
/** The score of every quadgram: the table of src/quadgrams.ts decoded once, the floor for a quadgram not in it. */
function quadTable(): Float32Array {
  if (table !== undefined) return table;
  const t = new Float32Array(N4).fill(QUAD_FLOOR);
  const raw = Uint8Array.from(atob(QUAD_DATA), (c) => c.charCodeAt(0));
  let p = 0;
  let idx = 0;
  for (let k = 0; k < QUAD_COUNT; k++) {
    let d = 0;
    let shift = 0;
    for (;;) {
      const b = raw[p++] as number;
      d += (b & 127) * 2 ** shift;
      if (b < 128) break;
      shift += 7;
    }
    idx += d;
    t[idx] = QUAD_LOW + (raw[QUAD_DELTA_BYTES + k] as number) * QUAD_STEP;
  }
  table = t;
  return t;
}

/** The letters of the bytes as codes 0 to 25 (either case). */
function letterCodes(data: Uint8Array): Uint8Array {
  const out: number[] = [];
  for (const b of data) {
    if (b >= 65 && b <= 90) out.push(b - 65);
    else if (b >= 97 && b <= 122) out.push(b - 97);
  }
  return Uint8Array.from(out);
}

/** The sum of the scores of the quadgrams of the letters `c` read through `key` (cipher letter to plain letter). */
function fitness(t: Float32Array, c: Uint8Array, key: Uint8Array): number {
  let s = 0;
  const n = c.length;
  if (n < 4) return 0;
  let idx =
    ((key[c[0] as number] as number) * 26 + (key[c[1] as number] as number)) * 26 +
    (key[c[2] as number] as number);
  for (let i = 3; i < n; i++) {
    idx = (idx % 17576) * 26 + (key[c[i] as number] as number);
    s += t[idx] as number;
  }
  return s;
}

/** The value rounded to 3 decimals (so that it reads, and compares, the same everywhere). */
function round3(x: number): number {
  return Math.round(x * 1000) / 1000;
}

/** mulberry32: a small seeded generator of 32-bit numbers. */
function prng(seed: number): () => number {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

class Clock {
  private readonly end: number;
  private n = 0;
  constructor(private readonly ctx: PrimitiveContext | undefined) {
    const ms = ctx?.limits.maxMillis ?? 30000;
    this.end = Date.now() + ms * 0.9;
  }
  /** Throws when the run was aborted or its time is used up. */
  tick(every = 1): void {
    if (++this.n % every !== 0) return;
    if (this.ctx?.signal?.aborted === true)
      throw new ForgeError({ code: "E_ABORTED", message: "aborted" });
    if (Date.now() > this.end)
      throw new ForgeError({
        code: "E_LIMIT_TIME",
        message: "subsolve: the search ran out of time: give fewer restarts or iterations",
      });
  }
}

/** The key (cipher letter to plain letter) that maps the cipher letters by frequency onto the English order. */
function frequencyKey(c: Uint8Array): Uint8Array {
  const count = new Array<number>(26).fill(0);
  for (const x of c) count[x] = (count[x] as number) + 1;
  const order = Array.from({ length: 26 }, (_, i) => i).sort(
    (a, b) => (count[b] as number) - (count[a] as number) || a - b,
  );
  const key = new Uint8Array(26);
  order.forEach((cl, rank) => {
    key[cl] = (FREQ_ORDER.charCodeAt(rank) as number) - 65;
  });
  return key;
}

/**
 * One climb: sweeps over the pairs of cipher letters, each in a random order, swapping the plain letters of a pair when
 * the fitness rises, until a whole sweep changes nothing (a local best); then the key is shaken (three random swaps)
 * and climbed again, the shaken key being kept only when it ends better, until `iterations` swaps have been tried in all.
 * `key` is left as the best key found; its fitness is returned.
 */
function climb(
  t: Float32Array,
  c: Uint8Array,
  key: Uint8Array,
  iterations: number,
  rnd: () => number,
  clock: Clock,
): number {
  const pairs: number[] = [];
  for (let i = 0; i < 26; i++) for (let j = i + 1; j < 26; j++) pairs.push(i * 26 + j);
  let tried = 0;
  /** Climb `k` to a local best, from fitness `from`; the fitness it reaches. */
  const settle = (k: Uint8Array, from: number): number => {
    let best = from;
    for (let improved = true; improved && tried < iterations;) {
      improved = false;
      for (let m = pairs.length - 1; m > 0; m--) {
        const r = Math.floor(rnd() * (m + 1));
        const x = pairs[m] as number;
        pairs[m] = pairs[r] as number;
        pairs[r] = x;
      }
      for (const pr of pairs) {
        if (tried++ >= iterations) break;
        clock.tick(64);
        const i = Math.floor(pr / 26);
        const j = pr % 26;
        const a = k[i] as number;
        k[i] = k[j] as number;
        k[j] = a;
        const sc = fitness(t, c, k);
        if (sc > best) {
          best = sc;
          improved = true;
        } else {
          k[j] = k[i] as number;
          k[i] = a;
        }
      }
    }
    return best;
  };
  let best = settle(key, fitness(t, c, key));
  const trial = new Uint8Array(26);
  while (tried < iterations) {
    trial.set(key);
    for (let n = 0; n < 3; n++) {
      const i = Math.floor(rnd() * 26);
      const j = Math.floor(rnd() * 26);
      const a = trial[i] as number;
      trial[i] = trial[j] as number;
      trial[j] = a;
    }
    const sc = settle(trial, fitness(t, c, trial));
    if (sc > best) {
      best = sc;
      key.set(trial);
    }
  }
  return best;
}

function shuffled(rnd: () => number): Uint8Array {
  const key = Uint8Array.from({ length: 26 }, (_, i) => i);
  for (let i = 25; i > 0; i--) {
    const j = Math.floor(rnd() * (i + 1));
    const a = key[i] as number;
    key[i] = key[j] as number;
    key[j] = a;
  }
  return key;
}

/** The solution for the text: the key, the deciphered bytes and the fitness per quadgram. */
export function solveText(
  data: Uint8Array,
  restarts: number,
  iterations: number,
  seed: number,
  ctx?: PrimitiveContext,
): { key: string; plain: Uint8Array; score: number } {
  const all = letterCodes(data);
  if (all.length < MIN_LETTERS)
    throw rangeFailure(
      `subsolve: the text has ${String(all.length)} letters, at least ${String(MIN_LETTERS)} are needed`,
    );
  const t = quadTable();
  const c = all.length > SEARCH_LETTERS ? all.subarray(0, SEARCH_LETTERS) : all;
  const rnd = prng(seed);
  const clock = new Clock(ctx);
  let bestKey: Uint8Array | undefined;
  let bestScore = -Infinity;
  for (let r = 0; r < restarts; r++) {
    const key = r === 0 ? frequencyKey(c) : shuffled(rnd);
    const s = climb(t, c, key, iterations, rnd, clock);
    if (s > bestScore) {
      bestScore = s;
      bestKey = key;
    }
  }
  const key = bestKey as Uint8Array;
  // A cipher letter that does not occur in the text has no say in the fitness: give those the plain letters that are
  // left over, in alphabetical order, so that the key is canonical.
  const present = new Uint8Array(26);
  for (const x of all) present[x] = 1;
  const used = new Uint8Array(26);
  for (let i = 0; i < 26; i++) if (present[i] === 1) used[key[i] as number] = 1;
  let spare = 0;
  for (let i = 0; i < 26; i++) {
    if (present[i] === 1) continue;
    while (used[spare] === 1) spare++;
    key[i] = spare++;
  }
  const plain = data.map((b) => {
    if (b >= 65 && b <= 90) return (key[b - 65] as number) + 65;
    if (b >= 97 && b <= 122) return (key[b - 97] as number) + 97;
    return b;
  });
  return {
    key: String.fromCharCode(...Array.from(key, (k) => k + 65)),
    plain,
    score: round3(fitness(t, all, key) / (all.length - 3)),
  };
}

/** The fitness of the letters of the text: the mean log10 probability of its quadgrams, rounded to 3 decimals. */
export function scoreText(data: Uint8Array): number {
  const all = letterCodes(data);
  if (all.length < 4)
    throw rangeFailure("subsolve: the text needs at least 4 letters to have a quadgram");
  const id = Uint8Array.from({ length: 26 }, (_, i) => i);
  return round3(fitness(quadTable(), all, id) / (all.length - 3));
}

function bytesOf(x: unknown): Uint8Array {
  const v = typeof x === "object" && x !== null && "v" in x ? (x as { v: unknown }).v : x;
  if (!(v instanceof Uint8Array)) throw rangeFailure("subsolve: the data is not bytes");
  return v;
}

function solve(
  data: unknown,
  restarts: number | bigint,
  iterations: number | bigint,
  seed: number | bigint,
  ctx?: PrimitiveContext,
): unknown {
  const r = solveText(bytesOf(data), Number(restarts), Number(iterations), Number(seed), ctx);
  return [
    { tag: "str", v: r.key },
    { tag: "bytes", v: r.plain },
    { tag: "num", v: r.score },
  ];
}

export const primitives: readonly PrimitiveDef[] = [
  definePrimitive(
    "subsolve",
    "_solve",
    "( data:bytes restarts:int iterations:int seed:int -- list )",
    solve as PrimitiveDef["fn"],
    {
      doc: "Hill-climb a monoalphabetic substitution of A to Z on a quadgram score: the key, the deciphered bytes and the mean log10 quadgram probability, as a list (private helper of subsolve:solve).",
      category: "Analysis",
    },
  ),
  definePrimitive(
    "subsolve",
    "_score",
    "( data:bytes -- num )",
    ((data: unknown) => scoreText(bytesOf(data))) as PrimitiveDef["fn"],
    {
      doc: "The mean log10 probability of the quadgrams of the letters of the text (private helper of subsolve:score).",
      category: "Analysis",
    },
  ),
];
