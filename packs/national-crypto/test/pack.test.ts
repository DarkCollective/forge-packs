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
 * The national-crypto pack end to end in node (PACKS.md section 13, PM2): the manifest passes the checks of section 2.4, the
 * pack loads through the real pack loader and the real baker core, its ops bake, its vectors pass, and what the manifest
 * says the entries provide is what they provide. This file is adapted from the identifiers pack's test; the pack is tested in
 * a forge checkout, with the pack copied to `packs/national-crypto`.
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

// To add a vocabulary: list it here with its ops. Everything else (the manifest's vocabulary list, the vector files, the
// loaded vocabularies, the catalogue) is checked against this one table.
const VOCABS: Record<string, string[]> = {
  gost28147: [
    "gost28147:decrypt",
    "gost28147:encrypt",
    "gost28147:unwrap-key",
    "gost28147:wrap-key",
  ],
  "gost-mac": ["gost-mac:sign", "gost-mac:verify"],
  gost3410: ["gost3410:public-key", "gost3410:sign", "gost3410:verify"],
  sm2: ["sm2:decrypt", "sm2:encrypt"],
  sm4: ["sm4:decrypt", "sm4:encrypt"],
};
const VOCAB_NAMES = Object.keys(VOCABS).sort();
const OPS = Object.values(VOCABS).flat().sort();

const bytes = (s: string): Uint8Array => new TextEncoder().encode(s);
const hexBytes = (h: string): Uint8Array =>
  Uint8Array.from(h.match(/../g) ?? [], (x) => parseInt(x, 16));
const recipe = (op: string, params: Record<string, unknown> = {}) => ({
  forge: 1,
  steps: [{ kind: "op", op, params }],
});

/** The registry entry of the pack as the generator writes it, with the worker entry loaded from source. */
function entry(): WorkerPackEntry {
  return {
    requires: manifestJson.requires.packs ?? [],
    vocabularies: manifestJson.vocabularies.map((v) => v.name),
    internalVocabularies: [],
    kinds: (manifestJson.kinds ?? []).map((k) => k.name),
    effects: manifestJson.capabilities.effects,
    load: () => import("../src/worker.js"),
  };
}

/** The same pack with its sources read from the file system by `createNodePackProvider`. */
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
  createPackLoader({ core: createNodeProvider(coreRoot), packs: { "national-crypto": e } });

describe("the manifest (PACKS.md section 2.4)", () => {
  const known = (path: string): boolean => existsSync(`${root}/${path}`);
  const context = {
    dirName: "national-crypto",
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
    expect(manifestJson.vocabularies.map((v) => v.name).sort()).toEqual(VOCAB_NAMES);
    expect(manifestJson.vocabularies.some((v) => v.internal === true)).toBe(false);
  });

  test("the package exports what the registries and the page import, and depends on the curve library", () => {
    const pkg = JSON.parse(readFileSync(`${root}/package.json`, "utf8")) as {
      name: string;
      exports: Record<string, unknown>;
      dependencies: Record<string, string>;
    };
    expect(pkg.name).toBe("@forge/pack-national-crypto");
    expect(Object.keys(pkg.exports).sort()).toEqual([
      "./catalogue.json",
      "./checks.json",
      "./help.json",
      "./page",
      "./worker",
    ]);
    expect(pkg.dependencies["@noble/curves"]).toBe("2.4.0");
  });

  test("vocab-file: every vocabulary file is listed and every primitive module belongs to a vocabulary", () => {
    expect(readdirSync(`${root}/vocab`).filter((f) => f.endsWith(".fth"))).toEqual(
      manifestJson.vocabularies.map((v) => `${v.name}.fth`),
    );
    expect(
      readdirSync(`${root}/src/prims`)
        .filter((f) => !f.endsWith(".test.ts"))
        .sort(),
    ).toEqual(VOCAB_NAMES.map((n) => `${n}.ts`));
  });
});

describe("the pack through the real loader and baker core, in node", () => {
  // `createNodePackProvider` reads the vocabulary files and the primitives; the pack is also built first, which is the
  // check that it compiles. `dist` is not committed.
  beforeAll(() => {
    const tsc = createRequire(import.meta.url).resolve("typescript/bin/tsc");
    execFileSync(process.execPath, [tsc, "-p", `${root}/tsconfig.build.json`], { cwd: root });
    expect(existsSync(`${root}/dist/worker.js`)).toBe(true);
  }, 120_000);

  test("loads, is echoed in InitInfo and registers no kind", async () => {
    const baker = createBakerCore({ packLoader: loaderOver(entry()) });
    const info = await baker.init({ packs: ["national-crypto"] });
    expect(info.packs).toEqual(["national-crypto"]);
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
    const r = await baker.bake(
      recipe("sm4:encrypt", { key: { value: "0123456789abcdeffedcba9876543210", enc: "hex" } }),
      bytes("x"),
      { trust: "trusted" },
    );
    expect(r.ok).toBe(false);
    await baker.dispose();
  });

  describe.each([
    ["the worker entry (import.meta.glob)", entry],
    ["createNodePackProvider over the pack", nodeEntry],
  ])("%s", (_name, make) => {
    test("sm4:encrypt and sm4:decrypt bake (GB/T 32907-2016 example 1)", async () => {
      const baker = createBakerCore({ packLoader: loaderOver(make()) });
      await baker.init({ packs: ["national-crypto"] });
      const key = { value: "0123456789abcdeffedcba9876543210", enc: "hex" };
      const params = { key, mode: "ECB", padding: "none", iv: { value: "", enc: "hex" } };
      const plain = hexBytes("0123456789abcdeffedcba9876543210");
      const r = await baker.bake(recipe("sm4:encrypt", params), plain, { trust: "trusted" });
      expect(r).toMatchObject({ ok: true });
      const out = (r as Extract<BakeResult, { ok: true }>).output;
      expect(out.kind).toBe("bytes");
      const cipher = out.kind === "bytes" ? out.bytes : new Uint8Array(0);
      expect(Buffer.from(cipher).toString("hex")).toBe("681edf34d206965e86b3e94f536e4246");
      const back = await baker.bake(recipe("sm4:decrypt", params), cipher, { trust: "trusted" });
      expect(back).toMatchObject({ ok: true });
      const backOut = (back as Extract<BakeResult, { ok: true }>).output;
      expect(backOut.kind === "bytes" ? Buffer.from(backOut.bytes).toString("hex") : "").toBe(
        "0123456789abcdeffedcba9876543210",
      );
      await baker.dispose();
    });

    test("sm2:encrypt with a point that is not on the curve is E_COERCE", async () => {
      const baker = createBakerCore({ packLoader: loaderOver(make()) });
      await baker.init({ packs: ["national-crypto"] });
      const x = "7994b4086b36bd21f4b0168f782572d975818caca02e3efd7fab4216d756e77b";
      const y = "84d86942a8ccbcbdedf9672af3df67d70611480d68886ce8310adfd35a1202bd";
      const bad = await baker.bake(
        recipe("sm2:encrypt", { "public-key-x": x, "public-key-y": y }),
        bytes("x"),
        { trust: "trusted" },
      );
      expect(bad).toMatchObject({ ok: false, error: { code: "E_COERCE" } });
      await baker.dispose();
    });
  });
});

describe("the vectors of the pack (PACKS.md section 10.3)", () => {
  test("every vector passes and every op of the pack has one", async () => {
    const loader = loaderOver(entry());
    const bundle = await loader.loadBundle("all", ["national-crypto"]);
    const runtime = assembleRuntime(bundle);
    const catalogue = buildCatalogue(runtime, {
      internalVocabs: bundle.internalVocabs,
      onlyVocabs: VOCAB_NAMES,
      warn: () => undefined,
    });
    expect(catalogue.ops.map((o) => o.qname).sort()).toEqual(OPS);

    const baker: Baker = createBakerCore({ packLoader: loader });
    await baker.init({ packs: ["national-crypto"] });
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
  }, 120_000);

  test("each vector file holds only vectors of its vocabulary, with error cases among them", () => {
    for (const name of VOCAB_NAMES) {
      const vectors = JSON.parse(
        readFileSync(`${root}/vocab/${name}.test.json`, "utf8"),
      ) as OpTestVector[];
      expect(vectors.every((v) => v.op.startsWith(`${name}:`))).toBe(true);
      expect(vectors.some((v) => "error" in v.expect)).toBe(true);
    }
  });
});

describe("the gost-sbox choice (defined in gost28147, used by gost-mac too)", () => {
  const S_BOXES = ["E-TEST", "E-A", "E-B", "E-C", "E-D", "E-Z", "D-TEST", "D-A"];

  test("the ops keep the option names, their order and the default, so an old link with sbox set still runs", async () => {
    const loader = loaderOver(entry());
    const bundle = await loader.loadBundle("all", ["national-crypto"]);
    const catalogue = buildCatalogue(assembleRuntime(bundle), {
      internalVocabs: bundle.internalVocabs,
      onlyVocabs: VOCAB_NAMES,
      warn: () => undefined,
    });
    for (const qname of [
      "gost28147:encrypt",
      "gost28147:decrypt",
      "gost-mac:sign",
      "gost-mac:verify",
    ]) {
      const op = catalogue.ops.find((o) => o.qname === qname);
      const sbox = op?.params.find((p) => p.name === "sbox");
      expect(sbox, qname).toMatchObject({ type: "choice", options: S_BOXES, default: "E-TEST" });
    }
    const baker: Baker = createBakerCore({ packLoader: loader });
    await baker.init({ packs: ["national-crypto"] });
    const key = { value: "10".repeat(32), enc: "hex" };
    for (const sbox of S_BOXES) {
      const r = await baker.bake(recipe("gost-mac:sign", { key, sbox }), bytes("abc"), {
        trust: "trusted",
      });
      expect(r, sbox).toMatchObject({ ok: true });
      const e = await baker.bake(recipe("gost28147:encrypt", { key, sbox }), bytes("abc"), {
        trust: "trusted",
      });
      expect(e, sbox).toMatchObject({ ok: true });
    }
    await baker.dispose();
  }, 60_000);
});

describe("the page entry", () => {
  test("provides no viewer and no helper, and states the pack API", async () => {
    const page = (await import("../src/page.js")).default;
    expect(Object.keys(page.viewers)).toEqual([]);
    expect(Object.keys(page.helpers)).toEqual([]);
    expect(page.packApi).toBe(1);
  });
});
