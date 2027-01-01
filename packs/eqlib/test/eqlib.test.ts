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
  const fth = readFileSync(here("../vocab/eqdata.fth"), "utf8");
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

/** The variables that cannot be isolated, by the reason `solving:isolate` gives. The solver form searches for them. */
const REASONS: readonly (readonly [RegExp, string])[] = [
  [/more than one (term|function)/, "dyn-incline theta, st-plane-normal theta"],
  // the unknown is under a power that is a letter, is that letter, or both
  [
    /exponent that is not a fixed rational number/,
    "th-adiabatic V1, th-adiabatic V2, th-adiabatic-temperature V1, th-adiabatic-temperature V2, gf-pressure Ma, gf-density Ma",
  ],
  [/both the base and the exponent/, "gf-pressure gamma, gf-density gamma, gf-area gamma"],
  [
    /more than one term/,
    "th-adiabatic gamma, th-adiabatic-temperature gamma, geo-ellipse-perimeter a, geo-ellipse-perimeter b, sol-pyramid-frustum A1, sol-pyramid-frustum A2, st-principal-1 sx, st-principal-1 sy, st-principal-2 sx, st-principal-2 sy, st-von-mises s1, st-von-mises s2, wv-damped m",
  ],
  [
    /more than one factor/,
    "el-rl-rise R, es-ring-field z, geo-heron s, gf-area Ma, gf-choked gamma, ht-log-mean dT1, ht-log-mean dT2, mg-loop-axis r, mp-energy c, mp-kinetic c, mp-light-doppler c, mp-light-doppler v, mp-momentum v, sol-cone-surface r",
  ],
  [
    /polynomial of degree over 2/,
    "mp-energy-momentum c, sol-cap h, th-van-der-waals V, th-van-der-waals n",
  ],
];
const UNSOLVABLE: Record<string, RegExp> = Object.fromEntries(
  REASONS.flatMap(([reason, keys]) => keys.split(", ").map((k) => [k, reason])),
);

/** Whether the failure of a variable is the listed one; a listed variable that works is a failure too. */
const unexpected = (key: string, r: RunResult): string[] => {
  const reason = UNSOLVABLE[key];
  if (reason === undefined) return r.ok ? [] : [`${key}: ${r.error.code}: ${r.error.message}`];
  if (r.ok) return [`${key}: listed as not solvable, but it was solved`];
  return r.error.code === "E_RANGE" && reason.test(r.error.message)
    ? []
    : [`${key}: ${r.error.code}: ${r.error.message}`];
};

/** A section of a free textbook, or a chapter or an entry of a public reference. */
const SOURCE =
  /^(OpenStax .+, section \d+\.\d+ |Hu, Modern Semiconductor Devices for Integrated Circuits, section \d+\.\d+ |(USDA Forest Products Laboratory|US Air Force|US Department of Energy|NASA Glenn Research Center|MIT OpenCourseWare 22\.314J|Wolfram MathWorld), )\S/;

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
  // the tangent has a pole, where the bisection would settle
  "dyn-banked-curve": "v",
  "op-brewster": "n2",
  "el-phase": "XL",
  "st-principal-angle": "txy",
  "gf-mach-cone": "vw",
  "geo-sines": "b",
  "th-ideal": "p",
  "th-combined": "p2",
  "th-adiabatic": "p2",
  "fl-continuity": "v2",
  "fl-bernoulli": "p2",
};
const GAS: Record<string, [number, number]> = { gamma: [1.2, 1.6], Ma: [1.5, 2], M1: [1.5, 2] };
/** Ranges that keep the values physical; any other variable is between 1 and 5. */
const RANGES: Record<string, Record<string, [number, number]>> = {
  "dyn-incline": { theta: [0.6, 0.9], mu: [0.1, 0.4] },
  "op-snell": { n1: [1, 1.3], n2: [1.4, 1.8] },
  "op-critical": { n1: [1.6, 2], n2: [1, 1.5] },
  "wv-doppler": { v: [300, 400], vo: [1, 30], vs: [1, 30] },
  "geo-cosines": { a: [3, 4], b: [3, 4] },
  "geo-sines": { alpha: [0.6, 0.9], beta: [0.3, 0.6] },
  "fl-bernoulli": { p1: [200, 300] },
  "wv-shm-speed": { A: [4, 5], x: [1, 3] },
  "geo-heron": { s: [6, 7] },
  "gf-choked": GAS,
  "gf-temperature": GAS,
  "gf-pressure": GAS,
  "gf-density": GAS,
  "gf-area": GAS,
  "gf-shock-mach": GAS,
  "gf-shock-pressure": GAS,
  "gf-shock-density": GAS,
  "th-adiabatic-temperature": GAS,
  "mp-tunnelling": { E: [1, 2], U0: [3, 4], bet: [0.1, 0.3], L: [1, 2] },
};

/** A consistent set of values for the variables of an equation. */
function consistent(e: Equation, seed: number): Map<string, number> {
  const r = rng(seed);
  const lhs = e.text.split("=")[0] as string;
  const forward = FORWARD[e.id] ?? (names(lhs)[0] as string);
  const values = new Map<string, number>();
  for (const v of e.variables) {
    if (v.name === forward) continue;
    const light: [number, number] | undefined = v.constant === "c0" ? [6, 9] : undefined;
    const range = RANGES[e.id]?.[v.name] ?? light ?? (v.unit === "rad" ? [0.3, 0.7] : [1, 5]);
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
  text
    .split("\n")
    .filter((l) => !l.startsWith("#"))
    .map((l) => Number(/= ([^[]+)/.exec(l)?.[1]));

describe("the table", () => {
  test("has 417 equations with distinct ids in 21 topics", () => {
    expect(equations.length).toBe(417);
    expect(new Set(equations.map((e) => e.id)).size).toBe(equations.length);
    expect(new Set(equations.map((e) => e.topic)).size).toBe(21);
  });

  test("every equation parses and has a condition and a source line", async () => {
    for (const e of equations) {
      expect(await str(`${lit(e.text)} sym:parse sym:>str`), e.id).toContain("=");
      expect(e.when.length, e.id).toBeGreaterThan(0);
      expect(e.source, e.id).toMatch(SOURCE);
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
  /** The angle unit is of no account to an equation without an angle in a function. */
  const inUnit = (angle: string): Equation[] =>
    angle === "rad" ? equations : equations.filter((e) => /(sin|cos|tan)\(/.test(e.text));

  test.each(["rad", "deg", "grad"])(
    "the symbolic solution exists for every variable not listed as unsolvable (math.angle %s)",
    async (angle) => {
      const failed: string[] = [];
      for (const e of inUnit(angle)) {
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
    const degrees = await str(`"n1=2, n2=1" "op-critical" "thetac" "deg" "" eqlib:evaluate`, {
      "math.angle": "deg",
    });
    expect(results(degrees)[0]).toBeCloseTo(30, 9);
  });

  test.each(["rad", "deg", "grad"])(
    "a variable left out of consistent values comes back (math.angle %s)",
    async (angle) => {
      const failed: string[] = [];
      let seed = 1;
      for (const e of inUnit(angle)) {
        const values = consistent(e, seed++);
        for (const v of e.variables) {
          const want = values.get(v.name) as number;
          // where there is no formula, evaluate searches from the guess
          const unit = v.unit === "1" ? "" : `[${v.unit}]`;
          const guess =
            UNSOLVABLE[`${e.id} ${v.name}`] === undefined ? "" : `${want * 1.02}${unit}`;
          const source = `${lit(given(e, values, v.name))} ${lit(e.id)} ${lit(v.name)} "" ${lit(guess)} eqlib:evaluate`;
          const r = await run(source, { "math.angle": angle });
          if (!r.ok) {
            failed.push(`${e.id} ${v.name}: ${r.error.code}: ${r.error.message}`);
            continue;
          }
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

describe("values worked out elsewhere", () => {
  // Each line: equation, the known values, the unknown, its value in SI units and where the value is from.
  const CASES: readonly (readonly [string, string, string, number, string])[] = [
    ["rot-ball", "m=5[kg], r=0.1[m]", "Ic", 0.02, "2/5 m r^2"],
    ["dyn-kepler", "a=1.496e11[m], M=1.989e30[kg]", "Tp", 31560000.0, "the year"],
    ["dyn-surface-gravity", "M=5.972e24[kg], r=6371[km]", "g", 9.82, "the Earth"],
    [
      "en-orbit",
      "m=1[kg], M=5.972e24[kg], r=6771[km]",
      "E",
      -29430000.0,
      "the space station, per kilogram",
    ],
    ["mp-black-hole", "M=1.989e30[kg]", "Rs", 2954, "the Sun"],
    ["dyn-banked-curve", "r=100[m], theta=31.3[deg]", "v", 24.4, "University Physics 1, 6.3"],
    ["bm-inertia-rectangle", "b=2[in], h=4[in]", "Ia", 4.439940616875199e-6, "10.67 in^4"],
    [
      "bm-simple-uniform",
      "w=100[lbf/ft], L=10[ft], Ey=1.6e6[psi], Ia=98.93[in^4]",
      "dfl",
      0.0036118799999999996,
      "5wL^4/384EI by hand",
    ],
    [
      "bm-fixed-centre",
      "P=1000[N], L=4[m], Ey=200[GPa], Ia=1e-6[m^4]",
      "dfl",
      0.0016667,
      "a quarter of the simple beam",
    ],
    ["bm-column", "Ey=200[GPa], Ia=1e-6[m^4], Kf=1, L=3[m]", "Pc", 219325, "pi^2 EI/L^2"],
    ["st-hoop", "p=2[MPa], r=0.5[m], tw=10[mm]", "sh", 100000000.0, "pr/t"],
    ["st-shear-modulus", "Ey=200[GPa], nu=0.3", "Gs", 76920000000.0, "steel"],
    ["gf-temperature", "Ma=2, gamma=1.4, Tt=1[K]", "T", 0.55556, "isentropic flow table"],
    ["gf-pressure", "Ma=2, gamma=1.4, pt=1[Pa]", "p", 0.1278, "isentropic flow table"],
    ["gf-density", "Ma=2, gamma=1.4, rhot=1[kg/m^3]", "rho", 0.23005, "isentropic flow table"],
    ["gf-area", "Ma=2, gamma=1.4, At=1[m^2]", "A", 1.6875, "isentropic flow table"],
    [
      "gf-choked",
      "At=1[m^2], pt=101325[Pa], gamma=1.4, Rs=287.05[J/(kg*K)], Tt=288.15[K]",
      "mdot",
      241.2,
      "0.6847 pt/sqrt(R Tt)",
    ],
    ["gf-shock-mach", "M1=2, gamma=1.4", "M2", 0.57735, "normal shock table"],
    ["gf-shock-pressure", "M1=2, gamma=1.4, p1=1[Pa]", "p2", 4.5, "normal shock table"],
    ["gf-shock-density", "M1=2, gamma=1.4, rho1=1[kg/m^3]", "rho2", 2.6667, "normal shock table"],
    ["ht-log-mean", "dT1=80[K], dT2=20[K]", "dTm", 43.28, "60/ln 4"],
    [
      "ht-net-radiation",
      "emis=0.97, A=1.5[m^2], T1=306.15[K], T2=295.15[K]",
      "P",
      98.7,
      "a person in a room",
    ],
    [
      "th-van-der-waals",
      "n=1[mol], V=22.414[L], T=273.15[K], a=0.3640[Pa*m^6/mol^2], b=4.267e-5[m^3/mol]",
      "p",
      100810.0,
      "carbon dioxide",
    ],
    ["th-free-path", "T=300[K], p=101325[Pa], r=1.85e-10[m]", "lam", 6.72e-8, "nitrogen"],
    ["th-mean-speed", "T=300[K], M=28.0134[g/mol]", "va", 476.2, "nitrogen"],
    ["es-point-field", "q=1[nC], r=1[m]", "Ef", 8.988, "the Coulomb constant"],
    [
      "es-accelerated",
      "V=100[V], q=1.602177e-19[C], m=9.109384e-31[kg]",
      "v",
      5931000.0,
      "an electron",
    ],
    ["es-sphere-capacitor", "r=6371[km]", "C", 0.0007089, "the Earth"],
    ["mg-wire", "I=1[A], r=1[m]", "B", 2e-7, "the old definition of the ampere"],
    ["mg-parallel", "I1=1[A], I2=1[A], d=1[m]", "fl", 2e-7, "the old definition of the ampere"],
    ["mg-solenoid", "mur=1, Nt=300, I=2[A], L=0.1[m]", "B", 0.00754, "mu0 n I"],
    [
      "mg-hall",
      "I=100[A], B=1.5[T], nq=5.9e28[1/m^3], d=1[cm]",
      "VH",
      1.587e-6,
      "University Physics 2, 11.6",
    ],
    ["mp-time-dilation", "v=2.99e8[m/s], tau=1[s]", "dt", 13.75, "gamma"],
    [
      "mp-velocity-addition",
      "up=224844343.5[m/s], v=224844343.5[m/s]",
      "u",
      287800760,
      "two of 0.75 c give 0.96 c",
    ],
    [
      "mp-energy",
      "m=9.109384e-31[kg], v=296794533.4[m/s]",
      "E",
      5.804e-13,
      "an electron, 3.62 MeV",
    ],
    ["mp-compton", "theta=90[deg]", "dl", 2.4263e-12, "the Compton wavelength"],
    ["mp-rydberg", "n1=2, n2=3", "lambda", 6.561e-7, "the red line of hydrogen"],
    ["mp-bohr-energy", "Z=1, n=1", "En", -2.1799e-18, "-13.6 eV"],
    ["mp-electron-wavelength", "V=54[V]", "lambda", 1.669e-10, "Davisson and Germer"],
    ["mp-box", "n=1, L=1[nm]", "E", 6.025e-20, "0.376 eV"],
    ["mp-photon-wavelength", "lambda=500[nm]", "E", 3.973e-19, "2.48 eV"],
    ["nu-half-life", "lam=1[1/s]", "Th", 0.693147, "ln 2"],
    ["nu-half-lives", "N0=1000, t=17190[yr], Th=5730[yr]", "N", 125, "three half-lives"],
    ["nu-binding", "Z=2, Nn=2, M=6.6446573e-27[kg]", "Eb", 4.533e-12, "helium-4, 28.3 MeV"],
    [
      "sc-built-in",
      "T=300[K], Na=1e17[1/cm^3], Nd=1e15[1/cm^3], ni=1e10[1/cm^3]",
      "Vbi",
      0.714,
      "0.0259 V ln 1e12",
    ],
    ["sc-thermal-noise", "T=300[K], R=1[kohm], df=1[Hz]", "vn", 4.07e-9, "4 nV"],
    ["sc-led", "Eg=1.9[eV]", "lambda", 6.526e-7, "red"],
    ["op-power", "f=0.5[m]", "P", 2, "two dioptres"],
    [
      "op-bragg",
      "m=1, lambda=0.154056[nm], d=0.31356[nm]",
      "theta",
      0.24823,
      "silicon 111 at 14.22 degrees",
    ],
    ["wv-sound-rod", "Ey=200[GPa], rho=7850[kg/m^3]", "v", 5048, "steel"],
    ["ch-ph", "aH=1e-3", "pH", 3, "by definition"],
    ["ch-nernst", "E0=1.10[V], T=298.15[K], Qr=100, n=2", "E", 1.0408, "0.0592/n per decade"],
    ["ch-electrolysis", "M=63.546[g/mol], I=1[A], t=1[h], n=2", "m", 0.0011855, "copper"],
    ["ch-osmosis", "c=0.3[mol/L], T=310.15[K]", "po", 773600.0, "blood, 7.6 atm"],
    [
      "ch-arrhenius-two",
      "k1=1[1/s], T1=298.15[K], T2=308.15[K], Ea=52.9[kJ/mol]",
      "k2",
      2.0,
      "twice as fast for 10 degrees",
    ],
    [
      "ch-vapour-pressure",
      "p1=101325[Pa], T1=373.15[K], T2=363.15[K], dH=40.7[kJ/mol]",
      "p2",
      70680.0,
      "water at 90 degrees",
    ],
    ["geo-heron", "s=6[m], a=3[m], b=4[m], c=5[m]", "A", 6, "the 3 4 5 triangle"],
    ["geo-ellipse-perimeter", "a=2[m], b=1[m]", "P", 9.6884, "the elliptic integral"],
    ["geo-sector", "r=2[m], theta=90[deg]", "A", 3.14159, "a quarter circle"],
    ["sol-cap", "r=1[m], h=1[m]", "V", 2.0944, "half a sphere"],
    ["sol-frustum", "h=3[m], r1=2[m], r2=1[m]", "V", 21.991, "7 pi"],
    ["sol-torus", "R=3[m], r=1[m]", "V", 59.218, "6 pi^2"],
  ];
  test.each(CASES)("%s from %s gives %s = %d (%s)", async (id, values, v, want) => {
    const got = results(await str(`${lit(values)} ${lit(id)} ${lit(v)} "" "" eqlib:evaluate`));
    expect(got.some((x) => Math.abs(x / want - 1) < 0.006)).toBe(true);
  });
});

describe("results as values", () => {
  test("a result, and a remark with it, is a value for the next equation", async () => {
    const speed = `"p=1e-19[kg*m/s], m=1.67262192595e-27[kg]" "mp-momentum" "v" "" "" eqlib:evaluate`;
    expect(await str(speed)).toContain("\n# no formula gives v");
    const energy = `${speed} "\\nm=1.67262192595e-27[kg]" cat "mp-energy" "E" "" "" eqlib:evaluate`;
    // sqrt((p c)^2 + (m c^2)^2)
    const c = 299792458;
    const want = Math.hypot(1e-19 * c, 1.67262192595e-27 * c * c);
    expect(results(await str(energy))[0]! / want).toBeCloseTo(1, 9);
  });

  test.each(["rad", "deg", "grad"])(
    "a set with angles is solved with math.angle %s",
    async (angle) => {
      const text = await str(`"R=20[m], v0=20[m/s]" "projectile" "" eqlib:solve-set`, {
        "math.angle": angle,
      });
      const turn = angle === "rad" ? 1 : (angle === "deg" ? 180 : 200) / Math.PI;
      // sin(2 theta) = R g / v0^2
      const theta = Math.asin((20 * 9.80665) / 400) / 2;
      const got = [...text.matchAll(/theta = ([\d.]+)\[(\w+)\]/g)];
      expect(got.map((m) => m[2])).toEqual([angle, angle]);
      expect(Number(got[0]?.[1])).toBeCloseTo(theta * turn, 9);
      expect(Number(got[1]?.[1])).toBeCloseTo((Math.PI / 2 - theta) * turn, 9);
      const given = await str(`"theta=30[deg], v0=20[m/s]" "projectile" "" eqlib:solve-set`, {
        "math.angle": angle,
      });
      expect(Number(/H = ([\d.]+)/.exec(given)?.[1])).toBeCloseTo(100 / (2 * 9.80665), 9);
    },
  );

  test("a guess chooses the solution of a set that is searched", async () => {
    const at = async (guess: string): Promise<string> =>
      str(`"pt=2[bar], p=1[bar], Ma=0.5" "isentropic-flow" ${lit(guess)} eqlib:solve-set`);
    expect(await at("gamma=1.3")).toMatch(/gamma = [\d.]+\n/);
    expect(await at("gamma=1.3")).toContain("# found by a search");
  });
});

describe("units and defaults of the constants pack", () => {
  const h = 6.62607015e-34;
  const e = 1.602176634e-19;

  test("evaluate reads eV for a value and for the result", async () => {
    const energy = await str(`"f=5e14[Hz]" "wv-photon" "E" "eV" "" eqlib:evaluate`);
    expect(energy).toContain("[eV]");
    expect(results(energy)[0]).toBeCloseTo((h * 5e14) / e, 12);
    const f = await str(`"E=2[eV]" "wv-photon" "f" "" "" eqlib:evaluate`);
    expect(results(f)[0]! / ((2 * e) / h)).toBeCloseTo(1, 12);
  });

  test("a unit nothing defines is still refused", async () => {
    const r = await run(`"f=5[zz]" "wv-photon" "E" "" "" eqlib:evaluate`);
    expect(r.ok ? "ok" : r.error.message).toContain("unknown unit 'zz'");
  });

  test("the Wien constant has its default, and a given value overrides it", async () => {
    const got = await str(`"T=5772[K]" "th-wien" "lambda" "" "" eqlib:evaluate`);
    expect(results(got)[0]! / (2.897771955e-3 / 5772)).toBeCloseTo(1, 12);
    const given = await str(`"T=2[K], b=6[m*K]" "th-wien" "lambda" "" "" eqlib:evaluate`);
    expect(results(given)[0]).toBe(3);
  });

  test("the Rayleigh limit is 1.22 lambda / D", async () => {
    const got = await str(`"lambda=550[nm], D=0.1[m]" "op-rayleigh" "theta" "" "" eqlib:evaluate`);
    expect(results(got)[0]! / ((1.22 * 550e-9) / 0.1)).toBeCloseTo(1, 12);
  });
});
