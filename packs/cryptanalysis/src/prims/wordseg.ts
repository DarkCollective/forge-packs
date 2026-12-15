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
 * wordseg primitive: the word segmentation of vocab/wordseg.fth. The parameters and the documentation are FL; the
 * search over the word table is the private primitive `_segment`.
 *
 * Method. Every maximal run of the letters A to Z and a to z is segmented on its own, as lower-case letters; the
 * characters outside runs are copied as they are, and a run is rewritten as its own characters (case kept) with a space
 * between the words found. A split of a run into words has the score the sum of the log10 probabilities of its words (a
 * unigram model); the best split is found by dynamic programming over the positions of the run.
 *
 * The model. A word of the table (src/words.ts, counted from six books) scores log10(count / total). A string of two or
 * more letters that is not in the table is an "unknown" word and scores
 *   log10(m) + log10((1 - q) / q) + L * log10(q / 26)
 * for L letters: m is the share of the words that are unknown, the length is geometric with the mean length of the
 * unknown words (q = 1 - 1 / mean) and each letter has the probability 1/26. An unknown run so costs a constant plus a
 * fixed amount per letter, and cutting it into pieces only costs more (each piece pays the constant) unless a cut makes
 * a known word. A single letter is a word only if it is in the table (a and i).
 *
 * Cost. The table words are looked up in a trie, so the work at each position is the length of the longest table word
 * that starts there (at most WORD_MAX_LENGTH letters); an unknown word may be of any length and costs constant time per
 * letter. A run of one letter that is not a table word has no valid split and is kept as it is.
 */
import { definePrimitive } from "@forge/lang";
import type { PrimitiveDef } from "@forge/lang";
import {
  WORD_COUNT,
  WORD_DATA,
  WORD_LOW,
  WORD_STEP,
  WORD_TOTAL,
  WORD_UNKNOWN,
  WORD_UNKNOWN_MEAN,
} from "../words.js";

interface Model {
  /** Child node of node `n` for letter `c` (0..25): `next[n * 26 + c]`, 0 for none (the root is node 0). */
  readonly next: Int32Array;
  /** The log10 probability of the word ending at each node, NaN where no word ends. */
  readonly score: Float64Array;
  /** The score of an unknown word of one letter, and the added score of each further letter. */
  readonly unknownFirst: number;
  readonly unknownMore: number;
}

let model: Model | undefined;

/** The trie of src/words.ts, decoded once, with the unknown-word model. */
function loadModel(): Model {
  if (model !== undefined) return model;
  const upper = WORD_DATA.length - 2 * WORD_COUNT + 1;
  const next = new Int32Array(26 * (upper + 1));
  const score = new Float64Array(upper + 1).fill(NaN);
  let nodes = 1;
  const logTotal = Math.log10(WORD_TOTAL);
  let prev = "";
  let p = 0;
  for (let k = 0; k < WORD_COUNT; k++) {
    const level = WORD_DATA.charCodeAt(p) - 65;
    const shared = WORD_DATA.charCodeAt(p + 1) - 48;
    p += 2;
    let q = p;
    while (q < WORD_DATA.length && WORD_DATA.charCodeAt(q) >= 97) q++;
    const word = prev.slice(0, shared) + WORD_DATA.slice(p, q);
    p = q;
    prev = word;
    let node = 0;
    for (let i = 0; i < word.length; i++) {
      const c = word.charCodeAt(i) - 97;
      let child = next[node * 26 + c] as number;
      if (child === 0) {
        child = nodes++;
        next[node * 26 + c] = child;
      }
      node = child;
    }
    score[node] = WORD_LOW + level * WORD_STEP - logTotal;
  }
  const stop = 1 / WORD_UNKNOWN_MEAN;
  const keep = 1 - stop;
  model = {
    next,
    score,
    unknownFirst: Math.log10(WORD_UNKNOWN) + Math.log10(stop / keep) + Math.log10(keep / 26),
    unknownMore: Math.log10(keep / 26),
  };
  return model;
}

/** The end positions of the words of the best split of the lower-case letter codes `run` (0..25), in order. */
function split(m: Model, run: Uint8Array): number[] {
  const n = run.length;
  const best = new Float64Array(n + 1).fill(-Infinity);
  const from = new Int32Array(n + 1);
  // An unknown word has at least two letters (a single letter is a word only if it is in the table). one[i]: the best
  // score of a split of run[0..i] that ends with an unknown word of one letter, not yet a word; open[i]: the same for
  // an unknown word of two or more letters; start[i]: where the unknown word of open[i] starts.
  const one = new Float64Array(n + 1).fill(-Infinity);
  const open = new Float64Array(n + 1).fill(-Infinity);
  const start = new Int32Array(n + 1);
  best[0] = 0;
  for (let i = 0; i < n; i++) {
    // The unknown word that ends after letter i: its first letter is this one, or it goes on from before.
    one[i + 1] = (best[i] as number) + m.unknownFirst;
    const second = (one[i] as number) + m.unknownMore;
    const more = (open[i] as number) + m.unknownMore;
    if (second >= more) {
      open[i + 1] = second;
      start[i + 1] = i - 1;
    } else {
      open[i + 1] = more;
      start[i + 1] = start[i] as number;
    }
    // The table words that start at i.
    const base = best[i] as number;
    let node = 0;
    for (let j = i; j < n; j++) {
      node = m.next[node * 26 + (run[j] as number)] as number;
      if (node === 0) break;
      const s = m.score[node] as number;
      if (s === s && base + s > (best[j + 1] as number)) {
        best[j + 1] = base + s;
        from[j + 1] = i;
      }
    }
    // best[i + 1] is final once the table words that end there (all start before i + 1) and the unknown word just
    // computed are tried.
    if ((open[i + 1] as number) > (best[i + 1] as number)) {
      best[i + 1] = open[i + 1] as number;
      from[i + 1] = start[i + 1] as number;
    }
  }
  const ends: number[] = [];
  for (let j = n; j > 0; j = from[j] as number) ends.push(j);
  return ends.reverse();
}

/** Whether the UTF-16 unit at `k` is a letter A to Z or a to z. */
function isLetter(text: string, k: number): boolean {
  const c = text.charCodeAt(k);
  return (c >= 65 && c <= 90) || (c >= 97 && c <= 122);
}

/** The text with a space inserted between the words of each run of letters; everything else is kept. */
export function segmentText(text: string): string {
  const m = loadModel();
  const out: string[] = [];
  let i = 0;
  while (i < text.length) {
    let j = i;
    if (isLetter(text, i)) {
      while (j < text.length && isLetter(text, j)) j++;
      const codes = new Uint8Array(j - i);
      for (let k = i; k < j; k++) codes[k - i] = (text.charCodeAt(k) | 32) - 97;
      let at = 0;
      for (const end of split(m, codes)) {
        if (at > 0) out.push(" ");
        out.push(text.slice(i + at, i + end));
        at = end;
      }
    } else {
      while (j < text.length && !isLetter(text, j)) j++;
      out.push(text.slice(i, j));
    }
    i = j;
  }
  return out.join("");
}

export const primitives: readonly PrimitiveDef[] = [
  definePrimitive(
    "wordseg",
    "_segment",
    "( data:str -- str )",
    ((data: string) => segmentText(data)) as PrimitiveDef["fn"],
    {
      doc: "Insert a space between the English words of each run of letters of the text, by the most probable split under a word-frequency model (private helper of wordseg:segment).",
      category: "Analysis",
    },
  ),
];
