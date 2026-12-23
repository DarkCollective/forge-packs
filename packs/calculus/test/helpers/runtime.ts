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
 * Shared setup of the calculus tests: a runtime with the math, qty, symbolic and calculus packs loaded through the real
 * loader, and readers for the final stack as text.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createPackLoader } from "@forge/packs";
import type { PackManifest, WorkerPackEntry } from "@forge/packs";
import { assembleRuntime } from "@forge/ops";
import { createNodeProvider } from "@forge/ops/node";
import { extText } from "@forge/lang";
import type { ForgeRuntime, Limits, RunResult, Value } from "@forge/lang";

const coreRoot = fileURLToPath(new URL("../../../../packages/ops", import.meta.url)).replace(
  /\/$/,
  "",
);

const manifestOf = (path: string): PackManifest =>
  JSON.parse(readFileSync(fileURLToPath(new URL(path, import.meta.url)), "utf8")) as PackManifest;

function entryOf(m: PackManifest, load: WorkerPackEntry["load"]): WorkerPackEntry {
  return {
    requires: m.requires.packs ?? [],
    vocabularies: m.vocabularies.map((v) => v.name),
    kinds: (m.kinds ?? []).map((k) => k.name),
    effects: m.capabilities.effects,
    load,
  };
}

export async function loadRuntime(): Promise<ForgeRuntime> {
  const loader = createPackLoader({
    core: createNodeProvider(coreRoot),
    packs: {
      math: entryOf(
        manifestOf("../../../math/manifest.json"),
        () => import("@forge/pack-math/worker"),
      ),
      qty: entryOf(
        manifestOf("../../../qty/manifest.json"),
        () => import("@forge/pack-qty/worker"),
      ),
      symbolic: entryOf(
        manifestOf("../../../symbolic/manifest.json"),
        () => import("@forge/pack-symbolic/worker"),
      ),
      calculus: entryOf(manifestOf("../../manifest.json"), () => import("../../src/worker.js")),
    },
  });
  return assembleRuntime(await loader.loadBundle("all", ["math", "qty", "symbolic", "calculus"]));
}

export type Options = Readonly<Record<string, string | number | boolean>>;

/** `kind:text` for an `ext`, `[..]` for a list, `tag:value` otherwise. */
export function textOf(v: Value): string {
  if (v.tag === "ext") return `${v.kind}:${extText(v.kind, v.v)}`;
  if (v.tag === "list") return `[${v.v.map(textOf).join(" ")}]`;
  return `${v.tag}:${String(v.v)}`;
}

export const stackText = (r: RunResult): string =>
  r.ok ? r.stack.map(textOf).join(" ") : `error ${r.error.code}: ${r.error.message}`;

export interface Runner {
  readonly rt: ForgeRuntime;
  run(src: string, options?: Options, limits?: Partial<Limits>): Promise<RunResult>;
  text(src: string, options?: Options, limits?: Partial<Limits>): Promise<string>;
}

export async function makeRunner(): Promise<Runner> {
  const rt = await loadRuntime();
  const run = (src: string, options?: Options, limits?: Partial<Limits>): Promise<RunResult> =>
    rt.run(src, { ...(options ? { options } : {}), ...(limits ? { limits } : {}) });
  return {
    rt,
    run,
    text: async (src, options, limits) => stackText(await run(src, options, limits)),
  };
}
