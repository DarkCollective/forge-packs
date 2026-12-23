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
 * The shipped library against its sources. `sources.json` holds the lines of the NIST listing that the library uses,
 * exactly as printed, and the values of the IAU resolutions and of WGS 84 (URLs and retrieval date in the file). The
 * library is read back as the text of `constants:lib` and compared with exact arithmetic of this file.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createPackLoader } from "@forge/packs";
import type { PackManifest, WorkerPackEntry } from "@forge/packs";
import { assembleRuntime } from "@forge/ops";
import { createNodeProvider } from "@forge/ops/node";
import type { ForgeRuntime, Value } from "@forge/lang";
import { beforeAll, describe, expect, test } from "vitest";

const here = (path: string): string => fileURLToPath(new URL(path, import.meta.url));
const manifest = (id: string): PackManifest =>
  JSON.parse(readFileSync(here(`../../${id}/manifest.json`), "utf8")) as PackManifest;
const entry = (m: PackManifest, load: WorkerPackEntry["load"]): WorkerPackEntry => ({
  requires: m.requires.packs ?? [],
  vocabularies: m.vocabularies.map((v) => v.name),
  kinds: (m.kinds ?? []).map((k) => k.name),
  effects: m.capabilities.effects,
  load,
});

interface Sources {
  codata: Record<string, string>;
  other: { values: Record<string, [string, string]> }[];
}
const sources = JSON.parse(readFileSync(here("./sources.json"), "utf8")) as Sources;

let rt: ForgeRuntime;

async function top(source: string): Promise<Value> {
  const r = await rt.run(source);
  if (!r.ok) throw new Error(`${source}: ${r.error.code}: ${r.error.message}`);
  return r.stack[0] as Value;
}
const textOf = async (source: string): Promise<string> =>
  String(((await top(source)) as Value & { v: unknown }).v);

interface Entry {
  value: string;
  unit: string;
  year: string;
  u: string;
}
const entries = new Map<string, Entry>();
/** The rows the groups list: symbol and name. */
const table: string[][] = [];

beforeAll(async () => {
  const loader = createPackLoader({
    core: createNodeProvider(here("../../../packages/ops").replace(/\/$/, "")),
    packs: {
      math: entry(manifest("math"), () => import("@forge/pack-math/worker")),
      qty: entry(manifest("qty"), () => import("@forge/pack-qty/worker")),
      constants: entry(manifest("constants"), () => import("../src/worker.js")),
    },
  });
  rt = assembleRuntime(await loader.loadBundle("all", ["math", "qty", "constants"]));
  const text = await textOf("constants:lib ext>text");
  const part = text.slice(text.indexOf("[const]"));
  for (const line of part.split("\n")) {
    const m = /^(\S+) = (\S+?)\[([^\]]*)\](?: \{(.*)\})?$/.exec(line);
    if (m === null) continue;
    const attrs = m[4] ?? "";
    entries.set(m[1] as string, {
      value: m[2] as string,
      unit: m[3] as string,
      year: /year=(\d+)/.exec(attrs)?.[1] ?? "",
      u: /u=([^,}]+)/.exec(attrs)?.[1] ?? "",
    });
  }
  // every constant has a row, so the groups list them all
  for (const g of (await textOf(`"" constants:group`)).split("\n")) {
    const group = g.split("  ")[0] as string;
    for (const l of (await textOf(`${JSON.stringify(group)} constants:group`)).split("\n")) {
      table.push(l.split("  "));
    }
  }
}, 60_000);

type Q = readonly [bigint, bigint];
/** A decimal with an optional exponent, or n/d, as an exact fraction. */
function exact(s: string): Q {
  const slash = s.indexOf("/");
  if (slash >= 0) return [BigInt(s.slice(0, slash)), BigInt(s.slice(slash + 1))];
  const m = /^(-?\d+)(?:\.(\d+))?(?:e([+-]?\d+))?$/.exec(s);
  if (m === null) throw new Error(`not a number: ${s}`);
  const frac = m[2] ?? "";
  const e = Number(m[3] ?? "0") - frac.length;
  const digits = BigInt((m[1] as string) + frac);
  return e >= 0 ? [digits * 10n ** BigInt(e), 1n] : [digits, 10n ** BigInt(-e)];
}
const same = (a: Q, b: Q): boolean => a[0] * b[1] === b[0] * a[1];
const printed = (s: string): string => s.replace(/ /g, "").replace("...", "");
const dimensionOf = async (unit: string): Promise<string> =>
  textOf(`unitlib:base constants:lib unitlib:merge ${JSON.stringify(unit)} unitlib:dimension`);
/** "m^3 kg^-1 s^-2" as a unit expression. */
const sourceUnit = (s: string): string => (s === "" ? "1" : s.trim().split(/\s+/).join("*"));

function column(line: string): { value: string; u: string; unit: string } {
  return {
    value: line.slice(60, 85).trim(),
    u: line.slice(85, 110).trim(),
    unit: line.slice(110).trim(),
  };
}

/** Whether the exact value q begins with the digits of s, a truncated printing such as 6.241 509 074... e18. */
function startsWith(q: Q, s: string): boolean {
  const m = /^(\d+)(?:\.(\d*))?(?:e(-?\d+))?$/.exec(printed(s));
  if (m === null) throw new Error(`not a number: ${s}`);
  const frac = m[2] ?? "";
  const scale = Number(m[3] ?? "0") - frac.length;
  const scaled: Q =
    scale >= 0 ? [q[0], q[1] * 10n ** BigInt(scale)] : [q[0] * 10n ** BigInt(-scale), q[1]];
  return scaled[0] / scaled[1] === BigInt((m[1] as string) + frac);
}

describe("the library against the sources", () => {
  test("every constant of the library has a source value and a table row", () => {
    const sourced = [
      ...Object.keys(sources.codata),
      ...sources.other.flatMap((o) => Object.keys(o.values)),
    ].sort();
    expect([...entries.keys()].sort()).toEqual(sourced);
    expect(table.map((r) => r[0] as string).sort()).toEqual(sourced);
  });

  test("every CODATA value, uncertainty and unit is the printed one", async () => {
    for (const [symbol, line] of Object.entries(sources.codata)) {
      const source = column(line);
      const e = entries.get(symbol) as Entry;
      const pi = /@pi/.test(e.unit);
      if (pi) {
        // exact with pi in the factor: compared as a number, to the digits printed
        const got = await textOf(
          `${JSON.stringify(symbol)} unitlib:base constants:lib unitlib:merge qty:const qty:value math:>num value:to-text`,
        );
        const want = Number(printed(source.value));
        expect(Math.abs(Number(got) / want - 1), symbol).toBeLessThan(1e-9);
      } else if (source.value.includes("...")) {
        expect(startsWith(exact(e.value), source.value), symbol).toBe(true);
      } else {
        expect(same(exact(e.value), exact(printed(source.value))), symbol).toBe(true);
      }
      if (source.u === "(exact)") expect(e.u, symbol).toBe("");
      else expect(same(exact(e.u), exact(printed(source.u))), symbol).toBe(true);
      if (!pi) {
        expect(await dimensionOf(e.unit), symbol).toBe(await dimensionOf(sourceUnit(source.unit)));
      }
    }
  });

  test("every IAU and WGS 84 value is the printed one", async () => {
    for (const o of sources.other) {
      for (const [symbol, [value, unit]] of Object.entries(o.values)) {
        const e = entries.get(symbol) as Entry;
        expect(same(exact(e.value), exact(printed(value))), symbol).toBe(true);
        expect(e.u, symbol).toBe("");
        expect(e.year, symbol).toMatch(/^20\d\d$/);
        expect(await dimensionOf(e.unit), symbol).toBe(await dimensionOf(sourceUnit(unit)));
      }
    }
  });

  test("no symbol is also read as a unit", async () => {
    for (const symbol of entries.keys()) {
      const r = await rt.run(`unitlib:base ${JSON.stringify(symbol)} unitlib:dimension`);
      expect(r.ok, symbol).toBe(false);
    }
  });

  test("every constant can be described and given as a quantity", async () => {
    for (const [symbol, name] of table as [string, string][]) {
      expect(await textOf(`${JSON.stringify(symbol)} constants:describe`), symbol).toContain(name);
      expect(await textOf(`${JSON.stringify(name)} constants:value`), symbol).not.toBe("");
    }
  });
});
