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
 * Property, degenerate-case and limit tests of the solving pack. Randomness is seeded, so a failure repeats. Roots are
 * checked here against values the test chose or with arithmetic of its own, not by the pack's own substitution.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createPackLoader } from "@forge/packs";
import type { PackManifest, WorkerPackEntry } from "@forge/packs";
import { assembleRuntime, buildCatalogue } from "@forge/ops";
import { createNodeProvider } from "@forge/ops/node";
import { extText, valueHelpers } from "@forge/lang";
import { compileRecipe } from "@forge/recipe";
import type { ForgeRuntime, Limits, RunResult, Value } from "@forge/lang";
import { UNTRUSTED_LIMITS } from "@forge/worker";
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

let rt: ForgeRuntime;

/** A runtime of its own: the pipeline tests load compiled text into one. */
async function loadRuntime(): Promise<ForgeRuntime> {
  const loader = createPackLoader({
    core: createNodeProvider(here("../../../packages/ops").replace(/\/$/, "")),
    packs: {
      math: entry(manifest("math"), () => import("@forge/pack-math/worker")),
      qty: entry(manifest("qty"), () => import("@forge/pack-qty/worker")),
      symbolic: entry(manifest("symbolic"), () => import("@forge/pack-symbolic/worker")),
      solving: entry(manifest("solving"), () => import("../src/worker.js")),
    },
  });
  return assembleRuntime(await loader.loadBundle("all", ["math", "qty", "symbolic", "solving"]));
}

beforeAll(async () => {
  rt = await loadRuntime();
}, 60_000);

/** mulberry32: a seeded generator of integers in [lo, hi]. */
function rng(seed: number): (lo: number, hi: number) => number {
  let s = seed >>> 0;
  return (lo, hi) => {
    s = (s + 0x6d2b79f5) >>> 0;
    let t = Math.imul(s ^ (s >>> 15), s | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return lo + Math.floor((((t ^ (t >>> 14)) >>> 0) / 4294967296) * (hi - lo + 1));
  };
}

interface Opts {
  options?: Record<string, string>;
  limits?: Partial<Limits>;
}

const lit = (s: string | number): string => (typeof s === "number" ? String(s) : JSON.stringify(s));

function run(op: string, args: (string | number)[], o: Opts = {}): Promise<RunResult> {
  return rt.run(`${args.map(lit).join(" ")} solving:${op}`, {
    ...(o.options ? { options: o.options } : {}),
    ...(o.limits ? { limits: o.limits } : {}),
  });
}

async function text(op: string, args: (string | number)[], o: Opts = {}): Promise<string> {
  const r = await run(op, args, o);
  if (!r.ok) throw new Error(`${r.error.code}: ${r.error.message}`);
  return (r.stack[0] as Value & { v: string }).v;
}

async function code(op: string, args: (string | number)[], o: Opts = {}): Promise<string> {
  const r = await run(op, args, o);
  return r.ok ? "ok" : r.error.code;
}

const gcd = (a: number, b: number): number => (b === 0 ? Math.abs(a) : gcd(b, a % b));
const fraction = (p: number, q: number): string => {
  const g = gcd(p, q) * Math.sign(q);
  return q / g === 1 ? String(p / g) : `${p / g}/${q / g}`;
};

/** A polynomial with chosen rational roots and multiplicities, and the lines the op must give. */
function known(r: (lo: number, hi: number) => number): { poly: string; lines: string[] } {
  const roots = new Map<string, { p: number; q: number; m: number }>();
  let degree = 0;
  const count = r(1, 3);
  while (roots.size < count && degree < 6) {
    const p = r(-9, 9);
    const q = r(1, 4);
    const m = r(1, Math.min(3, 6 - degree));
    const key = fraction(p, q);
    if (!roots.has(key)) {
      roots.set(key, { p, q, m });
      degree += m;
    }
  }
  const scale = r(1, 5) * (r(0, 1) === 0 ? 1 : -1);
  const factors = [...roots.values()].map((x) => `(${x.q}*x-(${x.p}))^${x.m}`);
  const lines = [...roots].map(
    ([key, x]) => `x = ${key}${x.m > 1 ? ` (multiplicity ${x.m})` : ""}`,
  );
  return { poly: `${scale}*${factors.join("*")}`, lines };
}

describe("polynomials with known rational roots", () => {
  test("are solved back exactly, with their multiplicities (seed 11)", async () => {
    const r = rng(11);
    for (let i = 0; i < 40; i++) {
      const { poly, lines } = known(r);
      const got = (await text("polynomial", [poly, "x"])).split("\n");
      expect(got.sort(), poly).toEqual(lines.sort());
    }
  }, 60_000);

  test("keep an irrational pair and its multiplicity beside them (seed 12)", async () => {
    const r = rng(12);
    for (let i = 0; i < 8; i++) {
      const k = [2, 3, 5, 7][r(0, 3)] as number;
      const m = r(1, 2);
      const a = r(-5, 5);
      const got = await text("polynomial", [`(x^2-${k})^${m}*(x-(${a}))`, "x"]);
      const times = m > 1 ? ` (multiplicity ${m})` : "";
      expect(got.split("\n").sort()).toEqual(
        [`x = ${a}`, `x = -sqrt(${k})${times}`, `x = sqrt(${k})${times}`].sort(),
      );
    }
  }, 60_000);
});

/** An exact fraction of the test's own, in lowest terms with a positive denominator. */
interface Q {
  n: bigint;
  d: bigint;
}
const q = (n: bigint, d = 1n): Q => {
  if (d === 0n) throw new Error("division by zero");
  let [a, b] = [n < 0n ? -n : n, d < 0n ? -d : d];
  while (b !== 0n) [a, b] = [b, a % b];
  const g = d < 0n ? -a : a;
  return { n: n / g, d: d / g };
};
const show = (x: Q): string => (x.d === 1n ? String(x.n) : `${x.n}/${x.d}`);
const read = (t: string): Q => {
  const [n, d] = t.split("/");
  return q(BigInt(n as string), BigInt(d ?? "1"));
};

/** The value of an expression of numbers, x, + - * / ^ and brackets at x, with the test's own arithmetic. */
function exact(text: string, x: Q): Q {
  const tokens = text.match(/\d+|[x+\-*/^()]/g) ?? [];
  let at = 0;
  const take = (t: string): boolean => tokens[at] === t && ++at > 0;
  const atom = (): Q => {
    if (take("(")) {
      const v = sum();
      take(")");
      return v;
    }
    const t = tokens[at++] as string;
    return t === "x" ? x : q(BigInt(t));
  };
  const power = (): Q => {
    const base = atom();
    if (!take("^")) return base;
    const k = BigInt(tokens[at++] as string);
    return q(base.n ** k, base.d ** k);
  };
  const unary = (): Q => {
    if (!take("-")) return power();
    const v = unary();
    return q(-v.n, v.d);
  };
  const product = (): Q => {
    let v = unary();
    for (;;) {
      if (take("*")) {
        const w = unary();
        v = q(v.n * w.n, v.d * w.d);
      } else if (take("/")) {
        const w = unary();
        v = q(v.n * w.d, v.d * w.n);
      } else return v;
    }
  };
  const sum = (): Q => {
    let v = product();
    for (;;) {
      const minus = tokens[at] === "-";
      if (!take("+") && !take("-")) return v;
      const w = product();
      v = q(v.n * w.d + (minus ? -w.n : w.n) * v.d, v.d * w.d);
    }
  };
  return sum();
}

/**
 * A rational equation with chosen roots of its numerator and chosen poles; a root may be a pole, and is then none.
 * `valid` maps each true solution to its multiplicity. The equation is written in one of four shapes.
 */
function rational(r: (lo: number, hi: number) => number):
  | {
      equation: string;
      valid: Map<string, number>;
      candidates: number;
    }
  | undefined {
  const value = (): Q => q(BigInt(r(-6, 6)), BigInt(r(1, 3)));
  const factor = (v: Q): string => `(${v.d}*x-(${v.n}))`;
  const poles = [value()];
  const other = value();
  if (show(other) !== show(poles[0] as Q)) poles.push(other);
  const shape = r(0, 3);
  const roots = new Map<string, { v: Q; m: number }>();
  const count = shape === 3 ? 1 : shape === 2 ? 2 : r(1, 3);
  for (let i = 0; i < count; i++) {
    const v = r(0, 3) === 0 ? (poles[r(0, poles.length - 1)] as Q) : value();
    const m = shape < 2 && r(0, 4) === 0 ? 2 : 1;
    const had = roots.get(show(v));
    roots.set(show(v), { v, m: (had?.m ?? 0) + m });
  }
  const top = [...roots.values()].map((x) => `${factor(x.v)}^${x.m}`).join("*");
  const [a, b] = [poles[0] as Q, (poles[1] ?? poles[0]) as Q];
  let equation: string;
  if (shape === 0) {
    equation = `${top}/(${poles.map(factor).join("*")}) = 0`;
  } else if (shape === 1) {
    poles.length = 1;
    const k = r(-5, 5);
    equation = `(${top}+(${k})*x)/${factor(a)} = (${k})*x/${factor(a)}`;
  } else if (shape === 2) {
    // (x-s)(x-t)/(x-a) = x + (a-s-t) + (a-s)(a-t)/(x-a)
    const [s, t] = [...roots.values()].flatMap((x) => Array<Q>(x.m).fill(x.v)) as [Q, Q];
    const minus = (u: Q, v: Q): Q => q(u.n * v.d - v.n * u.d, u.d * v.d);
    const c = minus(minus(a, s), t);
    const u = minus(a, s);
    const w = minus(a, t);
    const k = q(u.n * w.n, u.d * w.d);
    if (k.n === 0n) return undefined;
    equation = `x+(${show(c)}) = -(${show(k)})/(x-(${show(a)}))`;
    poles.length = 1;
  } else {
    // (x-s)/((x-a)(x-b)) = (a-s)/(a-b)/(x-a) + (b-s)/(b-a)/(x-b)
    const s = [...roots.values()][0]?.v as Q;
    if (poles.length < 2 || show(s) === show(a) || show(s) === show(b)) return undefined;
    const part = (u: Q, v: Q): Q =>
      q((u.n * s.d - s.n * u.d) * u.d * v.d, u.d * s.d * (u.n * v.d - v.n * u.d));
    equation = `(${show(part(a, b))})/(x-(${show(a)})) = -(${show(part(b, a))})/(x-(${show(b)}))`;
  }
  const bad = new Set(poles.map(show));
  const valid = new Map([...roots].filter(([k]) => !bad.has(k)).map(([k, x]) => [k, x.m]));
  return { equation, valid, candidates: roots.size };
}

describe("rational equations with chosen roots and poles", () => {
  test("give every solution and no pole (seed 51)", async () => {
    const r = rng(51);
    let done = 0;
    let excluded = 0;
    let none = 0;
    while (done < 320) {
      const made = rational(r);
      if (made === undefined) continue;
      done++;
      const { equation, valid, candidates } = made;
      const out = await text("isolate", [equation, "x"]);
      excluded += candidates - valid.size;
      if (valid.size === 0) {
        none++;
        expect(out, equation).toMatch(/^no solution: /);
        continue;
      }
      const got = new Map<string, number>();
      for (const line of out.split("\n")) {
        if (line.startsWith("rejected ")) continue;
        const m = /^x = (-?\d+(?:\/\d+)?)(?: \(multiplicity (\d+)\))?$/.exec(line);
        expect(m, `${equation}: ${line}`).not.toBeNull();
        got.set((m as RegExpExecArray)[1] as string, Number((m as RegExpExecArray)[2] ?? 1));
      }
      expect(got, equation).toEqual(valid);
      const [left, right] = equation.split("=") as [string, string];
      for (const x of got.keys()) {
        expect(exact(left, read(x)), `${equation} at ${x}`).toEqual(exact(right, read(x)));
      }
    }
    // the generator does make poles among the roots, and equations with nothing left
    expect(excluded).toBeGreaterThan(30);
    expect(none).toBeGreaterThan(5);
  }, 60_000);
});

/** The value of `side` of an equation with the letters bound, as a complex number. */
async function evaluate(side: string, env: Record<string, string>): Promise<[number, number]> {
  const binds = Object.entries(env)
    .map(([k, v]) => `{ ${lit(k)} ${lit(v)} sym:parse { } >record sym:eval }`)
    .join(" ");
  const r = await rt.run(`${lit(side)} sym:parse { ${binds} } >record sym:eval math:>num`);
  if (!r.ok) throw new Error(`${r.error.code}: ${r.error.message} in ${side}`);
  const v = r.stack[0] as Value;
  if (v.tag === "int" || v.tag === "num") return [Number(v.v), 0];
  if (v.tag !== "ext") throw new Error(`not a number: ${side}`);
  const t = extText(v.kind, v.v);
  const m = /^(.*?)([+-](?:[\d.]+(?:e[+-]?\d+)?)?)i$/.exec(t);
  if (m === null) return [0, Number(t.replace(/i$/, "").replace(/^([+-]?)$/, "$11"))];
  return [Number(m[1]), Number((m[2] as string).replace(/^([+-])$/, "$11"))];
}

describe("isolate, checked by substitution at random values of the other letters", () => {
  const equations = [
    "a*x+b=c",
    "a*(x-b)=c*x+d",
    "a/(x-b)=c",
    "(x-a)^2=b",
    "(x+a)^3=b",
    "x^4-a=b",
    "x^-2=a",
    "sqrt(x+a)=b",
    "exp(2*x)=a",
    "ln(x-a)=b/10",
    "a^x=b",
    "sin(x/a)=b/10",
    "cos(x)+a=b",
    "tan(x)*a=b",
    "a*x^2+b*x+c=d",
    "x/(x-a)=b",
    "(x+a+b)/(x+b)=-c",
    "a/x+x=b",
    "1/(x-a)+1/(x+b)=c",
    "(x^2-a^2)/(x-a)=-b",
    "1/(a*x)+1/x=b",
  ];
  test.each(equations)("%s", async (equation) => {
    const r = rng(equation.length * 97);
    const out = await text("isolate", [equation, "x"]);
    const solutions = out
      .split("\n")
      .filter((l) => l.startsWith("x = "))
      .map((l) => l.slice(4).split("  if ")[0] as string);
    expect(solutions.length).toBeGreaterThan(0);
    const [lhs, rhs] = equation.split("=") as [string, string];
    for (let i = 0; i < 3; i++) {
      // positive values keep every range condition (sqrt, ln) true
      const env = Object.fromEntries(
        ["a", "b", "c", "d"].map((k) => [k, `${r(2, 9)}/${[1, 2, 4][r(0, 2)] as number}`]),
      );
      if (env["a"] === env["c"]) env["c"] = "23/2";
      for (const solution of solutions) {
        const x = await evaluate(solution, env);
        const at = { ...env, x: `${x[0]}+(${x[1]})*i` };
        const l = await evaluate(lhs, at);
        const rr = await evaluate(rhs, at);
        const size = Math.max(1, Math.hypot(...l), Math.hypot(...rr));
        expect(Math.hypot(l[0] - rr[0], l[1] - rr[1]) / size, solution).toBeLessThan(1e-7);
      }
    }
  });
});

type C = [number, number];
const mul = (a: C, b: C): C => [a[0] * b[0] - a[1] * b[1], a[0] * b[1] + a[1] * b[0]];
const parseRoot = (line: string): C => {
  const t = line.replace("x ~= ", "").replace(/\*i$/, "i");
  const m = /^(-?[\d.]+(?:e[+-]?\d+)?)([+-][\d.]+(?:e[+-]?\d+)?)i$/.exec(t);
  return m === null ? [Number(t), 0] : [Number(m[1]), Number(m[2])];
};

describe("Durand-Kerner", () => {
  test("gives every root with a small residual (seed 21)", async () => {
    const r = rng(21);
    for (let i = 0; i < 15; i++) {
      const degree = r(2, 9);
      const c = Array.from({ length: degree + 1 }, () => r(-20, 20));
      c[degree] = r(1, 9);
      const poly = c.map((a, k) => `(${a})*x^${k}`).join("+");
      const roots = (await text("roots", [poly, "x", 500])).split("\n").map(parseRoot);
      expect(roots.length, poly).toBe(degree);
      for (const z of roots) {
        let p: C = [0, 0];
        let scale = 0;
        for (let k = degree; k >= 0; k--) {
          const t = mul(p, z);
          p = [t[0] + (c[k] as number), t[1]];
          scale = scale * Math.hypot(...z) + Math.abs(c[k] as number);
        }
        expect(Math.hypot(...p), poly).toBeLessThanOrEqual(1e-10 * scale);
      }
      // the sum of the roots is -c[n-1]/c[n], so none is found twice in place of another
      const sum = roots.reduce((s, z) => s + z[0], 0);
      expect(sum).toBeCloseTo(-(c[degree - 1] as number) / (c[degree] as number), 6);
    }
  }, 60_000);

  test("fails rather than give unconverged roots", async () => {
    expect(await code("roots", ["x^5-x-1", "x", 1])).toBe("E_RANGE");
    expect(await code("roots", ["(x-1)^6", "x", 500])).toBe("E_RANGE");
  });
});

describe("tiny decimals", () => {
  test.each([
    ["y=3e-13*x", "x ~= 3333333333333.3335*y"],
    ["2.0=3e-13/x", "x ~= 1.5e-13"],
    ["y=6.6e-34*x/3e8", "x ~= 4.5454545454545454e+41*y"],
    ["y=3e-13*k*x", "x ~= y*(3e-13*k)^-1  if k != 0"],
  ])("a coefficient that is written is not 0: %s", async (equation, expected) => {
    expect(await text("isolate", [equation, "x"])).toBe(expected);
  });

  test.each(["y=(0.1+0.2-0.3)*x", "y=x/(0.3-0.1-0.2)"])(
    "what rounding leaves of a sum is 0: %s",
    async (equation) => {
      expect(await text("isolate", [equation, "x"])).not.toMatch(/x (~)?= /);
    },
  );
});

describe("degenerate cases", () => {
  const cases: [string, string, string][] = [
    ["isolate", "0=0", "every x is a solution"],
    ["isolate", "0=1", "no solution: the two sides differ by -1 for every x"],
    ["isolate", "a*x-a*x=1", "no solution: the two sides differ by -1 for every x"],
    ["isolate", "x-x=0", "every x is a solution"],
    ["isolate", "x/x=1", "every x is a solution  if x != 0"],
    ["isolate", "x^2/x=0", "no solution: the denominator x is zero"],
    ["polynomial", "0", "every x is a solution"],
    ["polynomial", "x=x+1", "no solution: the two sides differ by -1 for every x"],
    ["roots", "7", "no solution: the two sides differ by 7 for every x"],
    ["polynomial", "x^4", "x = 0 (multiplicity 4)"],
    ["isolate", "1/(x-1)=1/(x-1)", "every x is a solution  if -1+x != 0"],
    ["isolate", "1/x=1/(x+1)", "no solution: with the denominators cleared it says 1 = 0"],
    ["isolate", "(x^2-1)/(x-1)=2", "no solution: the denominator (-1+x) is zero"],
    [
      "isolate",
      "(a-b)*x/(x-a-b)=(a^2-b^2)/(x-a-b)",
      "no solution: the denominator (x-a-b) is zero",
    ],
    ["isolate", "x^3/(x-1)=0", "x = 0 (multiplicity 3)"],
    ["isolate", "x^3/(x-a)=0", "x = 0 (multiplicity 3)  if a != 0"],
    [
      "isolate",
      "(x^2-2)/(x-sqrt(2))=0",
      "x = -sqrt(2)\nrejected branch sqrt(2): the denominator (x-sqrt(2)) is zero",
    ],
    ["isolate", "1/x+x=2.0", "x ~= 1.0 (multiplicity 2)"],
  ];
  test.each(cases)("%s of %s", async (op, equation, expected) => {
    expect(await text(op, [equation, "x", ...(op === "roots" ? [500] : [])])).toBe(expected);
  });

  test("what is not a rational equation is refused as before", async () => {
    for (const e of ["sin(x)/x+x=1", "x+1/sqrt(x)=2", "x^(1/2)+1/x=2", "x^-33+x=1", "1/x^2+x=3"]) {
      expect(await code("isolate", [e, "x"]), e).toBe("E_RANGE");
    }
    for (const op of ["polynomial", "quadratic", "roots"]) {
      const r = await run(op, ["x+1/x=2", "x", ...(op === "roots" ? [500] : [])]);
      expect(r.ok ? "ok" : r.error.message, op).toContain("use solving:isolate");
    }
  });

  test("a numerator with no exact roots advises what works on the equation as typed", async () => {
    const equation = "1/x^2+x=3";
    const r = await run("isolate", [equation, "x"]);
    const message = r.ok ? "ok" : r.error.message;
    expect(message).toContain(
      'set the option "Exact or approximate" (math.mode) to approx for decimals',
    );
    expect(message).toContain("solving:roots takes that factor, but not this equation");
    expect(message).not.toContain("use solving:roots");
    // following it gives the three roots of x^3 - 3x^2 + 1
    const out = await text("isolate", [equation, "x"], { options: { "math.mode": "approx" } });
    const found = out.split("\n").map((l) => Number(l.replace("x ~= ", "")));
    expect(found.length, out).toBe(3);
    for (const x of found) expect(1 / x ** 2 + x, out).toBeCloseTo(3, 9);
    // a polynomial keeps its own advice
    const plain = await run("polynomial", ["x^5-x-1", "x"]);
    expect(plain.ok ? "ok" : plain.error.message).toContain("to approx, or use solving:roots");
  });

  test("no variable where one is needed", async () => {
    expect(await code("isolate", ["a=1", "x"])).toBe("E_RANGE");
    expect(await code("root", ["5", "0", "1", "x", 200])).toBe("E_RANGE");
    expect(await code("linear", ["1=1", ""])).toBe("E_RANGE");
  });

  test("a failed principal branch of a periodic function is not called no solution", async () => {
    // asin(-1/2) is negative, so it is no square root; the other periods are still named
    const out = await text("isolate", ["sin(sqrt(x))=-1/2", "x"]);
    expect(out).toContain("x = (7/6*pi)^2");
    expect(out).toContain(
      "rejected branch asin(-1/2)^2: it needs principal_sqrt(asin(-1/2)), which is false",
    );
    expect(out).toContain("sqrt(x) = asin(-1/2) + 2*pi*k");
  });

  test("no periods are claimed when an outer condition already fails", async () => {
    expect(await text("isolate", ["sqrt(sin(x))=-2", "x"])).toBe(
      "no solution: it needs principal_sqrt(-2), which is false",
    );
  });
});

describe("options of the run", () => {
  test("approx gives decimals where the exact mode refuses (MD10)", async () => {
    const approx = { options: { "math.mode": "approx" } };
    expect(await code("polynomial", ["x^5-x-1", "x"])).toBe("E_RANGE");
    expect(await text("polynomial", ["x^5-x-1", "x"], approx)).toContain("x ~= 1.167303978261418");
    expect(await text("quadratic", ["x^2-2", "x"], approx)).toContain("x ~= 1.41421356237");
    expect(await text("isolate", ["2*x=1", "x"], approx)).toBe("x = 1/2");
    // a rational equation whose numerator, x^5 - x - 1, has no exact roots
    const quintic = "x^5/(x-1)=(x+1)/(x-1)";
    expect(await code("isolate", [quintic, "x"])).toBe("E_RANGE");
    const found = (await text("isolate", [quintic, "x"], approx)).split("\n");
    expect(found.length).toBe(5);
    expect(found).toContain("x ~= 1.1673039782614187");
  });
});

const degrees = { "math.angle": "deg" };
const numbers = (out: string): number[] =>
  out
    .split("\n")
    .filter((l) => l.startsWith("x "))
    .map((l) => Number(l.replace(/^x ~?= /, "")));
const close = (got: number[], want: number[], label: string): void => {
  expect(got.length, `${label}: ${got.join(" ")}`).toBe(want.length);
  got.forEach((g, i) => expect(g, label).toBeCloseTo(want[i] as number, 9));
};

describe("trigonometric equations in degrees", () => {
  const deg = (x: number): number => (x * 180) / Math.PI;

  test("exact angles, with their periods", async () => {
    const out = await text("isolate", ["sin(x)=1/2", "x"], { options: degrees });
    expect(out.split("\n")).toEqual([
      "x = 30",
      "x = 150",
      "for every integer k, x = asin(1/2) + 360*k is also a solution (not listed)",
      "for every integer k, x = 180-asin(1/2) + 360*k is also a solution (not listed)",
    ]);
  });

  test.each<Record<string, string>>([{}, { "math.mode": "approx" }])(
    "decimals, with options %o (seed 41)",
    async (mode) => {
      const r = rng(41);
      const options: Record<string, string> = { ...degrees, ...mode };
      for (let i = 0; i < 4; i++) {
        const v = r(1, 9) / 10;
        const sine = await text("isolate", [`sin(x)=${v}`, "x"], { options });
        close(numbers(sine), [deg(Math.asin(v)), 180 - deg(Math.asin(v))], sine);
        expect(sine).toContain(`x = asin(${v}) + 360*k is also a solution`);
        const cosine = await text("isolate", [`cos(x)=${v}`, "x"], { options });
        close(numbers(cosine), [deg(Math.acos(v)), -deg(Math.acos(v))], cosine);
        expect(cosine).toContain(`x = -acos(${v}) + 360*k is also a solution`);
        const tangent = await text("isolate", [`tan(x)=${v}`, "x"], { options });
        close(numbers(tangent), [deg(Math.atan(v))], tangent);
        expect(tangent).toContain(`x = atan(${v}) + 180*k is also a solution`);
      }
    },
    60_000,
  );

  test("gradians are like degrees, with 200 for 180", async () => {
    const options = { "math.angle": "grad" };
    const out = await text("isolate", ["sin(x)=1/2", "x"], { options });
    expect(out.split("\n")).toEqual([
      "x = 100/3",
      "x = 500/3",
      "for every integer k, x = asin(1/2) + 400*k is also a solution (not listed)",
      "for every integer k, x = 200-asin(1/2) + 400*k is also a solution (not listed)",
    ]);
    const tangent = await text("isolate", ["tan(x)=0.3", "x"], { options });
    close(numbers(tangent), [(Math.atan(0.3) * 200) / Math.PI], tangent);
    expect(tangent).toContain("+ 200*k");
    const pi = await text("isolate", ["sin(pi*x)=1/2", "x"], { options });
    expect(pi.split("\n").slice(0, 2)).toEqual(["x = 1/6", "x = 5/6"]);
    expect(await code("isolate", ["asin(x)=pi/6", "x"], { options })).toBe("E_RANGE");
  });

  test("an argument written with pi is in radians", async () => {
    const out = await text("isolate", ["sin(pi*x)=1/2", "x"], { options: degrees });
    expect(out.split("\n").slice(0, 2)).toEqual(["x = 1/6", "x = 5/6"]);
    expect(out).toContain("+ 2*pi*k");
    expect(await code("isolate", ["asin(x)=pi/6", "x"], { options: degrees })).toBe("E_RANGE");
  });

  test("the numeric root of a trigonometric equation", async () => {
    const root = async (e: string, lo: string, hi: string): Promise<number> =>
      numbers(await text("root", [e, lo, hi, "x", 200], { options: degrees }))[0] as number;
    expect(await root("sin(x)=0.5", "0", "90")).toBeCloseTo(30, 9);
    expect(await root("tan(x)=2.5", "0", "80")).toBeCloseTo(deg(Math.atan(2.5)), 9);
    expect(await root("sin(pi*x)=0.5", "0", "0.5")).toBeCloseTo(1 / 6, 9);
    const x = await root("cos(x)=x", "0", "2");
    expect(Math.cos((x * Math.PI) / 180)).toBeCloseTo(x, 12);
  });
});

/** Every line of a polynomial answer as a complex number. */
async function values(out: string): Promise<C[]> {
  const found: C[] = [];
  for (const line of out.split("\n"))
    found.push(await evaluate(line.slice(4).split(" (multiplicity")[0] as string, {}));
  return found;
}

/** Each wanted root is found once. */
function matches(got: C[], want: C[], label: string): void {
  expect(got.length, label).toBe(want.length);
  const left = [...got];
  for (const w of want) {
    const at = left.findIndex((z) => Math.hypot(z[0] - w[0], z[1] - w[1]) < 1e-7);
    expect(at, `${label}: no root ${w.join(", ")}`).toBeGreaterThanOrEqual(0);
    left.splice(at, 1);
  }
}

/** The roots of x^2 + b x + c. */
const pair = (b: number, c: number): C[] => {
  const d = b * b - 4 * c;
  const s = Math.sqrt(Math.abs(d));
  return d >= 0
    ? [
        [(-b - s) / 2, 0],
        [(-b + s) / 2, 0],
      ]
    : [
        [-b / 2, -s / 2],
        [-b / 2, s / 2],
      ];
};
const irreducible = (b: number, c: number): boolean => {
  const d = b * b - 4 * c;
  return d < 0 || !Number.isInteger(Math.sqrt(d));
};

describe("factors with no rational root", () => {
  test("two rational quadratics are found in their product (seed 51)", async () => {
    const r = rng(51);
    let done = 0;
    while (done < 20) {
      const [b, c, d, e] = [r(-6, 6), r(-9, 9), r(-6, 6), r(-9, 9)] as const;
      if (!irreducible(b, c) || !irreducible(d, e) || (b === d && c === e)) continue;
      done++;
      const poly = `(x^2+(${b})*x+(${c}))*(x^2+(${d})*x+(${e}))`;
      const out = await text("polynomial", [poly, "x"]);
      matches(await values(out), [...pair(b, c), ...pair(d, e)], poly);
    }
  }, 120_000);

  test("a polynomial in x^k gives every k-th root (seed 52)", async () => {
    const r = rng(52);
    const roots = (y: C, k: number): C[] => {
      const m = Math.hypot(...y) ** (1 / k);
      const th = Math.atan2(y[1], y[0]) / k;
      return Array.from({ length: k }, (_, j) => {
        const a = th + (2 * Math.PI * j) / k;
        return [m * Math.cos(a), m * Math.sin(a)];
      });
    };
    let done = 0;
    while (done < 10) {
      const k = r(2, 6);
      const [b, c] = [r(-5, 5), r(-9, 9)] as const;
      if (c === 0 || !irreducible(b, c)) continue;
      done++;
      const two = `x^${2 * k}+(${b})*x^${k}+(${c})`;
      // a quartic may split into two quadratics first; the set of roots is the same
      matches(
        await values(await text("polynomial", [two, "x"])),
        pair(b, c).flatMap((y) => roots(y, k)),
        two,
      );
    }
    for (const [k, c] of [
      [3, 2],
      [3, -5],
      [4, 7],
      [5, -3],
      [12, 2],
    ] as const) {
      const one = `x^${k}-(${c})`;
      matches(await values(await text("polynomial", [one, "x"])), roots([c, 0], k), one);
    }
  }, 120_000);

  test("what is still unsolved is not said to have no exact form", async () => {
    for (const e of ["x^4+x+1", "x^5-x-1", "x^6+x^2+1", "x^24-2"]) {
      const res = await run("polynomial", [e, "x"]);
      expect(res.ok ? "ok" : res.error.message, e).toContain("this op cannot find an exact form");
    }
  });
});

describe("a ratio of logarithms that is a fraction (seed 61)", () => {
  test("is given as the fraction", async () => {
    const r = rng(61);
    for (let i = 0; i < 12; i++) {
      const base = [2, 3, 5, 7][r(0, 3)] as number;
      const q = r(1, 4);
      const p = r(-6, 6);
      const b = base ** q;
      const value = p >= 0 ? `${base ** p}` : `1/${base ** -p}`;
      const out = await text("isolate", [`${b}^x=${value}`, "x"]);
      expect(out.split("\n")[0], `${b}^x=${value}`).toBe(`x = ${fraction(p, q)}`);
    }
    expect(await text("isolate", ["2^x=3", "x"])).toContain("x = ln(2)^-1*ln(3)");
  }, 60_000);
});

describe("the unknowns of a linear system are the letters written", () => {
  test.each([
    ["x+0*y=5", "", "infinitely many solutions"],
    ["x+y-y=5", "", "infinitely many solutions"],
    ["x+0*y=5", "x,y", "infinitely many solutions"],
    ["x+0*y=5", "x", "x = 5"],
    ["x+0*y=5; y=2", "", "x = 5\ny = 2"],
    ["0*x=1", "", "no solution: the equations contradict each other"],
  ])("%s with vars '%s'", async (system, vars, want) => {
    expect(await text("linear", [system, vars])).toBe(want);
  });
});

describe("linear systems with a known solution (seed 31)", () => {
  test("unique, none and infinitely many are told apart", async () => {
    const r = rng(31);
    for (let i = 0; i < 12; i++) {
      const x = r(-9, 9);
      const y = r(-9, 9);
      const [a, b, c, d] = [r(1, 6), r(-6, 6), r(-6, 6), r(1, 6)] as const;
      const eq = (p: number, q: number, k = 0): string => `(${p})*x+(${q})*y=${p * x + q * y + k}`;
      const full = await text("linear", [`${eq(a, b)}\n${eq(c, d)}`, ""]);
      const singular = a * d - b * c === 0;
      expect(full).toBe(singular ? "infinitely many solutions" : `x = ${x}\ny = ${y}`);
      expect(await text("linear", [`${eq(a, b)};${eq(2 * a, 2 * b)}`, ""])).toBe(
        "infinitely many solutions",
      );
      expect(await text("linear", [`${eq(a, b)};${eq(2 * a, 2 * b, 1)}`, ""])).toBe(
        "no solution: the equations contradict each other",
      );
      expect(
        await text("linear", [`${eq(a, b)};${eq(2 * a, 2 * b)};${eq(3 * a, 3 * b, 1)}`, ""]),
      ).toBe("no solution: the equations contradict each other");
    }
  }, 60_000);
});

describe("decimals in a linear system (seed 71)", () => {
  test("are the fractions they write", async () => {
    const r = rng(71);
    for (let i = 0; i < 10; i++) {
      // tenths in the coefficients, a solution chosen in hundredths
      const [x, y] = [r(-99, 99), r(-99, 99)];
      const [a, b, c, d] = [r(1, 30), r(-30, 30), r(-30, 30), r(1, 30)] as const;
      if (a * d === b * c) continue;
      const side = (p: number, q: number): string =>
        `(${p / 10})*x+(${q / 10})*y=${((p * x + q * y) / 1000).toFixed(3)}`;
      expect(await text("linear", [`${side(a, b)}\n${side(c, d)}`, ""])).toBe(
        `x = ${fraction(x, 100)}\ny = ${fraction(y, 100)}`,
      );
    }
  }, 60_000);

  test("malformed numbers stay errors, and very long ones are refused", async () => {
    for (const bad of ["x=.5", "x=5.", "0.5.5*x=1", "2.5x=1"])
      expect(await code("linear", [bad, ""]), bad).toBe("E_COERCE");
    expect(await code("linear", ["x=1e40", ""])).toBe("E_RANGE");
    expect(await code("linear", [`x=0.${"1".repeat(60)}`, ""])).toBe("E_RANGE");
  });
});

describe("limits", () => {
  test("degree, size of the text, coefficients and unknowns", async () => {
    expect(await code("polynomial", ["x^32-x", "x"])).toBe("E_RANGE"); // unsolved factor, within the cap
    expect((await run("polynomial", ["x^33-x", "x"])).ok).toBe(false);
    expect(await code("roots", ["x^33+1", "x", 500])).toBe("E_RANGE");
    expect(await code("isolate", [`x+${"a+".repeat(1100)}1=0`, "x"])).toBe("E_RANGE");
    expect(await code("polynomial", ["x^2-10000000001", "x"])).toBe("E_RANGE");
    expect(await code("isolate", ["x^13=2", "x"])).toBe("E_RANGE");
    const many = Array.from({ length: 17 }, (_, i) => `v${i}=1`).join(";");
    expect(await code("linear", [many, ""])).toBe("E_RANGE");
    expect(await code("linear", ["x=1;".repeat(33), ""])).toBe("E_RANGE");
    expect(await code("isolate", ["2[m]*x=4[m]", "x"])).toBe("E_RANGE");
  });

  const typical: [string, (string | number)[]][] = [
    ["isolate", ["a*x^2+b*x+c=d", "x"]],
    ["quadratic", ["x^2-2*x-1", "x"]],
    ["polynomial", ["(x^2-2)^2*(3*x-1)^3*x", "x"]],
    ["polynomial", ["x^24-x^12-1", "x"]],
    ["polynomial", ["x^4+2*x^3+5*x^2+4*x+3", "x"]],
    ["roots", ["x^12-x-1", "x", 500]],
    ["root", ["tan(x)-x", "4", "4.6", "x", 200]],
    ["linear", ["a+b+c+d=10;a-b=1;c-d=1;a+d=5", ""]],
  ];
  test.each(typical)("%s runs under the limits of an untrusted run", async (op, args) => {
    const r = await run(op, args, { limits: UNTRUSTED_LIMITS });
    expect(r.ok ? "ok" : `${r.error.code} ${r.error.message}`).toBe("ok");
  });

  test("a run over its step limit ends in E_LIMIT_STEPS", async () => {
    expect(await code("roots", ["x^32-x-1", "x", 500], { limits: { maxSteps: 20_000 } })).toBe(
      "E_LIMIT_STEPS",
    );
  });
});

/** The solutions of an answer as JavaScript functions of the other letters, leaving out those written with i. */
function solutions(out: string, v: string, angle: "rad" | "deg"): ((e: Env) => number)[] {
  return out
    .split("\n")
    .filter((l) => l.startsWith(`${v} = `) || l.startsWith(`${v} ~= `))
    .map((l) => (l.replace(/^.*?~?= /, "").split("  if ")[0] as string).trim())
    .filter((t) => !/(?<![a-z])i(?![a-z])/.test(t))
    .map((t) => expression(t, angle));
}

type Env = Record<string, number>;

/** An expression of the pack's text as JavaScript, with the angles in the given unit. */
function expression(text: string, angle: "rad" | "deg"): (e: Env) => number {
  const k = angle === "deg" ? Math.PI / 180 : 1;
  const functions: Record<string, (x: number) => number> = {
    sin: (x) => Math.sin(x * k),
    cos: (x) => Math.cos(x * k),
    tan: (x) => Math.tan(x * k),
    asin: (x) => Math.asin(x) / k,
    acos: (x) => Math.acos(x) / k,
    atan: (x) => Math.atan(x) / k,
    sqrt: Math.sqrt,
  };
  // JavaScript refuses a unary minus before a power: -u^n is written -1*u^n
  const js = text.replace(/(?<=^|\()-/g, "-1*").replace(/\^/g, "**");
  return (env) => {
    const scope: Record<string, unknown> = { ...functions, pi: Math.PI, ...env };
    const f = new Function(...Object.keys(scope), `return (${js});`) as (...a: unknown[]) => number;
    return f(...Object.values(scope));
  };
}

/** Every solution of the equation for v, put back into it at each set of values, makes the two sides agree. */
async function substitutes(
  equation: string,
  v: string,
  sets: Env[],
  options: Record<string, string> = {},
): Promise<number> {
  const angle = options["math.angle"] === "deg" ? "deg" : "rad";
  const found = solutions(await text("isolate", [equation, v], { options }), v, angle);
  const [l, r] = equation.split("=").map((s) => expression(s, angle)) as [
    (e: Env) => number,
    (e: Env) => number,
  ];
  expect(found.length, equation).toBeGreaterThan(0);
  for (const env of sets) {
    for (const x of found) {
      const at = { ...env, [v]: x(env) };
      expect(Number.isFinite(at[v]), `${equation} for ${v} at ${JSON.stringify(env)}`).toBe(true);
      const b = r(at);
      expect(Math.abs(l(at) - b), `${equation} for ${v} = ${at[v]}`).toBeLessThanOrEqual(
        1e-9 * Math.max(1, Math.abs(b)),
      );
    }
  }
  return found.length;
}

describe("decimals beside letters", () => {
  const cases: [string, string, Env[]][] = [
    ["y=1.22*x", "x", [{ y: 3 }, { y: -0.4 }]],
    ["y=1.5*x+2", "x", [{ y: 3 }, { y: -7 }]],
    ["y=x*1.5+2.5*x", "x", [{ y: 3 }]],
    ["y=x/1.5", "x", [{ y: 3 }]],
    ["y=1.5/x", "x", [{ y: 3 }, { y: -0.25 }]],
    ["y=(1.5*x+1)^2", "x", [{ y: 3 }]],
    ["y=x^2*1.5", "x", [{ y: 3 }]],
    ["y=1.5*x^3", "x", [{ y: 3 }]],
    ["y=1.5*x^4+2", "x", [{ y: 3 }]],
    ["y=a*x+1.5", "x", [{ y: 3, a: -2 }]],
    ["y=1.5*a*x+a*x", "x", [{ y: 3, a: 4 }]],
    ["a*x^2+1.5*x+c=0", "x", [{ a: 0.3, c: -2 }]],
    ["s=v0*t+4.9*t^2", "v0", [{ s: 12, t: 1.5 }]],
    ["s=v0*t+4.9*t^2", "t", [{ s: 12, v0: 3 }]],
    ["y=x^0.5", "x", [{ y: 3 }]],
    ["y=x^0.25", "x", [{ y: 3 }]],
    ["y=x^-2.0", "x", [{ y: 3 }]],
  ];

  test.each(["exact", "approx"])("solutions substitute back (math.mode %s)", async (mode) => {
    for (const [equation, v, sets] of cases) {
      await substitutes(equation, v, sets, { "math.mode": mode });
    }
  });

  test("a number is marked approximate", async () => {
    const out = await text("isolate", ["3=1.22*x", "x"]);
    expect(out.startsWith("x ~= ")).toBe(true);
    expect(Number(out.slice("x ~= ".length))).toBeCloseTo(3 / 1.22, 14);
  });

  test("a decimal power is the fraction it writes, and others are refused", async () => {
    const half = await run("isolate", ["y=x^1.5", "x"]);
    expect(half.ok ? "ok" : half.error.message).toContain("a fractional power other than 1/n");
    const other = await run("isolate", ["y=x^0.3333", "x"]);
    expect(other.ok ? "ok" : other.error.message).toContain("not a fixed rational number");
  });

  test("degree over 2 has numeric roots in approx mode only", async () => {
    const exact = await run("isolate", ["x^5-x^2-1.5=0", "x"]);
    expect(exact.ok ? "ok" : exact.error.message).toContain("decimal coefficients");
    const out = await text("isolate", ["x^5-x^2-1.5=0", "x"], {
      options: { "math.mode": "approx" },
    });
    const real = out.split("\n").filter((l) => !l.includes("i"));
    expect(real.length).toBe(1);
    const x = Number(real[0]!.split("~= ")[1]);
    expect(x ** 5 - x ** 2 - 1.5).toBeCloseTo(0, 10);
  });
});

describe("symbolic angles in degrees", () => {
  const cases: [string, string, Env[]][] = [
    ["y=sin(x)", "x", [{ y: 0.3 }, { y: -0.9 }]],
    ["y=cos(x)", "x", [{ y: 0.3 }]],
    ["y=tan(x)", "x", [{ y: 4 }]],
    ["n1*sin(t1)=n2*sin(t2)", "t2", [{ n1: 1, n2: 1.5, t1: 40 }]],
    ["n1*sin(t1)=n2*sin(t2)", "t1", [{ n1: 1.5, n2: 1, t2: 25 }]],
    ["y=sin(x/2)", "x", [{ y: 0.3 }]],
    ["y=sin(2*x+1)", "x", [{ y: 0.3 }]],
    ["y=sin(x+30)", "x", [{ y: -0.3 }]],
    ["y=cos(x+30)", "x", [{ y: -0.3 }]],
    ["y=1.5*sin(x)", "x", [{ y: 0.6 }]],
    ["y=a*sin(x)+b", "x", [{ y: 3, a: 4, b: 1 }]],
    ["y=sin(x)^2", "x", [{ y: 0.4 }]],
    ["y=asin(x)", "x", [{ y: 40 }, { y: -75 }]],
    ["y=acos(x)", "x", [{ y: 40 }, { y: 150 }]],
    ["y=atan(x)", "x", [{ y: 40 }]],
  ];

  test("solutions substitute back, as many as in radians", async () => {
    for (const [equation, v, sets] of cases) {
      const inDegrees = await substitutes(equation, v, sets, degrees);
      const radians = solutions(await text("isolate", [equation, v]), v, "rad").length;
      expect(inDegrees, equation).toBe(radians);
    }
  }, 60_000);

  test("give both families with 180 and 360*k", async () => {
    const out = await text("isolate", ["y=sin(x)", "x"], { options: degrees });
    expect(out.split("\n")).toEqual([
      "x = asin(y)",
      "x = 180-asin(y)",
      "for every integer k, x = asin(y) + 360*k is also a solution (not listed)",
      "for every integer k, x = 180-asin(y) + 360*k is also a solution (not listed)",
    ]);
  });

  test("a candidate that is wrong is still refused", async () => {
    // 180 - asin(2) with a complex asin, which is in radians, does not have the sine 2
    expect(await code("isolate", ["2=sin(x)", "x"], { options: degrees })).toBe("E_RANGE");
    // the check itself, given candidates that the solver would not build
    const check = async (candidate: string, options: Record<string, string>): Promise<string> => {
      const r = await rt.run(
        `IN: solve : t ( c:any -- str ) "y" sym:parse "sin(x)" sym:parse "x" c { } _verify "accepted" ;
         ${lit(candidate)} sym:parse t`,
        { options },
      );
      return r.ok ? "accepted" : r.error.message;
    };
    for (const options of [{}, degrees]) {
      for (const wrong of ["190-asin(y)", "asin(y)+1", "180+asin(y)"]) {
        expect(await check(wrong, options), wrong).toContain("does not satisfy the equation");
      }
    }
    expect(await check("180-asin(y)", degrees)).toBe("accepted");
    expect(await check("pi-asin(y)", {})).toBe("accepted");
  });
});

describe("the ends of the interval of root are expression parameters", () => {
  const root = async (lo: string, hi: string): Promise<string> => {
    const r = await rt.run(
      `"x^2=2" ${JSON.stringify(lo)} ${JSON.stringify(hi)} "x" 200 solving:root`,
    );
    return r.ok ? String((r.stack[0] as { v: unknown }).v) : r.error.code;
  };

  test("spaces, decimals and constants keep their meaning", async () => {
    const plain = await root("1", "2");
    expect(plain).toMatch(/^x ~= 1\.41421356/);
    for (const [lo, hi] of [
      [" 1\n", "2\t"],
      ["1.0", "2.0"],
      ["1", "pi/2"],
      ["0.5", "2.5e0"],
    ] as const) {
      expect((await root(lo, hi)).slice(0, 12), `${lo} ${hi}`).toBe(plain.slice(0, 12));
    }
  });

  test("form feed and vertical tab around an end are white space", async () => {
    const r = await rt.run('"x^2=2" 12 cp>str "1" cat "2" 11 cp>str cat "x" 200 solving:root');
    expect(r.ok && String((r.stack[0] as { v: unknown }).v)).toMatch(/^x ~= 1\.41421356/);
  });

  test("a bad end is E_COERCE", async () => {
    for (const bad of ["", "2x", "1+"]) expect(await root(bad, "2"), bad).toBe("E_COERCE");
  });
});

/** A step of a pipeline, as a pipeline stores it. */
const step = (name: string, params: Record<string, unknown> = {}) => ({
  kind: "op",
  op: name,
  params,
});
const register = (...steps: unknown[]) => ({ kind: "register", name: "r", steps });
const FROM_JSON = step("value:from-json");
const fromRegister = (path?: string) => (path === undefined ? { ref: "r" } : { ref: "r", path });
/** Leaves `text` as the data: what stands for the input after a register has taken it. */
const then = (input: string, text: string) =>
  step("text:replace", { find: input, replacement: text });
/** Compiles the pipeline, as the app does, and runs it over `input`: the last value, or the error's code. */
async function baked(rt: ForgeRuntime, steps: unknown[], input: string): Promise<string> {
  const compiled = compileRecipe({ forge: 1, steps } as never, buildCatalogue(rt) as never, {
    pins: "ignore",
  });
  if (!compiled.ok) throw new Error(JSON.stringify(compiled.issues));
  rt.setCurrentVocab("bake");
  rt.setCurrentVocab("user");
  rt.load(compiled.text, { unit: "recipe", scope: { current: "bake", using: [] } });
  const r = await rt.call("bake:main", [valueHelpers.bytes(new TextEncoder().encode(input))]);
  if (!r.ok) return r.error.code;
  const top = r.stack[r.stack.length - 1] as { v: unknown };
  return top.v instanceof Uint8Array ? new TextDecoder().decode(top.v) : String(top.v);
}

describe("a register supplies an end of the interval of root, in a compiled pipeline", () => {
  test.each([
    ["lo", { hi: "3" }, "x^2=5"],
    ["hi", { lo: "1" }, "x^2=2"],
  ] as const)("%s", async (param, others, equation) => {
    const root = (value: unknown) => step("solving:root", { ...others, [param]: value });
    const typed = await baked(await loadRuntime(), [root("2")], equation);
    expect(typed).toMatch(/^x ~= /);
    // The register holds the raw input, as bytes.
    expect(
      await baked(
        await loadRuntime(),
        [register(), then("2", equation), root(fromRegister())],
        "2",
      ),
    ).toBe(typed);
    // The register holds a record, and the path reaches a number of it.
    const record = '{"n":2}';
    expect(
      await baked(
        await loadRuntime(),
        [register(FROM_JSON), then(record, equation), root(fromRegister("n"))],
        record,
      ),
    ).toBe(typed);
    // Bytes that are not UTF-8.
    const bytes = [register(step("hex:decode")), then("ff", equation), root(fromRegister())];
    expect(await baked(await loadRuntime(), bytes, "ff")).toBe("E_COERCE");
  });
});

describe("from-roots", () => {
  const poly = async (roots: string): Promise<string> => {
    const r = await rt.run(`${JSON.stringify(roots)} "x" solving:from-roots .`);
    if (!r.ok) throw new Error(r.error.message);
    return r.output.trim();
  };

  test("the coefficients are those of a product worked out here", async () => {
    const next = rng(48);
    for (let n = 1; n <= 32; n++) {
      const roots = Array.from({ length: n }, () => next(-9, 9));
      const cs = roots.reduce<bigint[]>(
        (acc, r) => [...acc, 0n].map((c, k) => c - (acc[k - 1] ?? 0n) * BigInt(r)),
        [1n],
      );
      const expected = cs
        .map((c, k) => {
          if (c === 0n) return "";
          const e = n - k;
          const v = e === 0 ? "" : e === 1 ? "x" : `x^${e}`;
          const size = c < 0n ? -c : c;
          return `${c < 0n ? "-" : "+"}${size === 1n && v !== "" ? v : `${size}${v && "*"}${v}`}`;
        })
        .join("")
        .slice(1);
      expect(await poly(roots.join(n % 2 === 0 ? ", " : "\n"))).toBe(expected);
    }
  });

  test("polynomial and from-roots undo each other", async () => {
    for (const p of ["x^3-3*x+2", "x^2-2", "x^2+1", "x^4-10*x^2+1", "x^2-x-1", "x^5"]) {
      const r = await rt.run(`"${p}" "x" solving:polynomial "x" solving:from-roots .`);
      expect(r.ok ? r.output.trim() : r.error.message).toBe(p);
    }
  });

  test("a multiplicity has to be a number from 1 to 32, and there are at most 32 roots", async () => {
    for (const bad of ["1 (multiplicity 0)", "1 (multiplicity x)", "1 (multiplicity 33)"])
      await expect(poly(bad)).rejects.toThrow("multiplicity");
    await expect(poly("1 (multiplicity 20), 2 (multiplicity 13)")).rejects.toThrow("32 roots");
  });
});
