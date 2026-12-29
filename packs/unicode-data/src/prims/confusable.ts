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
 * confusable primitive: the character loop of confusable:skeleton (vocab/confusable.fth). The data are FL (the MA table of
 * confusables.txt and the Default_Ignorable_Code_Point ranges, in the ucdconf vocabulary), and so are the NFD steps before
 * and after and the documentation; this primitive only walks the text once, drops the code points that are in the ranges
 * and replaces each of the others by its prototype, which is what the FL loop did a character at a time.
 *
 * Why a primitive. The FL loop costs 60 interpreter steps for an ASCII character and up to 200 for another one, and each
 * character searches the 72 KB text of the table (a search that fails reads all of it), so 20000 Cyrillic characters took
 * 4 million steps and about 3 to 10 seconds, and 64 KiB did not fit the 5 million steps of an untrusted run. A
 * lookup table built once from the text makes a character a hash lookup.
 *
 * The table text is "\n", then the lines "source>prototype" (hex, the prototype as code points separated by spaces), each
 * ended by "\n". The ranges are "first-last" in hex separated by spaces, in ascending order. Both are parsed once and
 * kept while the same text is passed again.
 */
import { definePrimitive } from "@forge/lang";
import type { PrimitiveContext, PrimitiveDef } from "@forge/lang";
import { rangeFailure } from "@forge/ops/prims";

let tableText: string | undefined;
let tableMap: ReadonlyMap<number, string> = new Map();
let rangesText: string | undefined;
let rangesList: readonly (readonly [number, number])[] = [];

function hexCodes(s: string, what: string): number[] {
  return s.split(" ").map((h) => {
    if (!/^[0-9a-f]{1,6}$/.test(h)) throw rangeFailure(`confusable: bad ${what} '${h}'`);
    return parseInt(h, 16);
  });
}

/** The map from a source code point to its prototype as text; "" lines (the ends of the text) are skipped. */
function tableOf(text: string): ReadonlyMap<number, string> {
  if (text === tableText) return tableMap;
  const m = new Map<number, string>();
  for (const line of text.split("\n")) {
    if (line === "") continue;
    const at = line.indexOf(">");
    if (at < 0) throw rangeFailure("confusable: a line of the table has no '>'");
    const src = hexCodes(line.slice(0, at), "source");
    const proto = hexCodes(line.slice(at + 1), "prototype");
    m.set(src[0]!, String.fromCodePoint(...proto));
  }
  tableText = text;
  tableMap = m;
  return m;
}

/** The ranges as pairs, ascending. */
function rangesOf(text: string): readonly (readonly [number, number])[] {
  if (text === rangesText) return rangesList;
  const r =
    text === ""
      ? []
      : text.split(" ").map((p) => {
          const [a, b] = p.split("-");
          if (a === undefined || b === undefined)
            throw rangeFailure(`confusable: bad range '${p}'`);
          const lo = hexCodes(a, "range start")[0]!;
          const hi = hexCodes(b, "range end")[0]!;
          return [lo, hi] as const;
        });
  rangesText = text;
  rangesList = r;
  return r;
}

function ignorable(ranges: readonly (readonly [number, number])[], cp: number): boolean {
  let lo = 0;
  let hi = ranges.length - 1;
  while (lo <= hi) {
    const mid = (lo + hi) >> 1;
    const [a, b] = ranges[mid]!;
    if (cp < a) hi = mid - 1;
    else if (cp > b) lo = mid + 1;
    else return true;
  }
  return false;
}

/** The text without the code points of the ranges, each other code point replaced by its prototype when it has one. */
export function skeletonMap(
  text: string,
  table: string,
  ranges: string,
  ctx?: PrimitiveContext,
): string {
  const map = tableOf(table);
  const rs = rangesOf(ranges);
  const max = ctx?.limits.maxValueBytes;
  const out: string[] = [];
  let size = 0;
  for (const ch of text) {
    const cp = ch.codePointAt(0)!;
    if (cp >= 0xd800 && cp <= 0xdfff)
      throw rangeFailure("confusable: a lone surrogate is not a character");
    if (cp >= 0xad && ignorable(rs, cp)) continue;
    const p = map.get(cp) ?? ch;
    out.push(p);
    size += p.length;
    if (max !== undefined && 2 * size > max)
      throw rangeFailure("confusable: the skeleton is longer than the limit of a value");
  }
  return out.join("");
}

export const primitives: readonly PrimitiveDef[] = [
  definePrimitive(
    "confusable",
    "_skeleton-map",
    "( text:str table:str ranges:str -- str )",
    skeletonMap as PrimitiveDef["fn"],
    {
      doc: "Drop the code points that are in the ranges and replace each other code point by its prototype in the table, in one pass over the text (private helper of confusable:skeleton).",
      category: "Text",
    },
  ),
];
