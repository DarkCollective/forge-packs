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

// multitap (vocab/multitap.fth): the vectors are in vocab/multitap.test.json. These tests check the E.161 assignment
// for all 26 letters, the round trip of random text with each separator, and the T9 digits.
const { str, bytes } = valueHelpers;
const runtime = await packRuntime(["multitap"]);

// The keys of the 26 letters (E.161), A first, and the presses of each.
const KEYS = "22233344455566677778889999";
const PRESSES = [1, 2, 3, 1, 2, 3, 1, 2, 3, 1, 2, 3, 1, 2, 3, 1, 2, 3, 4, 1, 2, 3, 1, 2, 3, 4];
const LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";

const ascii = (t: string): Uint8Array => Uint8Array.from(t, (c) => c.charCodeAt(0) & 255);
const text = (b: Uint8Array): string => Array.from(b, (c) => String.fromCharCode(c)).join("");

async function call(qname: string, args: Value[]): Promise<string> {
  const r = await runtime.call(qname, args);
  if (!r.ok) throw new Error(`${r.error.code}: ${r.error.message}`);
  return text((r.stack[r.stack.length - 1] as { v: Uint8Array }).v);
}

const encode = (t: string, separator = "space") =>
  call("multitap:encode", [bytes(ascii(t)), str(separator)]);
const decode = (t: string) => call("multitap:decode", [bytes(ascii(t))]);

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

describe("multitap: the E.161 assignment", () => {
  test("every letter is its key pressed as many times as its place on it", async () => {
    for (let i = 0; i < 26; i++) {
      const letter = LETTERS[i] as string;
      const expected = (KEYS[i] as string).repeat(PRESSES[i] as number);
      expect(await encode(letter), letter).toBe(expected);
      expect(await decode(expected), letter).toBe(letter);
    }
  });

  test("the keys have the letters of E.161: three to a key, four on 7 and 9", () => {
    const groups: Record<string, string> = {};
    for (let i = 0; i < 26; i++)
      groups[KEYS[i] as string] = (groups[KEYS[i] as string] ?? "") + LETTERS[i];
    expect(groups).toEqual({
      "2": "ABC",
      "3": "DEF",
      "4": "GHI",
      "5": "JKL",
      "6": "MNO",
      "7": "PQRS",
      "8": "TUV",
      "9": "WXYZ",
    });
  });
});

describe("multitap: round trips of random text", () => {
  test("letters and spaces, with each separator, read back in upper case", async () => {
    const next = rng(13);
    const pool = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ   ";
    for (let i = 0; i < 40; i++) {
      let t = "";
      const n = 1 + Math.floor(next() * 50);
      for (let k = 0; k < n; k++) t += pool[Math.floor(next() * pool.length)];
      const want = t.toUpperCase().replace(/[^A-Z ]/g, "");
      for (const sep of ["space", "comma", "newline", "slash"]) {
        expect(await decode(await encode(t, sep)), sep).toBe(want);
      }
    }
  }, 120_000);

  test("two letters on one key stay apart with a separator", async () => {
    for (const pair of ["AB", "CA", "SS", "ZZ", "GH"]) {
      expect(await decode(await encode(pair))).toBe(pair);
    }
  });
});

describe("multitap: malformed input", () => {
  test("a run longer than its key has letters, the key 1, and a digit run of 0 are E_COERCE", async () => {
    expect(await errorOf("multitap:decode", [bytes(ascii("22222"))])).toBe("E_COERCE");
    expect(await errorOf("multitap:decode", [bytes(ascii("11"))])).toBe("E_COERCE");
    expect(await errorOf("multitap:decode", [bytes(ascii("000"))])).toBe("E_COERCE");
  });

  test("a letter or a mark in the digits is E_COERCE", async () => {
    expect(await errorOf("multitap:decode", [bytes(ascii("44!"))])).toBe("E_COERCE");
  });
});

describe("multitap: T9 digits", () => {
  test("one digit per letter, a 0 for the space, and the same digits for words that differ", async () => {
    expect(await call("multitap:t9", [bytes(ascii("GHI")), str("space")])).toBe("4 4 4");
    expect(await call("multitap:t9", [bytes(ascii("HI")), str("space")])).toBe("4 4");
    expect(await call("multitap:t9", [bytes(ascii("A B")), str("space")])).toBe("2 0 2");
  });
});
