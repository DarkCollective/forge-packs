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
 * The properties behind the vectors: every derivative rule against central differences, every antiderivative against
 * central differences of its own, the G7/K15 quadrature against known integrals, what a definite integral refuses,
 * the limits of an untrusted run, and the rule library. The random points are seeded, so a failure replays.
 */
import { readFileSync, readdirSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { valueHelpers } from "@forge/lang";
import type { ForgeRuntime } from "@forge/lang";
import { buildCatalogue } from "@forge/ops";
import { compileRecipe } from "@forge/recipe";
import { UNTRUSTED_LIMITS } from "@forge/worker";
import { beforeAll, describe, expect, test } from "vitest";
import { createRng } from "./helpers/rng.js";
import { loadRuntime, makeRunner } from "./helpers/runtime.js";
import type { Options, Runner } from "./helpers/runtime.js";

let r: Runner;
beforeAll(async () => {
  r = await makeRunner();
});

const q = (s: string): string => JSON.stringify(s);

/** The text an op leaves, or `error CODE: message`. */
async function op(name: string, args: (string | number)[], options?: Options): Promise<string> {
  const src = `${args.map((a) => (typeof a === "number" ? String(a) : q(a))).join(" ")} calculus:${name}`;
  return (await r.text(src, options)).replace(/^str:/, "");
}

/** The value of an expression at x = at, as a double; every other unknown is fixed. */
async function at(expr: string, x: number): Promise<number> {
  const out = await r.text(
    `${q(expr)} sym:parse { } >record "x" ${x.toFixed(12)} put "a" 1.3 put "b" 2.1 put "n" 2.7 put sym:eval math:>num`,
  );
  const m = /^num:(.*)$/.exec(out);
  if (!m) throw new Error(`${expr} at ${x}: ${out}`);
  return Number(m[1]);
}

/** A central difference of fourth order. */
async function slope(expr: string, x: number): Promise<number> {
  const h = 1e-3;
  const [a, b, c, d] = await Promise.all([
    at(expr, x - 2 * h),
    at(expr, x - h),
    at(expr, x + h),
    at(expr, x + 2 * h),
  ]);
  return (a - 8 * b + 8 * c - d) / (12 * h);
}

function points(seed: number, lo: number, hi: number, n = 4): number[] {
  const rng = createRng(seed);
  return Array.from({ length: n }, () => lo + (hi - lo) * rng.float());
}

const close = (got: number, want: number, tol = 1e-6): void => {
  expect(Math.abs(got - want)).toBeLessThanOrEqual(tol * (1 + Math.abs(want)));
};

/** [expression, lowest point, highest point]: a domain where it and its derivative are real. */
const DERIVATIVES: [string, number, number][] = [
  ["7", 0.1, 2],
  ["x", 0.1, 2],
  ["3*x+x^2", 0.1, 2],
  ["x*sin(x)*exp(x)", 0.1, 2],
  ["(x+1)/(x^2+1)", 0.1, 2],
  ["x^7", 0.1, 2],
  ["x^(1/3)", 0.5, 2],
  ["x^a", 0.5, 2],
  ["3^x", 0.1, 2],
  ["x^x", 0.5, 2],
  ["sin(2*x)", 0.1, 2],
  ["cos(x^2)", 0.1, 2],
  ["tan(x)", 0.1, 1.2],
  ["asin(x)", 0.05, 0.9],
  ["acos(x)", 0.05, 0.9],
  ["atan(3*x)", 0.1, 2],
  ["atan2(x^2,x+1)", 0.1, 2],
  ["sinh(x)", 0.1, 2],
  ["cosh(x)", 0.1, 2],
  ["tanh(x)", 0.1, 2],
  ["exp(sin(x))", 0.1, 2],
  ["ln(x^2+1)", 0.1, 2],
  ["sqrt(x^3+1)", 0.1, 2],
  ["abs(x-3)", 0.1, 2],
  ["sec(x)", 0.1, 1.2],
  ["csc(x)", 0.3, 2],
  ["cot(x)", 0.3, 2],
  ["sech(x)", 0.1, 2],
  ["csch(x)", 0.3, 2],
  ["coth(x)", 0.3, 2],
  ["asinh(x)", 0.1, 2],
  ["acosh(x)", 1.2, 3],
  ["atanh(x)", 0.05, 0.9],
  ["log10(x)", 0.3, 2],
  ["log2(x)", 0.3, 2],
  ["root(x,3)", 0.3, 2],
  ["root(x^2+1,5)", 0.3, 2],
];

describe("derivative against central differences at seeded points", () => {
  test.each(DERIVATIVES)("%s", async (expr, lo, hi) => {
    const d = await op("derivative", [expr, "x", 1]);
    expect(d).not.toMatch(/^error|\bd\(/);
    for (const x of points(expr.length * 7919, lo, hi)) close(await at(d, x), await slope(expr, x));
  });

  test("a second and a third derivative", async () => {
    const d2 = await op("derivative", ["sin(x)*exp(x)", "x", 2]);
    const d3 = await op("derivative", ["sin(x)*exp(x)", "x", 3]);
    for (const x of points(5, 0, 2)) {
      close(await at(d2, x), 2 * Math.exp(x) * Math.cos(x));
      close(await at(d3, x), 2 * Math.exp(x) * (Math.cos(x) - Math.sin(x)));
    }
  });
});

const INTEGRANDS: [string, number, number][] = [
  ["x^5-2*x+7", 0.1, 2],
  ["x^-3", 0.3, 2],
  ["x^(3/2)", 0.3, 2],
  ["(2*x+1)^5", 0.1, 1],
  ["1/(3*x+1)", 0.1, 2],
  ["1/sqrt(2*x+1)", 0.1, 2],
  ["sqrt(3*x+2)", 0.1, 2],
  ["sin(2*x+1)", 0.1, 2],
  ["cos(x/3)", 0.1, 2],
  ["tan(x)", 0.1, 1.2],
  ["exp(3*x)", 0.1, 1],
  ["e^(2*x)", 0.1, 1],
  ["2^x", 0.1, 2],
  ["ln(2*x)", 0.3, 2],
  ["ln(x)^2", 0.3, 2],
  ["log10(x)", 0.3, 2],
  ["sinh(x)", 0.1, 2],
  ["cosh(2*x)", 0.1, 1],
  ["tanh(x)", 0.1, 2],
  ["sec(x)", 0.1, 1.2],
  ["csc(x)", 0.3, 2],
  ["cot(x)", 0.3, 2],
  ["sech(x)", 0.1, 2],
  ["csch(x)", 0.3, 2],
  ["coth(x)", 0.3, 2],
  ["asin(x)", 0.05, 0.9],
  ["acos(x)", 0.05, 0.9],
  ["atan(2*x)", 0.1, 2],
  ["asinh(x)", 0.1, 2],
  ["acosh(x)", 1.2, 3],
  ["atanh(x)", 0.05, 0.9],
  ["sin(x)^2", 0.1, 2],
  ["cos(3*x)^2", 0.1, 1],
  ["tan(x)^2", 0.1, 1.2],
  ["1/cos(x)^2", 0.1, 1.2],
  ["1/sin(x)^2", 0.3, 2],
  ["1/cosh(x)^2", 0.1, 2],
  ["sin(x)*cos(x)", 0.1, 2],
  ["1/sqrt(1-x^2)", 0.05, 0.9],
  ["1/sqrt(x^2+1)", 0.1, 2],
  ["1/sqrt(x^2-1)", 1.2, 3],
  ["sqrt(1-x^2)", 0.05, 0.9],
  ["1/(1+x^2)", 0.1, 2],
  ["1/(x^2+2*x+5)", 0.1, 2],
  ["x/(x^2+x+1)", 0.1, 2],
  ["1/(x^2-3)", 2, 4],
  ["(x^4+1)/(x^3-x)", 1.2, 3],
  ["1/((x-1)^2*(x+2))", 1.2, 3],
  ["(3*x+1)/((2*x-1)*(x^2+4))", 0.6, 2],
  ["x^3*exp(2*x)", 0.1, 1],
  ["x^2*sin(3*x)", 0.1, 2],
  ["(x+1)*cos(x)", 0.1, 2],
  ["x*sinh(x)", 0.1, 2],
  ["x^2*cosh(x)", 0.1, 2],
  ["x*2^x", 0.1, 2],
  ["x^2*ln(x)", 0.3, 2],
  ["x^2*atan(x)", 0.1, 2],
  ["exp(x)*cos(2*x)", 0.1, 2],
  ["exp(-x)*sin(x)", 0.1, 2],
  ["(x+1)*(x-2)", 0.1, 2],
  ["a*sin(b*x)", 0.1, 2],
  ["x^n", 0.3, 2],
  ["x^-n", 0.5, 2],
  ["(2*x+1)^n", 0.1, 1],
  ["(a*x+b)^n", 0.1, 1],
  ["a^x", 0.1, 2],
  ["a^(3*x+1)", 0.1, 1],
  ["pi^x", 0.1, 1],
  ["x^pi", 0.3, 2],
];

describe("an antiderivative differentiates back, checked here by central differences", () => {
  test.each(INTEGRANDS)("%s", async (expr, lo, hi) => {
    const big = await op("antiderivative", [expr, "x"]);
    expect(big).not.toMatch(/^error/);
    for (const x of points(expr.length * 104729, lo, hi))
      close(await slope(big, x), await at(expr, x), 1e-5);
  });

  test.each([
    "exp(-x^2)",
    "sin(x)/x",
    "x*tan(x)",
    "sin(x^2)",
    "1/(x^4+1)",
    "x/(x^2+1)^7",
    "sin(x)^3",
    "x^x",
    "f(x)",
    "ln(x)/(x+1)",
  ])("%s is refused, not guessed", async (expr) => {
    expect(await op("antiderivative", [expr, "x"])).toMatch(/^error E_RANGE: no closed form found/);
  });
});

describe("parameters", () => {
  test("a refusal suggests the numeric integral only when no other unknown is left", async () => {
    expect(await op("antiderivative", ["exp(-x^2)", "x"])).toMatch(/: use numeric-integral$/);
    for (const out of [
      await op("antiderivative", ["exp(-a*x^2)", "x"]),
      await op("definite-integral", ["x^n", "x", "0", "1"]),
      await op("definite-integral", ["exp(-x^2)", "x", "0", "b"]),
    ]) {
      expect(out).toMatch(/needs a value for every variable but x, and these have none: [abn]$/);
    }
  });

  test("numbers keep their own rules: x^-1, 1^x and a base that is not positive", async () => {
    expect(await op("antiderivative", ["x^-1", "x"])).toBe("ln(x)");
    expect(await op("antiderivative", ["1^x", "x"])).toBe("x");
    expect(await op("antiderivative", ["0^x", "x"])).toMatch(/^error E_RANGE/);
    expect(await op("antiderivative", ["(-2)^x", "x"])).toMatch(/^error E_RANGE/);
  });
});

describe("math.angle deg", () => {
  const deg: Options = { "math.angle": "deg" };
  const RAD = /^error E_RANGE: calculus needs the option "Angle unit" \(math\.angle\) set to rad/;

  test.each<[string, (string | number)[]]>([
    ["derivative", ["sin(x)", "x", 1]],
    ["derivative", ["x*atan(2*x)", "x", 1]],
    ["derivative", ["atan2(x,1)", "x", 1]],
    ["derivative", ["f(cos(x))", "x", 1]],
    ["derivative", ["tan(x)", "x", 0]],
    ["taylor", ["cos(x)", "x", "0", 3]],
    ["summation", ["sin(k)", "k", "1", "3"]],
    ["antiderivative", ["x*cos(x)", "x"]],
    ["antiderivative", ["exp(x)*csc(x)", "x"]],
    ["antiderivative", ["1/(1+x^2)", "x"]],
    ["antiderivative", ["1/sqrt(1-x^2)", "x"]],
    ["definite-integral", ["sin(x)", "x", "0", "1"]],
    ["numeric-integral", ["sin(x)", "x", "0", "1"]],
    ["numeric-integral", ["asin(x)+sec(x)+cot(x+1)+acos(x)", "x", "0", "1"]],
  ])("%s %j is refused", async (name, args) => {
    expect(await op(name, args, deg)).toMatch(RAD);
    expect(await op(name, args, { ...deg, "math.mode": "approx" })).toMatch(RAD);
  });

  test.each<[string, (string | number)[]]>([
    ["derivative", ["x^2*sin(a)", "x", 1]],
    ["derivative", ["sinh(x)", "x", 1]],
    ["taylor", ["exp(x)", "x", "0", 3]],
    ["summation", ["k*sin(a)", "k", "1", "n"]],
    ["antiderivative", ["tanh(x)", "x"]],
    ["definite-integral", ["x^2", "x", "0", "1"]],
    ["numeric-integral", ["1/(1+x^2)", "x", "0", "1"]],
  ])("%s %j is as in radians", async (name, args) => {
    const out = await op(name, args, deg);
    expect(out).not.toMatch(/^error/);
    expect(out).toBe(await op(name, args));
  });

  test("gradians are refused in the same way", async () => {
    const grad: Options = { "math.angle": "grad" };
    expect(await op("derivative", ["sin(x)", "x", 1], grad)).toMatch(RAD);
    expect(await op("derivative", ["x^2", "x", 1], grad)).toBe("2*x");
  });

  test("an exact value is not taken from an inverse trig antiderivative; approx gives the number", async () => {
    const args = ["1/(1+x^2)", "x", "0", "1"];
    expect(await op("definite-integral", args, deg)).toMatch(
      /^error E_RANGE: no exact value.*set it to rad/,
    );
    close(
      Number(await op("definite-integral", args, { ...deg, "math.mode": "approx" })),
      Math.PI / 4,
      1e-10,
    );
  });

  test("a library function whose derivative is trig is refused too", async () => {
    const mine =
      "symlib:base calculus:lib symlib:merge " +
      q("[d]\nd(si(?u), ?x) -> cos(?u)*d(?u, ?x)") +
      " symlib:parse symlib:merge";
    expect(await r.text(`sym"si(x)" "x" ${mine} calculus:deriv-with`, deg)).toMatch(RAD);
  });
});

const numeric = async (expr: string, a: string, b: string): Promise<[number, number]> => {
  const out = await op("numeric-integral", [expr, "x", a, b]);
  const [v, e] = out.split("\n");
  if (e === undefined) throw new Error(out);
  return [Number(v), Number(e)];
};

describe("Gauss-Kronrod G7/K15", () => {
  const KNOWN: [string, string, string, number][] = [
    ["x^13", "0", "1", 1 / 14],
    ["x^22", "0", "1", 1 / 23],
    ["exp(x)", "0", "1", Math.E - 1],
    ["sin(x)", "0", "pi", 2],
    ["1/(1+x^2)", "0", "1", Math.PI / 4],
    ["exp(-x^2)", "0", "1", 0.7468241328124271],
    ["4*sqrt(1-x^2)", "0", "1", Math.PI],
    ["1/sqrt(x)", "0", "1", 2],
    ["ln(x)", "0", "1", -1],
    ["cos(20*x)", "0", "5", Math.sin(100) / 20],
    ["sin(x)", "pi", "0", -2],
  ];
  test.each(KNOWN)("%s from %s to %s", async (expr, a, b, want) => {
    const [value, err] = await numeric(expr, a, b);
    expect(Math.abs(value - want)).toBeLessThanOrEqual(1e-8);
    expect(err).toBeGreaterThanOrEqual(0);
    expect(err).toBeLessThanOrEqual(1e-9 * (1 + Math.abs(want)));
  });

  test("an integrand that oscillates too fast for 200 intervals is refused with its estimate", async () => {
    expect(await op("numeric-integral", ["sin(100*x)", "x", "0", "10"])).toMatch(
      /^error E_RANGE: the numeric integral did not converge/,
    );
  });
});

describe("the exact definite integral is given only where it is shown valid", () => {
  const di = (f: string, a: string, b: string, o?: Options): Promise<string> =>
    op("definite-integral", [f, "x", a, b], o);

  test.each([
    ["1/x", "-1", "1"],
    ["1/x^2", "-1", "1"],
    ["1/(x-1/3)^2", "0", "1"],
    ["1/(x^2-2)", "0", "2"],
    ["tan(x)", "0", "2"],
    ["csc(x)", "-1", "1"],
    ["ln(x)", "-1", "1"],
    ["sqrt(x)", "-1", "1"],
    ["1/sqrt(x)", "0", "1"],
    ["1/(a*x+1)", "0", "1"],
    ["x^n", "0", "1"],
    ["(a*x+b)^n", "0", "1"],
  ])("%s from %s to %s is refused", async (f, a, b) => {
    expect(await di(f, a, b)).toMatch(/^error E_RANGE: no exact value/);
  });

  test.each([
    ["x^3", "-1", "2", "15/4"],
    ["1/(x^2-1)", "2", "3", "-1/2*ln(4)+1/2*ln(2)+1/2*ln(3)"],
    ["sqrt(x)", "0", "4", "16/3"],
    ["cos(x)", "0", "pi/2", "1"],
    ["x*exp(x)", "0", "1", "1"],
  ])("%s from %s to %s is %s", async (f, a, b, want) => {
    expect(await di(f, a, b)).toBe(want);
  });

  test("math.mode approx gives a num where there is no exact value, and exact mode never does", async () => {
    const approx: Options = { "math.mode": "approx" };
    close(Number(await di("exp(-x^2)", "0", "1", approx)), 0.7468241328124271, 1e-10);
    expect(await di("exp(-x^2)", "0", "1")).toMatch(/\(math\.mode\) to approx/);
    expect(await di("1/x", "-1", "1", approx)).toMatch(/^error/);
  });
});

describe("taylor and summation", () => {
  test("the error of a Taylor polynomial is within the next term", async () => {
    const p = await op("taylor", ["sin(x)", "x", "0", 7]);
    for (const x of points(11, -1, 1, 6)) {
      expect(Math.abs((await at(p, x)) - Math.sin(x))).toBeLessThanOrEqual(
        Math.abs(x) ** 9 / 362880 + 1e-11,
      );
    }
  });

  test.each([1, 2, 3, 5, 8, 13])(
    "the closed form of the sum of k^%i agrees with adding",
    async (p) => {
      const closed = await op("summation", [`k^${p}`, "k", "1", "n"]);
      let want = 0n;
      for (let k = 1n; k <= 12n; k++) want += k ** BigInt(p);
      const got = await r.text(`${q(closed)} sym:parse { } >record "n" 12 put sym:eval`);
      expect(got).toBe(`int:${want}`);
      expect(await op("summation", [`k^${p}`, "k", "1", "12"])).toBe(String(want));
      expect(await op("summation", [`k^${p}`, "k", "-4", "12"])).toBe(
        String(
          Array.from({ length: 17 }, (_, i) => BigInt(i - 4) ** BigInt(p)).reduce((a, b) => a + b),
        ),
      );
    },
  );

  test("a symbolic ratio with integer bounds is added, so it holds for a ratio of 1", async () => {
    const s = await op("summation", ["x^k", "k", "0", "3"]);
    expect(await r.text(`${q(s)} sym:parse { } >record "x" 1 put sym:eval`)).toBe("int:4");
  });

  test("exact input never gives a decimal", async () => {
    for (const out of [
      await op("summation", ["3^(2*k+1)", "k", "0", "3"]),
      await op("summation", ["(1/3)^k", "k", "-2", "n"]),
      await op("antiderivative", ["x^2/3+1/7", "x"]),
      await op("taylor", ["ln(1+x)", "x", "0", 6]),
    ]) {
      expect(out).not.toMatch(/error|\d\.\d/);
    }
  });
});

describe("the words on expressions", () => {
  test("deriv, integrate, taylor-of, sum-of, integrate-def and integrate-num take a sym", async () => {
    expect(await r.text('sym"x^3" "x" 2 calculus:deriv')).toBe("sym:6*x");
    expect(await r.text('sym"2*x" "x" calculus:integrate')).toBe("sym:x^2");
    expect(await r.text('sym"exp(x)" "x" 0 2 calculus:taylor-of')).toBe("sym:1+x+1/2*x^2");
    expect(await r.text('sym"k" "k" 1 4 calculus:sum-of')).toMatch(/10$/);
    expect(await r.text('sym"x" "x" 0 2 calculus:integrate-def')).toMatch(/2$/);
    expect(await r.text('sym"x" "x" 0 2 calculus:integrate-num')).toBe("num:2 num:0");
  });

  test("a merged library adds a function of the user's own to derivative and antiderivative", async () => {
    const mine =
      "symlib:base calculus:lib symlib:merge " +
      q(
        "[fn]\nfn sinc(?u) = sin(?u)/?u\n[d]\nd(sinc(?u), ?x) -> (?u*cos(?u) - sin(?u))/?u^2*d(?u, ?x)\n[int]\nint(si(?u), ?x) -> lin(?u*si(?u) + cos(?u), ?u)",
      ) +
      " symlib:parse symlib:merge";
    expect(await r.text(`sym"sinc(x)" "x" ${mine} calculus:deriv-with`)).toBe(
      "sym:x^-2*(-sin(x)+x*cos(x))",
    );
    // a rule that the check cannot confirm (si has no definition here) is not believed
    expect(await r.text(`sym"si(x)" "x" ${mine} calculus:integrate-with`)).toMatch(
      /^error E_RANGE/,
    );
  });

  test("a wrong rule of a user library never gives a wrong antiderivative", async () => {
    const wrong = `symlib:base calculus:lib symlib:merge ${q("[int]\nint(sin(?u), ?x) -> lin(cos(?u), ?u)")} symlib:parse symlib:merge`;
    expect(await r.text(`sym"sin(x)" "x" ${wrong} calculus:integrate-with`)).toMatch(
      /^error E_RANGE: the antiderivative found could not be checked/,
    );
  });
});

describe("limits", () => {
  const untrusted = (src: string) => r.run(src, undefined, UNTRUSTED_LIMITS);

  test.each([
    '"x^x^x" "x" 32 calculus:derivative',
    '"(x^2+1)^300" "x" calculus:antiderivative',
    '"k^1000" "k" "1" "n" calculus:summation',
    '"x^x^x^x" "x" "1" 32 calculus:taylor',
  ])("%s stops at a limit in an untrusted run", async (src) => {
    const res = await untrusted(src);
    expect(res.ok ? "ok" : res.error.code).toMatch(/^E_LIMIT_/);
  });

  test.each([
    '"x*sin(x)*exp(x)" "x" 8 calculus:derivative',
    '"(x^2+1)^20" "x" calculus:antiderivative',
    '"sin(x)/(1+x^2)" "x" "0" "10" calculus:numeric-integral',
    '"1/(x^2-1)" "x" "2" "3" calculus:definite-integral',
    '"k^32" "k" "1" "n" calculus:summation',
  ])("%s runs within the untrusted limits", async (src) => {
    const res = await untrusted(src);
    expect(res.ok ? "ok" : res.error.message).toBe("ok");
  });
});

describe("the rule library", () => {
  const source = readFileSync(
    fileURLToPath(new URL("../vocab/calculus.fth", import.meta.url)),
    "utf8",
  );
  const text = source.slice(source.indexOf("\n[d]\n"), source.indexOf('" symlib:parse ;'));
  const rules = text.split("\n").filter((l) => l.includes("->"));

  test("every rule states its identity or its reference in a comment", () => {
    expect(rules.length).toBe(35 + 48);
    for (const line of rules) expect(line).toMatch(/#.*\[(DLMF|A&S)[^\]]*\]$/);
  });

  // The content hash is pinned in library-hash.test.ts.
  test("has the sections d and int with these rule counts", async () => {
    expect(await r.text("calculus:lib symlib:sections")).toBe("[str:d str:int]");
    expect(
      await r.text('calculus:lib "d" symlib:rules len calculus:lib "int" symlib:rules len'),
    ).toBe("int:35 int:48");
  });

  test("the linearity rules of section int split a sum and take out a constant", async () => {
    expect(await r.text('sym"int(3*f(x)+2, x)" calculus:lib "int" sym:rewrite')).toBe(
      "sym:2*x+3*int(f(x),x)",
    );
  });
});

describe("the guides run as written", () => {
  type Params = Readonly<Record<string, string | number>>;
  const dir = fileURLToPath(new URL("../guides", import.meta.url));
  const stages = readdirSync(dir).flatMap((slug) => {
    const guide = JSON.parse(readFileSync(`${dir}/${slug}/guide.json`, "utf8")) as {
      stages: { input: { file: string }; pipeline: string }[];
    };
    return guide.stages.map((s, i) => [`${slug} stage ${i + 1}`, slug, i, s] as const);
  });

  test.each(stages)("%s", async (_name, slug, i, stage) => {
    const root = `${dir}/${slug}`;
    const recipe = JSON.parse(readFileSync(`${root}/${stage.pipeline}`, "utf8")) as {
      steps: { op: string; params?: Params }[];
    };
    const input = readFileSync(`${root}/stage-${i + 1}/${stage.input.file}`, "utf8");
    const calls = recipe.steps.map((s) => call(s.op, s.params));
    const out = await r.text([q(input), ...calls].join(" "));
    // a table follows the first line of a solution: the page of the guide in Forge holds all of it
    const shown = slug === "solve-a-stiff-equation" ? out.split("\n")[0] : out;
    expect(shown).toBe(`str:${GUIDE_RESULTS[slug]?.[i]}`);
  });

  test("the standard method stops on stage 2 of the stiff guide with the message it quotes", async () => {
    const root = `${dir}/solve-a-stiff-equation`;
    const input = readFileSync(`${root}/stage-2/e.txt`, "utf8");
    const name = "calculus:numeric-differential-equation";
    const out = await r.text(`${q(input)} ${call(name, { start: "0", rows: 5 })}`);
    const message = "too many steps, so it may be stiff (try the method stiff) or oscillate fast";
    expect(out).toMatch(/^error E_RANGE/);
    expect(out).toContain(message);
    const prose = readFileSync(`${root}/prose.html`, "utf8").replace(/\s+/g, " ");
    expect(prose).toContain(message);
  });

  /** The call of a step: its settings over the defaults of the operation, in the order of its parameters. */
  function call(name: string, params: Params = {}): string {
    const all: Params = { ...GUIDE_DEFAULTS[name], ...params };
    const values = Object.values(all).map((v) => (typeof v === "string" ? q(v) : String(v)));
    return [...values, name].join(" ");
  }
});

const GUIDE_DEFAULTS: Readonly<Record<string, Readonly<Record<string, string | number>>>> = {
  "algebra:approximate": { bindings: "" },
  "calculus:antiderivative": { var: "x" },
  "calculus:derivative": { var: "x", order: 1 },
  "calculus:numeric-integral": { var: "x", from: "0", to: "1" },
  "calculus:numeric-differential-equation": {
    var: "x",
    from: "0",
    to: "1",
    start: "1",
    rows: 10,
    method: "standard",
  },
};

const GUIDE_RESULTS: Readonly<Record<string, readonly string[]>> = {
  "integrate-a-function": [
    "cos(x)+x*sin(x)",
    "x*cos(x)",
    "0.746824132812427\n7.887024366937112e-13",
  ],
  "solve-a-stiff-equation": [
    "at x = 1: y = 0.55690896",
    "at x = 1: y = 0.54030315",
    "at x = 5: y = 0.0067446917, y' = -0.0067446917",
    "0.006744691690776243",
    "at x = 40: a = 0.71582707, b = 0.0000091855348, c = 0.28416375",
  ],
};

describe("limits and points are expression parameters", () => {
  const integral = (to: string): Promise<string> => op("definite-integral", ["x", "x", "0", to]);

  test.each([
    ["1", "1/2"],
    [" \t1\n ", "1/2"],
    ["1.5", "1.125"],
    ["pi/2", "1/2*(1/2*pi)^2"],
  ])("the upper limit %j", async (to, expected) => {
    expect(await integral(to)).toBe(expected);
  });

  test("form feed and vertical tab around a limit are white space", async () => {
    const out = await r.text(
      '"x" "x" "0" 12 cp>str "1" cat 11 cp>str cat calculus:definite-integral',
    );
    expect(out).toBe("str:1/2");
  });

  test("a limit with a unit is read as a quantity, which this integral refuses", async () => {
    expect(await integral("2[m]")).toMatch(/^error E_RANGE/);
  });

  test("a register supplies a limit as text", async () => {
    const out = await r.text(
      ': f ( -- str ) "1" :> top "x" "x" "0" top calculus:definite-integral ; f',
    );
    expect(out).toBe("str:1/2");
  });

  test("a bad limit or point is E_COERCE", async () => {
    for (const bad of ["", "  ", "2x", "1+", "\u00a01"]) {
      expect(await integral(bad), JSON.stringify(bad)).toMatch(/^error E_COERCE/);
    }
    expect(await op("taylor", ["exp(x)", "x", "2x", 2])).toMatch(/^error E_COERCE/);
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

describe("a register supplies a limit or a point, in a compiled pipeline", () => {
  const places = [
    ["taylor point", "calculus:taylor", "point", "x^3", { order: 3 }],
    ["summation from", "calculus:summation", "from", "k", { to: "5" }],
    ["summation to", "calculus:summation", "to", "k", {}],
    ["definite-integral from", "calculus:definite-integral", "from", "x", { to: "3" }],
    ["definite-integral to", "calculus:definite-integral", "to", "x", {}],
    ["numeric-integral from", "calculus:numeric-integral", "from", "x", { to: "3" }],
    ["numeric-integral to", "calculus:numeric-integral", "to", "x", {}],
  ] as const;

  test.each(places)("%s", async (_name, name, param, integrand, others) => {
    const rt = await loadRuntime();
    const typed = await baked(rt, [step(name, { ...others, [param]: "2" })], integrand);
    expect(typed).not.toMatch(/^E_/);
    const use = step(name, { ...others, [param]: fromRegister() });
    // The register holds the raw input, as bytes.
    expect(await baked(await loadRuntime(), [register(), then("2", integrand), use], "2")).toBe(
      typed,
    );
    // The register holds a record, and the path reaches a number of it.
    const record = '{"n":2}';
    const field = step(name, { ...others, [param]: fromRegister("n") });
    expect(
      await baked(
        await loadRuntime(),
        [register(FROM_JSON), then(record, integrand), field],
        record,
      ),
    ).toBe(typed);
    // Bytes that are not UTF-8.
    expect(
      await baked(
        await loadRuntime(),
        [register(step("hex:decode")), then("ff", integrand), use],
        "ff",
      ),
    ).toBe("E_COERCE");
  });
});
