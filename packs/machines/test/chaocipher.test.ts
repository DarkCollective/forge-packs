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

// chaocipher is FL (vocab/chaocipher.fth); these tests drive it through the runtime. The published example (Rubin, 2010) is in
// vocab/chaocipher.test.json; here are round trips with random alphabets, the properties of the permutations, and the errors.

const runtime = await packRuntime(["chaocipher"]);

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

const A = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
const PUBLISHED_LEFT = "HXUCZVAMDSLKPEFJRIGTWOBNYQ";
const PUBLISHED_RIGHT = "PTLNBQDEOYSFAVZKGJRIHWXUMC";

function messageOf(next: () => number, n: number): string {
  const alphabet = [..."ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz .,!0123"];
  let out = "";
  for (let i = 0; i < n; i++) out += pick(next, alphabet);
  return out;
}

describe("chaocipher: the published example", () => {
  test("the defaults give the published ciphertext, and decrypting gives the plaintext", async () => {
    expect(await bake("chaocipher:encrypt", "WELLDONEISBETTERTHANWELLSAID", {})).toBe(
      "OAHQHCNYNXTSZJRRHJBYHQKSOUJY",
    );
    expect(await bake("chaocipher:decrypt", "OAHQHCNYNXTSZJRRHJBYHQKSOUJY", {})).toBe(
      "WELLDONEISBETTERTHANWELLSAID",
    );
  });

  test("the defaults are the alphabets of the published example", async () => {
    const meta = runtime.meta("chaocipher:encrypt");
    const defaults = Object.fromEntries(meta.params.map((p) => [p.name, String(p.default)]));
    expect(defaults["left"]).toBe(PUBLISHED_LEFT);
    expect(defaults["right"]).toBe(PUBLISHED_RIGHT);
  });
});

describe("chaocipher: round trips", () => {
  test("decrypt undoes encrypt for random alphabets and messages, and keeps case and other bytes", async () => {
    const next = rng(77);
    for (let i = 0; i < 40; i++) {
      const left = shuffled(next, [...A]).join("");
      const right = shuffled(next, [...A]).join("");
      const message = messageOf(next, 1 + Math.floor(next() * 80));
      const cipher = await bake("chaocipher:encrypt", message, { left, right });
      expect(cipher.length).toBe(message.length);
      for (let k = 0; k < message.length; k++) {
        const m = message.charAt(k);
        const c = cipher.charAt(k);
        if (/[A-Za-z]/.test(m)) expect(c === c.toUpperCase()).toBe(m === m.toUpperCase());
        else expect(c).toBe(m);
      }
      expect(await bake("chaocipher:decrypt", cipher, { left, right })).toBe(message);
    }
  }, 120_000);

  test("a message of 20000 letters is enciphered and recovered within the limits of an untrusted run", async () => {
    const next = rng(3);
    const message = Array.from({ length: 20000 }, () => A.charAt(Math.floor(next() * 26))).join("");
    const r = await runtime.call(
      "chaocipher:encrypt",
      [bytes(encode(message)), str(PUBLISHED_LEFT), str(PUBLISHED_RIGHT)],
      { limits: { maxSteps: 5_000_000 } },
    );
    expect(r.ok).toBe(true);
    if (!r.ok) return;
    const cipher = decode((r.stack[r.stack.length - 1] as { v: Uint8Array }).v);
    expect(await bake("chaocipher:decrypt", cipher, {})).toBe(message);
  }, 120_000);

  test("the same letter twice in a row is enciphered differently (the alphabets move after every letter)", async () => {
    const cipher = await bake("chaocipher:encrypt", "AAAAAAAAAAAAAAAAAAAAAAAAAA", {});
    expect(new Set(cipher).size).toBeGreaterThan(10);
  });
});

describe("chaocipher: the alphabets", () => {
  test("lower case alphabets are the same as upper case ones", async () => {
    const lower = await bake("chaocipher:encrypt", "HELLO", {
      left: PUBLISHED_LEFT.toLowerCase(),
      right: PUBLISHED_RIGHT.toLowerCase(),
    });
    expect(lower).toBe(await bake("chaocipher:encrypt", "HELLO", {}));
  });

  test("an alphabet that is not a permutation of the 26 letters is E_RANGE, naming the alphabet", async () => {
    await expect(
      bake("chaocipher:encrypt", "A", { left: "AACDEFGHIJKLMNOPQRSTUVWXYZ" }),
    ).rejects.toThrow(/E_RANGE: left: a letter is used twice/);
    await expect(
      bake("chaocipher:decrypt", "A", { right: "AACDEFGHIJKLMNOPQRSTUVWXYZ" }),
    ).rejects.toThrow(/E_RANGE: right: a letter is used twice/);
  });
});
