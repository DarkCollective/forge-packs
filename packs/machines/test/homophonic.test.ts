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

// homophonic is FL (vocab/homophonic.fth); these tests drive it through the runtime. The vectors in
// vocab/homophonic.test.json are hand computations; here are round trips, the cycling of the symbols, the flattening of the
// letter frequencies, determinism (no random choice) and the table checks.

const runtime = await packRuntime(["homophonic"]);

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

const SEPARATORS: [string, string][] = [
  ["space", " "],
  ["comma", ","],
  ["semicolon", ";"],
  ["tab", "\t"],
];

describe("homophonic: round trips", () => {
  test("decrypt undoes encrypt with the default table, for every separator", async () => {
    const next = rng(8);
    for (let i = 0; i < 30; i++) {
      let message = "";
      const n = 1 + Math.floor(next() * 60);
      for (let k = 0; k < n; k++) message += pick(next, [..."abcdefghijklmnopqrstuvwxyzABC .,"]);
      const [separator] = pick(next, SEPARATORS);
      const cipher = await bake("homophonic:encrypt", message, { separator });
      const expected = message.toUpperCase().replace(/[^A-Z]/g, "");
      expect(await bake("homophonic:decrypt", cipher, { separator })).toBe(expected);
    }
  }, 120_000);

  test("a message of 30000 letters is enciphered and recovered", async () => {
    const next = rng(99);
    const message = Array.from({ length: 30000 }, () =>
      String.fromCharCode(65 + Math.floor(next() * 26)),
    ).join("");
    const cipher = await bake("homophonic:encrypt", message, {});
    expect(await bake("homophonic:decrypt", cipher, {})).toBe(message);
  }, 120_000);
});

describe("homophonic: the choice of symbol is deterministic and cycles", () => {
  test("the same input gives the same output every time", async () => {
    const a = await bake("homophonic:encrypt", "THE QUICK BROWN FOX", {});
    const b = await bake("homophonic:encrypt", "THE QUICK BROWN FOX", {});
    expect(a).toBe(b);
  });

  test("each letter takes its symbols in order and starts again after the last", async () => {
    const table = "A:a1,a2,a3 B:b1";
    const cipher = await bake("homophonic:encrypt", "ABAABAAAB", { table, separator: "comma" });
    expect(cipher).toBe("a1,b1,a2,a3,b1,a1,a2,a3,b1");
  });

  test("a frequent letter is spread evenly over its symbols, which flattens the frequencies", async () => {
    const cipher = await bake("homophonic:encrypt", "E".repeat(1100), {});
    const counts = new Map<string, number>();
    for (const symbol of cipher.split(" ")) counts.set(symbol, (counts.get(symbol) ?? 0) + 1);
    expect(counts.size).toBe(11);
    for (const n of counts.values()) expect(n).toBe(100);
  });

  test("the ops carry no random effect", () => {
    const effects = (op: string): unknown =>
      (runtime.meta(op) as { effects?: unknown }).effects ?? [];
    expect(effects("homophonic:encrypt")).toEqual([]);
    expect(effects("homophonic:decrypt")).toEqual([]);
  });
});

describe("homophonic: the default table", () => {
  test("it has 100 symbols, 00 to 99, each once, and all 26 letters", async () => {
    const meta = runtime.meta("homophonic:encrypt");
    const table = String(meta.params.find((p) => p.name === "table")?.default);
    const symbols = table.split(" ").flatMap((e) => e.split(":")[1]?.split(",") ?? []);
    expect(symbols.length).toBe(100);
    expect(new Set(symbols).size).toBe(100);
    expect([...symbols].sort()).toEqual(
      Array.from({ length: 100 }, (_, i) => String(i).padStart(2, "0")),
    );
    expect(
      table
        .split(" ")
        .map((e) => e.charAt(0))
        .join(""),
    ).toBe("ABCDEFGHIJKLMNOPQRSTUVWXYZ");
  });
});

describe("homophonic: table errors", () => {
  test("a bad table is E_RANGE", async () => {
    const bad = ["A:1 A:2", "A:1,2 B:2", "A1", "AB:1", "A:", ":1", "A:1;2"];
    for (const table of bad) {
      await expect(
        bake("homophonic:encrypt", "A", { table, separator: "semicolon" }),
        table,
      ).rejects.toThrow(/E_RANGE/);
    }
  });

  test("a letter with no entry cannot be enciphered, and an unknown symbol cannot be read", async () => {
    await expect(bake("homophonic:encrypt", "AB", { table: "A:1" })).rejects.toThrow(
      /E_RANGE: table: no symbol for the letter B/,
    );
    await expect(bake("homophonic:decrypt", "1 2", { table: "A:1" })).rejects.toThrow(
      /E_COERCE.*the symbol 2 is not in the table/,
    );
  });
});
