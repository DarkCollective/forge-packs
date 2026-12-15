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
 * Tests of the `sm4` vocabulary through the runtime (vocab/sm4.fth over the private primitives of src/prims/sm4.ts and
 * the shared `blockmode` layer of the core). The known answers are in vocab/sm4.test.json. These run the words: 64 KiB
 * in every mode against the SHA-256 of OpenSSL's output and against a reference CBC, CFB, OFB and CTR written here on
 * the single-block function (independent of the blockmode layer), with the VM steps within the limits; round trips at
 * every length around the block size in every mode; and the error codes.
 */
import { sha256 } from "@noble/hashes/sha2.js";
import { valueHelpers } from "@forge/lang";
import { describe, expect, test } from "vitest";
import { sm4EncryptBlock } from "../src/prims/sm4.js";
import { packRuntime } from "./runtime.js";

const { bytes, str } = valueHelpers;
const runtime = await packRuntime(["sm4"]);

const hex = (u: Uint8Array) => Array.from(u, (b) => b.toString(16).padStart(2, "0")).join("");
const pattern = (n: number) => Uint8Array.from({ length: n }, (_, i) => (i * 31 + 7) & 0xff);
const xorBytes = (a: Uint8Array, b: Uint8Array) => a.map((x, i) => x ^ b[i]!);

const BS = 16;
const KLEN = 16;
const MODES = ["ECB", "CBC", "CFB", "OFB", "CTR"];
const enc = sm4EncryptBlock;

async function run(
  word: "encrypt" | "decrypt",
  data: Uint8Array,
  mode: string,
  opts: { key?: Uint8Array; iv?: Uint8Array; padding?: string } = {},
) {
  const iv = opts.iv ?? pattern(BS).map((b) => b ^ 0x5a);
  const args = [
    bytes(data),
    bytes(opts.key ?? pattern(KLEN)),
    bytes(iv),
    str(mode),
    str(opts.padding ?? "pkcs7"),
  ];
  const r = await runtime.call(`sm4:${word}`, args);
  if (!r.ok) return { code: r.error.code, steps: r.steps };
  return { out: (r.stack[r.stack.length - 1] as { v: Uint8Array }).v, steps: r.steps };
}

/** CBC, CFB, OFB and CTR written out on the single-block function, for whole data of any length (a short last block for the stream modes). */
function reference(mode: string, data: Uint8Array, key: Uint8Array, iv: Uint8Array): Uint8Array {
  const out = new Uint8Array(data.length);
  let prev: Uint8Array = Uint8Array.from(iv);
  const ctr = Uint8Array.from(iv);
  for (let i = 0; i < data.length; i += BS) {
    const blk = data.subarray(i, Math.min(i + BS, data.length));
    let ct: Uint8Array;
    if (mode === "CBC") {
      ct = enc(xorBytes(blk, prev), key);
      prev = ct;
    } else if (mode === "CFB") {
      ct = xorBytes(blk, enc(prev, key));
      prev = ct.length === BS ? ct : prev;
    } else if (mode === "OFB") {
      prev = enc(prev, key);
      ct = xorBytes(blk, prev);
    } else {
      ct = xorBytes(blk, enc(ctr, key));
      // The counter adds one to the last four bytes, big-endian, wrapping without a carry into the rest.
      for (let j = BS - 1; j >= BS - 4; j--) {
        ctr[j] = (ctr[j]! + 1) & 255;
        if (ctr[j] !== 0) break;
      }
    }
    out.set(ct, i);
  }
  return out;
}

/**
 * SHA-256 of the 64 KiB ciphertext produced by OpenSSL (an independent implementation), fixed here: the pattern
 * (i * 31 + 7) mod 256 under the key pattern(16) and the IV pattern(16) xor 0x5a, with PKCS#7 for ECB and CBC.
 */
const DIGESTS: Record<string, string> = {
  ECB: "caa8cce64266d370d0a43a7b3a969451c2ece5177a9e688898c706887dcabea1",
  CBC: "c583b1b42b6e9987e6a68d0ab118bd871b1dfaed5afbd7d547b998e219875c73",
  CFB: "6cd09ec5431c3c451a00769ded7a346c480a2be641a51152ee8df9fdd339b13e",
  OFB: "1b0da24a21261cebc777751cd2fe4d930483e7f15b794c62f789f9ec91f62129",
  CTR: "337caebdbb2c7cadf2e84ef567c6348f1ba299b0b02859dbd4353114190bb7d4",
};

describe("sm4", () => {
  const data = pattern(65536);
  const key = pattern(KLEN);
  const iv = pattern(BS).map((b) => b ^ 0x5a);

  test.each(MODES)(
    "64 KiB in %s round trips and matches the reference mode",
    async (mode) => {
      const encrypted = await run("encrypt", data, mode);
      expect(encrypted.out).toBeDefined();
      expect(encrypted.steps!).toBeLessThan(5_000_000);
      const padded = mode === "ECB" || mode === "CBC";
      expect(encrypted.out!.length).toBe(padded ? 65536 + BS : 65536);
      if (mode !== "ECB") {
        expect(hex(encrypted.out!.subarray(0, 65536))).toBe(hex(reference(mode, data, key, iv)));
      }
      const dec = await run("decrypt", encrypted.out!, mode);
      expect(hex(dec.out!)).toBe(hex(data));
      expect(dec.steps!).toBeLessThan(5_000_000);
    },
    120_000,
  );

  test.each(Object.keys(DIGESTS))(
    "64 KiB in %s against OpenSSL",
    async (mode) => {
      const encrypted = await run("encrypt", data, mode);
      expect(hex(sha256(encrypted.out!))).toBe(DIGESTS[mode]);
    },
    120_000,
  );

  test("every length around the block size round-trips in every mode", async () => {
    for (const mode of MODES) {
      for (let n = 0; n <= 3 * BS + 1; n++) {
        const d = pattern(n);
        const encrypted = await run("encrypt", d, mode);
        const dec = await run("decrypt", encrypted.out!, mode);
        expect(hex(dec.out!)).toBe(hex(d));
        const padded = mode === "ECB" || mode === "CBC";
        expect(encrypted.out!.length).toBe(padded ? (Math.floor(n / BS) + 1) * BS : n);
        const whole = padded ? n - (n % BS) : n;
        if (mode !== "ECB" && whole > 0)
          expect(hex(encrypted.out!.subarray(0, whole))).toBe(
            hex(reference(mode, d.subarray(0, whole), key, iv)),
          );
      }
    }
  });

  test("CTR counts the last four bytes, big-endian, across a counter that wraps", async () => {
    const d = pattern(7 * BS + 3);
    const ivs = [
      // the last word one before its wrap, and at its wrap, with non-zero bytes above it
      Uint8Array.from({ length: BS }, (_, i) =>
        i < BS - 4 ? 0x55 + i : i === BS - 1 ? 0xfe : 0xff,
      ),
      Uint8Array.from({ length: BS }, (_, i) => (i < BS - 4 ? 0x55 + i : 0xff)),
    ];
    for (const wrapIv of ivs) {
      const encrypted = await run("encrypt", d, "CTR", { iv: wrapIv });
      expect(hex(encrypted.out!)).toBe(hex(reference("CTR", d, key, wrapIv)));
      const dec = await run("decrypt", encrypted.out!, "CTR", { iv: wrapIv });
      expect(hex(dec.out!)).toBe(hex(d));
    }
  });

  test("a wrong key length is E_RANGE, even for an empty input", async () => {
    for (const bad of [0, KLEN + 1, KLEN - 1, 300]) {
      const r = await run("encrypt", new Uint8Array(0), "CBC", { key: pattern(bad) });
      expect(r.code).toBe("E_RANGE");
    }
  });

  test("a wrong IV length is E_RANGE for CBC and ignored for ECB", async () => {
    const bad = await run("encrypt", data.subarray(0, 32), "CBC", { iv: new Uint8Array(3) });
    expect(bad.code).toBe("E_RANGE");
    const ok = await run("encrypt", data.subarray(0, 32), "ECB", { iv: new Uint8Array(3) });
    expect(ok.out).toBeDefined();
  });

  test("padding none needs whole blocks (E_COERCE), pkcs7 checks (E_COERCE)", async () => {
    const odd = await run("encrypt", pattern(BS + 1), "ECB", { padding: "none" });
    expect(odd.code).toBe("E_COERCE");
    const dec = await run("decrypt", pattern(BS + 1), "ECB");
    expect(dec.code).toBe("E_COERCE");
    const badPad = await run("decrypt", pattern(BS), "ECB");
    expect(badPad.code).toBe("E_COERCE");
  });
});
