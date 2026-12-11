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

// double-columnar is FL (vocab/double-columnar.fth), a composition of the core columnar words. The fixed vectors are in
// vocab/double-columnar.test.json; these tests compare it with an independent oracle written here (a direct columnar
// transposition, applied twice), on random bytes, and check the round trip, the pad and the size limits.
const { str, bytes, int, bool } = valueHelpers;
const runtime = await packRuntime(["double-columnar"]);

function rng(seed: number): () => number {
  let s = seed >>> 0;
  return () => {
    s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
    return s / 0x100000000;
  };
}

const randomBytes = (next: () => number, n: number): Uint8Array =>
  Uint8Array.from({ length: n }, () => Math.floor(next() * 256));

type Arg = string | number | boolean;
const toValue = (a: Arg) =>
  typeof a === "string" ? str(a) : typeof a === "number" ? int(a) : bool(a);

async function call(op: string, data: Uint8Array, ...rest: Arg[]) {
  const r = await runtime.call(op, [bytes(data), ...rest.map(toValue)]);
  if (!r.ok) throw new Error(`${r.error.code}: ${r.error.message}`);
  return { out: (r.stack[r.stack.length - 1] as { v: Uint8Array }).v, steps: r.steps };
}

async function errorOf(op: string, data: Uint8Array, ...rest: Arg[]) {
  const r = await runtime.call(op, [bytes(data), ...rest.map(toValue)]);
  expect(r.ok).toBe(false);
  if (r.ok) throw new Error("expected an error");
  return r.error;
}

/** The text filled with the pad letter to a multiple of w (nothing when pad is empty). */
function filled(text: Uint8Array, w: number, pad: string): number[] {
  const data = [...text];
  while (pad !== "" && data.length % w !== 0) data.push(pad.charCodeAt(0));
  return data;
}

/** One columnar transposition read directly: the columns in the order of the key letters (ties left to right). */
function columnar(data: number[], key: string): number[] {
  const k = key.toUpperCase();
  const w = k.length;
  const order = Array.from({ length: w }, (_, i) => i).sort(
    (a, b) => (k[a] as string).localeCompare(k[b] as string) || a - b,
  );
  const out: number[] = [];
  for (const c of order) for (let i = c; i < data.length; i += w) out.push(data[i] as number);
  return out;
}

const randomKey = (next: () => number): string => {
  const len = 1 + Math.floor(next() * 9);
  return Array.from({ length: len }, () => "ABCDEFGHIJKLMnopqr"[Math.floor(next() * 18)]).join("");
};

describe("double-columnar against the oracle", () => {
  test("random bytes and keys, with and without pad: encrypt matches, decrypt inverts", async () => {
    const next = rng(21);
    for (let t = 0; t < 120; t++) {
      const k1 = randomKey(next);
      const k2 = randomKey(next);
      const text = randomBytes(next, Math.floor(next() * 60));
      const pad = next() < 0.3 ? "Z" : "";
      const first = filled(text, k1.length, pad);
      const expected = columnar(columnar(first, k1), k2);
      const { out } = await call("double-columnar:encrypt", text, k1, k2, pad);
      expect([...out], `${k1} ${k2} ${pad} ${text.length}`).toEqual(expected);
      const back = await call("double-columnar:decrypt", out, k1, k2);
      expect([...back.out]).toEqual(first);
    }
  }, 60_000);

  test("the pad fills the first grid only: the output is as long as the first grid", async () => {
    const { out } = await call(
      "double-columnar:encrypt",
      Uint8Array.from([1, 2, 3, 4, 5, 6, 7]),
      "CAB",
      "BADE",
      "X",
    );
    expect(out).toHaveLength(9);
  });

  test("two keys that are the same word are still two transpositions", async () => {
    const text = Uint8Array.from([..."ABCDEFGHI"].map((c) => c.charCodeAt(0)));
    const { out } = await call("double-columnar:encrypt", text, "CAB", "CAB", "");
    expect(new TextDecoder().decode(out)).toBe("EFDHIGBCA");
  });
});

describe("double-columnar at 64 KiB", () => {
  test("a 64 KiB text round trips inside the default limits", async () => {
    const text = randomBytes(rng(9), 65536);
    const enc = await call("double-columnar:encrypt", text, "ZEBRAS", "STRIPE", "");
    expect([...enc.out]).toEqual(columnar(columnar([...text], "ZEBRAS"), "STRIPE"));
    const dec = await call("double-columnar:decrypt", enc.out, "ZEBRAS", "STRIPE");
    expect([...dec.out]).toEqual([...text]);
  }, 60_000);
});

describe("errors", () => {
  test("a key that is not letters, or is empty, is refused by the parameter check", async () => {
    const text = Uint8Array.from([65, 66, 67]);
    expect((await errorOf("double-columnar:encrypt", text, "CA1", "BA", "")).code).toBe(
      "E_PARAM_INVALID",
    );
    expect((await errorOf("double-columnar:decrypt", text, "CAB", "B A")).code).toBe(
      "E_PARAM_INVALID",
    );
    expect((await errorOf("double-columnar:encrypt", text, "CAB", "", "")).code).toBe(
      "E_PARAM_INVALID",
    );
  });
});

describe("module", () => {
  test("the words are documented", () => {
    const meta = runtime.meta("double-columnar:encrypt");
    expect(meta.params.map((p) => p.name)).toEqual(["key1", "key2", "pad"]);
    for (const p of meta.params) expect(p.doc).toBeTruthy();
    expect(runtime.meta("double-columnar:decrypt").params.map((p) => p.name)).toEqual([
      "key1",
      "key2",
    ]);
  });
});
