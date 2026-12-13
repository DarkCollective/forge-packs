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
 * The zerowidth vocabulary through the baker: round trips of every word over several alphabets and places, and the
 * size the default limits allow. The vectors of vocab/zerowidth.test.json hold the outputs of the real tool.
 */
import { fileURLToPath } from "node:url";
import { createPackLoader } from "@forge/packs";
import type { WorkerPackEntry } from "@forge/packs";
import { createNodeProvider } from "@forge/ops/node";
import { createBakerCore } from "@forge/worker";
import type { Baker, OutputValue } from "@forge/worker";
import { describe, expect, test } from "vitest";

const coreRoot = fileURLToPath(new URL("../../../packages/ops", import.meta.url)).replace(
  /\/$/,
  "",
);
const entry: WorkerPackEntry = {
  requires: [],
  vocabularies: ["zerowidth"],
  internalVocabularies: [],
  kinds: [],
  effects: [],
  load: () => import("../src/worker.js"),
};
const make = async (): Promise<Baker> => {
  const baker = createBakerCore({
    packLoader: createPackLoader({ core: createNodeProvider(coreRoot), packs: { stego: entry } }),
  });
  await baker.init({ packs: ["stego"] });
  return baker;
};

const bytes = (s: string): Uint8Array => new TextEncoder().encode(s);
async function run(
  baker: Baker,
  op: string,
  input: Uint8Array,
  params: Record<string, unknown> = {},
): Promise<OutputValue> {
  const r = await baker.bake({ forge: 1, steps: [{ kind: "op", op, params }] }, input, {
    trust: "trusted",
  });
  if (!r.ok) throw new Error(`${op}: ${JSON.stringify(r.error)}`);
  return r.output;
}
const textOf = (o: OutputValue): string => {
  if (o.kind !== "str") throw new Error(`unexpected output kind ${o.kind}`);
  return o.text;
};
const bytesOf = (o: OutputValue): Uint8Array => {
  if (o.kind !== "bytes") throw new Error(`unexpected output kind ${o.kind}`);
  return o.bytes;
};
/** Pseudo-random bytes from a seed (a linear congruential generator, enough for test data). */
function randBytes(n: number, seed: number): Uint8Array {
  let s = seed >>> 0;
  const out = new Uint8Array(n);
  for (let i = 0; i < n; i++) {
    s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
    out[i] = s >>> 24;
  }
  return out;
}
const hidden = (s: string, set: string): string => [...s].filter((c) => set.includes(c)).join("");
const DEFAULT = "\u200c\u200d\u202c\ufeff";
const ALPHABETS = [
  DEFAULT,
  "\u200b\u200c",
  "\u200b\u200c\u200d\u2060\ufeff",
  "\u200b\u200c\u200d\u2060\ufeff\u202c\u202d\u202e\u2062",
];
// Alphabets of 2, 4, 5 and 9 characters have no group above the range (3, 6 and 7 do).

describe("zerowidth round trips", () => {
  test("encode then decode gives the bytes back, for every length, place and alphabet; the cover is untouched", async () => {
    const baker = await make();
    for (const chars of ALPHABETS) {
      for (const place of ["end", "start", "spread"]) {
        for (const n of [0, 1, 2, 3, 17, 40]) {
          for (const cover of ["", "a", "Hello, world", "h\u00e9llo \u4e16\u754c \ud83d\ude00!"]) {
            const secret = randBytes(n, n * 31 + cover.length);
            const stego = textOf(
              await run(baker, "zerowidth:encode", secret, { cover, chars, place }),
            );
            expect([...stego].filter((c) => !chars.includes(c)).join("")).toBe(cover);
            const back = bytesOf(await run(baker, "zerowidth:decode", bytes(stego), { chars }));
            expect(Buffer.from(back).toString("hex")).toBe(Buffer.from(secret).toString("hex"));
            const count = await run(baker, "zerowidth:detect", bytes(stego), { chars });
            expect(count).toMatchObject({ text: String(hidden(stego, chars).length) });
          }
        }
      }
    }
    await baker.dispose();
  }, 120_000);

  test("encode-text then decode-text gives the text back, with characters above U+FFFF", async () => {
    const baker = await make();
    const secrets = [
      "",
      "a",
      "Hello, world!",
      "h\u00e9llo \u4e16\u754c",
      "\ud83d\ude00\ud83d\udc4d",
      "a\ud83d\ude00b",
    ];
    for (const chars of ALPHABETS) {
      for (const place of ["end", "start", "spread"]) {
        for (const secret of secrets) {
          const stego = textOf(
            await run(baker, "zerowidth:encode-text", bytes(secret), {
              cover: "cover text",
              chars,
              place,
            }),
          );
          expect(textOf(await run(baker, "zerowidth:decode-text", bytes(stego), { chars }))).toBe(
            secret,
          );
        }
      }
    }
    await baker.dispose();
  }, 120_000);

  test("encode-vs then decode-vs gives the bytes back for every byte value, and detect-vs counts them", async () => {
    const baker = await make();
    for (const n of [0, 1, 5, 256, 300]) {
      const secret = n === 256 ? Uint8Array.from({ length: 256 }, (_, i) => i) : randBytes(n, n);
      const stego = textOf(await run(baker, "zerowidth:encode-vs", secret));
      expect(
        Buffer.from(bytesOf(await run(baker, "zerowidth:decode-vs", bytes(stego)))).toString("hex"),
      ).toBe(Buffer.from(secret).toString("hex"));
      expect(await run(baker, "zerowidth:detect-vs", bytes(stego))).toMatchObject({
        text: String(n),
      });
    }
    await baker.dispose();
  }, 60_000);

  test("4 KiB of secret fit inside the default limits", async () => {
    const baker = await make();
    const secret = randBytes(4096, 5);
    const stego = textOf(
      await run(baker, "zerowidth:encode", secret, { cover: "x".repeat(500), place: "spread" }),
    );
    expect(
      Buffer.from(bytesOf(await run(baker, "zerowidth:decode", bytes(stego)))).toString("hex"),
    ).toBe(Buffer.from(secret).toString("hex"));
    await baker.dispose();
  }, 120_000);
});
