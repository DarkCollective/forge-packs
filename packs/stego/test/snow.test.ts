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
 * The snow vocabulary through the baker: round trips of encode and decode over covers, line lengths, line ends and
 * message sizes, the properties of the format that the vectors of vocab/snow.test.json show on single cases (the cover
 * is kept, the runs fit before the line length, the first tab starts the data), the errors, and the size the default
 * limits allow (a 50 KB message).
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
  vocabularies: ["snow"],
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
const hex = (b: Uint8Array): string => Buffer.from(b).toString("hex");
/** The column after a text, as SNOW counts: a tab to the next multiple of 8, every other byte one. */
function columns(s: string): number {
  let c = 0;
  for (const b of Buffer.from(s, "utf8")) c = b === 9 ? (c & ~7) + 8 : c + 1;
  return c;
}
const lines = (text: string): string[] => {
  const parts = text.split("\n");
  if (parts[parts.length - 1] === "") parts.pop();
  return parts;
};
const stripEnd = (s: string): string => s.replace(/[ \t\r\n]+$/, "");

const COVERS = [
  "",
  "one line",
  "one line\n",
  "The quick brown fox\njumps over\nthe lazy dog\n",
  "café 世界\n\ttabbed line\n   \nlast line without a line feed",
  "x".repeat(100) + "\n" + "y".repeat(71) + "\nshort\r\nwith CR\r\n",
  Array.from({ length: 40 }, (_, i) => `line ${i} of a longer cover text, with some words`).join(
    "\n",
  ),
];

describe("snow round trips", () => {
  test("decode reads what encode wrote, for every cover, line length and message length", async () => {
    const baker = await make();
    for (const cover of COVERS) {
      for (const lineLength of [9, 10, 16, 17, 24, 80, 200]) {
        for (const n of [0, 1, 2, 3, 4, 5, 11, 40]) {
          const msg = randBytes(n, n * 131 + cover.length + lineLength);
          const stego = textOf(
            await run(baker, "snow:encode", msg, { cover, "line-length": lineLength }),
          );
          expect(hex(bytesOf(await run(baker, "snow:decode", bytes(stego))))).toBe(hex(msg));
          const found = await run(baker, "snow:detect", bytes(stego));
          expect(found).toMatchObject({
            text: String(Math.floor((3 * Math.ceil((8 * n) / 3)) / 8)),
          });
        }
      }
    }
    await baker.dispose();
  }, 120_000);

  test("the cover is kept: each line is its cover line plus white space, no run reaches the line length", async () => {
    const baker = await make();
    for (const cover of COVERS) {
      for (const lineLength of [9, 17, 80]) {
        const msg = randBytes(37, cover.length + lineLength);
        const stego = textOf(
          await run(baker, "snow:encode", msg, { cover, "line-length": lineLength }),
        );
        expect(stego.endsWith("\n")).toBe(true);
        expect(stego.includes("\r")).toBe(false);
        const out = lines(stego);
        const src = lines(cover).map(stripEnd);
        expect(out.length).toBeGreaterThanOrEqual(src.length);
        out.forEach((line, i) => {
          const text = stripEnd(line);
          expect(text).toBe(i < src.length ? src[i] : "");
          const tail = line.slice(text.length);
          expect(/^[ \t]*$/.test(tail)).toBe(true);
          if (tail.length > 0) expect(columns(line)).toBeLessThan(lineLength);
        });
        // The first line with white space begins it with the tab that starts the data.
        const first = out.find((line) => line !== stripEnd(line));
        expect(first !== undefined && first.slice(stripEnd(first).length).startsWith("\t")).toBe(
          true,
        );
      }
    }
    await baker.dispose();
  }, 120_000);

  test("a cover that already has white space at the ends of its lines is cleaned, and the message still reads", async () => {
    const baker = await make();
    const cover = "alpha  \nbeta\t\ngamma \t \ndelta\n";
    const msg = randBytes(20, 5);
    const stego = textOf(await run(baker, "snow:encode", msg, { cover }));
    expect(hex(bytesOf(await run(baker, "snow:decode", bytes(stego))))).toBe(hex(msg));
    expect(lines(stego).slice(0, 4).map(stripEnd)).toEqual(["alpha", "beta", "gamma", "delta"]);
    await baker.dispose();
  });

  test("newline crlf writes carriage returns and line feeds, and decode reads them", async () => {
    const baker = await make();
    const msg = randBytes(30, 9);
    const cover = "one\ntwo\nthree\n";
    const lf = textOf(await run(baker, "snow:encode", msg, { cover }));
    const crlf = textOf(await run(baker, "snow:encode", msg, { cover, newline: "crlf" }));
    expect(crlf).toBe(lf.replace(/\n/g, "\r\n"));
    expect(hex(bytesOf(await run(baker, "snow:decode", bytes(crlf))))).toBe(hex(msg));
    await baker.dispose();
  });

  test("the message may be text as well as bytes", async () => {
    const baker = await make();
    const msg = "héllo 世界 😀";
    const stego = textOf(await run(baker, "snow:encode", bytes(msg), { cover: "a\nb\n" }));
    expect(new TextDecoder().decode(bytesOf(await run(baker, "snow:decode", bytes(stego))))).toBe(
      msg,
    );
    await baker.dispose();
  });
});

describe("snow errors", () => {
  test("line-length outside 9 to 65536 is E_RANGE; a run of 8 spaces is E_COERCE", async () => {
    const baker = await make();
    for (const lineLength of [8, 0, -1, 65537]) {
      await expect(
        run(baker, "snow:encode", bytes("Hi"), { "line-length": lineLength }),
      ).rejects.toThrow(/E_RANGE/);
    }
    await expect(run(baker, "snow:decode", bytes("x\t        \n"))).rejects.toThrow(/E_COERCE/);
    await baker.dispose();
  });
});

describe("snow at size", () => {
  test("a 50 KB message goes in and out within the default limits, with and without a cover", async () => {
    const baker = await make();
    const msg = randBytes(50 * 1024, 77);
    const cover = Array.from({ length: 2000 }, (_, i) => `line ${i} of the cover text`).join("\n");
    for (const c of ["", cover]) {
      const t0 = performance.now();
      const stego = textOf(await run(baker, "snow:encode", msg, { cover: c }));
      const t1 = performance.now();
      const back = bytesOf(await run(baker, "snow:decode", bytes(stego)));
      const t2 = performance.now();
      expect(Buffer.from(back).equals(Buffer.from(msg))).toBe(true);
      expect(t1 - t0).toBeLessThan(15_000);
      expect(t2 - t1).toBeLessThan(15_000);
    }
    await baker.dispose();
  }, 120_000);

  test("messages around the chunk sizes of the conversions round trip", async () => {
    const baker = await make();
    for (const n of [1799, 1800, 1801, 3601, 13333, 13334, 13335]) {
      const msg = randBytes(n, n);
      const stego = textOf(
        await run(baker, "snow:encode", msg, { cover: "a cover\nof two lines\n" }),
      );
      expect(hex(bytesOf(await run(baker, "snow:decode", bytes(stego))))).toBe(hex(msg));
    }
    await baker.dispose();
  }, 120_000);
});
