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
 * The content hash of finance:lib, pinned (MATH.md, M5.9). The hash is the SHA-256 of the library's canonical text,
 * so a failure here means an entry was added, removed or changed (comments and spacing do not count).
 *
 * To change it on purpose: make the change, run this test, check that the difference in the library is the one you
 * meant, then paste the received hash from the failure over the constant below.
 */
import { assembleRuntime } from "@forge/ops";
import { expect, test } from "vitest";
import { KERNEL, loader } from "./helpers/run.js";

const LIB_HASH = "081255c6a84119ae139c30e045873a8f6096786dca5325e02bf1ef1f192f236f";

test("finance:lib", async () => {
  const rt = assembleRuntime(await loader(true).loadBundle("all", [...KERNEL, "finance"]));
  const r = await rt.run("finance:lib symlib:hash");
  expect(r.ok ? r.stack[0] : r.error.message).toEqual({ tag: "str", v: LIB_HASH });
}, 120_000);
