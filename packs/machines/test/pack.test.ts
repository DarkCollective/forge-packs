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
 * The machines pack end to end in node (PACKS.md section 13, PM1a): the manifest passes the checks of section 2.4, the
 * pack loads through the real pack loader and the real baker core, its ops bake, its vectors pass, and what the manifest
 * says the entries provide is what they provide. This file is adapted from the identifiers pack's test; the pack is tested in
 * a forge checkout, with the pack copied to `packs/machines`.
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
  bombe: ["bombe:search"],
  "book-cipher": ["book-cipher:decrypt", "book-cipher:encrypt"],
  chaocipher: ["chaocipher:decrypt", "chaocipher:encrypt"],
  checkerboard: ["checkerboard:decrypt", "checkerboard:encrypt"],
  colossus: ["colossus:count"],
  "double-columnar": ["double-columnar:decrypt", "double-columnar:encrypt"],
  enigma: ["enigma:encrypt"],
  fialka: ["fialka:crypt"],
  grille: ["grille:decrypt", "grille:encrypt"],
  hagelin: ["hagelin:crypt"],
  homophonic: ["homophonic:decrypt", "homophonic:encrypt"],
  "keyboard-shift": ["keyboard-shift:remap"],
  lorenz: ["lorenz:decrypt", "lorenz:encrypt"],
  multitap: ["multitap:decode", "multitap:encode", "multitap:t9"],
  myszkowski: ["myszkowski:decrypt", "myszkowski:encrypt"],
  route: ["route:decrypt", "route:encrypt"],
  "running-key": ["running-key:decrypt", "running-key:encrypt"],
  scytale: ["scytale:decrypt", "scytale:encrypt"],
  sigaba: ["sigaba:crypt"],
  solitaire: ["solitaire:decrypt", "solitaire:encrypt"],
  "tap-code": ["tap-code:decode", "tap-code:encode"],
  typex: ["typex:encrypt"],
};
// The internal helper vocabulary: callable from the pack's words, never in the catalogue, no vectors of its own.
const INTERNAL_NAMES = ["machutil"];
const VOCAB_NAMES = Object.keys(VOCABS).sort();
const OPS = Object.values(VOCABS).flat().sort();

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
  createPackLoader({ core: createNodeProvider(coreRoot), packs: { machines: e } });

describe("the manifest (PACKS.md section 2.4)", () => {
  const known = (path: string): boolean => existsSync(`${root}/${path}`);
  const context = {
    dirName: "machines",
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
    expect(manifestJson.vocabularies.filter((v) => v.internal !== true).map((v) => v.name)).toEqual(
      VOCAB_NAMES,
    );
    expect(manifestJson.vocabularies.filter((v) => v.internal === true).map((v) => v.name)).toEqual(
      INTERNAL_NAMES,
    );
  });

  test("the package exports what the registries and the page import, and has no dependency but the workspace packages", () => {
    const pkg = JSON.parse(readFileSync(`${root}/package.json`, "utf8")) as {
      name: string;
      exports: Record<string, unknown>;
      dependencies: Record<string, string>;
    };
    expect(pkg.name).toBe("@forge/pack-machines");
    expect(Object.keys(pkg.exports).sort()).toEqual([
      "./catalogue.json",
      "./checks.json",
      "./help.json",
      "./page",
      "./worker",
    ]);
    expect(Object.keys(pkg.dependencies).sort()).toEqual(["@forge/lang", "@forge/ops"]);
  });

  test("vocab-file: every vocabulary file is listed and every primitive module belongs to a vocabulary", () => {
    expect(readdirSync(`${root}/vocab`).filter((f) => f.endsWith(".fth"))).toEqual(
      manifestJson.vocabularies.map((v) => `${v.name}.fth`),
    );
    expect(
      readdirSync(`${root}/src/prims`)
        .filter((f) => !f.endsWith(".test.ts"))
        .sort(),
    ).toEqual(["bombe.ts", "sigaba.ts"]);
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
    const info = await baker.init({ packs: ["machines"] });
    expect(info.packs).toEqual(["machines"]);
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
    const r = await baker.bake(recipe("enigma:encrypt"), bytes("A"), { trust: "trusted" });
    expect(r.ok).toBe(false);
    await baker.dispose();
  });

  describe.each([
    ["the worker entry (import.meta.glob)", entry],
    ["createNodePackProvider over the pack", nodeEntry],
  ])("%s", (_name, make) => {
    test("enigma:encrypt bakes (the Enigma instruction manual of 1930) and is its own inverse", async () => {
      const baker = createBakerCore({ packLoader: loaderOver(make()) });
      await baker.init({ packs: ["machines"] });
      const params = {
        rotors: "II I III",
        reflector: "A",
        rings: "XMV",
        positions: "ABL",
        plugboard: "AM FI NV PS TU WZ",
      };
      const cipher =
        "GCDSEAHUGWTQGRKVLFGXUCALXVYMIGMMNMFDXTGNVHVRMMEVOUYFZSLRHDRRXFJWCFHUHMUNZEFRDISIKBGPMYVXUZ";
      const plain =
        "FEINDLIQEINFANTERIEKOLONNEBEOBAQTETXANFANGSUEDAUSGANGBAERWALDEXENDEDREIKMOSTWAERTSNEUAUFKLAERUNGXABTXAUFKLRUNGSXFEINDNICHT";
      const r = await baker.bake(recipe("enigma:encrypt", params), bytes(cipher), {
        trust: "trusted",
      });
      expect(r).toMatchObject({ ok: true });
      const out = (r as Extract<BakeResult, { ok: true }>).output;
      expect(out.kind).toBe("bytes");
      const text = out.kind === "bytes" ? new TextDecoder().decode(out.bytes) : "";
      expect(text.startsWith(plain.slice(0, 80))).toBe(true);
      const back = await baker.bake(recipe("enigma:decrypt", params), bytes(text), {
        trust: "trusted",
      });
      const backOut = (back as Extract<BakeResult, { ok: true }>).output;
      expect(backOut.kind === "bytes" ? new TextDecoder().decode(backOut.bytes) : "").toBe(cipher);
      await baker.dispose();
    });

    test("sigaba:crypt bakes through its primitive (the zeroised machine) and round trips", async () => {
      const baker = createBakerCore({ packLoader: loaderOver(make()) });
      await baker.init({ packs: ["machines"] });
      const r = await baker.bake(
        recipe("sigaba:crypt", { mode: "encrypt" }),
        bytes("ZERO ONE TWO THREE FOUR FIVE SIX"),
        { trust: "trusted" },
      );
      expect(r).toMatchObject({ ok: true });
      const out = (r as Extract<BakeResult, { ok: true }>).output;
      const cipher = out.kind === "bytes" ? new TextDecoder().decode(out.bytes) : "";
      expect(cipher).toBe("IRDGJZJSDGQQOBPJPQZNMFDBZOHBDAGC");
      await baker.dispose();
    });

    test("enigma:encrypt with two rotors for the Enigma I is E_RANGE", async () => {
      const baker = createBakerCore({ packLoader: loaderOver(make()) });
      await baker.init({ packs: ["machines"] });
      const bad = await baker.bake(recipe("enigma:encrypt", { rotors: "I II" }), bytes("A"), {
        trust: "trusted",
      });
      expect(bad).toMatchObject({ ok: false, error: { code: "E_RANGE" } });
      await baker.dispose();
    });
  });
});

describe("the vectors of the pack (PACKS.md section 10.3)", () => {
  test("every vector passes and every op of the pack has one", async () => {
    const loader = loaderOver(entry());
    const bundle = await loader.loadBundle("all", ["machines"]);
    const runtime = assembleRuntime(bundle);
    const catalogue = buildCatalogue(runtime, {
      internalVocabs: bundle.internalVocabs,
      onlyVocabs: VOCAB_NAMES,
      warn: () => undefined,
    });
    expect(catalogue.ops.map((o) => o.qname).sort()).toEqual(OPS);

    const baker: Baker = createBakerCore({ packLoader: loader });
    await baker.init({ packs: ["machines"] });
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

describe("the choices moved out of core util.fth (other-chars in machutil, wheel-pattern in lorenz)", () => {
  const OTHER_CHARS = ["keep", "remove"];
  const WHEEL_PATTERNS = ["KH", "ZMUG", "BREAM", "custom"];

  test("the ops keep the option names, their order and the default, so an old link with the parameter set still runs", async () => {
    const loader = loaderOver(entry());
    const bundle = await loader.loadBundle("all", ["machines"]);
    const catalogue = buildCatalogue(assembleRuntime(bundle), {
      internalVocabs: bundle.internalVocabs,
      onlyVocabs: VOCAB_NAMES,
      warn: () => undefined,
    });
    const choice = (qname: string, param: string) =>
      catalogue.ops.find((o) => o.qname === qname)?.params.find((p) => p.name === param);
    for (const qname of ["enigma:encrypt", "typex:encrypt"]) {
      expect(choice(qname, "others"), qname).toMatchObject({
        type: "choice",
        options: OTHER_CHARS,
        default: "keep",
      });
    }
    for (const qname of ["lorenz:encrypt", "lorenz:decrypt", "colossus:count"]) {
      expect(choice(qname, "pattern"), qname).toMatchObject({
        type: "choice",
        options: WHEEL_PATTERNS,
        default: "KH",
      });
    }
  });

  test("the option names bake: others remove on enigma:encrypt, pattern ZMUG on lorenz:encrypt", async () => {
    const baker: Baker = createBakerCore({ packLoader: loaderOver(entry()) });
    await baker.init({ packs: ["machines"] });
    const e = await baker.bake(recipe("enigma:encrypt", { others: "remove" }), bytes("A-A"), {
      trust: "trusted",
    });
    expect(e).toMatchObject({ ok: true });
    const out = (e as Extract<BakeResult, { ok: true }>).output;
    expect(out.kind === "bytes" ? out.bytes.length : -1).toBe(2);
    for (const pattern of WHEEL_PATTERNS.filter((p) => p !== "custom")) {
      const l = await baker.bake(recipe("lorenz:encrypt", { pattern }), bytes("HELLO"), {
        trust: "trusted",
      });
      expect(l, pattern).toMatchObject({ ok: true });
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
