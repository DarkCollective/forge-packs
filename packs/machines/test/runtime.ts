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
 * A runtime of the machines pack for the tests: the pack through the real pack loader (the core from the files of
 * `packages/ops`, the pack's sources through the globs of `src/worker.ts`), with only the vocabularies asked for and
 * what they use. The pack is tested in a forge checkout, with the pack copied to `packs/machines`.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createPackLoader } from "@forge/packs";
import type { WorkerPackEntry } from "@forge/packs";
import { assembleRuntime } from "@forge/ops";
import { createNodeProvider } from "@forge/ops/node";

export const root = fileURLToPath(new URL("..", import.meta.url)).replace(/\/$/, "");
export const coreRoot = fileURLToPath(new URL("../../../packages/ops", import.meta.url)).replace(
  /\/$/,
  "",
);

/** The registry entry of the pack, with the worker entry loaded from source (the globs of `src/worker.ts`, as Vite applies them). */
export function entry(): WorkerPackEntry {
  const manifest = JSON.parse(readFileSync(`${root}/manifest.json`, "utf8")) as {
    vocabularies: { name: string }[];
  };
  return {
    requires: [],
    internalVocabularies: ["machutil"],
    vocabularies: manifest.vocabularies.map((v) => v.name),
    kinds: [],
    effects: [],
    load: () => import("../src/worker.js"),
  };
}

/** The runtime with the vocabularies `names` (and their dependencies) of the pack enabled. */
export async function packRuntime(names: readonly string[]) {
  const loader = createPackLoader({
    core: createNodeProvider(coreRoot),
    packs: { machines: entry() },
  });
  return assembleRuntime(await loader.loadBundle(names, ["machines"]));
}
