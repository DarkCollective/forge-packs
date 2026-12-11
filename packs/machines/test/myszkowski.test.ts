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

// myszkowski is FL (vocab/myszkowski.fth). The fixed vectors are in vocab/myszkowski.test.json; these tests compare it with
// an independent oracle written here (the columns are read directly, group by group, with no sorting), on random bytes,
// and check the round trip, the pad, the link with the columnar words and the size limits.
const { str, bytes } = valueHelpers;
const runtime = await packRuntime(["myszkowski"]);

/** The oracle: every distinct key letter in order, and for each the rows top to bottom and its columns left to right. */
function oracle(text: Uint8Array, key: string, pad = ""): Uint8Array {
  const k = key.toUpperCase();
  const w = k.length;
  const data = [...text];
  while (pad !== "" && data.length % w !== 0) data.push(pad.charCodeAt(0));
  const out: number[] = [];
  for (const letter of [...new Set(k)].sort()) {
    for (let row = 0; row * w < data.length; row++) {
      for (let c = 0; c < w; c++) {
        const i = row * w + c;
        if (k[c] === letter && i < data.length) out.push(data[i] as number);
      }
    }
  }
  return Uint8Array.from(out);
}

function rng(seed: number): () => number {
  let s = seed >>> 0;
  return () => {
    s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
    return s / 0x100000000;
  };
}

const randomBytes = (next: () => number, n: number): Uint8Array =>
  Uint8Array.from({ length: n }, () => Math.floor(next() * 256));

const randomKey = (next: () => number): string => {
  const len = 1 + Math.floor(next() * 9);
  const alphabet = next() < 0.5 ? "ABC" : "AbcdefGHIjk";
  return Array.from({ length: len }, () => alphabet[Math.floor(next() * alphabet.length)]).join("");
};

async function call(op: string, data: Uint8Array, ...rest: string[]) {
  if (op === "myszkowski:encrypt" && rest.length === 1) rest.push(""); // the pad defaults to none
  const r = await runtime.call(op, [bytes(data), ...rest.map((s) => str(s))]);
  if (!r.ok) throw new Error(`${r.error.code}: ${r.error.message}`);
  return { out: (r.stack[r.stack.length - 1] as { v: Uint8Array }).v, steps: r.steps };
}

describe("myszkowski against the oracle", () => {
  test("random bytes, keys with and without repeated letters, with and without pad: encrypt matches, decrypt inverts", async () => {
    const next = rng(11);
    for (let t = 0; t < 120; t++) {
      const key = randomKey(next);
      const text = randomBytes(next, Math.floor(next() * 50));
      const pad = next() < 0.3 ? "Q" : "";
      const expected = oracle(text, key, pad);
      const { out } = await call("myszkowski:encrypt", text, key, pad);
      expect([...out], `${key} ${pad} ${text.length}`).toEqual([...expected]);
      const back = await call("myszkowski:decrypt", out, key);
      const padded = [...text];
      while (pad !== "" && padded.length % key.length !== 0) padded.push(pad.charCodeAt(0));
      expect([...back.out]).toEqual(padded);
    }
  }, 60_000);

  test("a key of distinct letters gives the core columnar transposition, with and without pad", async () => {
    const next = rng(5);
    for (const key of ["ZEBRAS", "tomato", "Key", "qwertyuiop"]) {
      const distinct = [...new Set(key.toUpperCase())].length === key.length;
      if (!distinct) continue;
      for (const pad of ["", "X"]) {
        const text = randomBytes(next, 37);
        const mine = await call("myszkowski:encrypt", text, key, pad);
        const core = await call("transposition:columnar-encrypt", text, key, pad);
        expect([...mine.out]).toEqual([...core.out]);
      }
    }
  });

  test("a key of one letter, repeated, changes nothing", async () => {
    const text = randomBytes(rng(3), 23);
    expect([...(await call("myszkowski:encrypt", text, "kkkk")).out]).toEqual([...text]);
  });

  test("the key is case-insensitive", async () => {
    const text = randomBytes(rng(4), 30);
    const a = await call("myszkowski:encrypt", text, "TomAto");
    const b = await call("myszkowski:encrypt", text, "TOMATO");
    expect([...a.out]).toEqual([...b.out]);
  });
});

describe("myszkowski at 64 KiB", () => {
  test("a 64 KiB text round trips inside the default limits", async () => {
    const text = randomBytes(rng(9), 65536);
    const enc = await call("myszkowski:encrypt", text, "TOMATOPOTATO");
    expect([...enc.out]).toEqual([...oracle(text, "TOMATOPOTATO")]);
    const dec = await call("myszkowski:decrypt", enc.out, "TOMATOPOTATO");
    expect([...dec.out]).toEqual([...text]);
  }, 60_000);
});

describe("module", () => {
  test("the words are documented and inverse of each other", () => {
    const meta = runtime.meta("myszkowski:encrypt");
    expect(meta.params.map((p) => p.name)).toEqual(["key", "pad"]);
    for (const p of meta.params) expect(p.doc).toBeTruthy();
    expect(runtime.meta("myszkowski:decrypt").params.map((p) => p.name)).toEqual(["key"]);
  });
});
