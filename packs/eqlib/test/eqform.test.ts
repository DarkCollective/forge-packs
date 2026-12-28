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
    for (const angle of ["rad", "deg"]) {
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
    expect(rows).toHaveLength(100);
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
        else if (!/no real value|between -90 and 90/.test(r)) refused.push(`${id} ${v}: ${r}`);
      }
    }
    expect(refused).toEqual([]);
    expect(answered).toBeGreaterThan(340);
  }, 60_000);
});
