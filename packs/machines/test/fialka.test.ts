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

const { str } = valueHelpers;
const runtime = await packRuntime(["fialka"]);

const PARAM_NAMES = [
  "mode",
  "set",
  "keyboard",
  "wheels",
  "rings",
  "cores",
  "flipped",
  "core-turns",
  "positions",
  "card",
  "others",
] as const;
type Settings = Record<(typeof PARAM_NAMES)[number], string>;

function defaults(): Settings {
  const meta = runtime.meta("fialka:crypt");
  const out: Record<string, string> = {};
  for (const p of meta.params) out[p.name] = String(p.default);
  return out as Settings;
}
const DEFAULTS = defaults();

async function run(input: string, s: Partial<Settings>) {
  const o = { ...DEFAULTS, ...s };
  return runtime.call("fialka:crypt", [str(input), ...PARAM_NAMES.map((n) => str(o[n]))]);
}

async function enc(text: string, s: Partial<Settings> = {}): Promise<string> {
  const r = await run(text, s);
  if (!r.ok) throw new Error(`${r.error.code}: ${r.error.message}`);
  const top = r.stack[r.stack.length - 1] as { v: string };
  return top.v;
}

async function errorOf(
  s: Partial<Settings>,
  text = "HELLO",
): Promise<{ code: string; message: string }> {
  const r = await run(text, s);
  expect(r.ok).toBe(false);
  if (r.ok) throw new Error("expected an error");
  return r.error;
}

// fialka is FL (vocab/fialka.fth), with the wheel wirings, pins, entry disc and reflector of Crypto Museum's published
// reconstruction. The vectors in vocab/fialka.test.json come from an independent simulator and from the museum's table of
// wheel positions; the tests here are round trips and properties of the data and of the model.
const CYRILLIC = "АБВГДЕЖЗИКЛМНОПРСТУФХЦЧШЩЫЬЮЯЙ";
const LATIN = "FADULT5PBRKVZJGHCNE7QWXIOSM8Y2";

function rng(seed: number): () => number {
  let s = seed >>> 0;
  return () => {
    s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
    return s / 0x100000000;
  };
}

function marks(next: () => number, n: number): string {
  let out = "";
  for (let i = 0; i < n; i++) out += CYRILLIC[Math.floor(next() * 30)];
  return out;
}

function permutation(next: () => number, items: string): string[] {
  const a = [...items];
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(next() * (i + 1));
    [a[i], a[j]] = [a[j] as string, a[i] as string];
  }
  return a;
}

function randomKey(next: () => number): Partial<Settings> {
  return {
    set: ["68", "3K", "5K", "6K"][Math.floor(next() * 4)] as string,
    wheels: permutation(next, CYRILLIC.slice(0, 10)).join(""),
    cores: permutation(next, CYRILLIC.slice(0, 10)).join(""),
    rings: marks(next, 10),
    "core-turns": marks(next, 10),
    positions: marks(next, 10),
    flipped: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10].filter(() => next() < 0.3).join(" "),
    card: next() < 0.5 ? "" : permutation(next, CYRILLIC).join(""),
  };
}

function randomText(next: () => number, keys: string, n: number): string {
  let out = "";
  for (let i = 0; i < n; i++) out += keys[Math.floor(next() * keys.length)];
  return out;
}

describe("fialka round trip and structure", () => {
  test("deciphering with mode decrypt returns the text, for random keys, on both keyboards", async () => {
    const next = rng(20261211);
    for (let n = 0; n < 24; n++) {
      const cyr = n % 2 === 0;
      const key = { ...randomKey(next), keyboard: cyr ? "cyrillic" : "latin" };
      const text = randomText(next, cyr ? CYRILLIC : LATIN, 1 + Math.floor(next() * 200));
      const once = await enc(text, { ...key, mode: "encrypt" });
      expect(await enc(once, { ...key, mode: "decrypt" })).toBe(text);
    }
  }, 120_000);

  test("the machine is not reciprocal: encrypting twice does not return the text", async () => {
    const text = randomText(rng(3), LATIN, 80);
    const once = await enc(text);
    expect(await enc(once)).not.toBe(text);
  });

  test("a letter can encipher to itself (the isolated contact), but not at every key press", async () => {
    const text = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".repeat(8);
    const out = await enc(text);
    const same = [...text].filter((c, i) => out[i] === c).length;
    expect(same).toBeGreaterThan(0);
    expect(same).toBeLessThan(text.length / 4);
  });

  test("the output has the same length and stays inside the 30 keys of the keyboard", async () => {
    const next = rng(5);
    const out = await enc(randomText(next, CYRILLIC, 120), { keyboard: "cyrillic" });
    expect([...out]).toHaveLength(120);
    for (const c of out) expect(CYRILLIC).toContain(c);
    for (const c of await enc(randomText(next, LATIN, 120))) expect(LATIN).toContain(c);
  });

  test("wheel labels and numbers give the same key", async () => {
    expect(await enc("HELLOWORLD", { wheels: "КИЗЖЕДГВБА" })).toBe(
      await enc("HELLOWORLD", { wheels: "10 9 8 7 6 5 4 3 2 1" }),
    );
    const numbers = (t: string): string => [...t].map((c) => CYRILLIC.indexOf(c) + 1).join(" ");
    expect(await enc("HELLOWORLD", { rings: "БВГДЕЖЗИКЛ", positions: "ЯЮЬЫЩШЧЦХФ" })).toBe(
      await enc("HELLOWORLD", { rings: numbers("БВГДЕЖЗИКЛ"), positions: numbers("ЯЮЬЫЩШЧЦХФ") }),
    );
  });

  test("the wheel sets differ, lower case equals upper case, the empty card is the identity", async () => {
    const outs = await Promise.all(
      ["68", "3K", "5K", "6K"].map((set) => enc("HELLOWORLD", { set })),
    );
    expect(new Set(outs).size).toBe(4);
    expect(await enc("привет", { keyboard: "cyrillic" })).toBe(
      await enc("ПРИВЕТ", { keyboard: "cyrillic" }),
    );
    expect(await enc("HELLO", { card: "" })).toBe(await enc("HELLO", { card: CYRILLIC }));
  });

  test("a bad key is E_RANGE with a message naming the setting", async () => {
    expect((await errorOf({ wheels: "АААБВГДЕЖЗ" })).message).toContain("wheels");
    expect((await errorOf({ cores: "АААБВГДЕЖЗ" })).message).toContain("cores");
    expect((await errorOf({ rings: "ABCDEFGHIJ" })).message).toContain("rings");
    expect((await errorOf({ card: "А".repeat(30) })).message).toContain("card");
    expect((await errorOf({ flipped: "11" })).message).toContain("flipped");
    expect((await errorOf({ "core-turns": "1 2 3 4 5 6 7 8 9 31" })).code).toBe("E_RANGE");
  });
});

describe("the data of Crypto Museum's reconstruction", () => {
  async function word(name: string): Promise<unknown> {
    const r = await runtime.call(name, []);
    if (!r.ok) throw new Error(r.error.message);
    return (r.stack[r.stack.length - 1] as unknown as { v: unknown }).v;
  }
  const sorted = (t: string): string => [...t].sort().join("");

  test("every wheel is a permutation of the 30 marks and every pin is a mark, for the four sets", async () => {
    const wirings = (await word("fialka:wheel-wirings")) as Map<string, { v: string }>;
    const pins = (await word("fialka:wheel-pins")) as Map<string, { v: string }>;
    const keys = ["68", "3K", "5K", "6K"].flatMap((set) =>
      [...CYRILLIC.slice(0, 10)].map((l) => set + l),
    );
    expect([...wirings.keys()].sort()).toEqual([...keys].sort());
    expect([...pins.keys()].sort()).toEqual([...keys].sort());
    for (const k of keys) {
      expect(sorted((wirings.get(k) as { v: string }).v)).toBe(sorted(CYRILLIC));
      const p = (pins.get(k) as { v: string }).v;
      for (const c of p) expect(CYRILLIC).toContain(c);
      // the pin counts of the real wheels are all prime numbers (7 to 23)
      expect([7, 11, 13, 17, 19, 23]).toContain(p.length);
    }
  });

  test("the entry disc is a permutation, and the reflectors pair the contacts except 13 and the cycle 16, 18, 24", async () => {
    const ed = (await word("fialka:entry-disc")) as string;
    const coding = (await word("fialka:reflector-coding")) as string;
    const decoding = (await word("fialka:reflector-decoding")) as string;
    expect(sorted(ed)).toBe(sorted(CYRILLIC));
    const at = (t: string, i: number): number => CYRILLIC.indexOf(t[i - 1] as string) + 1;
    for (const refl of [coding, decoding]) {
      expect(at(refl, 13)).toBe(13);
      for (let i = 1; i <= 30; i++) {
        if ([13, 16, 18, 24].includes(i)) continue;
        expect(at(refl, at(refl, i))).toBe(i);
      }
    }
    expect([at(coding, 16), at(coding, 18), at(coding, 24)]).toEqual([18, 24, 16]);
    expect([at(decoding, 16), at(decoding, 18), at(decoding, 24)]).toEqual([24, 16, 18]);
    const keys = (await word("fialka:latin-keys")) as string;
    expect(keys).toBe(LATIN);
    expect(new Set(keys).size).toBe(30);
  });
});

describe("fialka size", () => {
  test("a message of 10 000 letters runs inside the step budget and round-trips", async () => {
    const text = randomText(rng(99), LATIN, 10_000);
    const out = await enc(text);
    expect(out).toHaveLength(10_000);
    expect(await enc(out, { mode: "decrypt" })).toBe(text);
  }, 120_000);
});
