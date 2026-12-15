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
 * The identifiers pack end to end in node (PACKS.md section 13, P8a): the manifest passes the checks of section 2.4, the
 * pack loads through the real pack loader and the real baker core, its ops bake, its vectors pass, and what the manifest
 * says the entries provide is what they provide. This file is adapted from the legacy-text pack, which is adapted from the demo pack's test of the forge repository
 * (packs/demo/test/pack.test.ts); the pack is tested in a forge checkout, with the pack copied to `packs/identifiers`.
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
import type { Baker, BakeResult, OpTestVector, OutputValue } from "@forge/worker";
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
  bip39: ["bip39:decode", "bip39:encode", "bip39:to-seed", "bip39:validate"],
  bubblebabble: ["bubblebabble:decode", "bubblebabble:encode"],
  luhn: ["luhn:check-digit", "luhn:validate"],
  damm: ["damm:check-digit", "damm:validate"],
  ean: ["ean:check-digit", "ean:validate"],
  iban: ["iban:check-digits", "iban:format", "iban:validate"],
  isbn: ["isbn:check-digit", "isbn:to-10", "isbn:to-13", "isbn:validate"],
  iso7064: ["iso7064:check-digit", "iso7064:validate"],
  verhoeff: ["verhoeff:check-digit", "verhoeff:validate"],
  vin: ["vin:check-digit", "vin:validate"],
  proquint: ["proquint:decode", "proquint:encode"],
};
const VOCAB_NAMES = Object.keys(VOCABS).sort();
// The internal helper vocabularies: callable from the pack's words, never in the catalogue, no vectors of their own.
const INTERNAL_NAMES = ["idutil"];
const OPS = Object.values(VOCABS).flat().sort();

/** The text of a str or bool output. */
function shown(output: OutputValue): string {
  if (output.kind === "str") return output.text;
  if (output.kind === "bool") return String(output.value);
  throw new Error(`unexpected output kind ${output.kind}`);
}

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
  createPackLoader({ core: createNodeProvider(coreRoot), packs: { identifiers: e } });

describe("the manifest (PACKS.md section 2.4)", () => {
  const known = (path: string): boolean => existsSync(`${root}/${path}`);
  const context = {
    dirName: "identifiers",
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

  test("the package exports what the registries and the page import", () => {
    const pkg = JSON.parse(readFileSync(`${root}/package.json`, "utf8")) as {
      name: string;
      exports: Record<string, unknown>;
    };
    expect(pkg.name).toBe("@forge/pack-identifiers");
    expect(Object.keys(pkg.exports).sort()).toEqual([
      "./catalogue.json",
      "./checks.json",
      "./help.json",
      "./page",
      "./worker",
    ]);
  });

  test("vocab-file: every vocabulary file is listed and every listed vocabulary has a file", () => {
    expect(readdirSync(`${root}/vocab`).filter((f) => f.endsWith(".fth"))).toEqual(
      manifestJson.vocabularies.map((v) => `${v.name}.fth`),
    );
    expect(existsSync(`${root}/src/prims`)).toBe(false);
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
    const info = await baker.init({ packs: ["identifiers"] });
    expect(info.packs).toEqual(["identifiers"]);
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
    const r = await baker.bake(recipe("luhn:validate"), bytes("79927398713"), { trust: "trusted" });
    expect(r.ok).toBe(false);
    await baker.dispose();
  });

  describe.each([
    ["the worker entry (import.meta.glob)", entry],
    ["createNodePackProvider over the built pack", nodeEntry],
  ])("%s", (_name, make) => {
    test("luhn:check-digit and luhn:validate bake, and the check digit makes the number validate", async () => {
      const baker = createBakerCore({ packLoader: loaderOver(make()) });
      await baker.init({ packs: ["identifiers"] });
      const text = async (op: string, input: string) => {
        const r = await baker.bake(recipe(op), bytes(input), { trust: "trusted" });
        expect(r).toMatchObject({ ok: true });
        return shown((r as Extract<BakeResult, { ok: true }>).output);
      };
      expect(await text("luhn:check-digit", "7992739871")).toBe("3");
      expect(await text("luhn:validate", "79927398713")).toBe("true");
      expect(await text("luhn:validate", "79927398714")).toBe("false");
      await baker.dispose();
    });

    test("luhn:validate of a character that is not a digit is E_COERCE at the step", async () => {
      const baker = createBakerCore({ packLoader: loaderOver(make()) });
      await baker.init({ packs: ["identifiers"] });
      const bad = await baker.bake(recipe("luhn:validate"), bytes("12x4"), { trust: "trusted" });
      expect(bad).toMatchObject({ ok: false, error: { code: "E_COERCE", path: "/steps/0" } });
      await baker.dispose();
    });
  });
});

describe("the vectors of the pack (PACKS.md section 10.3)", () => {
  test("every vector passes and every op of the pack has one", async () => {
    const loader = loaderOver(entry());
    const bundle = await loader.loadBundle("all", ["identifiers"]);
    const runtime = assembleRuntime(bundle);
    const catalogue = buildCatalogue(runtime, {
      internalVocabs: bundle.internalVocabs,
      onlyVocabs: VOCAB_NAMES,
      warn: () => undefined,
    });
    expect(catalogue.ops.map((o) => o.qname).sort()).toEqual(OPS);

    const baker: Baker = createBakerCore({ packLoader: loader });
    await baker.init({ packs: ["identifiers"] });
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

describe("the page entry", () => {
  test("provides no viewer and no helper, and states the pack API", async () => {
    const page = (await import("../src/page.js")).default;
    expect(Object.keys(page.viewers)).toEqual([]);
    expect(Object.keys(page.helpers)).toEqual([]);
    expect(page.packApi).toBe(1);
  });
});

describe("luhn against Luhn mod N (Wikipedia), through the baker", () => {
  /** The Luhn mod N check character, as on Wikipedia ("Luhn mod N algorithm"). */
  function reference(digits: string, n: number): string {
    let factor = 2;
    let sum = 0;
    for (let i = digits.length - 1; i >= 0; i--) {
      const add = factor * parseInt(digits[i] as string, 36);
      factor = factor === 2 ? 1 : 2;
      sum += Math.floor(add / n) + (add % n);
    }
    return ((n - (sum % n)) % n).toString(n);
  }
  function randDigits(n: number, radix: number, seed: number): string {
    let s = seed >>> 0;
    let out = "";
    for (let i = 0; i < n; i++) {
      s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
      out += (s % radix).toString(radix);
    }
    return out;
  }
  async function run(baker: Baker, op: string, radix: number, input: string): Promise<string> {
    const r = await baker.bake(recipe(op, { radix }), bytes(input), { trust: "trusted" });
    if (!r.ok) throw new Error(JSON.stringify(r));
    return shown(r.output);
  }

  test("check-digit agrees with Luhn mod N for every even radix, and the number then validates", async () => {
    const baker = createBakerCore({ packLoader: loaderOver(entry()) });
    await baker.init({ packs: ["identifiers"] });
    for (let radix = 2; radix <= 36; radix += 2) {
      for (let n = 1; n < 12; n++) {
        const digits = randDigits(n, radix, n * radix);
        const check = await run(baker, "luhn:check-digit", radix, digits);
        expect(check, `${digits} radix ${radix}`).toBe(reference(digits, radix));
        expect(await run(baker, "luhn:validate", radix, digits + check)).toBe("true");
        const wrong = ((parseInt(check, radix) + 1) % radix).toString(radix);
        expect(await run(baker, "luhn:validate", radix, digits + wrong)).toBe("false");
      }
    }
    await baker.dispose();
  }, 120_000);

  test("65536 digits fit inside the default limits", async () => {
    const baker = createBakerCore({ packLoader: loaderOver(entry()) });
    await baker.init({ packs: ["identifiers"] });
    const digits = randDigits(65536, 10, 9);
    const check = await run(baker, "luhn:check-digit", 10, digits);
    expect(check).toBe(reference(digits, 10));
    expect(await run(baker, "luhn:validate", 10, digits + check)).toBe("true");
    await baker.dispose();
  }, 60_000);
});

describe("bip39, bubblebabble and proquint: round trips and the seed, through the baker", () => {
  const hex = (b: Uint8Array): string => Buffer.from(b).toString("hex");
  /** Pseudo-random bytes from a seed (a linear congruential generator, enough for test data). */
  function randBytes(n: number, seed: number): Uint8Array {
    let s = seed >>> 0;
    const out = new Uint8Array(n);
    for (let i = 0; i < n; i++) {
      s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
      out[i] = s >>> 24;
    }
    return out;
  }
  async function bakeOk(
    baker: Baker,
    op: string,
    input: Uint8Array,
    params: Record<string, unknown> = {},
  ): Promise<OutputValue> {
    const r = await baker.bake(recipe(op, params), input, { trust: "trusted" });
    if (!r.ok) throw new Error(`${op}: ${JSON.stringify(r.error)}`);
    return r.output;
  }
  const bytesOf = (o: OutputValue): Uint8Array => {
    if (o.kind !== "bytes") throw new Error(`unexpected output kind ${o.kind}`);
    return o.bytes;
  };

  test("bip39: every entropy size round-trips and validates", async () => {
    const baker = createBakerCore({ packLoader: loaderOver(entry()) });
    await baker.init({ packs: ["identifiers"] });
    for (const n of [16, 20, 24, 28, 32]) {
      for (let k = 0; k < 6; k++) {
        const entropy = randBytes(n, n * 100 + k);
        const mnemonic = shown(await bakeOk(baker, "bip39:encode", entropy));
        expect(mnemonic.split(" ").length).toBe((n * 8 + (n * 8) / 32) / 11);
        expect(hex(bytesOf(await bakeOk(baker, "bip39:decode", bytes(mnemonic))))).toBe(
          hex(entropy),
        );
        expect(shown(await bakeOk(baker, "bip39:validate", bytes(mnemonic)))).toBe("true");
      }
    }
    await baker.dispose();
  }, 60_000);

  test("bip39:to-seed agrees with node's PBKDF2 and takes well under ten seconds", async () => {
    const { pbkdf2Sync } = await import("node:crypto");
    const baker = createBakerCore({ packLoader: loaderOver(entry()) });
    await baker.init({ packs: ["identifiers"] });
    const mnemonic = "legal winner thank year wave sausage worth useful legal winner thank yellow";
    for (const passphrase of ["", "TREZOR", "pässwörd①"]) {
      const started = Date.now();
      const seed = bytesOf(await bakeOk(baker, "bip39:to-seed", bytes(mnemonic), { passphrase }));
      expect(Date.now() - started).toBeLessThan(10_000);
      const salt = `mnemonic${passphrase}`.normalize("NFKD");
      const expected = pbkdf2Sync(mnemonic.normalize("NFKD"), salt, 2048, 64, "sha512");
      expect(hex(seed)).toBe(expected.toString("hex"));
    }
    await baker.dispose();
  }, 60_000);

  test("bubblebabble and proquint: every length round-trips", async () => {
    const baker = createBakerCore({ packLoader: loaderOver(entry()) });
    await baker.init({ packs: ["identifiers"] });
    for (let n = 0; n <= 40; n++) {
      const data = randBytes(n, 7000 + n);
      const babble = shown(await bakeOk(baker, "bubblebabble:encode", data));
      expect(babble).toMatch(/^x[a-z-]*x$/);
      expect(hex(bytesOf(await bakeOk(baker, "bubblebabble:decode", bytes(babble))))).toBe(
        hex(data),
      );
      if (n % 2 === 0) {
        const quint = shown(await bakeOk(baker, "proquint:encode", data));
        expect(quint.split("-").length).toBe(n / 2 || 1);
        expect(hex(bytesOf(await bakeOk(baker, "proquint:decode", bytes(quint))))).toBe(hex(data));
      }
    }
    await baker.dispose();
  }, 60_000);

  test("bubblebabble and proquint: 32 KiB fit inside the default limits", async () => {
    const baker = createBakerCore({ packLoader: loaderOver(entry()) });
    await baker.init({ packs: ["identifiers"] });
    const data = randBytes(32768, 11);
    const babble = shown(await bakeOk(baker, "bubblebabble:encode", data));
    expect(hex(bytesOf(await bakeOk(baker, "bubblebabble:decode", bytes(babble))))).toBe(hex(data));
    const quint = shown(await bakeOk(baker, "proquint:encode", data));
    expect(hex(bytesOf(await bakeOk(baker, "proquint:decode", bytes(quint))))).toBe(hex(data));
    await baker.dispose();
  }, 120_000);
});

describe("the check-digit vocabularies, through the baker", () => {
  async function text(
    baker: Baker,
    op: string,
    input: string,
    params: Record<string, unknown> = {},
  ): Promise<string> {
    const r = await baker.bake(recipe(op, params), bytes(input), { trust: "trusted" });
    if (!r.ok) throw new Error(`${op} ${input}: ${JSON.stringify(r)}`);
    return shown(r.output);
  }
  /** A reproducible pseudo-random string over the characters. */
  function rand(n: number, chars: string, seed: number): string {
    let s = seed >>> 0;
    let out = "";
    for (let i = 0; i < n; i++) {
      s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
      out += chars[(s >>> 8) % chars.length];
    }
    return out;
  }
  const DIGITS = "0123456789";
  const ALNUM = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ";
  const LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";

  test("every system of iso7064: the check characters make the text validate, and a changed last character does not", async () => {
    const baker = createBakerCore({ packLoader: loaderOver(entry()) });
    await baker.init({ packs: ["identifiers"] });
    const systems: Record<string, string> = {
      "mod-11-2": DIGITS,
      "mod-37-2": ALNUM + "*",
      "mod-97-10": DIGITS,
      "mod-661-26": LETTERS,
      "mod-1271-36": ALNUM,
      "hybrid-11-10": DIGITS,
      "hybrid-27-26": LETTERS,
      "hybrid-37-36": ALNUM,
    };
    for (const [system, chars] of Object.entries(systems)) {
      for (let n = 1; n < 20; n++) {
        const data = rand(n, chars, n * 31 + system.length);
        const check = await text(baker, "iso7064:check-digit", data, { system });
        expect(
          await text(baker, "iso7064:validate", data + check, { system }),
          `${system} ${data}`,
        ).toBe("true");
        // Change the last character to the next character of the alphabet of the check.
        const alphabet = chars + (system === "mod-11-2" ? "X" : "");
        const last = check.slice(-1);
        const other = alphabet[(alphabet.indexOf(last) + 1) % alphabet.length] as string;
        expect(
          await text(baker, "iso7064:validate", data + check.slice(0, -1) + other, { system }),
          `${system} ${data}`,
        ).toBe("false");
      }
    }
    await baker.dispose();
  }, 60_000);

  test("iban: every country of the table, with its length, gets check digits that validate, and the print form validates", async () => {
    const source = readFileSync(`${root}/vocab/iban.fth`, "utf8");
    const table = /"(AD24 [^"]+)"/.exec(source)?.[1] ?? "";
    const entries = table.split(" ");
    expect(entries.length).toBeGreaterThan(80);
    expect(entries.every((e) => /^[A-Z]{2}\d{2}$/.test(e))).toBe(true);
    const countries = entries.map((e) => e.slice(0, 2));
    expect(new Set(countries).size).toBe(entries.length);
    expect(countries).toEqual([...countries].sort());
    const baker = createBakerCore({ packLoader: loaderOver(entry()) });
    await baker.init({ packs: ["identifiers"] });
    for (const e of entries) {
      const country = e.slice(0, 2);
      const length = Number(e.slice(2));
      const account = country + rand(length - 4, ALNUM, length * 7 + country.charCodeAt(0));
      const digits = await text(baker, "iban:check-digits", account);
      expect(digits, country).toMatch(/^\d\d$/);
      const iban = country + digits + account.slice(2);
      expect(await text(baker, "iban:validate", iban), country).toBe("true");
      const printed = await text(baker, "iban:format", iban);
      expect(await text(baker, "iban:validate", printed), country).toBe("true");
      expect(await text(baker, "iban:validate", iban + "0"), country).toBe("false");
    }
    await baker.dispose();
  }, 60_000);

  test("isbn: to-13 then to-10 gives the ISBN-10 back, and both forms validate", async () => {
    const baker = createBakerCore({ packLoader: loaderOver(entry()) });
    await baker.init({ packs: ["identifiers"] });
    for (let i = 0; i < 40; i++) {
      const body = rand(9, DIGITS, i + 1);
      const isbn10 = body + (await text(baker, "isbn:check-digit", body));
      expect(await text(baker, "isbn:validate", isbn10)).toBe("true");
      const isbn13 = await text(baker, "isbn:to-13", isbn10);
      expect(isbn13).toHaveLength(13);
      expect(await text(baker, "isbn:validate", isbn13)).toBe("true");
      expect(await text(baker, "ean:validate", isbn13)).toBe("true");
      expect(await text(baker, "isbn:to-10", isbn13)).toBe(isbn10);
    }
    await baker.dispose();
  }, 60_000);

  test("verhoeff and damm catch every single-digit error and adjacent transposition of random numbers", async () => {
    const baker = createBakerCore({ packLoader: loaderOver(entry()) });
    await baker.init({ packs: ["identifiers"] });
    for (const vocab of ["verhoeff", "damm"]) {
      for (let i = 0; i < 4; i++) {
        const body = rand(8, DIGITS, i * 13 + vocab.length);
        const full = body + (await text(baker, `${vocab}:check-digit`, body));
        expect(await text(baker, `${vocab}:validate`, full)).toBe("true");
        for (let p = 0; p < full.length; p++) {
          for (const d of DIGITS) {
            if (d === full[p]) continue;
            const bad = full.slice(0, p) + d + full.slice(p + 1);
            expect(await text(baker, `${vocab}:validate`, bad), `${vocab} ${bad}`).toBe("false");
          }
          if (p + 1 < full.length && full[p] !== full[p + 1]) {
            const bad = full.slice(0, p) + full[p + 1] + full[p] + full.slice(p + 2);
            expect(await text(baker, `${vocab}:validate`, bad), `${vocab} ${bad}`).toBe("false");
          }
        }
      }
    }
    await baker.dispose();
  }, 120_000);
});
