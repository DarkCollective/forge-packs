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
 * Every equation of the library: it parses, its variables and their descriptions agree, its two sides have one
 * dimension, and it can be solved for each variable. The solutions are checked with numbers: a consistent set of values
 * is made by an evaluator of this file (plain JavaScript and a bisection), and each variable in turn is left out and
 * asked of `eqlib:evaluate`, which must give it back.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createPackLoader } from "@forge/packs";
import type { PackManifest, WorkerPackEntry } from "@forge/packs";
import { assembleRuntime } from "@forge/ops";
import { createNodeProvider } from "@forge/ops/node";
import type { ForgeRuntime, RunResult, Value } from "@forge/lang";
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

interface Variable {
  name: string;
  unit: string;
  description: string;
  constant: string;
}
interface Equation {
  id: string;
  topic: string;
  title: string;
  text: string;
  variables: Variable[];
  when: string;
  source: string;
}

/** The rows of the table, read from the vocabulary source: the words that read them are private. */
const equations: Equation[] = (() => {
  const fth = readFileSync(here("../vocab/eqlib.fth"), "utf8");
  const start = fth.indexOf('"', fth.indexOf("MEMO: _table")) + 1;
  return fth
    .slice(start, fth.indexOf('"', start))
    .split("\n")
    .map((l) => l.trim())
    .filter((l) => l !== "")
    .map((l) => {
      const [id, topic, title, text, vars, when, source] = l.split("|") as string[];
      return {
        id: id as string,
        topic: topic as string,
        title: title as string,
        text: text as string,
        when: when as string,
        source: source as string,
        variables: (vars as string).split(";").map((v) => {
          const [name, unit, description, constant] = v.split("~");
          return {
            name: name as string,
            unit: unit as string,
            description: description as string,
            constant: constant ?? "",
          };
        }),
      };
    });
})();

/** The variables that cannot be isolated, with the reason `solving:isolate` gives. */
const UNSOLVABLE: Record<string, RegExp> = {
  // sin and cos of the angle in two terms
  "dyn-incline theta": /more than one (term|function)/,
  // the resistance stands above and below the line
  "el-divider R2": /more than one factor/,
  // the speed of sound stands above and below the line
  "wv-doppler v": /more than one factor/,
  // a volume raised to a symbolic power
  "th-adiabatic V1": /exponent that is not a fixed rational number/,
  "th-adiabatic V2": /exponent that is not a fixed rational number/,
  // gamma is the exponent on both sides
  "th-adiabatic gamma": /more than one term/,
};

/** Whether the failure of a variable is the listed one; a listed variable that works is a failure too. */
const unexpected = (key: string, r: RunResult): string[] => {
  const reason = UNSOLVABLE[key];
  if (reason === undefined) return r.ok ? [] : [`${key}: ${r.error.code}: ${r.error.message}`];
  if (r.ok) return [`${key}: listed as not solvable, but it was solved`];
  return r.error.code === "E_RANGE" && reason.test(r.error.message)
    ? []
    : [`${key}: ${r.error.code}: ${r.error.message}`];
};

const FUNCTIONS = ["sin", "cos", "tan", "sqrt", "exp", "ln", "log10"];
const names = (text: string): string[] =>
  [...new Set(text.match(/[A-Za-z_][A-Za-z0-9_]*/g) ?? [])].filter(
    (n) => !FUNCTIONS.includes(n) && n !== "pi",
  );

let rt: ForgeRuntime;

beforeAll(async () => {
  const loader = createPackLoader({
    core: createNodeProvider(here("../../../packages/ops").replace(/\/$/, "")),
    packs: {
      math: entry(manifest("math"), () => import("@forge/pack-math/worker")),
      qty: entry(manifest("qty"), () => import("@forge/pack-qty/worker")),
      symbolic: entry(manifest("symbolic"), () => import("@forge/pack-symbolic/worker")),
      solving: entry(manifest("solving"), () => import("@forge/pack-solving/worker")),
      constants: entry(manifest("constants"), () => import("@forge/pack-constants/worker")),
      eqlib: entry(manifest("eqlib"), () => import("../src/worker.js")),
    },
  });
  rt = assembleRuntime(
    await loader.loadBundle("all", ["math", "qty", "symbolic", "solving", "constants", "eqlib"]),
  );
}, 60_000);

const lit = (s: string): string => JSON.stringify(s);
const run = (source: string, options?: Record<string, string>): Promise<RunResult> =>
  rt.run(source, options ? { options } : {});
async function str(source: string, options?: Record<string, string>): Promise<string> {
  const r = await run(source, options);
  if (!r.ok) throw new Error(`${source}: ${r.error.code}: ${r.error.message}`);
  return String((r.stack[0] as Value & { v: unknown }).v);
}

/** The text of the argument of every sin, cos, tan, exp, ln and log10 call. */
function argumentsOfFunctions(text: string): string[] {
  const found: string[] = [];
  for (const m of text.matchAll(/(?:sin|cos|tan|exp|ln|log10)\(/g)) {
    const start = m.index + m[0].length;
    let depth = 1;
    let i = start;
    for (; depth > 0; i++) depth += text[i] === "(" ? 1 : text[i] === ")" ? -1 : 0;
    found.push(text.slice(start, i - 1));
  }
  return found;
}

/** mulberry32: a seeded generator of numbers in [lo, hi). */
function rng(seed: number): (lo: number, hi: number) => number {
  let s = seed >>> 0;
  return (lo, hi) => {
    s = (s + 0x6d2b79f5) >>> 0;
    let t = Math.imul(s ^ (s >>> 15), s | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return lo + (((t ^ (t >>> 14)) >>> 0) / 4294967296) * (hi - lo);
  };
}

/** One side of an equation with numbers. */
function side(text: string, values: Map<string, number>): number {
  const js = text
    .replace(/\^/g, "**")
    .replace(/[A-Za-z_][A-Za-z0-9_]*/g, (n) =>
      FUNCTIONS.includes(n) ? `Math.${n === "ln" ? "log" : n}` : n === "pi" ? "Math.PI" : `v_${n}`,
    );
  const list = [...values];
  const f = new Function(...list.map(([n]) => `v_${n}`), `return (${js});`) as (
    ...a: number[]
  ) => number;
  return f(...list.map(([, v]) => v));
}

const difference = (e: Equation, values: Map<string, number>): number => {
  const [l, r] = e.text.split("=") as [string, string];
  return side(l, values) - side(r, values);
};

/** The variable computed from the others, where the pick of the values leaves no choice of it. */
const FORWARD: Record<string, string> = {
  "op-snell": "theta2",
  "geo-sines": "b",
  "th-ideal": "p",
  "th-combined": "p2",
  "th-adiabatic": "p2",
  "fl-continuity": "v2",
  "fl-bernoulli": "p2",
};
/** Ranges that keep the values physical; any other variable is between 1 and 5. */
const RANGES: Record<string, Record<string, [number, number]>> = {
  "dyn-incline": { theta: [0.6, 0.9], mu: [0.1, 0.4] },
  "op-snell": { n1: [1, 1.3], n2: [1.4, 1.8] },
  "op-critical": { n1: [1.6, 2], n2: [1, 1.5] },
  "wv-doppler": { v: [300, 400], vo: [1, 30], vs: [1, 30] },
  "geo-cosines": { a: [3, 4], b: [3, 4] },
  "geo-sines": { alpha: [0.6, 0.9], beta: [0.3, 0.6] },
  "fl-bernoulli": { p1: [200, 300] },
};

/** A consistent set of values for the variables of an equation. */
function consistent(e: Equation, seed: number): Map<string, number> {
  const r = rng(seed);
  const lhs = e.text.split("=")[0] as string;
  const forward = FORWARD[e.id] ?? (names(lhs)[0] as string);
  const values = new Map<string, number>();
  for (const v of e.variables) {
    if (v.name === forward) continue;
    const range = RANGES[e.id]?.[v.name] ?? (v.unit === "rad" ? [0.3, 0.7] : [1, 5]);
    values.set(v.name, r(...(range as [number, number])));
  }
  const f = (x: number): number => difference(e, new Map(values).set(forward, x));
  // the first sign change on a logarithmic scale of each sign, then bisection
  for (const sign of [1, -1]) {
    let last = sign * 1e-9;
    for (let k = -90; k <= 120; k++) {
      const x = sign * 10 ** (k / 10);
      const a = f(last);
      const b = f(x);
      if (Number.isFinite(a) && Number.isFinite(b) && Math.sign(a) !== Math.sign(b)) {
        let [lo, hi] = [last, x];
        for (let i = 0; i < 200; i++) {
          const mid = (lo + hi) / 2;
          if (Math.sign(f(mid)) === Math.sign(a)) lo = mid;
          else hi = mid;
        }
        return values.set(forward, lo);
      }
      last = x;
    }
  }
  throw new Error(`${e.id}: no consistent values for ${forward}`);
}

const given = (e: Equation, values: Map<string, number>, omit: string): string =>
  e.variables
    .filter((v) => v.name !== omit)
    .map((v) => `${v.name}=${values.get(v.name)}${v.unit === "1" ? "" : `[${v.unit}]`}`)
    .join(", ");

const results = (text: string): number[] =>
  text.split("\n").map((l) => Number(/= ([^[]+)/.exec(l)?.[1]));

describe("the table", () => {
  test("has 60 to 100 equations with distinct ids in the nine topics", () => {
    expect(equations.length).toBeGreaterThanOrEqual(60);
    expect(equations.length).toBeLessThanOrEqual(100);
    expect(new Set(equations.map((e) => e.id)).size).toBe(equations.length);
    expect(new Set(equations.map((e) => e.topic)).size).toBe(9);
  });

  test("every equation parses and has a condition and a source line", async () => {
    for (const e of equations) {
      expect(await str(`${lit(e.text)} sym:parse sym:>str`), e.id).toContain("=");
      expect(e.when.length, e.id).toBeGreaterThan(0);
      expect(e.source, e.id).toMatch(/^OpenStax .+, section \d+\.\d+ /);
    }
  });

  test("every name of an equation is described, and every description names one", () => {
    for (const e of equations) {
      expect(e.variables.map((v) => v.name).sort(), e.id).toEqual(names(e.text).sort());
      for (const v of e.variables) {
        expect(v.description.length, `${e.id} ${v.name}`).toBeGreaterThan(0);
        expect(["e", "i", "pi"], e.id).not.toContain(v.name);
      }
    }
  });

  test("the two sides have the same dimension, with unit quantities", async () => {
    for (const e of equations) {
      const env = e.variables
        .map((v) =>
          v.unit === "1"
            ? `{ ${lit(v.name)} 1 }`
            : `{ ${lit(v.name)} 1 ${lit(v.unit)} qty:make qty:base }`,
        )
        .join(" ");
      const dimension = (s: string): Promise<string> =>
        str(`${lit(s)} sym:parse { ${env} } >record sym:eval math:>num qty:dimension`);
      // The functions are taken off, every number and pi is 1 and a difference is a sum, so that exact integer quantities are enough; the argument of each
      // function is checked on its own to be a plain number.
      const bare = (s: string): string =>
        s
          .replace(/(sin|cos|tan|exp|ln|log10)\(/g, "(")
          .replace(/\bpi\b/g, "1")
          .replace(/(?<=[A-Za-z0-9_)])-/g, "+")
          .replace(/(?<![A-Za-z0-9_^.])\d+(\.\d+)?(?![A-Za-z0-9_])/g, "1");
      const [l, r] = e.text.split("=") as [string, string];
      expect(await dimension(bare(l)), e.id).toBe(await dimension(bare(r)));
      for (const arg of argumentsOfFunctions(e.text)) {
        expect(await dimension(bare(arg)), `${e.id}: ${arg}`).toBe("1");
      }
    }
  });

  test("every constant default is a constant of constants:lib in the unit of its variable", async () => {
    for (const e of equations) {
      for (const v of e.variables.filter((x) => x.constant !== "" && x.constant !== "acute")) {
        const r = await run(
          `${lit(v.constant)} unitlib:base constants:lib unitlib:merge qty:const ${lit(v.unit)} unitlib:base constants:lib unitlib:merge qty:convert-with`,
        );
        expect(r.ok ? "ok" : r.error.message, `${e.id} ${v.name}`).toBe("ok");
      }
    }
  });
});

describe("solving for each variable", () => {
  test.each(["rad", "deg"])(
    "the symbolic solution exists for every variable not listed as unsolvable (math.angle %s)",
    async (angle) => {
      const failed: string[] = [];
      for (const e of equations) {
        for (const v of e.variables) {
          const r = await run(`${lit(e.id)} ${lit(v.name)} eqlib:solve`, { "math.angle": angle });
          failed.push(...unexpected(`${e.id} ${v.name}`, r));
        }
      }
      expect(failed).toEqual([]);
    },
    300_000,
  );

  test("with math.angle deg an angle is solved for, with 180 for pi", async () => {
    const text = await str(`"op-critical" "thetac" eqlib:solve`, { "math.angle": "deg" });
    expect(text).toContain("thetac = asin(n2*n1^-1)");
    expect(text).toContain("thetac = 180-asin(n2*n1^-1)");
    expect(text).toContain("+ 360*k");
    const degrees = await str(`"n1=2, n2=1" "op-critical" "thetac" "deg" eqlib:evaluate`, {
      "math.angle": "deg",
    });
    expect(results(degrees)[0]).toBeCloseTo(30, 9);
  });

  test.each(["rad", "deg"])(
    "a variable left out of consistent values comes back (math.angle %s)",
    async (angle) => {
      const failed: string[] = [];
      let seed = 1;
      for (const e of equations) {
        const values = consistent(e, seed++);
        for (const v of e.variables) {
          const source = `${lit(given(e, values, v.name))} ${lit(e.id)} ${lit(v.name)} "" eqlib:evaluate`;
          const r = await run(source, { "math.angle": angle });
          failed.push(...unexpected(`${e.id} ${v.name}`, r));
          if (!r.ok) continue;
          const want = values.get(v.name) as number;
          const got = results(String((r.stack[0] as Value & { v: unknown }).v));
          if (!got.some((x) => Math.abs(x - want) <= 1e-6 * Math.abs(want))) {
            failed.push(`${e.id} ${v.name}: want ${want}, got ${got.join(" ")}`);
          }
        }
      }
      expect(failed).toEqual([]);
    },
    300_000,
  );
});

describe("units and defaults of the constants pack", () => {
  const h = 6.62607015e-34;
  const e = 1.602176634e-19;

  test("evaluate reads eV for a value and for the result", async () => {
    const energy = await str(`"f=5e14[Hz]" "wv-photon" "E" "eV" eqlib:evaluate`);
    expect(energy).toContain("[eV]");
    expect(results(energy)[0]).toBeCloseTo((h * 5e14) / e, 12);
    const f = await str(`"E=2[eV]" "wv-photon" "f" "" eqlib:evaluate`);
    expect(results(f)[0]! / ((2 * e) / h)).toBeCloseTo(1, 12);
  });

  test("a unit nothing defines is still refused", async () => {
    const r = await run(`"f=5[zz]" "wv-photon" "E" "" eqlib:evaluate`);
    expect(r.ok ? "ok" : r.error.message).toContain("unknown unit 'zz'");
  });

  test("the Wien constant has its default, and a given value overrides it", async () => {
    const got = await str(`"T=5772[K]" "th-wien" "lambda" "" eqlib:evaluate`);
    expect(results(got)[0]! / (2.897771955e-3 / 5772)).toBeCloseTo(1, 12);
    const given = await str(`"T=2[K], b=6[m*K]" "th-wien" "lambda" "" eqlib:evaluate`);
    expect(results(given)[0]).toBe(3);
  });

  test("the Rayleigh limit is 1.22 lambda / D", async () => {
    const got = await str(`"lambda=550[nm], D=0.1[m]" "op-rayleigh" "theta" "" eqlib:evaluate`);
    expect(results(got)[0]! / ((1.22 * 550e-9) / 0.1)).toBeCloseTo(1, 12);
  });
});
