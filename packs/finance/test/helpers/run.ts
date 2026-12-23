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

/** Loads the math, qty and symbolic packs, with or without the finance pack, and runs ops as untrusted pipelines. */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createPackLoader } from "@forge/packs";
import type { PackManifest, WorkerPackEntry } from "@forge/packs";
import { createNodeProvider } from "@forge/ops/node";
import type { Baker } from "@forge/worker";

const root = fileURLToPath(new URL("../..", import.meta.url)).replace(/\/$/, "");
const coreRoot = `${root}/../../packages/ops`;

/** The whole of the pack's FL. */
export const source = readFileSync(`${root}/vocab/finance.fth`, "utf8");
export const KERNEL = ["math", "qty", "symbolic"];

function entry(dir: string, load: WorkerPackEntry["load"]): WorkerPackEntry {
  const m = JSON.parse(readFileSync(`${dir}/manifest.json`, "utf8")) as PackManifest;
  return {
    requires: m.requires.packs ?? [],
    vocabularies: m.vocabularies.map((v) => v.name),
    kinds: (m.kinds ?? []).map((k) => k.name),
    effects: m.capabilities.effects,
    load,
  };
}

export const loader = (withFinance: boolean) =>
  createPackLoader({
    core: createNodeProvider(coreRoot),
    packs: {
      math: entry(`${root}/../math`, () => import("@forge/pack-math/worker")),
      qty: entry(`${root}/../qty`, () => import("@forge/pack-qty/worker")),
      symbolic: entry(`${root}/../symbolic`, () => import("@forge/pack-symbolic/worker")),
      ...(withFinance ? { finance: entry(root, () => import("../../src/worker.js")) } : {}),
    },
  });

export type Outcome =
  | { readonly ok: true; readonly text: string }
  | { readonly ok: false; readonly code: string; readonly message: string };

/** One untrusted run (so under UNTRUSTED_LIMITS) of a finance op. */
export async function outcome(
  baker: Baker,
  op: string,
  input: string,
  params: Record<string, string> = {},
  approx = false,
): Promise<Outcome> {
  const recipe = {
    forge: 1,
    ...(approx ? { options: { "math.mode": "approx" } } : {}),
    steps: [{ kind: "op", op, params }],
  };
  const r = await baker.bake(recipe, new TextEncoder().encode(input), { trust: "untrusted" });
  if (!r.ok) return { ok: false, code: r.error.code, message: r.error.message };
  return { ok: true, text: r.output.kind === "str" ? r.output.text : r.output.kind };
}

export const APPROX: readonly (readonly [string, string, Record<string, string>])[] = [
  ["finance:number-of-periods", "-1000", { rate: "0.1", pmt: "0", fv: "2000" }],
  ["finance:rate-per-period", "-1", { nper: "2", pmt: "0", fv: "2" }],
  ["finance:nominal-rate", "1", { compounds: "2" }],
  ["finance:internal-rate", "-1000 500 700", {}],
];
