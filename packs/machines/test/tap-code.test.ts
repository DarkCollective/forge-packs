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
import type { Value } from "@forge/lang";
import { describe, expect, test } from "vitest";
import { packRuntime } from "./runtime.js";

// tap-code (vocab/tap-code.fth): the vectors are in vocab/tap-code.test.json. These tests check the square in
// every cell, the round trips of both styles on random text, and that decoding never gives K.
const { str, bytes } = valueHelpers;
const runtime = await packRuntime(["tap-code"]);

// The square of the code (K is written as C), in reading order.
const GRID = "ABCDEFGHIJLMNOPQRSTUVWXYZ";

const ascii = (t: string): Uint8Array => Uint8Array.from(t, (c) => c.charCodeAt(0) & 255);
const text = (b: Uint8Array): string => Array.from(b, (c) => String.fromCharCode(c)).join("");

async function call(qname: string, args: Value[]): Promise<string> {
  const r = await runtime.call(qname, args);
  if (!r.ok) throw new Error(`${r.error.code}: ${r.error.message}`);
  return text((r.stack[r.stack.length - 1] as { v: Uint8Array }).v);
}

const encode = (t: string, style = "dots", separator = "comma") =>
  call("tap-code:encode", [bytes(ascii(t)), str(style), str(separator)]);
const decode = (t: string) => call("tap-code:decode", [bytes(ascii(t))]);

async function errorOf(qname: string, args: Value[]): Promise<string> {
  const r = await runtime.call(qname, args);
  expect(r.ok).toBe(false);
  return r.ok ? "" : r.error.code;
}

function rng(seed: number): () => number {
  let s = seed >>> 0;
  return () => {
    s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
    return s / 0x100000000;
  };
}

/** Random text of letters (either case, with K), spaces and punctuation; the expected letters are the square's. */
function randomText(next: () => number, n: number): { text: string; letters: string } {
  const pool = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ 0123456789!?";
  let t = "";
  for (let i = 0; i < n; i++) t += pool[Math.floor(next() * pool.length)];
  const letters = [...t.toUpperCase()]
    .filter((c) => c >= "A" && c <= "Z")
    .map((c) => (c === "K" ? "C" : c))
    .join("");
  return { text: t, letters };
}

describe("tap-code: the square", () => {
  test("every cell: row and column taps, and the digit pair, for all 25 letters", async () => {
    for (let p = 0; p < 25; p++) {
      const letter = GRID[p] as string;
      const row = Math.floor(p / 5) + 1;
      const col = (p % 5) + 1;
      expect(await encode(letter, "dots", "comma")).toBe(`${".".repeat(row)} ${".".repeat(col)}`);
      expect(await encode(letter, "digits", "none")).toBe(`${row}${col}`);
      expect(await decode(`${row}${col}`)).toBe(letter);
    }
  });

  test("K is the same cell as C", async () => {
    expect(await encode("K", "digits", "none")).toBe(await encode("C", "digits", "none"));
    expect(await decode("13")).toBe("C");
  });

  test("the row of a letter is encoded first, then its column", async () => {
    expect(await encode("E", "digits", "none")).toBe("15");
    expect(await encode("V", "digits", "none")).toBe("51");
  });
});

describe("tap-code: round trips of random text", () => {
  test("dots, with comma and with newline separators", async () => {
    const next = rng(7);
    for (let i = 0; i < 40; i++) {
      const { text: t, letters } = randomText(next, 1 + Math.floor(next() * 60));
      for (const sep of ["comma", "newline"]) {
        const enc = await encode(t, "dots", sep);
        expect(await decode(enc)).toBe(letters);
      }
    }
  }, 120_000);

  test("digits, with space, comma and none", async () => {
    const next = rng(11);
    for (let i = 0; i < 40; i++) {
      const { text: t, letters } = randomText(next, 1 + Math.floor(next() * 60));
      for (const sep of ["space", "comma", "none"]) {
        expect(await decode(await encode(t, "digits", sep))).toBe(letters);
      }
    }
  });

  test("decoding never gives K, whatever is encoded", async () => {
    const next = rng(3);
    for (let i = 0; i < 20; i++) {
      const { text: t } = randomText(next, 80);
      expect(await decode(await encode(t, "digits", "space"))).not.toContain("K");
    }
  }, 120_000);
});

describe("tap-code: malformed input and arguments", () => {
  test("a text that mixes dots and digits, or that has a bad digit, is E_COERCE", async () => {
    expect(await errorOf("tap-code:decode", [bytes(ascii("12 .. ..."))])).toBe("E_COERCE");
    expect(await errorOf("tap-code:decode", [bytes(ascii("16"))])).toBe("E_COERCE");
  });

  test("dots with a space separator is E_RANGE, as is the tap code with no separator", async () => {
    expect(await errorOf("tap-code:encode", [bytes(ascii("A")), str("dots"), str("space")])).toBe(
      "E_RANGE",
    );
    expect(await errorOf("tap-code:encode", [bytes(ascii("A")), str("dots"), str("none")])).toBe(
      "E_RANGE",
    );
  });

  test("digits with none is fine: the pairs run together and read back", async () => {
    expect(await encode("ABCDE", "digits", "none")).toBe("1112131415");
    expect(await decode("1112131415")).toBe("ABCDE");
  });
});
