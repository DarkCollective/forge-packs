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
 * The subsolve primitive on its own: the determinism of a seeded run, the canonical key, the bounds (the abort flag and
 * the time limit) and the score. The answers against known texts are the vectors of vocab/subsolve.test.json.
 */
import type { PrimitiveContext } from "@forge/lang";
import { describe, expect, test } from "vitest";
import { MIN_LETTERS, scoreText, solveText } from "../src/prims/subsolve.js";

const enc = (s: string): Uint8Array => new TextEncoder().encode(s);
const dec = (b: Uint8Array): string => new TextDecoder().decode(b);

// A known alphabet (a permutation that is not an involution), applied to a plain text of the pack's own making.
const PLAIN =
  "the old man sat by the river and watched the water go past, and he thought of the years that had gone and of the " +
  "friends who had left the town for the cities in the south, and when the evening came he walked home slowly " +
  "along the road, past the church and the mill, with the cold wind in his face and a quiet joy in his heart";
const FROM = "abcdefghijklmnopqrstuvwxyz";
const TO = "qwertyuiopasdfghjklzxcvbnm";
const cipher = (s: string): string =>
  [...s].map((c) => (FROM.includes(c) ? (TO[FROM.indexOf(c)] as string) : c)).join("");

describe("subsolve primitive", () => {
  test("a seeded run is repeatable and solves the text", () => {
    const a = solveText(enc(cipher(PLAIN)), 20, 5000, 1);
    const b = solveText(enc(cipher(PLAIN)), 20, 5000, 1);
    expect(b).toEqual(a);
    expect(dec(a.plain)).toBe(PLAIN);
    expect(a.score).toBeGreaterThan(-4.8);
    expect(a.score).toBeLessThan(-3.5);
  });

  test("the key is canonical: cipher letters that do not occur take the left-over plain letters in order", () => {
    const r = solveText(enc(cipher(PLAIN)), 20, 5000, 1);
    const present = new Set([...cipher(PLAIN)].filter((c) => /[a-z]/.test(c)));
    expect([...r.key].sort().join("")).toBe(FROM.toUpperCase());
    const missing = [...FROM.toUpperCase()].filter((c) => !present.has(c.toLowerCase()));
    const spare = [...FROM.toUpperCase()].filter(
      (p) => !([...present].map((c) => r.key[c.charCodeAt(0) - 97]) as string[]).includes(p),
    );
    expect(missing.map((c) => r.key[c.charCodeAt(0) - 65]).join("")).toBe(spare.join(""));
  });

  test("case and non-letters are kept", () => {
    const text = cipher(
      "The Old Man sat by the river, and watched the water go past; " + PLAIN,
    ).replace(/^t/, "T");
    const r = solveText(enc(text), 20, 5000, 3);
    const out = dec(r.plain);
    expect(out.length).toBe(text.length);
    for (let i = 0; i < text.length; i++) {
      const c = text[i] as string;
      if (!/[A-Za-z]/.test(c)) expect(out[i]).toBe(c);
      else expect(out[i] === out[i]?.toUpperCase()).toBe(c === c.toUpperCase());
    }
  });

  test("too few letters is E_RANGE", () => {
    expect(() => solveText(enc("a".repeat(MIN_LETTERS - 1) + "1234"), 1, 100, 1)).toThrow(
      /at least 40/,
    );
    expect(() => scoreText(enc("abc"))).toThrow(/4 letters/);
  });

  test("an aborted run is E_ABORTED and a run out of time is E_LIMIT_TIME", () => {
    const ctx = (maxMillis: number, aborted: boolean): PrimitiveContext =>
      ({
        signal: { aborted },
        limits: { maxMillis },
      }) as unknown as PrimitiveContext;
    const long = enc(cipher(PLAIN.repeat(10)));
    expect(() => solveText(long, 200, 100000, 1, ctx(30000, true))).toThrow(/aborted/);
    expect(() => solveText(long, 200, 100000, 1, ctx(1, false))).toThrow(/ran out of time/);
  });

  test("score: English beats the same letters enciphered", () => {
    expect(scoreText(enc(PLAIN))).toBeGreaterThan(scoreText(enc(cipher(PLAIN))) + 0.5);
    expect(scoreText(enc("The Quick Brown Fox"))).toBe(scoreText(enc("THEQUICKBROWNFOX")));
  });
});
