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

// scytale is FL (vocab/scytale.fth). The fixed vectors are in vocab/scytale.test.json; these tests compare it with an
// independent oracle written here (the strip is wound round the rod letter by letter), on random bytes, and check the
// round trip, the pad, the link with the columnar words and the size limits.
const { str, bytes, int, bool } = valueHelpers;
const runtime = await packRuntime(["scytale"]);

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

/** The oracle: a rod of f faces carries lines of ceil(n / f) letters; the strip reads column after column, a face at a time. */
function oracle(text: Uint8Array, f: number, pad = ""): number[] {
  const data = filled(text, f, pad);
  const n = data.length;
  const l = Math.ceil(n / f);
  const out: number[] = [];
  for (let col = 0; col < l; col++) {
    for (let face = 0; face < f; face++) {
      if (face * l + col < n) out.push(data[face * l + col] as number);
    }
  }
  return out;
}

describe("scytale against the oracle", () => {
  test("random bytes, rods of 1 to 12 faces, with and without pad: encrypt matches, decrypt inverts", async () => {
    const next = rng(31);
    for (let t = 0; t < 150; t++) {
      const faces = 1 + Math.floor(next() * 12);
      const text = randomBytes(next, Math.floor(next() * 70));
      const pad = next() < 0.3 ? "Q" : "";
      const { out } = await call("scytale:encrypt", text, faces, pad);
      expect([...out], `${faces} ${pad} ${text.length}`).toEqual(oracle(text, faces, pad));
      const back = await call("scytale:decrypt", out, faces);
      expect([...back.out]).toEqual(filled(text, faces, pad));
    }
  }, 60_000);

  test("a full rod is the core columnar transposition with the key in natural order, on the grid turned on its side", async () => {
    // 4 faces of 5 letters: the lines are the rows of the transposed grid, the strip reads the columns of a 5-wide grid
    const text = randomBytes(rng(2), 20);
    const mine = await call("scytale:encrypt", text, 4, "");
    const core = await call("transposition:columnar-encrypt", text, "ABCDE", "");
    expect([...mine.out]).toEqual([...core.out]);
  });

  test("a rod with more faces than letters, or with one face, changes nothing", async () => {
    const text = randomBytes(rng(8), 7);
    expect([...(await call("scytale:encrypt", text, 7, "")).out]).toEqual([...text]);
    expect([...(await call("scytale:encrypt", text, 40, "")).out]).toEqual([...text]);
    expect([...(await call("scytale:encrypt", text, 1, "")).out]).toEqual([...text]);
  });
});

describe("scytale at 64 KiB", () => {
  test("a 64 KiB text round trips inside the default limits", async () => {
    const text = randomBytes(rng(9), 65536);
    const enc = await call("scytale:encrypt", text, 37, "");
    expect([...enc.out]).toEqual(oracle(text, 37));
    const dec = await call("scytale:decrypt", enc.out, 37);
    expect([...dec.out]).toEqual([...text]);
  }, 60_000);
});

describe("errors", () => {
  test("a rod of no faces is refused by the parameter check", async () => {
    const text = Uint8Array.from([65, 66, 67]);
    expect((await errorOf("scytale:encrypt", text, 0, "")).code).toBe("E_PARAM_INVALID");
    expect((await errorOf("scytale:decrypt", text, -2)).code).toBe("E_PARAM_INVALID");
  });
});

describe("module", () => {
  test("the words are documented", () => {
    const meta = runtime.meta("scytale:encrypt");
    expect(meta.params.map((p) => p.name)).toEqual(["faces", "pad"]);
    for (const p of meta.params) expect(p.doc).toBeTruthy();
    expect(runtime.meta("scytale:decrypt").params.map((p) => p.name)).toEqual(["faces"]);
  });
});
