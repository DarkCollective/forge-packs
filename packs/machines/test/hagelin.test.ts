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

// hagelin is FL only (vocab/hagelin.fth). These tests drive hagelin:crypt through the runtime; the known
// answers (the published check string) are also in vocab/hagelin.test.json.
const { str, bytes } = valueHelpers;
const runtime = await packRuntime(["hagelin"]);

interface Key {
  mode: string;
  model: string;
  pins: string;
  lugs: string;
  positions: string;
  groups: string;
  other: string;
}

const DEFAULT: Key = {
  mode: "encrypt",
  model: "M-209",
  pins: "",
  lugs: "",
  positions: "AAAAAA",
  groups: "five",
  other: "drop",
};

const encode = (t: string): Uint8Array => Uint8Array.from(t, (c) => c.charCodeAt(0) & 255);
const decode = (b: Uint8Array): string => String.fromCharCode(...b);

async function crypt(text: string | Uint8Array, over: Partial<Key> = {}) {
  const k = { ...DEFAULT, ...over };
  return runtime.call("hagelin:crypt", [
    bytes(typeof text === "string" ? encode(text) : text),
    str(k.mode),
    str(k.model),
    str(k.pins),
    str(k.lugs),
    str(k.positions),
    str(k.groups),
    str(k.other),
  ]);
}

async function text(t: string, over: Partial<Key> = {}): Promise<string> {
  const r = await crypt(t, over);
  if (!r.ok) throw new Error(`${r.error.code}: ${r.error.message}`);
  const top = r.stack[r.stack.length - 1] as { v: Uint8Array | string };
  return typeof top.v === "string" ? top.v : decode(top.v);
}

async function codeOf(r: Awaited<ReturnType<typeof crypt>>): Promise<string> {
  return r.ok ? "ok" : r.error.code;
}

function rng(seed: number): () => number {
  let s = seed >>> 0;
  return () => {
    s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
    return s / 0x100000000;
  };
}

// The check string of the example key of the public record (Wikipedia, "M-209"): 26 letters A at AAAAAA.
const CHECK = "TNJUWAUQTKCZKNUTOTBCWARWIO";

// A reference implementation written independently of the FL (physical model: the pin in play is the one
// 15, 14, ... letters on from the window letter, the bars are counted one by one).
const ALPHA = [
  "ABCDEFGHIJKLMNOPQRSTUVWXYZ",
  "ABCDEFGHIJKLMNOPQRSTUVXYZ",
  "ABCDEFGHIJKLMNOPQRSTUVX",
  "ABCDEFGHIJKLMNOPQRSTU",
  "ABCDEFGHIJKLMNOPQRS",
  "ABCDEFGHIJKLMNOPQ",
];
function reference(plain: string, pins: string[], lugs: string[], pos: string): string {
  const alpha = ALPHA;
  const off = [15, 14, 13, 12, 11, 10];
  const at = [...pos].map((c, w) => alpha[w]!.indexOf(c));
  let out = "";
  for (const ch of plain) {
    const active: boolean[] = alpha.map((a, w) => {
      const n = a.length;
      return pins[w]!.includes(a[(at[w]! + off[w]!) % n]!);
    });
    let k = 0;
    for (const bar of lugs) {
      const [x, y] = bar.split("-").map(Number) as [number, number];
      if ((x > 0 && active[x - 1]) || (y > 0 && active[y - 1])) k++;
    }
    out += String.fromCharCode(65 + ((25 + k - (ch.charCodeAt(0) - 65)) % 26));
    for (let w = 0; w < alpha.length; w++) at[w] = (at[w]! + 1) % alpha[w]!.length;
  }
  return out;
}

const PINS = "ABDHIKMNSTVW ADEGJKLMORSUX ABGHJLMNRSTUX CEFHIMNPSTU BDEFHIMNPS ABDHKNOQ";
const LUGS =
  "3-6 0-6 1-6 1-5 4-5 0-4 0-4 0-4 0-4 2-0 2-0 2-0 2-0 2-0 2-0 2-0 2-0 2-0 2-0 2-5 2-5 0-5 0-5 0-5 0-5 0-5 0-5";

describe("hagelin:crypt", () => {
  test("the published check string: 26 letters A at AAAAAA with the example key", async () => {
    expect(await text("A".repeat(26), { groups: "none" })).toBe(CHECK);
  });

  test("the empty settings are the example key", async () => {
    expect(await text("A".repeat(26), { pins: PINS, lugs: LUGS, groups: "none" })).toBe(CHECK);
  });

  test("groups of five", async () => {
    expect(await text("A".repeat(26))).toBe("TNJUW AUQTK CZKNU TOTBC WARWI O");
  });

  test("agrees with the independent reference on random keys and text", async () => {
    const next = rng(209);
    const pick = (n: number) => Math.floor(next() * n);
    for (let trial = 0; trial < 25; trial++) {
      const pins = ALPHA.map((a) => [...a].filter(() => next() < 0.5).join("") || "-");
      const lugs = Array.from({ length: 27 }, () => `${pick(7)}-${pick(7)}`);
      const pos = ALPHA.map((a) => a[pick(a.length)]).join("");
      const plain = Array.from({ length: pick(300) }, () =>
        String.fromCharCode(65 + pick(26)),
      ).join("");
      const expected = reference(
        plain,
        pins.map((p) => (p === "-" ? "" : p)),
        lugs,
        pos,
      );
      const got = await text(plain, {
        pins: pins.join(" "),
        lugs: lugs.join(" "),
        positions: pos,
        groups: "none",
      });
      expect(got).toBe(expected);
    }
  }, 120_000);

  test("round trip: a space is Z and comes back as a space", async () => {
    const plain = "THE QUICK BROWN FOX JUMPS OVER THE LAZY DOG";
    const cipher = await text(plain, { positions: "KFQDRM" });
    expect(cipher).toMatch(/^[A-Z]{5}( [A-Z]{1,5})*$/);
    expect(await text(cipher, { mode: "decrypt", positions: "KFQDRM" })).toBe(
      plain.replace("LAZY", "LA Y"),
    );
  });

  test("the cipher is reciprocal on letters", async () => {
    const c = await text("SOMETEXT", { groups: "none" });
    expect(await text(c, { groups: "none" })).toBe("SOMETEXT");
  });

  test("the C-38 is the M-209", async () => {
    expect(await text("HELLO WORLD", { model: "C-38" })).toBe(await text("HELLO WORLD"));
  });

  test("empty input gives empty output", async () => {
    expect(await text("")).toBe("");
    expect(await text("", { mode: "decrypt" })).toBe("");
  });

  test("malformed settings are E_RANGE", async () => {
    for (const bad of [
      { positions: "AAAAAW" },
      { pins: "AB CD" },
      {
        pins: "ABDHIKMNSTVW ADEGJKLMORSUX ABGHJLMNRSTUX CEFHIMNPSTU BDEFHIMNPS ABDHKNOZ",
      },
      { lugs: "3-6 0-6" },
      { lugs: LUGS.replace("3-6", "3-7") },
      { lugs: LUGS.replace("3-6", "36 ") },
    ]) {
      expect(await codeOf(await crypt("A", bad))).toBe("E_RANGE");
    }
  });

  test("other bytes are dropped, or E_COERCE with other=error", async () => {
    expect(await text("a,b!", { groups: "none" })).toBe(await text("AB", { groups: "none" }));
    expect(await codeOf(await crypt("A!", { other: "error" }))).toBe("E_COERCE");
  });

  test("64 KiB runs within the step budget", async () => {
    const r = await crypt("A".repeat(65536), { groups: "five" });
    expect(await codeOf(r)).toBe("ok");
  }, 120_000);
});
