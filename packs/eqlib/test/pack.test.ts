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
 * A topic pack end to end in node: the manifest passes the checks of PACKS.md section 2.4 and keeps the topic profile,
 * the pack loads with the math pack through the real loader and baker core, and every vector of `vocab/*.test.json`
 * passes. Everything is read from the manifest, so a copy of the template needs no edit here unless it requires another
 * kernel pack (add it to `REQUIRED`). The pack is tested in a forge checkout, with the pack copied to `packs/<id>`.
 */
import { execFileSync } from "node:child_process";
import { existsSync, readFileSync, readdirSync, statSync } from "node:fs";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";
import { createPackLoader, validateManifest } from "@forge/packs";
import type { PackManifest, WorkerPackEntry } from "@forge/packs";
import { assembleRuntime, buildCatalogue } from "@forge/ops";
import { createNodeProvider } from "@forge/ops/node";
import { createBakerCore, runOpVectors } from "@forge/worker";
import type { Baker, OpTestVector } from "@forge/worker";
import { beforeAll, describe, expect, test } from "vitest";

const root = fileURLToPath(new URL("..", import.meta.url)).replace(/\/$/, "");
const coreRoot = fileURLToPath(new URL("../../../packages/ops", import.meta.url)).replace(
  /\/$/,
  "",
);
const readManifest = (dir: string): PackManifest =>
  JSON.parse(readFileSync(`${dir}/manifest.json`, "utf8")) as PackManifest;
const manifestJson = readManifest(root);
const id = manifestJson.id;
// The internal vocabularies hold words for FL, not ops.
const vocabularies = manifestJson.vocabularies
  .filter((v) => v.internal !== true)
  .map((v) => v.name);

/** The registry entry of a pack as the generator writes it. */
function entryOf(m: PackManifest, load: WorkerPackEntry["load"]): WorkerPackEntry {
  return {
    requires: m.requires.packs ?? [],
    vocabularies: m.vocabularies.map((v) => v.name),
    kinds: (m.kinds ?? []).map((k) => k.name),
    effects: m.capabilities.effects,
    load,
  };
}

/** The packs this one requires, with their own requirements, in load order. */
const REQUIRED = {
  constants: {
    manifest: readManifest(fileURLToPath(new URL("../../constants", import.meta.url))),
    load: () => import("@forge/pack-constants/worker"),
  },
  math: {
    manifest: readManifest(fileURLToPath(new URL("../../math", import.meta.url))),
    load: () => import("@forge/pack-math/worker"),
  },
  qty: {
    manifest: readManifest(fileURLToPath(new URL("../../qty", import.meta.url))),
    load: () => import("@forge/pack-qty/worker"),
  },
  symbolic: {
    manifest: readManifest(fileURLToPath(new URL("../../symbolic", import.meta.url))),
    load: () => import("@forge/pack-symbolic/worker"),
  },
  solving: {
    manifest: readManifest(fileURLToPath(new URL("../../solving", import.meta.url))),
    load: () => import("@forge/pack-solving/worker"),
  },
};
const enabled = [...Object.keys(REQUIRED), id];

const loader = () =>
  createPackLoader({
    core: createNodeProvider(coreRoot),
    packs: {
      ...Object.fromEntries(
        Object.entries(REQUIRED).map(([k, p]) => [k, entryOf(p.manifest, p.load)]),
      ),
      [id]: entryOf(manifestJson, () => import("../src/worker.js")),
    },
  });

beforeAll(() => {
  const tsc = createRequire(import.meta.url).resolve("typescript/bin/tsc");
  execFileSync(process.execPath, [tsc, "-p", `${root}/tsconfig.build.json`], { cwd: root });
  expect(existsSync(`${root}/dist/worker.js`)).toBe(true);
}, 120_000);

describe("the manifest (PACKS.md section 2.4)", () => {
  const context = {
    dirName: id,
    packageName: (JSON.parse(readFileSync(`${root}/package.json`, "utf8")) as { name: string })
      .name,
    coreVocabs: readdirSync(`${coreRoot}/vocab`)
      .filter((f) => f.endsWith(".fth"))
      .map((f) => f.slice(0, -4)),
    packs: Object.values(REQUIRED).map(({ manifest }) => ({
      id: manifest.id,
      vocabularies: manifest.vocabularies.map((v) => v.name),
      kinds: (manifest.kinds ?? []).map((k) => k.name),
      requires: manifest.requires.packs ?? [],
    })),
    fileExists: (path: string) => existsSync(`${root}/${path}`),
    fileSize: (p: string) => statSync(`${root}/${p}`).size,
  };

  test("validates: the schema and every check that needs only the manifest and the files", () => {
    const result = validateManifest(manifestJson, context);
    expect(result).toEqual({ ok: true, manifest: expect.anything(), problems: [] });
  });

  test("keeps the topic profile: vocabularies only", () => {
    expect(manifestJson.kinds ?? []).toEqual([]);
    expect(manifestJson.entries.page).toBeUndefined();
    expect(manifestJson.capabilities).toEqual({ effects: [] });
    expect(manifestJson.externalCode ?? []).toEqual([]);
    expect(existsSync(`${root}/src/prims`)).toBe(false);
  });
});

describe("the vectors of the pack (PACKS.md section 10.3)", () => {
  test("every vector passes and every op of the pack has one", async () => {
    const packLoader = loader();
    const bundle = await packLoader.loadBundle("all", enabled);
    const catalogue = buildCatalogue(assembleRuntime(bundle), {
      onlyVocabs: vocabularies,
      warn: () => undefined,
    });
    const baker: Baker = createBakerCore({ packLoader });
    await baker.init({ packs: enabled });
    const files: Record<string, OpTestVector[]> = {};
    for (const f of readdirSync(`${root}/vocab`).filter((n) => n.endsWith(".test.json"))) {
      files[f] = JSON.parse(readFileSync(`${root}/vocab/${f}`, "utf8")) as OpTestVector[];
    }
    const report = await runOpVectors({ baker, catalogue, files });
    expect(report.failures).toEqual([]);
    expect(report.total).toBeGreaterThan(0);
    expect(report.passed).toBe(report.total);
    expect(report.uncovered).toEqual([]);
    await baker.dispose();
  });
});
