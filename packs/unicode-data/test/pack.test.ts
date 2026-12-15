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
 * The unicode-data pack end to end in node (PACKS.md section 13, P8a): the manifest passes the checks of section 2.4, the pack
 * loads through the real pack loader and the real baker core, its ops bake, its vectors pass, and what the manifest says
 * the entries provide is what they provide. This file is adapted from the stego pack's test; it reads the
 * vocabularies from the manifest and the vectors from `vocab/*.test.json`, so adding a vocabulary needs no change here
 * (its own tests go in `test/<vocabulary>.test.ts`). The pack is tested in a forge checkout, with the pack copied to
 * `packs/unicode-data`.
 */
import { execFileSync } from "node:child_process";
import { existsSync, readFileSync, readdirSync, statSync } from "node:fs";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";
import { createPackLoader, validateManifest } from "@forge/packs";
import type { PackManifest, WorkerPackEntry } from "@forge/packs";
import { assembleRuntime, buildCatalogue } from "@forge/ops";
import type { WorkerPack } from "@forge/ops";
import { createNodePackProvider, createNodeProvider } from "@forge/ops/node";
import { createBakerCore, runOpVectors } from "@forge/worker";
import type { Baker, BakeResult, OpTestVector } from "@forge/worker";
import { beforeAll, describe, expect, test } from "vitest";

const root = fileURLToPath(new URL("..", import.meta.url)).replace(/\/$/, "");
const manifestJson = JSON.parse(readFileSync(`${root}/manifest.json`, "utf8")) as PackManifest;
const coreRoot = fileURLToPath(new URL("../../../packages/ops", import.meta.url)).replace(
  /\/$/,
  "",
);

const VOCAB_NAMES = manifestJson.vocabularies
  .filter((v) => v.internal !== true)
  .map((v) => v.name)
  .sort();
// The internal helper vocabularies: callable from the pack's words, never in the catalogue, no vectors of their own.
const INTERNAL_NAMES = manifestJson.vocabularies
  .filter((v) => v.internal === true)
  .map((v) => v.name)
  .sort();

const bytes = (s: string): Uint8Array => new TextEncoder().encode(s);
const recipe = (op: string, params: Record<string, unknown> = {}) => ({
  forge: 1,
  steps: [{ kind: "op", op, params }],
});

/** The registry entry of the pack as the generator writes it, with the worker entry loaded from source. */
function entry(): WorkerPackEntry {
  return {
    requires: manifestJson.requires.packs ?? [],
    vocabularies: manifestJson.vocabularies.map((v) => v.name),
    internalVocabularies: INTERNAL_NAMES,
    kinds: (manifestJson.kinds ?? []).map((k) => k.name),
    effects: manifestJson.capabilities.effects,
    load: () => import("../src/worker.js"),
  };
}

/** The same pack with its vocabulary sources read from the file system by `createNodePackProvider`. */
function nodeEntry(): WorkerPackEntry {
  return {
    ...entry(),
    load: async () => {
      const worker = (await import("../src/worker.js")).default as WorkerPack;
      return { default: { ...worker, provider: createNodePackProvider(root) } };
    },
  };
}

const loaderOver = (e: WorkerPackEntry) =>
  createPackLoader({ core: createNodeProvider(coreRoot), packs: { "unicode-data": e } });

describe("the manifest (PACKS.md section 2.4)", () => {
  const known = (path: string): boolean => existsSync(`${root}/${path}`);
  const context = {
    dirName: "unicode-data",
    packageName: (JSON.parse(readFileSync(`${root}/package.json`, "utf8")) as { name: string })
      .name,
    coreVocabs: readdirSync(`${coreRoot}/vocab`)
      .filter((f) => f.endsWith(".fth"))
      .map((f) => f.slice(0, -4)),
    packs: [],
    fileExists: known,
    fileSize: (p: string) => statSync(`${root}/${p}`).size,
  };

  test("validates: the schema and every check that needs only the manifest and the files", () => {
    const result = validateManifest(manifestJson, context);
    expect(result).toEqual({ ok: true, manifest: expect.anything(), problems: [] });
  });

  test("the pack is stable, asks for no capability and has no kinds, only vocabularies", () => {
    expect(manifestJson.channel).toBe("stable");
    expect(manifestJson.capabilities.effects).toEqual([]);
    expect(manifestJson.kinds ?? []).toEqual([]);
    expect(VOCAB_NAMES.length).toBeGreaterThan(0);
  });

  test("the package exports what the registries and the page import", () => {
    const pkg = JSON.parse(readFileSync(`${root}/package.json`, "utf8")) as {
      name: string;
      exports: Record<string, unknown>;
    };
    expect(pkg.name).toBe("@forge/pack-unicode-data");
    expect(Object.keys(pkg.exports).sort()).toEqual([
      "./catalogue.json",
      "./checks.json",
      "./help.json",
      "./page",
      "./worker",
    ]);
  });

  test("vocab-file: every vocabulary file is listed and every listed vocabulary has a file", () => {
    expect(
      readdirSync(`${root}/vocab`)
        .filter((f) => f.endsWith(".fth"))
        .sort(),
    ).toEqual(manifestJson.vocabularies.map((v) => `${v.name}.fth`).sort());
    // the pack is FL but for the one primitive, the character loop of confusable:skeleton
    expect(readdirSync(`${root}/src/prims`)).toEqual(["confusable.ts"]);
  });
});

describe("the pack through the real loader and baker core, in node", () => {
  // `createNodePackProvider` reads the vocabulary files; the pack is also built first, which is the check that it compiles.
  // `dist` is not committed.
  beforeAll(() => {
    const tsc = createRequire(import.meta.url).resolve("typescript/bin/tsc");
    execFileSync(process.execPath, [tsc, "-p", `${root}/tsconfig.build.json`], { cwd: root });
    expect(existsSync(`${root}/dist/worker.js`)).toBe(true);
  }, 120_000);

  test("loads, is echoed in InitInfo and registers no kind", async () => {
    const baker = createBakerCore({ packLoader: loaderOver(entry()) });
    const info = await baker.init({ packs: ["unicode-data"] });
    expect(info.packs).toEqual(["unicode-data"]);
    for (const v of VOCAB_NAMES) expect(info.vocabs).toContain(v);
    const pack = (await import("../src/worker.js")).default as WorkerPack;
    const registered: string[] = [];
    pack.registerKinds((k) => registered.push(k.kind));
    expect(registered).toEqual([]);
    await baker.dispose();
  });

  test("with the pack off, its ops are not in the runtime", async () => {
    const baker = createBakerCore({ packLoader: loaderOver(entry()) });
    await baker.init({ vocabs: "all" });
    const r = await baker.bake(recipe("codepoint:name"), bytes("x"), {
      trust: "trusted",
    });
    expect(r.ok).toBe(false);
    await baker.dispose();
  });

  describe.each([
    ["the worker entry (import.meta.glob)", entry],
    ["createNodePackProvider over the built pack", nodeEntry],
  ])("%s", (_name, make) => {
    test("codepoint:name bakes and gives the name of a character", async () => {
      const baker = createBakerCore({ packLoader: loaderOver(make()) });
      await baker.init({ packs: ["unicode-data"] });
      const r = await baker.bake(recipe("codepoint:name"), bytes("A"), { trust: "trusted" });
      expect(r).toMatchObject({ ok: true });
      expect((r as Extract<BakeResult, { ok: true }>).output).toMatchObject({
        kind: "str",
        text: "LATIN CAPITAL LETTER A",
      });
      await baker.dispose();
    });

    test("codepoint:inspect bakes and gives a table of one row per code point", async () => {
      const baker = createBakerCore({ packLoader: loaderOver(make()) });
      await baker.init({ packs: ["unicode-data"] });
      const r = await baker.bake(recipe("codepoint:inspect"), bytes("a\u{1f600}"), {
        trust: "trusted",
      });
      expect(r).toMatchObject({ ok: true });
      const out = (r as Extract<BakeResult, { ok: true }>).output;
      expect(out).toMatchObject({ kind: "ext", extKind: "table" });
      const table = JSON.parse((out as { text: string }).text) as { rows: string[][] };
      expect(table.rows.map((row) => row[0])).toEqual(["U+0061", "U+1F600"]);
      await baker.dispose();
    });
  });
});

describe("the vectors of the pack (PACKS.md section 10.3)", () => {
  test("every vector passes and every op of the pack has one", async () => {
    const loader = loaderOver(entry());
    const bundle = await loader.loadBundle("all", ["unicode-data"]);
    const runtime = assembleRuntime(bundle);
    const catalogue = buildCatalogue(runtime, {
      internalVocabs: bundle.internalVocabs,
      onlyVocabs: VOCAB_NAMES,
      warn: () => undefined,
    });
    expect(catalogue.ops.length).toBeGreaterThan(0);
    for (const o of catalogue.ops) expect(VOCAB_NAMES).toContain(o.qname.split(":")[0]);

    const baker: Baker = createBakerCore({ packLoader: loader });
    await baker.init({ packs: ["unicode-data"] });
    const files: Record<string, OpTestVector[]> = {};
    for (const f of readdirSync(`${root}/vocab`).filter((n) => n.endsWith(".test.json"))) {
      files[f] = JSON.parse(readFileSync(`${root}/vocab/${f}`, "utf8")) as OpTestVector[];
    }
    expect(Object.keys(files).sort()).toEqual(VOCAB_NAMES.map((n) => `${n}.test.json`));
    const report = await runOpVectors({ baker, catalogue, files });
    expect(report.failures).toEqual([]);
    expect(report.total).toBeGreaterThanOrEqual(10);
    expect(report.passed).toBe(report.total);
    expect(report.uncovered).toEqual([]);
    await baker.dispose();
  });

  test("each vector file holds only vectors of its vocabulary, each with a ref, with error cases among them", () => {
    for (const name of VOCAB_NAMES) {
      const vectors = JSON.parse(
        readFileSync(`${root}/vocab/${name}.test.json`, "utf8"),
      ) as (OpTestVector & { ref?: string })[];
      expect(vectors.every((v) => v.op.startsWith(`${name}:`))).toBe(true);
      expect(vectors.every((v) => typeof v.ref === "string" && v.ref.length > 0)).toBe(true);
      expect(vectors.some((v) => "error" in v.expect)).toBe(true);
    }
  });
});

describe("the default limits of an untrusted run", () => {
  test("codepoint:inspect fits 3000 characters in the steps of an untrusted run", async () => {
    const baker = createBakerCore({ packLoader: loaderOver(entry()) });
    await baker.init({ packs: ["unicode-data"] });
    // Every 16th code point from U+0020 on that is not a surrogate: a mix of scripts, with names of every kind.
    const cps: number[] = [];
    for (let c = 0x20; cps.length < 3000; c += 16) if (c < 0xd800 || c > 0xdfff) cps.push(c);
    const r = await baker.bake(
      recipe("codepoint:inspect"),
      bytes(String.fromCodePoint(...cps)),
      {},
    );
    expect(r).toMatchObject({ ok: true });
    await baker.dispose();
  }, 120_000);
});

describe("the page entry", () => {
  test("provides no viewer and no helper, and states the pack API", async () => {
    const page = (await import("../src/page.js")).default;
    expect(Object.keys(page.viewers)).toEqual([]);
    expect(Object.keys(page.helpers)).toEqual([]);
    expect(page.packApi).toBe(1);
  });
});
