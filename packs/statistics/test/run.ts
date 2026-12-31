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

/** Runs ops of the pack through the real pack loader and baker core, with the options and trust of a run. */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createPackLoader } from "@forge/packs";
import type { PackManifest, WorkerPackEntry } from "@forge/packs";
import { createNodeProvider } from "@forge/ops/node";
import { createBakerCore } from "@forge/worker";
import type { Baker, BakeResult } from "@forge/worker";

const root = fileURLToPath(new URL("..", import.meta.url)).replace(/\/$/, "");
const coreRoot = fileURLToPath(
  new URL("../../../packages/ops", import.meta.url),
).replace(/\/$/, "");
const readManifest = (dir: string): PackManifest =>
  JSON.parse(readFileSync(`${dir}/manifest.json`, "utf8")) as PackManifest;

function entry(
  m: PackManifest,
  load: WorkerPackEntry["load"],
): WorkerPackEntry {
  return {
    requires: m.requires.packs ?? [],
    vocabularies: m.vocabularies.map((v) => v.name),
    kinds: (m.kinds ?? []).map((k) => k.name),
    effects: m.capabilities.effects,
    load,
  };
}

export interface RunOptions {
  readonly approx?: boolean;
  readonly trust?: "trusted" | "untrusted";
}

export async function startBaker(): Promise<Baker> {
  const packLoader = createPackLoader({
    core: createNodeProvider(coreRoot),
    packs: {
      math: entry(
        readManifest(`${root}/../math`),
        () => import("@forge/pack-math/worker"),
      ),
      statistics: entry(readManifest(root), () => import("../src/worker.js")),
    },
  });
  const baker = createBakerCore({ packLoader });
  await baker.init({ packs: ["math", "statistics"] });
  return baker;
}

export function bake(
  baker: Baker,
  op: string,
  input: string,
  params: Record<string, string> = {},
  { approx = false, trust = "trusted" }: RunOptions = {},
): Promise<BakeResult> {
  const recipe = {
    forge: 1,
    ...(approx ? { options: { "math.mode": "approx" } } : {}),
    steps: [{ kind: "op", op: `statistics:${op}`, params }],
  };
  return baker.bake(recipe, new TextEncoder().encode(input), { trust });
}

/** The text of a successful run, or `error <code>`. */
export async function out(
  baker: Baker,
  op: string,
  input: string,
  params: Record<string, string> = {},
  options: RunOptions = {},
): Promise<string> {
  const r = await bake(baker, op, input, params, options);
  if (!r.ok) return `error ${r.error.code}`;
  return r.output.kind === "str"
    ? r.output.text
    : `unexpected ${r.output.kind}`;
}
