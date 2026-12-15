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

// running-key is FL (vocab/running-key.fth); these tests drive it through the runtime. The vectors in
// vocab/running-key.test.json are hand computations; here are round trips, the agreement with the core Vigenere cipher
// (the same arithmetic with a key as long as the message), and the key rules.
const runtime = await packRuntime(["running-key", "classical"]);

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

const LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz";
const OTHERS = " ,.!?-0123456789\n";

function text(next: () => number, n: number, alphabet: string): string {
  let out = "";
  for (let i = 0; i < n; i++) out += pick(next, [...alphabet]);
  return out;
}

describe("running-key: round trips", () => {
  test("decrypt undoes encrypt for random messages, passages and offsets", async () => {
    const next = rng(11);
    for (let i = 0; i < 40; i++) {
      const message = text(next, 1 + Math.floor(next() * 60), LETTERS + OTHERS);
      const offset = Math.floor(next() * 30);
      const key = text(next, 120 + offset, LETTERS + OTHERS);
      const cipher = await bake("running-key:encrypt", message, { key, offset });
      expect(cipher.length).toBe(message.length);
      expect(await bake("running-key:decrypt", cipher, { key, offset })).toBe(message);
    }
  }, 120_000);

  test("a message of 60000 letters under a passage of 60000 letters is enciphered and recovered", async () => {
    const next = rng(5);
    const message = text(next, 60000, LETTERS);
    const key = text(next, 60000, LETTERS);
    const cipher = await bake("running-key:encrypt", message, { key });
    expect(await bake("running-key:decrypt", cipher, { key })).toBe(message);
  }, 120_000);

  test("bytes that are not letters pass through and use no key letter", async () => {
    expect(await bake("running-key:encrypt", "1 2 3", { key: "A" })).toBe("1 2 3");
    expect(await bake("running-key:encrypt", "a-b", { key: "bc" })).toBe("b-d");
  });
});

describe("running-key: agreement with classical:vigenere-encrypt", () => {
  test("a passage as long as the message gives the Vigenere result with that passage as the key", async () => {
    const next = rng(23);
    for (let i = 0; i < 20; i++) {
      const message = text(next, 1 + Math.floor(next() * 100), LETTERS + OTHERS);
      const letters = message.replace(/[^A-Za-z]/g, "").length;
      if (letters === 0) continue;
      const key = text(next, letters, LETTERS);
      const vigenere = await runtime.call("classical:vigenere-encrypt", [
        bytes(encode(message)),
        str(key),
      ]);
      expect(vigenere.ok).toBe(true);
      if (!vigenere.ok) continue;
      const expected = decode((vigenere.stack[vigenere.stack.length - 1] as { v: Uint8Array }).v);
      expect(await bake("running-key:encrypt", message, { key })).toBe(expected);
    }
  });
});

describe("running-key: the key passage", () => {
  test("only its ASCII letters count, in either case", async () => {
    const a = await bake("running-key:encrypt", "HELLO", { key: "W-o-r.l d!" });
    const b = await bake("running-key:encrypt", "HELLO", { key: "WORLD" });
    expect(a).toBe(b);
  });

  test("a passage too short for the message is E_RANGE and says how many letters are missing", async () => {
    await expect(bake("running-key:encrypt", "HELLO", { key: "abc" })).rejects.toThrow(
      /E_RANGE: the key passage has 3 letters, but the message needs 5/,
    );
    await expect(
      bake("running-key:encrypt", "HELLO", { key: "abcdef", offset: 3 }),
    ).rejects.toThrow(/E_RANGE: the key passage has 6 letters, but the message needs 8/);
  });

  test("the metadata names the inverse", () => {
    expect(runtime.meta("running-key:encrypt").discovery?.inverse).toBe("running-key:decrypt");
    expect(runtime.meta("running-key:decrypt").discovery?.inverse).toBe("running-key:encrypt");
  });
});
