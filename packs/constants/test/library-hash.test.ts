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
 * The content hash of constants:lib, pinned (MATH.md, M5.9). The hash is the SHA-256 of the library's canonical text,
 * so a failure here means an entry was added, removed or changed (comments and spacing do not count).
 *
 * To change it on purpose: make the change, run this test, check that the difference in the library is the one you
 * meant, then paste the received hash from the failure over the constant below.
 * It includes unitlib:constants of the qty pack, so a change there changes this hash too.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { assembleRuntime } from "@forge/ops";
import { createNodeProvider } from "@forge/ops/node";
import { createPackLoader } from "@forge/packs";
import type { PackManifest, WorkerPackEntry } from "@forge/packs";
import { expect, test } from "vitest";

const LIB_HASH = "68b1e0664ee3699f62c80df2b97fae8a65ade624b98dc5c9be4e7ae85c9e05f9";

const here = (path: string): string => fileURLToPath(new URL(path, import.meta.url));

function entry(id: string, load: WorkerPackEntry["load"]): WorkerPackEntry {
  const m = JSON.parse(readFileSync(here(`../../${id}/manifest.json`), "utf8")) as PackManifest;
  return {
    requires: m.requires.packs ?? [],
    vocabularies: m.vocabularies.map((v) => v.name),
    kinds: (m.kinds ?? []).map((k) => k.name),
    effects: m.capabilities.effects,
    load,
  };
}

test("constants:lib", async () => {
  const loader = createPackLoader({
    core: createNodeProvider(here("../../../packages/ops").replace(/\/$/, "")),
    packs: {
      math: entry("math", () => import("@forge/pack-math/worker")),
      qty: entry("qty", () => import("@forge/pack-qty/worker")),
      constants: entry("constants", () => import("../src/worker.js")),
    },
  });
  const rt = assembleRuntime(await loader.loadBundle("all", ["math", "qty", "constants"]));
  const r = await rt.run("constants:lib unitlib:hash");
  expect(r.ok ? r.stack[0] : r.error.message).toEqual({ tag: "str", v: LIB_HASH });
}, 120_000);
