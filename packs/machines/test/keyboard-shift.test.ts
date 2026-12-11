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

// keyboard-shift (vocab/keyboard-shift.fth): the vectors are in vocab/keyboard-shift.test.json. These tests check that
// remapping is reversible between any two layouts (on the keys of the from-layout), and that the layouts have the
// 45 keys of the main block, all different, in every layout.
const { str, bytes } = valueHelpers;
const runtime = await packRuntime(["keyboard-shift"]);

// The unshifted rows of each layout, the same key order as vocab/keyboard-shift.fth (number row, top, home, bottom).
const LAYOUTS: Record<string, string> = {
  qwerty: "1234567890-=qwertyuiop[]asdfghjkl;'zxcvbnm,./",
  dvorak: "1234567890[]',.pyfgcrl/=aoeuidhtns-;qjkxbmwvz",
  colemak: "1234567890-=qwfpgjluy;[]arstdhneio'zxcvbkm,./",
  azerty: "&é\"'(-è_çà)=azertyuiop^$qsdfghjklmùwxcvbn,;:!",
  qwertz: "1234567890ß´qwertzuiopü+asdfghjklöäyxcvbnm,.-",
};
const NAMES = [...Object.keys(LAYOUTS), "qwerty-right", "qwerty-left"];

const utf8 = (t: string): Uint8Array => new TextEncoder().encode(t);
const back = (b: Uint8Array): string => new TextDecoder().decode(b);

async function remap(t: string, from: string, to: string): Promise<string> {
  const r = await runtime.call("keyboard-shift:remap", [bytes(utf8(t)), str(from), str(to)]);
  if (!r.ok) throw new Error(`${r.error.code}: ${r.error.message}`);
  return back((r.stack[r.stack.length - 1] as { v: Uint8Array }).v);
}

function rng(seed: number): () => number {
  let s = seed >>> 0;
  return () => {
    s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
    return s / 0x100000000;
  };
}

describe("keyboard-shift: the layouts", () => {
  test("each named layout has 45 keys, all different", () => {
    for (const [name, keys] of Object.entries(LAYOUTS)) {
      expect([...keys], name).toHaveLength(45);
      expect(new Set(keys).size, name).toBe(45);
    }
  });

  test("the QWERTY variants are QWERTY with every row turned one key, so each uses the same characters", async () => {
    const qwerty = [...(LAYOUTS.qwerty ?? "")];
    const rightKeys = "234567890-=1wertyuiop[]qsdfghjkl;'axcvbnm,./z";
    const leftKeys = "=1234567890-]qwertyuiop['asdfghjkl;/zxcvbnm,.";
    expect([...rightKeys].sort()).toEqual([...qwerty].sort());
    expect([...leftKeys].sort()).toEqual([...qwerty].sort());
    expect(await remap("qwe", "qwerty", "qwerty-right")).toBe("wer");
    expect(await remap("wer", "qwerty-right", "qwerty")).toBe("qwe");
  });
});

describe("keyboard-shift: round trips", () => {
  test("lower-case text typed on any layout reads back exactly, through any other layout", async () => {
    const next = rng(5);
    const names = NAMES;
    for (let i = 0; i < 60; i++) {
      const from = names[Math.floor(next() * names.length)] as string;
      const to = names[Math.floor(next() * names.length)] as string;
      // The text is drawn from the keys of the from-layout (the QWERTY variants use QWERTY's characters), so every
      // character has a key on the other side and the round trip is exact.
      const keys = [...(LAYOUTS[from.startsWith("qwerty-") ? "qwerty" : from] ?? "")];
      let t = "";
      for (let k = 0; k < 40; k++) t += keys[Math.floor(next() * 45)];
      const there = await remap(t, from, to);
      expect(await remap(there, to, from), `${from} to ${to}`).toBe(t);
    }
  });

  test("a layout to itself is the identity, for upper case, digits and symbols", async () => {
    for (const name of Object.keys(LAYOUTS)) {
      const t = "Hello, World 42! [ok]";
      expect(await remap(t, name, name), name).toBe(t);
    }
  });
});
