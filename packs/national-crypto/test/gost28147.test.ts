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

/*
 * Tests of the `gost28147` vocabulary through the runtime (vocab/gost28147.fth, with the private primitives of
 * src/prims/gost28147.ts): the published known answers are in vocab/gost28147.test.json. These cover 64 KiB in CBC and
 * CTR with key meshing (against the SHA-256 of the output of a throwaway independent reference), round trips at every
 * length around the block size in every mode, the error codes, and the key wrap for every S-box.
 */
import { sha256 } from "@noble/hashes/sha2.js";
import { valueHelpers } from "@forge/lang";
import { describe, expect, test } from "vitest";
import { packRuntime } from "./runtime.js";

const { bytes, str } = valueHelpers;
const runtime = await packRuntime(["gost28147"]);

const hex = (u: Uint8Array) => Array.from(u, (b) => b.toString(16).padStart(2, "0")).join("");
const pattern = (n: number) => Uint8Array.from({ length: n }, (_, i) => (i * 31 + 7) & 0xff);
const none = new Uint8Array(0);
const GKEY = Uint8Array.from({ length: 32 }, (_, i) => (i * 7 + 3) & 255);
const GIV = Uint8Array.from({ length: 8 }, (_, i) => (i * 11 + 5) & 255);

type Arg = Uint8Array | string;
async function call(word: string, args: Arg[]) {
  const vals = args.map((a) => (a instanceof Uint8Array ? bytes(a) : str(a)));
  const r = await runtime.call(word, vals);
  if (!r.ok) return { code: r.error.code, steps: r.steps };
  return { out: (r.stack[r.stack.length - 1] as { v: Uint8Array }).v, steps: r.steps };
}
async function ok(word: string, args: Arg[]): Promise<Uint8Array> {
  const r = await call(word, args);
  if (r.out === undefined) throw new Error(`${word}: ${String(r.code)}`);
  return r.out;
}

const digest = (u: Uint8Array) => hex(sha256(u));

describe("gost28147 over 64 KiB", () => {
  const data = pattern(65536);

  test("CBC and CTR with key meshing", async () => {
    const cbc = await call("gost28147:encrypt", [data, GKEY, GIV, "CBC", "pkcs7", "E-A", "NO"]);
    expect(digest(cbc.out!)).toBe(
      "e48bdf96eb9728c998a21f73bf17ce894f7613767bf97a721c98fa730580434b",
    );
    expect(cbc.steps).toBeLessThan(2_000_000);
    const ctr = await call("gost28147:encrypt", [data, GKEY, GIV, "CTR", "pkcs7", "E-A", "CP"]);
    expect(digest(ctr.out!)).toBe(
      "e88174e2b94b6f7f2941f74642c7390013e7a0adec64abd9c75507dfa32418d0",
    );
  });
});

describe("modes round trip at every length", () => {
  const lengths = [0, 1, 7, 8, 9, 15, 16, 17, 23, 24, 25, 40];
  const modes = ["CBC", "CFB", "OFB", "CTR", "ECB"];
  for (const mode of modes) {
    test(`gost28147 in ${mode}`, async () => {
      for (const n of lengths) {
        const d = pattern(n);
        const pairs: Arg[][] = [
          [GKEY, GIV, mode, "pkcs7", "E-D", "NO"],
          [GKEY, GIV, mode, "pkcs7", "E-Z", "CP"],
        ];
        for (const rest of pairs) {
          const c = await ok("gost28147:encrypt", [d, ...rest]);
          expect(hex(await ok("gost28147:decrypt", [c, ...rest]))).toBe(hex(d));
          if (mode === "CFB" || mode === "OFB" || mode === "CTR") expect(c.length).toBe(n);
        }
      }
    });
  }

  test("a key of the wrong length is E_RANGE even for an empty input", async () => {
    expect(
      (
        await call("gost28147:encrypt", [
          none,
          new Uint8Array(16),
          none,
          "CBC",
          "pkcs7",
          "E-A",
          "NO",
        ])
      ).code,
    ).toBe("E_RANGE");
  });
});

describe("gost28147 key wrap", () => {
  test("wrap then unwrap for every S-box and both wrappings", async () => {
    const cek = pattern(32);
    const ukm = Uint8Array.from([9, 8, 7, 6, 5, 4, 3, 2]);
    for (const sbox of ["E-TEST", "E-A", "E-B", "E-C", "E-D", "E-Z", "D-TEST", "D-A"]) {
      for (const w of ["NO", "CP"]) {
        const wrapped = await ok("gost28147:wrap-key", [cek, GKEY, ukm, sbox, w]);
        expect(wrapped.length).toBe(36);
        expect(hex(await ok("gost28147:unwrap-key", [wrapped, GKEY, ukm, sbox, w]))).toBe(hex(cek));
        const bad = await call("gost28147:unwrap-key", [
          wrapped,
          GKEY,
          ukm,
          sbox,
          w === "NO" ? "CP" : "NO",
        ]);
        expect(bad.code).toBe("E_COERCE");
      }
    }
  });

  test("CP wrapping differs from NO", async () => {
    const cek = pattern(32);
    const ukm = new Uint8Array(8).fill(3);
    const a = await ok("gost28147:wrap-key", [cek, GKEY, ukm, "E-A", "NO"]);
    const b = await ok("gost28147:wrap-key", [cek, GKEY, ukm, "E-A", "CP"]);
    expect(hex(a)).not.toBe(hex(b));
  });
});
