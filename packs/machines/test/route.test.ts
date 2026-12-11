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

// route is FL (vocab/route.fth). The fixed vectors are in vocab/route.test.json; these tests compare it with an independent
// oracle written here (the spiral is walked cell by cell, turning at the edge or at a cell already visited; the other
// routes are listed directly), for every route, corner, sense and direction, on grids of many shapes with short last rows.
const { str, bytes, int, bool } = valueHelpers;
const runtime = await packRuntime(["route"]);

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

type Cell = [number, number];
const ROUTES = [
  "spiral",
  "rows",
  "columns",
  "rows-snake",
  "columns-snake",
  "diagonal",
  "diagonal-snake",
];
const STARTS = ["top-left", "top-right", "bottom-left", "bottom-right"];
const SENSES = ["clockwise", "anticlockwise"];

/** The cells of a rows x cols grid in the order of the route, as (row, column). */
function cells(rows: number, cols: number, route: string, start: string, sense: string): Cell[] {
  const mirror = ([r, c]: Cell): Cell => [
    start.startsWith("bottom") ? rows - 1 - r : r,
    start.endsWith("right") ? cols - 1 - c : c,
  ];
  if (route === "spiral") {
    const first: Record<string, Cell> = {
      "top-left": [0, 0],
      "top-right": [0, cols - 1],
      "bottom-right": [rows - 1, cols - 1],
      "bottom-left": [rows - 1, 0],
    };
    const clockwise: Record<string, Cell> = {
      "top-left": [0, 1],
      "top-right": [1, 0],
      "bottom-right": [0, -1],
      "bottom-left": [-1, 0],
    };
    const anticlockwise: Record<string, Cell> = {
      "top-left": [1, 0],
      "top-right": [0, -1],
      "bottom-right": [-1, 0],
      "bottom-left": [0, 1],
    };
    let [r, c] = first[start] as Cell;
    let [dr, dc] = (sense === "clockwise" ? clockwise : anticlockwise)[start] as Cell;
    const seen = new Set<string>();
    const out: Cell[] = [];
    for (let k = 0; k < rows * cols; k++) {
      out.push([r, c]);
      seen.add(`${r},${c}`);
      const blocked = (a: number, b: number) =>
        a < 0 || b < 0 || a >= rows || b >= cols || seen.has(`${a},${b}`);
      if (blocked(r + dr, c + dc)) {
        [dr, dc] = sense === "clockwise" ? [dc, -dr] : [-dc, dr];
      }
      r += dr;
      c += dc;
    }
    return out;
  }
  const base: Cell[] = [];
  if (route === "rows") {
    for (let r = 0; r < rows; r++) for (let c = 0; c < cols; c++) base.push([r, c]);
  } else if (route === "columns") {
    for (let c = 0; c < cols; c++) for (let r = 0; r < rows; r++) base.push([r, c]);
  } else if (route === "rows-snake") {
    for (let r = 0; r < rows; r++) {
      for (let k = 0; k < cols; k++) base.push([r, r % 2 === 0 ? k : cols - 1 - k]);
    }
  } else if (route === "columns-snake") {
    for (let c = 0; c < cols; c++) {
      for (let k = 0; k < rows; k++) base.push([c % 2 === 0 ? k : rows - 1 - k, c]);
    }
  } else {
    for (let d = 0; d < rows + cols - 1; d++) {
      const line: Cell[] = [];
      for (let r = 0; r < rows; r++) if (d - r >= 0 && d - r < cols) line.push([r, d - r]);
      if (route === "diagonal-snake" && d % 2 === 0) line.reverse();
      base.push(...line);
    }
  }
  return base.map(mirror);
}

/** The positions of the text in the order of the route, skipping the cells a short last row lacks. */
function perm(
  n: number,
  cols: number,
  route: string,
  start: string,
  sense: string,
  backwards: boolean,
): number[] {
  const rows = Math.ceil(n / cols);
  const p = cells(rows, cols, route, start, sense)
    .map(([r, c]) => r * cols + c)
    .filter((i) => i < n);
  return backwards ? p.reverse() : p;
}

describe("route against the oracle", () => {
  test("every route, corner, sense and direction on grids of many shapes: encrypt matches, decrypt inverts", async () => {
    const next = rng(41);
    for (const route of ROUTES) {
      for (const start of STARTS) {
        for (const sense of SENSES) {
          for (const backwards of [false, true]) {
            const cols = 1 + Math.floor(next() * 7);
            const text = randomBytes(next, Math.floor(next() * 45));
            const p = perm(text.length, cols, route, start, sense, backwards);
            const label = `${route} ${start} ${sense} ${backwards} ${cols} ${text.length}`;
            expect(new Set(p).size, label).toBe(text.length);
            const { out } = await call(
              "route:encrypt",
              text,
              cols,
              route,
              start,
              sense,
              backwards,
              "",
            );
            expect([...out], label).toEqual(p.map((i) => text[i] as number));
            const back = await call("route:decrypt", out, cols, route, start, sense, backwards);
            expect([...back.out], label).toEqual([...text]);
          }
        }
      }
    }
  }, 120_000);

  test("full grids of every shape up to 6 by 6 are covered once by every route", async () => {
    for (let rows = 1; rows <= 6; rows++) {
      for (let cols = 1; cols <= 6; cols++) {
        const text = Uint8Array.from({ length: rows * cols }, (_, i) => i);
        for (const route of ROUTES) {
          const { out } = await call(
            "route:encrypt",
            text,
            cols,
            route,
            "bottom-left",
            "anticlockwise",
            false,
            "",
          );
          expect(
            [...out].sort((a, b) => a - b),
            `${route} ${rows}x${cols}`,
          ).toEqual([...text]);
        }
      }
    }
  }, 120_000);

  test("the pad fills the last row, and is added before the route is walked", async () => {
    const text = Uint8Array.from([..."ABCDEFGHIJ"].map((c) => c.charCodeAt(0)));
    const { out } = await call(
      "route:encrypt",
      text,
      4,
      "columns",
      "top-left",
      "clockwise",
      false,
      "Z",
    );
    expect(new TextDecoder().decode(out)).toBe("AEIBFJCGZDHZ");
  });

  test("the defaults are the clockwise spiral from the top left", () => {
    const meta = runtime.meta("route:encrypt");
    expect(meta.params.map((p) => p.name)).toEqual([
      "columns",
      "route",
      "start",
      "sense",
      "backwards",
      "pad",
    ]);
    expect(meta.params.slice(2, 5).map((p) => p.default)).toEqual(["top-left", "clockwise", false]);
    expect(meta.params[1]?.default).toBe("spiral");
    for (const p of meta.params) expect(p.doc).toBeTruthy();
  });
});

describe("route at 64 KiB", () => {
  test("a 64 KiB text round trips inside the default limits, for a spiral and for a diagonal", async () => {
    const text = randomBytes(rng(9), 65536);
    for (const route of ["spiral", "diagonal-snake"]) {
      const enc = await call(
        "route:encrypt",
        text,
        256,
        route,
        "top-right",
        "anticlockwise",
        false,
        "",
      );
      expect([...enc.out]).toEqual(
        perm(65536, 256, route, "top-right", "anticlockwise", false).map((i) => text[i] as number),
      );
      const dec = await call(
        "route:decrypt",
        enc.out,
        256,
        route,
        "top-right",
        "anticlockwise",
        false,
      );
      expect([...dec.out]).toEqual([...text]);
    }
  }, 120_000);
});

describe("errors", () => {
  test("a width of 0 is refused by the parameter check", async () => {
    const e = await errorOf(
      "route:encrypt",
      Uint8Array.from([65]),
      0,
      "spiral",
      "top-left",
      "clockwise",
      false,
      "",
    );
    expect(e.code).toBe("E_PARAM_INVALID");
  });
});
