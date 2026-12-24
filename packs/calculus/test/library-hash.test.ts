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
 * The content hash of the rule libraries of the calculus pack, pinned (MATH.md, M5.9). The hash is the SHA-256 of the library's canonical text,
 * so a failure here means an entry was added, removed or changed (comments and spacing do not count).
 *
 * To change it on purpose: make the change, run this test, check that the difference in the library is the one you
 * meant, then paste the received hash from the failure over the constants below.
 * `_shapes` is private, but it is shipped rule data too: it decides how an expression is taken apart.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { beforeAll, describe, expect, test } from "vitest";
import { makeRunner } from "./helpers/runtime.js";
import type { Runner } from "./helpers/runtime.js";

const LIB_HASH = "f0ce809b7a34c7134639c09b1c182425e26e7db7ce62f3e05736b6dc823ffc16";
const SHAPES_HASH = "6b07c77b8e5a8a1a61dc5be2e4a77d805d2d6515d03214f30a76d7bc66e75d63";

let r: Runner;
beforeAll(async () => {
  r = await makeRunner();
});

/** `_shapes` is private, so a copy of the pack's source is loaded with a public word that reads its hash. */
const shapesHash = async (): Promise<string> => {
  const own = await makeRunner();
  const source = readFileSync(
    fileURLToPath(new URL("../vocab/calculus.fth", import.meta.url)),
    "utf8",
  );
  own.rt.load(`${source}\n: pin-shapes ( -- str ) _shapes symlib:hash ;\n`, {
    unit: "pin.fth",
    trusted: false,
  });
  return own.text("calculus:pin-shapes");
};

describe("the rule libraries", () => {
  test("calculus:lib", async () => {
    expect(await r.text("calculus:lib symlib:hash")).toBe(`str:${LIB_HASH}`);
  });

  test("calculus:_shapes", async () => {
    expect(await shapesHash()).toBe(`str:${SHAPES_HASH}`);
  });
});
