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

const { str, bytes, int } = valueHelpers;

// The package has no TextEncoder typings; the text here is ASCII.
const encode = (t: string): Uint8Array => Uint8Array.from(t, (c) => c.charCodeAt(0) & 255);
const decode = (b: Uint8Array): string => Array.from(b, (c) => String.fromCharCode(c)).join("");

type Params = Record<string, string | number>;

function rng(seed: number): () => number {
  let s = seed >>> 0;
  return () => {
    s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
    return s / 0x100000000;
  };
}

function pick<T>(next: () => number, items: readonly T[]): T {
  return items[Math.floor(next() * items.length)] as T;
}

function shuffled<T>(next: () => number, items: readonly T[]): T[] {
  const a = [...items];
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(next() * (i + 1));
    [a[i], a[j]] = [a[j] as T, a[i] as T];
  }
  return a;
}

// checkerboard is FL (vocab/checkerboard.fth); these tests drive it through the runtime. The vectors in
// vocab/checkerboard.test.json are hand computations on the default board; here are round trips over random boards, blank
// digits and numeric keys, the length of the output, and the errors.

const runtime = await packRuntime(["checkerboard"]);

async function bake(op: string, input: string, params: Params): Promise<string> {
  const meta = runtime.meta(op);
  const args = meta.params.map((p) => {
    const v = params[p.name] ?? p.default;
    return p.type === "int" ? int(Number(v)) : str(String(v));
  });
  const r = await runtime.call(op, [bytes(encode(input)), ...args]);
  if (!r.ok) throw new Error(`${r.error.code}: ${r.error.message}`);
  return decode((r.stack[r.stack.length - 1] as { v: Uint8Array }).v);
}

const DEFAULT_BOARD = "ETAONRISBCDFGHJKLMPQ/UVWXYZ.";

// A random board: the first eight symbols on the top row, the escape / in a lower row, and blanks whose two digits for the
// escape differ.
function randomSetup(next: () => number): { board: string; blanks: string } {
  for (;;) {
    const board = shuffled(next, [...DEFAULT_BOARD]).join("");
    const blanks = shuffled(next, [..."0123456789"])
      .slice(0, 2)
      .join("");
    const p = board.indexOf("/");
    if (p < 8) continue;
    const row = Number(blanks.charAt(Math.floor((p - 8) / 10)));
    const col = (p - 8) % 10;
    if (row !== col) return { board, blanks };
  }
}

describe("checkerboard: round trips", () => {
  test("decrypt undoes encrypt: letters, digits and the full stop come back, in upper case, over random boards and keys", async () => {
    const next = rng(5);
    const symbols = [..."ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz.0123456789 ,!"];
    for (let i = 0; i < 60; i++) {
      const { board, blanks } = randomSetup(next);
      const keynum = next() < 0.5 ? "" : String(Math.floor(next() * 1e6));
      let message = "";
      const n = 1 + Math.floor(next() * 60);
      for (let k = 0; k < n; k++) message += pick(next, symbols);
      const cipher = await bake("checkerboard:encrypt", message, { board, blanks, keynum });
      expect(cipher).toMatch(/^[0-9]*$/);
      const expected = message.toUpperCase().replace(/[^A-Z0-9.]/g, "");
      expect(await bake("checkerboard:decrypt", cipher, { board, blanks, keynum })).toBe(expected);
    }
  }, 120_000);

  test("a top-row symbol is one digit and every other symbol two", async () => {
    const top = await bake("checkerboard:encrypt", "ETAONRIS".repeat(5), {});
    expect(top.length).toBe(40);
    const lower = await bake("checkerboard:encrypt", "BCDFGHJKLM".repeat(5), {});
    expect(lower.length).toBe(100);
    expect(lower).toMatch(/^(2[0-9]){50}$/);
  });

  test("a message of 30000 symbols with figures is enciphered and recovered", async () => {
    const next = rng(13);
    const symbols = [..."ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"];
    let message = "";
    for (let i = 0; i < 30000; i++) message += pick(next, symbols);
    const cipher = await bake("checkerboard:encrypt", message, { keynum: "31415" });
    expect(await bake("checkerboard:decrypt", cipher, { keynum: "31415" })).toBe(message);
  }, 120_000);
});

describe("checkerboard: the numeric key", () => {
  test("it is added digit by digit mod 10 without carry, and repeats", async () => {
    const plain = await bake("checkerboard:encrypt", "ATTACKATDAWN", {});
    const keyed = await bake("checkerboard:encrypt", "ATTACKATDAWN", { keynum: "789" });
    expect(keyed.length).toBe(plain.length);
    const key = "789";
    const expected = [...plain]
      .map((d, i) => String((Number(d) + Number(key.charAt(i % 3))) % 10))
      .join("");
    expect(keyed).toBe(expected);
  });
});

describe("checkerboard: errors", () => {
  test("a bad board or blanks is E_RANGE", async () => {
    const bad: Params[] = [
      { board: "ETAONRISBCDFGHJKLMPQ/UVWXYZ1" },
      { board: "EETAONRISBCDFGHJKLMPQ/UVWXY." },
      { blanks: "55" },
    ];
    for (const params of bad) {
      await expect(
        bake("checkerboard:encrypt", "A", params),
        JSON.stringify(params),
      ).rejects.toThrow(/E_RANGE/);
    }
  });

  test("digits in the message need the / escape in a lower row, with two different digits", async () => {
    await expect(
      bake("checkerboard:encrypt", "1", { board: "/TAONRISBCDEFGHJKLMPQUVWXYZ." }),
    ).rejects.toThrow(/E_RANGE: the escape/);
    // the escape at row 2, column 2 would be written 22, the same as the figure 2
    await expect(
      bake("checkerboard:encrypt", "1", { board: "ETAONRISBC/DFGHJKLMPQUVWXYZ.", blanks: "26" }),
    ).rejects.toThrow(/E_RANGE: the escape/);
    await expect(
      bake("checkerboard:encrypt", "1", { board: "ETAONRISBCDFGHJKLMPQUVWXYZ./", blanks: "26" }),
    ).resolves.toBe("691169");
  });

  test("damaged digits are E_COERCE", async () => {
    await expect(bake("checkerboard:decrypt", "2", {})).rejects.toThrow(/E_COERCE/);
    await expect(bake("checkerboard:decrypt", "6", {})).rejects.toThrow(/E_COERCE/);
    await expect(bake("checkerboard:decrypt", "6213", {})).rejects.toThrow(/E_COERCE/);
  });
});
