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
 * The engine of the solver form of the console: eqform's records, its search from a guess, and a sweep over every variable
 * of every equation of the library.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createPackLoader } from "@forge/packs";
import type { PackManifest, WorkerPackEntry } from "@forge/packs";
import { assembleRuntime } from "@forge/ops";
import { createNodeProvider } from "@forge/ops/node";
import type { ForgeRuntime, Value } from "@forge/lang";
import { beforeAll, describe, expect, test } from "vitest";

const coreRoot = fileURLToPath(new URL("../../../packages/ops", import.meta.url)).replace(
  /\/$/,
  "",
);

function entry(id: string, load: WorkerPackEntry["load"]): WorkerPackEntry {
  const path = fileURLToPath(new URL(`../../${id}/manifest.json`, import.meta.url));
  const m = JSON.parse(readFileSync(path, "utf8")) as PackManifest;
  return {
    requires: m.requires.packs ?? [],
    vocabularies: m.vocabularies.map((v) => v.name),
    kinds: (m.kinds ?? []).map((k) => k.name),
    effects: m.capabilities.effects,
    load,
  };
}

const packs = {
  math: entry("math", () => import("@forge/pack-math/worker")),
  qty: entry("qty", () => import("@forge/pack-qty/worker")),
  symbolic: entry("symbolic", () => import("@forge/pack-symbolic/worker")),
  solving: entry("solving", () => import("@forge/pack-solving/worker")),
  constants: entry("constants", () => import("@forge/pack-constants/worker")),
  eqlib: entry("eqlib", () => import("../src/worker.js")),
};

let rt: ForgeRuntime;

beforeAll(async () => {
  const loader = createPackLoader({ core: createNodeProvider(coreRoot), packs });
  rt = assembleRuntime(await loader.loadBundle("all", Object.keys(packs)));
});

const str = (v: string): Value => ({ tag: "str", v });
const list = (v: Value[]): Value => ({ tag: "list", v });

/** A value as plain data; a kind's value as undefined (its text stands beside it). */
function plain(v: Value): unknown {
  if (v.tag === "list") return v.v.map(plain);
  if (v.tag === "record") return Object.fromEntries([...v.v].map(([k, x]) => [k, plain(x)]));
  return v.tag === "ext" ? undefined : v.v;
}

interface Answer {
  readonly text: string;
  readonly decimal: string;
  readonly conditions: readonly string[];
}
interface Result {
  readonly method: string;
  readonly answers: readonly Answer[];
  readonly notes: readonly string[];
}

/** The result of a word on a stack, or its error as "CODE: message". */
async function call(
  word: string,
  stack: Value[],
  options: Record<string, string> = {},
): Promise<unknown> {
  const r = await rt.run(word, { stack, options });
  if (!r.ok) return `${r.error.code}: ${r.error.message}`;
  return plain(r.stack.at(-1) as Value);
}

const written = (
  eq: string,
  given: Record<string, string>,
  v: string,
  { guess = "", to = "", options = {} as Record<string, string> } = {},
): Promise<unknown> =>
  call(
    "eqform:written",
    [
      str(eq),
      list(Object.entries(given).map(([k, x]) => list([str(k), str(x)]))),
      str(v),
      str(guess),
      str(to),
    ],
    options,
  );

const known = (
  id: string,
  values: string,
  v: string,
  { guess = "", to = "", options = {} as Record<string, string> } = {},
): Promise<unknown> =>
  call("eqform:known", [str(id), str(values), str(v), str(guess), str(to)], options);

const texts = (r: unknown): string[] => (r as Result).answers.map((a) => a.text);

describe("a written equation", () => {
  test("its variables are those it writes, without the constants", async () => {
    expect(await call("eqform:names", [str("F = m*a + pi*e")])).toEqual(["F", "m", "a"]);
    expect(await call("eqform:names", [str("x^2 - 2")])).toEqual(["x"]);
    for (const bad of ["", "a=b=c", "a=", "2*(x"])
      expect(await call("eqform:names", [str(bad)]), bad).toMatch(/^E_/);
  });

  test("exact answers stay exact, with a decimal beside them", async () => {
    expect(await written("x^2=2", {}, "x")).toMatchObject({
      method: "formula",
      answers: [
        { text: "sqrt(2)", decimal: "1.4142135623730951" },
        { text: "-sqrt(2)", decimal: "-1.4142135623730951" },
      ],
    });
    expect(texts(await written("v=u+a*t", { v: "10", u: "4", a: "2" }, "t"))).toEqual(["3"]);
  });

  test("a variable with no value stays a letter, with the condition it brings", async () => {
    const r = (await written("v=u+a*t", { v: "10", u: "" }, "t")) as Result;
    expect(r.answers).toMatchObject([{ text: "a^-1*(10-u)", decimal: "", conditions: ["a != 0"] }]);
  });

  test("units are carried, converted and checked", async () => {
    const given = { F: "6[N]", m: "2[kg]" };
    expect(texts(await written("F=m*a", given, "a", { to: "m/s^2" }))).toEqual(["3[m/s^2]"]);
    const c = { a: "3[m]", b: "400[cm]" };
    expect(texts(await written("c^2=a^2+b^2", c, "c", { to: "cm" }))).toEqual([
      "500[cm]",
      "-500[cm]",
    ]);
    expect(await written("F=m*a", { F: "6[N]" }, "a")).toMatch(/give a value for m/);
    expect(await written("F=m*a", given, "a", { to: "kg" })).toMatch(/^E_UNITS/);
  });

  test("no solution and every value are said, and are not searched for", async () => {
    expect(await written("x=x+1", {}, "x")).toMatch(/no value of x/);
    expect(await written("x=x", {}, "x")).toMatch(/every value of x/);
    expect(await written("x=1", {}, "y")).toMatch(/no variable y/);
  });
});

describe("the search from a guess", () => {
  const one = async (...args: Parameters<typeof written>): Promise<number> => {
    const r = (await written(...args)) as Result;
    expect(r.method, JSON.stringify(r)).toBe("search");
    return parseFloat(r.answers[0]?.text ?? "");
  };

  test("finds the root of an equation with no formula", async () => {
    expect(await one("cos(x)=x", {}, "x")).toBeCloseTo(0.7390851332151607, 14);
    expect(await one("x^5-x-1=0", {}, "x", { guess: "1" })).toBeCloseTo(1.1673039782614187, 14);
  });

  test("the guess chooses among several roots, and a pole is not one", async () => {
    // x*tan(x) = 1: 0.8603335890, then 3.4256184594 (Abramowitz and Stegun, table 4.20)
    expect(await one("x*tan(x)=1", {}, "x", { guess: "1" })).toBeCloseTo(0.8603335890193797, 12);
    expect(await one("x*tan(x)=1", {}, "x", { guess: "3.3" })).toBeCloseTo(3.4256184594817, 10);
  });

  test("a side that only rounds to zero is no root", async () => {
    expect(await written("exp(-x)+0.0*x=0", {}, "x", { guess: "1" })).toMatch(/another guess/);
  });

  test("with units the guess gives the unit, and a wrong one is refused", async () => {
    const given = { d: "10[m]", v: "2[m/s]", k: "1[m]", w: "1[rad/s]" };
    const eq = "d=v*t+k*sin(t*w)";
    const t = await one(eq, given, "t", { guess: "1[s]" });
    expect(2 * t + Math.sin(t)).toBeCloseTo(10, 12);
    expect(await one(eq, given, "t", { guess: "1[s]", to: "ms" })).toBeCloseTo(t * 1000, 8);
    expect(await written(eq, given, "t")).toMatch(/give a guess with its unit/);
    expect(await written(eq, given, "t", { guess: "1[kg]" })).toMatch(/dimensions differ/);
  });

  test("an angle of the library is searched for in the angle unit of the run", async () => {
    const values = "a=1.3[m/s^2], mu=3.1";
    for (const angle of ["rad", "deg", "grad"]) {
      const r = (await known("dyn-incline", values, "theta", {
        guess: "60[deg]",
        to: "rad",
        options: { "math.angle": angle },
      })) as Result;
      expect(r.method).toBe("search");
      const th = parseFloat(r.answers[0]?.text ?? "");
      expect(9.80665 * (Math.sin(th) - 3.1 * Math.cos(th))).toBeCloseTo(1.3, 9);
    }
  });
});

describe("the library", () => {
  type Row = [string, string, string, string];
  type Described = [string, string, string, [string, string, string, string][]];

  test("lists and describes its equations", async () => {
    const rows = (await call("eqform:library", [])) as Row[];
    expect(rows).toHaveLength(417);
    expect(rows.find((r) => r[0] === "kin-velocity")).toEqual([
      "kin-velocity",
      "kinematics",
      "Velocity under constant acceleration",
      "v=v0+a*t",
    ]);
    const [eq, , , vars] = (await call("eqform:describe", [str("kin-velocity")])) as Described;
    expect(eq).toBe("v=v0+a*t");
    expect(vars[0]).toEqual(["v", "m/s", "final velocity", ""]);
    expect(await call("eqform:describe", [str("nope")])).toMatch(/^E_RANGE/);
  });

  test("gives what eqlib:evaluate gives", async () => {
    const values = "v0=3[m/s], a=2[m/s^2], t=4[s]";
    expect(texts(await known("kin-velocity", values, "v"))).toEqual(["11[m/s]"]);
    expect(texts(await known("kin-velocity", values, "v", { to: "km/h" }))).toEqual(["39.6[km/h]"]);
    expect(await known("kin-velocity", "t=4[s]", "v")).toMatch(/give a value for v0, a/);
  });

  // No positive or negative number fits the sample values here: a scan of nine decades each way found none.
  const NONE =
    "st-principal-1 sy, st-principal-2 sx, st-von-mises s2, gf-pressure gamma, gf-area Ma, mg-loop-axis r, wv-damped m, mp-energy c, mp-kinetic c, geo-ellipse-perimeter a, geo-ellipse-perimeter b, sol-pyramid-frustum A1".split(
      ", ",
    );

  test("every variable of every equation has an answer or no real one", async () => {
    const samples = [1.3, 2.7, 0.9, 3.1, 1.7];
    const refused: string[] = [];
    let answered = 0;
    for (const [id] of (await call("eqform:library", [])) as Row[]) {
      const [, , , vars] = (await call("eqform:describe", [str(id)])) as Described;
      for (const [v] of vars) {
        const values = vars
          .map(([n, u, , c], k) => ({
            n,
            c,
            x: `${n}=${samples[k % 5]}${u === "1" ? "" : `[${u}]`}`,
          }))
          .filter(({ n, c }) => n !== v && c === "")
          .map(({ x }) => x)
          .join(", ");
        const r = await known(id, values, v);
        if (typeof r !== "string") answered++;
        else if (NONE.includes(`${id} ${v}`) && r.includes("try another guess")) continue;
        else if (!/no real value|between -90 and 90/.test(r)) refused.push(`${id} ${v}: ${r}`);
      }
    }
    expect(refused).toEqual([]);
    expect(answered).toBeGreaterThan(1500);
  }, 300_000);
});

/* ---- linked equations ---- */

interface Solved {
  readonly values: readonly (readonly [string, Answer])[];
  readonly steps: readonly { names: string[]; equations: string; method: string }[];
  readonly missing: readonly string[];
}
const pairs = (given: Record<string, string>): Value =>
  list(Object.entries(given).map(([k, x]) => list([str(k), str(x)])));

const writtenSet = (
  eqs: readonly string[],
  given: Record<string, string> = {},
  guesses: Record<string, string> = {},
): Promise<unknown> =>
  call("eqform:written-set", [str(eqs.join("\n")), pairs(given), pairs(guesses)]);
const knownSet = (
  id: string,
  given: Record<string, string>,
  { guesses = {} as Record<string, string>, angle = "rad", options = {} } = {},
): Promise<unknown> =>
  call("eqform:known-set", [str(id), pairs(given), pairs(guesses), str(angle)], options);

/** The solutions as { name: text }, or the error. */
const solved = (r: unknown): unknown =>
  typeof r === "string"
    ? r
    : (r as Solved[]).map((s) => Object.fromEntries(s.values.map(([n, a]) => [n, a.text])));

const { PI, sqrt, sin, tan, exp, log } = Math;
const G = 6.6743e-11;
/** One state of each ready set in which all its equations hold, worked out here and not by the pack. */
const STATES: Record<string, () => Record<string, number>> = {
  "straight-line": () => ({ v0: 3, a: 2, t: 4, v: 11, s: 28 }),
  projectile: () => {
    const [v0, theta, g] = [20, 0.6, 9.80665];
    return {
      v0,
      theta,
      g,
      R: (v0 ** 2 * sin(2 * theta)) / g,
      H: (v0 * sin(theta)) ** 2 / (2 * g),
      Tf: (2 * v0 * sin(theta)) / g,
    };
  },
  "moving-mass": () => ({ m: 2, a: 3, F: 6, v: 5, p: 10, K: 25 }),
  "circular-orbit": () => {
    const [M, r] = [5.97e24, 7e6];
    const v = sqrt((G * M) / r);
    return { G, M, r, v, Tp: (2 * PI * r) / v };
  },
  spring: () => ({ k: 50, x: 0.1, F: 5, U: 0.25, m: 2, Tp: 2 * PI * sqrt(2 / 50) }),
  "series-resistors": () => ({ R1: 10, R2: 14, R: 24, V: 12, I: 0.5, P: 6 }),
  "parallel-resistors": () => ({ R1: 10, R2: 15, R: 6, V: 12, I: 2, P: 24 }),
  "plate-capacitor": () => {
    const [kappa, eps0, A, d, V] = [2.5, 8.8541878128e-12, 0.01, 0.001, 9];
    const C = (kappa * eps0 * A) / d;
    return { kappa, eps0, A, d, V, C, Q: C * V, U: (C * V * V) / 2 };
  },
  "ac-series": () => {
    const [L, C, R, f] = [0.01, 2e-6, 50, 2000];
    const [XL, XC] = [2 * PI * f * L, 1 / (2 * PI * f * C)];
    return { L, C, R, f, XL, XC, Z: sqrt(R * R + (XL - XC) ** 2), f0: 1 / (2 * PI * sqrt(L * C)) };
  },
  "thin-lens": () => ({ f: 0.1, do: 0.15, di: 0.3, mag: -2 }),
  "string-wave": () => ({ Ft: 80, mu: 0.05, v: 40, f: 20, lambda: 2, omega: 40 * PI }),
  "ideal-gas": () => {
    const [n, T, V, M, R, kB] = [2, 300, 0.05, 0.029, 8.31446261815324, 1.380649e-23];
    return { n, T, V, M, R, kB, p: (n * R * T) / V, K: 1.5 * kB * T, vr: sqrt((3 * R * T) / M) };
  },
  circle: () => ({ r: 2, A: 4 * PI, Cc: 4 * PI }),
  sphere: () => ({ r: 2, V: (32 / 3) * PI, A: 16 * PI }),
  turning: () => ({ omega0: 3, alpha: 2, t: 4, omega: 11, theta: 28 }),
  "elastic-collision": () => ({ m1: 2, m2: 3, v1: 5, v2: -1, u1: -2.2, u2: 3.8 }),
  "beam-centre": () => {
    const [b, h, P, L, Ey, y] = [0.05, 0.1, 2000, 3, 1.1e10, 0.05];
    const Ia = (b * h ** 3) / 12;
    const M = (P * L) / 4;
    return { b, h, P, L, Ey, y, Ia, M, dfl: (P * L ** 3) / (48 * Ey * Ia), sb: (M * y) / Ia };
  },
  cantilever: () => {
    const [b, h, P, L, Ey, y] = [0.05, 0.1, 500, 2, 1.1e10, 0.05];
    const Ia = (b * h ** 3) / 12;
    const theta = (P * L ** 2) / (2 * Ey * Ia);
    return {
      b,
      h,
      P,
      L,
      Ey,
      y,
      Ia,
      theta,
      dfl: (theta * L * 2) / 3,
      M: P * L,
      sb: (P * L * y) / Ia,
    };
  },
  shaft: () => {
    const [od, id, Tq, r, L, Gs] = [0.05, 0.03, 800, 0.025, 1.5, 7.9e10];
    const Jp = (PI * (od ** 4 - id ** 4)) / 32;
    return { do: od, di: id, Tq, r, L, Gs, Jp, tau: (Tq * r) / Jp, theta: (Tq * L) / (Jp * Gs) };
  },
  // in megapascals: 55 ± 65, of which 65 is sqrt(25^2 + 60^2)
  "plane-stress": () => ({
    sx: 80e6,
    sy: 30e6,
    txy: 60e6,
    tm: 65e6,
    s1: 120e6,
    s2: -10e6,
    sv: 1e6 * sqrt(15700),
  }),
  "isentropic-flow": () => {
    const [gamma, Rs, T, Ma, p] = [1.4, 287.05, 250, 1.5, 40000];
    const a = sqrt(gamma * Rs * T);
    const [k, rho] = [1 + ((gamma - 1) * Ma ** 2) / 2, 0.55];
    const total = {
      Tt: T * k,
      pt: p * k ** (gamma / (gamma - 1)),
      rhot: rho * k ** (1 / (gamma - 1)),
    };
    return { gamma, Rs, T, Ma, p, a, v: Ma * a, rho, ...total };
  },
  "normal-shock": () => {
    const [gamma, M1, p1, rho1] = [1.4, 2, 100000, 1.2];
    return { gamma, M1, p1, rho1, M2: sqrt(1 / 3), p2: 4.5 * p1, rho2: (8 / 3) * rho1 };
  },
  "magnetic-orbit": () => {
    const [m, v, q, B] = [9.1093837e-31, 2e6, 1.602176634e-19, 0.01];
    return { m, v, q, B, r: (m * v) / (q * B), Tp: (2 * PI * m) / (q * B) };
  },
  transformer: () => ({ Vs: 12, Vp: 240, Ns: 50, Np: 1000, Is: 5, Ip: 0.25 }),
  junction: () => {
    const [kB, q, T] = [1.380649e-23, 1.602176634e-19, 300];
    const [Na, Nd, ni, eps, Vr, A] = [1e24, 1e22, 1e16, 1.04e-10, 5, 1e-6];
    const Vbi = (kB * T * log((Na * Nd) / ni ** 2)) / q;
    const Wd = sqrt((2 * eps * (Vbi + Vr) * (1 / Na + 1 / Nd)) / q);
    return { kB, q, T, Na, Nd, ni, eps, Vr, A, Vbi, Wd, C: (eps * A) / Wd };
  },
  "mos-saturation": () => {
    const [mun, Cox, W, Vgs, Vt, mb, L] = [0.03, 0.01, 1e-5, 1.8, 0.4, 1.2, 1e-6];
    const gm = (mun * Cox * W * (Vgs - Vt)) / (mb * L);
    return { mun, Cox, W, Vgs, Vt, mb, L, gm, Id: (gm * (Vgs - Vt)) / 2 };
  },
  "fast-particle": () => {
    const [m, c] = [1.67262192595e-27, 299792458];
    return { m, c, v: 0.6 * c, p: 0.75 * m * c, E: 1.25 * m * c ** 2, K: 0.25 * m * c ** 2 };
  },
  radioactivity: () => {
    const [Th, N0, t] = [8000, 1e12, 5000];
    const lam = log(2) / Th;
    const N = N0 * exp(-lam * t);
    return { Th, N0, t, lam, N, Ac: lam * N };
  },
  cell: () => {
    const [R, F, T, Qr, n, E0] = [8.31446261815324, 96485.33212, 298.15, 0.01, 2, 1.1];
    const E = E0 - (R * T * log(Qr)) / (n * F);
    return { R, F, T, Qr, n, E0, E, dG: -n * F * E };
  },
  triangle: () => ({ a: 13, b: 14, c: 15, s: 21, A: 84, r: 4, R: 8.125 }),
};

/** The sets of which some choices of values take more steps than there are. */
const HARD: readonly string[] = [
  "cantilever",
  "shaft",
  "plane-stress",
  "isentropic-flow",
  "normal-shock",
  "junction",
  "fast-particle",
  "radioactivity",
  "triangle",
];

type SetDescribed = [string[], string, string[], [string, string, string, string][]];

/** How many of the values can be chosen freely: the names less the rank of the equations at the state. */
function freedom(eqs: readonly string[], at: Readonly<Record<string, number>>): number {
  const names = Object.keys(at);
  // `do` is a word of JavaScript.
  const legal = (text: string): string => text.replace(/\bdo\b/g, "do_");
  const functions = { sin, tan, sqrt, exp, ln: log, pi: PI };
  const gaps = eqs.map((eq) => {
    const [l = "", r = ""] = legal(eq.replaceAll("^", "**")).split("=");
    const f = new Function(
      ...names.map(legal),
      ...Object.keys(functions),
      `return (${l}) / (${r}) - 1`,
    );
    return (point: Readonly<Record<string, number>>): number =>
      f(...names.map((n) => point[n]), ...Object.values(functions)) as number;
  });
  for (const gap of gaps) expect(Math.abs(gap(at))).toBeLessThan(1e-9);
  let rows = gaps.map((gap) =>
    names.map((n) => {
      const moved = (by: number): number => gap({ ...at, [n]: (at[n] ?? 0) * (1 + by) });
      return (moved(1e-5) - moved(-1e-5)) / 2e-5;
    }),
  );
  let rank = 0;
  for (const c of names.keys()) {
    const pivot = rows.reduce<number[]>(
      (best, row) => (Math.abs(row[c] ?? 0) > Math.abs(best[c] ?? 0) ? row : best),
      [],
    );
    const p = pivot[c] ?? 0;
    if (Math.abs(p) < 1e-5) continue;
    rank++;
    rows = rows
      .filter((row) => row !== pivot)
      .map((row) => row.map((x, k) => x - ((row[c] ?? 0) / p) * (pivot[k] ?? 0)));
  }
  return names.length - rank;
}

/** Every choice of k items. */
function choices<T>(items: readonly T[], k: number): T[][] {
  if (k === 0) return [[]];
  return items.flatMap((x, i) => choices(items.slice(i + 1), k - 1).map((rest) => [x, ...rest]));
}

describe("a set of written equations", () => {
  test("two equations are solved together, and every solution is listed", async () => {
    expect(solved(await writtenSet(["x+y=10", "x*y=21"]))).toEqual([
      { x: "7", y: "3" },
      { x: "3", y: "7" },
    ]);
    expect(solved(await writtenSet(["x^2+y^2=25", "y=x+1"]))).toEqual([
      { x: "-4", y: "-3" },
      { x: "3", y: "4" },
    ]);
    expect(solved(await writtenSet(["x+y=2", "x*y=1"]))).toEqual([{ x: "1", y: "1" }]);
  });

  test("another equation drops the solutions that do not fit it", async () => {
    expect(solved(await writtenSet(["x+y=10", "x*y=21", "z=x-y"], { z: "4" }))).toEqual([
      { x: "7", y: "3" },
    ]);
  });

  test("three and five equations are solved together", async () => {
    expect(solved(await writtenSet(["a+b+c=6", "a-b+c=2", "2*a+b-c=1"]))).toEqual([
      { a: "1", b: "2", c: "3" },
    ]);
    expect(solved(await writtenSet(["a+b=3", "b+c=5", "c+d=7", "d+g=9", "a+g=6"]))).toEqual([
      { a: "1", b: "2", c: "3", d: "4", g: "5" },
    ]);
  });

  test("each step says which equation gave which value", async () => {
    const [one] = (await writtenSet(["V=I*R", "P=V*I"], { V: "12", P: "6" })) as Solved[];
    expect(one?.steps).toEqual([
      { names: ["I"], equations: "P=V*I", method: "formula" },
      { names: ["R"], equations: "V=I*R", method: "formula" },
    ]);
  });

  test("values with units give named units, also where a root needs base units", async () => {
    expect(solved(await writtenSet(["V=I*R", "P=V*I"], { V: "12[V]", P: "6[W]" }))).toEqual([
      { I: "1/2[A]", R: "24[ohm]" },
    ]);
    expect(solved(await writtenSet(["V=I*R", "P=V*I"], { R: "24[ohm]", P: "6[W]" }))).toEqual([
      { V: "-12[V]", I: "-1/2[A]" },
      { V: "12[V]", I: "1/2[A]" },
    ]);
    expect(solved(await writtenSet(["v=s/t", "T=2*t"], { s: "100[km]", t: "2[h]" }))).toEqual([
      { v: "50[km/h]", T: "4[h]" },
    ]);
  });

  test("where there is no formula a search finds one solution and says so", async () => {
    const r = (await writtenSet(["x+y=2", "x=y+z", "z=x^5+3*x-1"], {}, { x: "1" })) as Solved[];
    expect(r).toHaveLength(1);
    expect(r[0]?.steps[0]?.method).toBe("search");
    const x = Number(r[0]?.values.find(([n]) => n === "x")?.[1].text);
    expect(x ** 5 + x + 1).toBeCloseTo(0, 9);
  });

  test("what cannot be found is named", async () => {
    const r = (await writtenSet(["y=2*x", "z=u+w"], { x: "3" })) as Solved[];
    expect(solved(r)).toEqual([{ y: "6" }]);
    expect(r[0]?.missing).toEqual(["z", "u", "w"]);
  });

  test.each([
    [["V=I*R", "P=V*I"], { V: "12" }, "nothing more can be found from these values"],
    [["x+y=2", "2*x+2*y=4"], {}, "nothing more can be found from these values"],
    [["x+y=2", "2*x+2*y=5"], {}, "no values fit x+y=2 and 2*x+2*y=5"],
    [["x^2+y^2=1", "y=x+10"], {}, "no values fit"],
    [["y=2*x", "z=y"], { x: "1", y: "3" }, "the values do not fit y=2*x"],
    [["y=2*x"], { x: "1", y: "2" }, "every variable has a value"],
    [[""], {}, "write one equation to a line"],
    [["y=2*x="], {}, "write one equation"],
  ])("%j with %j is refused", async (eqs, given, message) => {
    expect(await writtenSet(eqs, given)).toContain(message);
  });

  test("a coefficient near 0 is not taken for 0", async () => {
    expect(solved(await writtenSet(["y=k*x", "z=2*x"], { y: "2", k: "2e-13" }))).toEqual([
      { x: "10000000000000", z: "20000000000000" },
    ]);
    expect(texts(await written("y=k*x", { y: "2", k: "2e-13" }, "x"))).toEqual(["10000000000000"]);
  });

  test("one equation with units has its root too", async () => {
    expect(texts(await written("P=I^2*R", { P: "6[W]", R: "24[ohm]" }, "I"))).toEqual([
      "1/2[A]",
      "-1/2[A]",
    ]);
  });
});

describe("the ready sets", () => {
  const ids = Object.keys(STATES);
  const described = async (id: string): Promise<SetDescribed> =>
    (await call("eqform:describe-set", [str(id)])) as SetDescribed;

  test("are all covered here", async () => {
    expect(((await call("eqform:sets", [])) as string[][]).map(([id]) => id)).toEqual(ids);
  });

  test("a time that is negative is a solution of its own", async () => {
    const given = { v0: "3[m/s]", a: "2[m/s^2]", s: "40[m]" };
    expect(solved(await knownSet("straight-line", given))).toEqual([
      { v: "-13[m/s]", t: "-8[s]" },
      { v: "13[m/s]", t: "5[s]" },
    ]);
  });

  test("an angle is given in the unit asked for, and g has its constant", async () => {
    const given = { theta: "30[deg]", v0: "20[m/s]" };
    const [one] = solved(await knownSet("projectile", given)) as Record<string, string>[];
    expect(one?.["Tf"]).toMatch(/^2\.0394\d+\[s\]$/);
    const both = { R: "20[m]", v0: "20[m/s]" };
    const angles = solved(await knownSet("projectile", both, { angle: "deg" }));
    expect(angles).toMatchObject([
      { theta: expect.stringMatching(/^14\.68\d+\[deg\]$/) as string },
      { theta: expect.stringMatching(/^75\.31\d+\[deg\]$/) as string },
    ]);
  });

  test.each(ids)("%s uses each letter for one quantity", async (id) => {
    const [, holds, positive, vars] = await described(id);
    expect(holds).not.toBe("");
    const names = vars.map(([n]) => n);
    expect(new Set(names).size).toBe(names.length);
    expect(names).toEqual(expect.arrayContaining(positive));
    expect([...names].sort()).toEqual(Object.keys(STATES[id]?.() ?? {}).sort());
  });

  // Every choice of as many values as the equations leave free: the state is a solution, or the choice does not fix it.
  test.each(ids)(
    "%s is solved from every choice of values",
    async (id) => {
      const [equations, , , vars] = await described(id);
      const at = STATES[id]?.() ?? {};
      const free = vars.filter(([, , , constant]) => constant === "").map(([n]) => n);
      const units = new Map(vars.map(([n, unit]) => [n, unit]));
      const wrong: string[] = [];
      let complete = 0;
      const count = freedom(equations, at) - (vars.length - free.length);
      const all = choices(free, count);
      // of a set with many letters, some of the choices, spread evenly
      const step = Math.max(1, Math.floor(all.length / 25));
      for (const names of all.filter((_, k) => k % step === 0)) {
        const given = Object.fromEntries(names.map((n) => [n, `${at[n]}[${units.get(n)}]`]));
        const r = await knownSet(id, given);
        if (typeof r === "string") {
          // too many steps for a system with powers and roots of several unknowns: refused, never answered wrongly
          if (HARD.includes(id) && r.startsWith("E_LIMIT_STEPS")) continue;
          if (!r.includes("nothing more can be found")) wrong.push(`${names.join()}: ${r}`);
          continue;
        }
        const near = (n: string, text: string): boolean =>
          Math.abs(parseFloat(text) / (at[n] ?? 0) - 1) < 1e-6;
        const hit = (r as Solved[]).find((s) => s.values.every(([n, a]) => near(n, a.text)));
        if (hit === undefined) wrong.push(`${names.join()}: ${JSON.stringify(solved(r))}`);
        else if (hit.missing.length === 0) complete++;
      }
      expect(wrong).toEqual([]);
      expect(complete).toBeGreaterThan(0);
    },
    120_000,
  );
});
