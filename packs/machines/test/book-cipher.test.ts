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

// book-cipher is FL (vocab/book-cipher.fth); these tests drive it through the runtime. The vectors in
// vocab/book-cipher.test.json are hand computations; here are round trips for every unit and format, the way repeated
// units are used, and the errors.

const runtime = await packRuntime(["book-cipher"]);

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

const PAGE = [
  "It was the best of times, it was the worst of times, it was the age of wisdom,",
  "it was the age of foolishness, it was the epoch of belief, it was the epoch of incredulity,",
  "it was the season of Light, it was the season of Darkness, it was the spring of hope,",
  "it was the winter of despair.",
].join("\n");
const PAGE_LETTERS = [...new Set(PAGE.toLowerCase().replace(/[^a-z]/g, ""))];
const WORDS = ["it", "was", "the", "age", "of", "times", "epoch", "season", "hope", "light"];

describe("book-cipher: round trips", () => {
  test("words: decrypt undoes encrypt for every format and separator, in upper case", async () => {
    const next = rng(2);
    for (const format of ["numbers", "lines"]) {
      for (const occurrence of ["cycle", "first"]) {
        for (const separator of ["space", "comma", "newline"]) {
          const message = Array.from({ length: 1 + Math.floor(next() * 25) }, () =>
            pick(next, WORDS),
          ).join(" ");
          const params = { text: PAGE, unit: "words", format, separator };
          const cipher = await bake("book-cipher:encrypt", message, { ...params, occurrence });
          expect(await bake("book-cipher:decrypt", cipher, params)).toBe(message.toUpperCase());
        }
      }
    }
  });

  test("letters: decrypt undoes encrypt for every format", async () => {
    const next = rng(6);
    for (const format of ["numbers", "lines"]) {
      for (const occurrence of ["cycle", "first"]) {
        const message = Array.from({ length: 1 + Math.floor(next() * 60) }, () =>
          pick(next, PAGE_LETTERS),
        ).join("");
        const params = { text: PAGE, unit: "letters", format };
        const cipher = await bake("book-cipher:encrypt", message, { ...params, occurrence });
        expect(await bake("book-cipher:decrypt", cipher, params)).toBe(message.toUpperCase());
      }
    }
  });

  test("a message of 4000 words under a text of 6000 words, within the limits of an untrusted run", async () => {
    const next = rng(31);
    const vocabulary = Array.from({ length: 500 }, (_, i) => "w" + i);
    const text = Array.from({ length: 6000 }, () => pick(next, vocabulary)).join(" ");
    const message = Array.from({ length: 4000 }, () => pick(next, vocabulary)).join(" ");
    const r = await runtime.call(
      "book-cipher:encrypt",
      [bytes(encode(message)), str(text), str("words"), str("numbers"), str("cycle"), str("space")],
      { limits: { maxSteps: 5_000_000 } },
    );
    expect(r.ok).toBe(true);
    if (!r.ok) return;
    const cipher = decode((r.stack[r.stack.length - 1] as { v: Uint8Array }).v);
    expect(await bake("book-cipher:decrypt", cipher, { text })).toBe(message.toUpperCase());
  }, 120_000);
});

describe("book-cipher: repeated units", () => {
  const text = "a b a c a";

  test("cycle goes round the occurrences in turn and first always takes the first", async () => {
    expect(await bake("book-cipher:encrypt", "a a a a a a", { text })).toBe("1 3 5 1 3 5");
    expect(await bake("book-cipher:encrypt", "a a a a a a", { text, occurrence: "first" })).toBe(
      "1 1 1 1 1 1",
    );
  });

  test("each word has its own turn", async () => {
    expect(await bake("book-cipher:encrypt", "a b a b a", { text })).toBe("1 2 3 2 5");
  });

  test("the choice is the same on every run (no random effect)", async () => {
    const a = await bake("book-cipher:encrypt", "a a b a", { text });
    expect(await bake("book-cipher:encrypt", "a a b a", { text })).toBe(a);
  });
});

describe("book-cipher: words and lines", () => {
  test("case and punctuation of the text and the message do not matter, nor do punctuation-only pieces", async () => {
    const text = "Hello, WORLD!  --  it's 2 o'clock";
    expect(await bake("book-cipher:encrypt", "hello world its 2 oclock", { text })).toBe(
      "1 2 3 4 5",
    );
  });

  test("lines count from 1 and items count within the line; empty lines are skipped over", async () => {
    const text = "one two\n\nthree four five\n";
    expect(await bake("book-cipher:encrypt", "one five", { text, format: "lines" })).toBe(
      "1.1 3.3",
    );
    expect(await bake("book-cipher:decrypt", "1.2 3.1", { text, format: "lines" })).toBe(
      "TWO THREE",
    );
  });
});

describe("book-cipher: errors", () => {
  const text = "The cat sat";

  test("a unit that is not in the text is E_RANGE", async () => {
    await expect(bake("book-cipher:encrypt", "dog", { text })).rejects.toThrow(
      /E_RANGE: 'DOG' is not in the key text/,
    );
    await expect(bake("book-cipher:encrypt", "z", { text, unit: "letters" })).rejects.toThrow(
      /E_RANGE: 'Z'/,
    );
  });

  test("a position outside the text is E_RANGE and a token that is not a position is E_COERCE", async () => {
    await expect(bake("book-cipher:decrypt", "4", { text })).rejects.toThrow(
      /E_RANGE: position 4 is outside/,
    );
    await expect(bake("book-cipher:decrypt", "0", { text })).rejects.toThrow(/E_RANGE/);
    await expect(bake("book-cipher:decrypt", "-1", { text })).rejects.toThrow(/E_COERCE/);
    await expect(bake("book-cipher:decrypt", "1.5", { text })).rejects.toThrow(/E_COERCE/);
    await expect(bake("book-cipher:decrypt", "5", { text, format: "lines" })).rejects.toThrow(
      /E_COERCE/,
    );
    await expect(bake("book-cipher:decrypt", "1.9", { text, format: "lines" })).rejects.toThrow(
      /E_RANGE/,
    );
  });
});
