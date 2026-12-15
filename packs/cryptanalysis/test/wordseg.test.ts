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
 * The wordseg primitive on its own: only spaces are added, the cut of a run does not depend on its neighbours, a long
 * input is fast, and the word table decodes to what its header says. The answers against known texts are the vectors
 * of vocab/wordseg.test.json.
 */
import { describe, expect, test } from "vitest";
import { segmentText } from "../src/prims/wordseg.js";
import { WORD_COUNT, WORD_DATA } from "../src/words.js";

/** A seeded stream of numbers 0 to 2^32 - 1 (mulberry32), so that the tests need no Math.random. */
function prng(seed: number): () => number {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

describe("wordseg primitive", () => {
  test("only spaces are added, whatever the text", () => {
    const rnd = prng(3);
    const pool = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 ,.;'\n\téß中";
    for (let k = 0; k < 200; k++) {
      let s = "";
      for (let i = Math.floor(rnd() * 80); i > 0; i--)
        s += pool[Math.floor(rnd() * pool.length)] as string;
      // The text is the output with some spaces taken out, and the characters of a run keep their case.
      let i = 0;
      for (const ch of Array.from(segmentText(s))) {
        if (ch === s[i]) i++;
        else expect(ch).toBe(" ");
      }
      expect(i).toBe(s.length);
    }
  });

  test("each run is cut on its own, so a separator makes no difference to the words around it", () => {
    const a = segmentText("thequickbrownfox");
    const b = segmentText("overthelazydog");
    expect(segmentText("thequickbrownfox,overthelazydog")).toBe(`${a},${b}`);
    expect(segmentText("thequickbrownfox7overthelazydog")).toBe(`${a}7${b}`);
    expect(segmentText("thequickbrownfoxéoverthelazydog")).toBe(`${a}é${b}`);
  });

  test("the case does not change the cut", () => {
    const lower = segmentText("itwasthebestoftimes");
    expect(segmentText("ITWASTHEBESTOFTIMES")).toBe(lower.toUpperCase());
    expect(segmentText("ItWasTheBestOfTimes")).toBe("It Was The Best Of Times");
  });

  test("a long run that is no English stays whole", () => {
    const rnd = prng(9);
    // Letters from the end of the alphabet only: no table word is made of them.
    const run = Array.from({ length: 5000 }, () => "QXZJVKWXZ"[Math.floor(rnd() * 9)]).join("");
    expect(segmentText(run)).toBe(run);
  });

  test("64 KiB of letters are cut in well under a second, once the table is loaded", () => {
    const text = "itwasthebestoftimesitwastheworstoftimes".repeat(1700);
    segmentText("warm");
    const t = performance.now();
    const out = segmentText(text);
    const ms = performance.now() - t;
    expect(text.length).toBeGreaterThan(65536);
    expect(out.split(" ").length).toBe(12 * 1700);
    expect(ms).toBeLessThan(1000);
  }, 120_000);

  test("the table has the words its header counts, in alphabetical order", () => {
    const words: string[] = [];
    let prev = "";
    for (const m of WORD_DATA.matchAll(/([A-Z])(\d)([a-z]*)/g)) {
      const w = prev.slice(0, Number(m[2])) + (m[3] as string);
      words.push(w);
      prev = w;
    }
    expect(words.length).toBe(WORD_COUNT);
    expect(words).toEqual([...words].sort());
    expect(new Set(words).size).toBe(WORD_COUNT);
    expect(words).toContain("the");
    expect(words.filter((w) => w.length === 1).sort()).toEqual(["a", "i"]);
  });
});
