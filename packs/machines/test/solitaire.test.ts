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

// solitaire is FL (vocab/solitaire.fth); these tests drive it through the runtime. Schneier's published test vectors are in
// vocab/solitaire.test.json; here are round trips, the keying, the padding and grouping, and the deck checks.

const runtime = await packRuntime(["solitaire"]);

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

const NULL_KEY_STREAM = [4, 23, 10, 24, 8, 25, 18, 6, 4, 7];
const letterOf = (n: number): string => String.fromCharCode(65 + (n % 26));
const DECK = Array.from({ length: 54 }, (_, i) => i + 1);

describe("solitaire: Schneier's test vectors", () => {
  test("the unkeyed deck gives the keystream 4 23 10 24 8 25 18 6 4 7, as Schneier lists it", async () => {
    const cipher = await bake("solitaire:encrypt", "A".repeat(10), { group: 0 });
    expect([...cipher].map((c) => c.charCodeAt(0) - 65)).toEqual(NULL_KEY_STREAM);
    expect(cipher).toBe([...NULL_KEY_STREAM].map(letterOf).join(""));
  });

  test("the keyed vectors of the description (from memory, checked by an independent implementation)", async () => {
    const vectors: [string, string][] = [
      ["f", "XYIUQ BMHKK JBEGY"],
      ["fo", "TUJYM BERLG XNDIW"],
      ["foo", "ITHZU JIWGR FARMW"],
      ["a", "XODAL GSCUL IQNSC"],
      ["aa", "OHGWM XXCAI MCIQP"],
      ["aaa", "DCSQY HBQZN GDRUT"],
      ["b", "XQEEM OITLZ VDSQS"],
      ["bc", "QNGRK QIHCL GWSCE"],
      ["bcd", "FMUBY BMAXH NQXCJ"],
      ["cryptonomicon", "SUGSR SXSWQ RMXOH"],
    ];
    for (const [passphrase, expected] of vectors) {
      expect(await bake("solitaire:encrypt", "A".repeat(15), { passphrase }), passphrase).toBe(
        expected,
      );
      expect(await bake("solitaire:decrypt", expected, { passphrase }), passphrase).toBe(
        "A".repeat(15),
      );
    }
  });
});

describe("solitaire: round trips", () => {
  test("decrypt undoes encrypt for random messages, passphrases and decks; the padding X is the only addition", async () => {
    const next = rng(41);
    for (let i = 0; i < 25; i++) {
      const message = Array.from({ length: 1 + Math.floor(next() * 60) }, () =>
        String.fromCharCode(65 + Math.floor(next() * 26)),
      ).join("");
      const passphrase =
        next() < 0.5 ? "" : message.slice(0, 1 + Math.floor(next() * 5)).toLowerCase();
      const deck = next() < 0.5 ? "" : shuffled(next, DECK).join(" ");
      const group = pick(next, [0, 3, 5, 7]);
      const cipher = await bake("solitaire:encrypt", message, { passphrase, deck, group });
      const plain = await bake("solitaire:decrypt", cipher, { passphrase, deck });
      expect(plain.startsWith(message)).toBe(true);
      expect(plain.slice(message.length)).toBe("X".repeat(plain.length - message.length));
      if (group > 0) expect(plain.length % group).toBe(0);
      else expect(plain).toBe(message);
    }
  }, 120_000);

  test("a message of 10000 letters is enciphered within the limits of an untrusted run", async () => {
    const next = rng(9);
    const message = Array.from({ length: 10000 }, () =>
      String.fromCharCode(65 + Math.floor(next() * 26)),
    ).join("");
    const r = await runtime.call(
      "solitaire:encrypt",
      [bytes(encode(message)), str("secret"), str(""), int(0)],
      { limits: { maxSteps: 5_000_000 } },
    );
    expect(r.ok).toBe(true);
    if (!r.ok) return;
    const cipher = decode((r.stack[r.stack.length - 1] as { v: Uint8Array }).v);
    expect(await bake("solitaire:decrypt", cipher, { passphrase: "secret" })).toBe(message);
  }, 120_000);
});

describe("solitaire: the message", () => {
  test("only letters count: case, spaces and other bytes are dropped", async () => {
    const a = await bake("solitaire:encrypt", "Do not use PC! 123", {});
    const b = await bake("solitaire:encrypt", "DONOTUSEPC", {});
    expect(a).toBe(b);
    expect(a).toBe("HLXMB TKKTJ");
  });

  test("padding with X fills the last group and group 0 turns padding and spaces off", async () => {
    const five = await bake("solitaire:encrypt", "ABC", {});
    expect(five.replace(" ", "").length).toBe(5);
    expect(await bake("solitaire:decrypt", five, {})).toBe("ABCXX");
    const none = await bake("solitaire:encrypt", "ABC", { group: 0 });
    expect(none.length).toBe(3);
    expect(five.startsWith(none)).toBe(true);
  });

  test("an empty message gives an empty ciphertext", async () => {
    expect(await bake("solitaire:encrypt", "", {})).toBe("");
    expect(await bake("solitaire:encrypt", "123", {})).toBe("");
  });
});

describe("solitaire: the deck", () => {
  test("the deck in order, given explicitly, is the unkeyed deck", async () => {
    const a = await bake("solitaire:encrypt", "HELLO", { deck: DECK.join(" ") });
    expect(a).toBe(await bake("solitaire:encrypt", "HELLO", {}));
  });

  test("a different deck gives a different keystream", async () => {
    const a = await bake("solitaire:encrypt", "AAAAAAAAAA", {
      deck: [...DECK].reverse().join(" "),
    });
    expect(a).not.toBe("EXKYI ZSGEH");
  });

  test("a bad deck is E_RANGE: wrong size, a repeated card, a card above 54, or text", async () => {
    const bad = [
      DECK.slice(0, 53).join(" "),
      ["1", ...DECK.slice(0, 53)].join(" "),
      [...DECK.slice(0, 53), "55"].join(" "),
      "ace king queen",
    ];
    for (const deck of bad) {
      await expect(bake("solitaire:encrypt", "A", { deck }), deck).rejects.toThrow(/E_RANGE: deck/);
    }
  });
});
