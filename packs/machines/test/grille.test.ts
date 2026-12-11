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
import { valueHelpers } from "@forge/lang";
import { describe, expect, test } from "vitest";
import { packRuntime } from "./runtime.js";

// grille is FL (vocab/grille.fth). The fixed vectors are in vocab/grille.test.json (the 4 by 4 ones are hand-checked);
// these tests compare it with an independent oracle written here (the card is turned cell by cell and the letters are put
// in a grid), on random cards of several sizes, both directions, with and without fill, and check what is refused.
const { str, bytes, int, bool } = valueHelpers;
const runtime = await packRuntime(["grille"]);

function rng(seed: number): () => number {
  let s = seed >>> 0;
  return () => {
    s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
    return s / 0x100000000;
  };
}

const randomBytes = (next: () => number, n: number): Uint8Array =>
  Uint8Array.from({ length: n }, () => Math.floor(next() * 256));

type Arg = string | number | boolean;
const toValue = (a: Arg) =>
  typeof a === "string" ? str(a) : typeof a === "number" ? int(a) : bool(a);

async function call(op: string, data: Uint8Array, ...rest: Arg[]) {
  const r = await runtime.call(op, [bytes(data), ...rest.map(toValue)]);
  if (!r.ok) throw new Error(`${r.error.code}: ${r.error.message}`);
  return { out: (r.stack[r.stack.length - 1] as { v: Uint8Array }).v, steps: r.steps };
}

async function errorOf(op: string, data: Uint8Array, ...rest: Arg[]) {
  const r = await runtime.call(op, [bytes(data), ...rest.map(toValue)]);
  expect(r.ok).toBe(false);
  if (r.ok) throw new Error("expected an error");
  return r.error;
}

/** The text filled with the pad letter to a multiple of w (nothing when pad is empty). */
function filled(text: Uint8Array, w: number, pad: string): number[] {
  const data = [...text];
  while (pad !== "" && data.length % w !== 0) data.push(pad.charCodeAt(0));
  return data;
}

type Cell = [number, number];

/** The four cells that the turns of an n by n card link (rows and columns counted from 0). */
function orbit([r, c]: Cell, n: number): Cell[] {
  return [
    [r, c],
    [c, n - 1 - r],
    [n - 1 - r, n - 1 - c],
    [n - 1 - c, r],
  ];
}

/** A random valid card: one hole in every orbit of the cells. */
function randomCard(next: () => number, n: number): Cell[] {
  const seen = new Set<string>();
  const holes: Cell[] = [];
  for (let r = 0; r < n; r++) {
    for (let c = 0; c < n; c++) {
      if (seen.has(`${r},${c}`)) continue;
      const o = orbit([r, c], n);
      for (const [a, b] of o) seen.add(`${a},${b}`);
      holes.push(o[Math.floor(next() * 4)] as Cell);
    }
  }
  return holes;
}

const written = (holes: Cell[]) => holes.map(([r, c]) => `${r + 1},${c + 1}`).join(" ");

/** The order in which the cells are written: the holes of each of the four positions in reading order. */
function sequence(n: number, holes: Cell[], clockwise: boolean): number[] {
  let cur = holes;
  const seq: number[] = [];
  for (let k = 0; k < 4; k++) {
    seq.push(...cur.map(([r, c]) => r * n + c).sort((a, b) => a - b));
    cur = cur.map(([r, c]): Cell => (clockwise ? [c, n - 1 - r] : [n - 1 - c, r]));
  }
  return seq;
}

function oracleEncrypt(
  text: Uint8Array,
  n: number,
  holes: Cell[],
  clockwise: boolean,
  fill: string,
): number[] {
  const data = filled(text, n * n, fill);
  const seq = sequence(n, holes, clockwise);
  const out: number[] = [];
  for (let b = 0; b < data.length; b += n * n) {
    const block = data.slice(b, b + n * n);
    const grid = new Map<number, number>();
    block.forEach((v, j) => grid.set(seq[j] as number, v));
    for (let cell = 0; cell < n * n; cell++) if (grid.has(cell)) out.push(grid.get(cell) as number);
  }
  return out;
}

describe("grille against the oracle", () => {
  test("random cards of size 2 to 10, both directions, with and without fill: encrypt matches, decrypt inverts", async () => {
    const next = rng(51);
    for (let t = 0; t < 80; t++) {
      const n = 2 * (1 + Math.floor(next() * 5));
      const holes = randomCard(next, n);
      const clockwise = next() < 0.5;
      const fill = next() < 0.3 ? "K" : "";
      const text = randomBytes(next, Math.floor(next() * n * n * 2.5));
      const label = `${n} ${clockwise} ${fill} ${text.length}`;
      const direction = clockwise ? "clockwise" : "anticlockwise";
      const { out } = await call("grille:encrypt", text, n, written(holes), direction, fill);
      expect([...out], label).toEqual(oracleEncrypt(text, n, holes, clockwise, fill));
      const back = await call("grille:decrypt", out, n, written(holes), direction);
      expect([...back.out], label).toEqual(filled(text, n * n, fill));
    }
  }, 60_000);

  test("the order of the holes in the text does not matter", async () => {
    const next = rng(2);
    const holes = randomCard(next, 6);
    const text = randomBytes(next, 36);
    const a = await call("grille:encrypt", text, 6, written(holes), "clockwise", "");
    const b = await call("grille:encrypt", text, 6, written([...holes].reverse()), "clockwise", "");
    expect([...a.out]).toEqual([...b.out]);
  });
});

describe("grille at 64 KiB", () => {
  test("a 64 KiB text round trips inside the default limits", async () => {
    const next = rng(9);
    const n = 8;
    const holes = randomCard(next, n);
    const text = randomBytes(next, 65536);
    const enc = await call("grille:encrypt", text, n, written(holes), "clockwise", "");
    expect([...enc.out]).toEqual(oracleEncrypt(text, n, holes, true, ""));
    const dec = await call("grille:decrypt", enc.out, n, written(holes), "clockwise");
    expect([...dec.out]).toEqual([...text]);
  }, 120_000);
});

describe("cards that are refused (E_RANGE, with a message that says why)", () => {
  const text = Uint8Array.from([65, 66, 67]);
  const refused = async (n: number, holes: string, part: RegExp) => {
    const e = await errorOf("grille:encrypt", text, n, holes, "clockwise", "");
    expect(e.code).toBe("E_RANGE");
    expect(e.message).toMatch(part);
  };

  test("an odd size", () => refused(3, "1,1 1,2", /even size/));
  test("holes that meet when the card is turned", () =>
    refused(4, "1,1 1,4 2,2 2,3", /each cell exactly once/));
  test("two holes at the same place", () =>
    refused(4, "1,1 1,1 1,2 2,2", /each cell exactly once/));
  test("too few holes", () => refused(4, "1,1 1,2", /needs 4 holes, not 2/));
  test("too many holes", () => refused(4, "1,1 1,2 1,3 2,2 2,1", /needs 4 holes, not 5/));
  test("a hole outside the card", () => refused(4, "1,1 1,2 1,3 5,5", /from 1 to 4/));
  test("a hole counted from 0", () => refused(4, "0,0 1,2 1,3 2,2", /from 1 to 4/));
  test("an odd count of numbers", () => refused(4, "1,1 1,2 1,3 2", /must be even/));
  test("holes that are not numbers", () => refused(4, "1,1 a,b", /whole numbers/));
  test("a negative number", () => refused(4, "1,1 -1,2 1,3 2,2", /whole numbers/));
  test("a size below 2 or above 64 is refused by the parameter check", async () => {
    for (const n of [0, 1, 65]) {
      const e = await errorOf("grille:encrypt", text, n, "1,1", "clockwise", "");
      expect(e.code).toBe("E_PARAM_INVALID");
    }
  });
});

describe("module", () => {
  test("the words are documented", () => {
    const meta = runtime.meta("grille:encrypt");
    expect(meta.params.map((p) => p.name)).toEqual(["size", "holes", "direction", "fill"]);
    for (const p of meta.params) expect(p.doc).toBeTruthy();
    expect(runtime.meta("grille:decrypt").params.map((p) => p.name)).toEqual([
      "size",
      "holes",
      "direction",
    ]);
  });
});
