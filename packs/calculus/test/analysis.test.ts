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
 * Limits, integrals to infinity, narrow peaks and differential equations: known values, refusals, and the formula of a
 * differential equation against its numeric solution.
 */
import { beforeAll, describe, expect, test } from "vitest";
import { makeRunner } from "./helpers/runtime.js";
import type { Options, Runner } from "./helpers/runtime.js";

let r: Runner;
beforeAll(async () => {
  r = await makeRunner();
});

/** The text an op leaves, or `error CODE: message`. */
async function op(name: string, args: (string | number)[], options?: Options): Promise<string> {
  const src = args.map((a) => (typeof a === "number" ? String(a) : JSON.stringify(a))).join(" ");
  return (await r.text(`${src} calculus:${name}`, options)).replace(/^str:/, "");
}
const limit = (e: string, point: string, side = "both", options?: Options): Promise<string> =>
  op("limit", [e, "x", point, side], options);

/** The value of an expression at x, as a double. */
async function at(expr: string, x: number): Promise<number> {
  const out = await r.text(
    `${JSON.stringify(expr)} sym:parse { } >record "x" ${x.toFixed(12)} put sym:eval math:>num math:re`,
  );
  const m = /^num:(.*)$/.exec(out);
  if (!m) throw new Error(`${expr} at ${x}: ${out}`);
  return Number(m[1]);
}

describe("limit", () => {
  test.each([
    ["(x^2-1)/(x-1)", "1", "2"],
    ["(sin(x)-x)/x^3", "0", "-1/6"],
    ["(tan(x)-sin(x))/x^3", "0", "1/2"],
    ["(sin(x)/x)^(1/x^2)", "0", "exp(-1/6)"],
    ["1/x^2-1/sin(x)^2", "0", "-1/3"],
    ["(1+a/x)^x", "oo", "exp(a)"],
    ["x^100/exp(x)", "oo", "0"],
    ["ln(x)/x", "oo", "0"],
    ["ln(ln(x))/ln(x)", "oo", "0"],
    ["x^(1/x)", "oo", "1"],
    ["(2^x+3^x)^(1/x)", "oo", "3"],
    ["(1-tanh(x))*exp(2*x)", "oo", "2"],
    ["sqrt(x^2+x)+x", "-oo", "-1/2"],
    ["atan(x)", "-oo", "-1/2*pi"],
    ["x*exp(x)", "-oo", "0"],
    ["(x-a)/(x^2-a^2)", "a", "1/2*a^-1"],
    ["x*sin(1/x)", "0", "0"],
    ["(sqrt(x)-2)/(x-4)", "4", "1/4"],
    ["(x+1)*sin(1/ln(x))", "oo", "oo"],
    ["(x^3)^(1/ln(x)^2)", "oo", "1"],
    ["sqrt(x)", "0", "0"],
    ["1/x^2", "0", "oo"],
  ])("%s at %s is %s", async (e, point, expected) => {
    expect(await limit(e, point)).toBe(expected);
  });

  test("from one side", async () => {
    expect(await limit("exp(1/x)", "0", "left")).toBe("0");
    expect(await limit("exp(1/x)", "0", "right")).toBe("oo");
    expect(await limit("tan(x)", "pi/2", "left")).toBe("oo");
    expect(await limit("abs(x)/x", "0", "left")).toBe("-1");
  });

  test.each([
    ["1/x", "0", "the two sides differ: -oo from the left and oo from the right"],
    ["sin(x)", "oo", "keeps oscillating"],
    ["a*x", "oo", "the sign of a is not known"],
    ["exp(exp(x))", "oo", "an exponential of an exponential"],
    ["floor(x)", "1", "has no series"],
    ["ln(-x^2)", "0", "not real"],
    ["x", "x", "cannot hold the variable"],
  ])("%s at %s is refused", async (e, point, message) => {
    expect(await limit(e, point)).toContain(message);
  });

  test("degrees are refused", async () => {
    expect(await limit("sin(x)/x", "0", "both", { "math.angle": "deg" })).toContain("set to rad");
  });
});

describe("integrals to infinity", () => {
  test.each([
    ["exp(-x^2)", "0", "oo", "1/2*sqrt(pi)"],
    ["x^3*exp(-x)", "0", "oo", "6"],
    ["x^2*exp(-x^2/2)", "-oo", "oo", "sqrt(2*pi)"],
    ["x*exp(-x^2)", "0", "oo", "1/2"],
    ["1/x^2", "1", "oo", "1"],
    ["1/(x*(x+1))", "1", "oo", "ln(2)"],
    ["exp(-x)*sin(x)", "0", "oo", "1/2"],
    ["exp(x)", "-oo", "0", "1"],
    ["exp(-x)", "oo", "0", "-1"],
  ])("%s from %s to %s is %s", async (e, from, to, expected) => {
    expect(await op("definite-integral", [e, "x", from, to])).toBe(expected);
  });

  test("a pole inside and a divergent one are refused", async () => {
    expect(await op("definite-integral", ["1/x", "x", "1", "oo"])).toContain("diverges");
    expect(await op("definite-integral", ["1/(x^2-4)", "x", "0", "oo"])).toContain(
      "no exact value",
    );
    expect(await op("numeric-integral", ["1/x", "x", "1", "oo"])).toContain("did not converge");
    expect(await op("numeric-integral", ["exp(x)", "x", "0", "oo"])).toContain("error E_RANGE");
  });

  test.each([
    ["exp(-x^2)", "0", "3000", Math.sqrt(Math.PI) / 2],
    ["exp(-(x-1234.5)^2)", "0", "100000", Math.sqrt(Math.PI)],
    ["1/(1+(x-1500)^2*1000000)", "0", "3000", (2 * Math.atan(1.5e6)) / 1000],
    ["exp(-(x-50)^2)", "-oo", "oo", Math.sqrt(Math.PI)],
    ["x^3/(exp(x)-1)", "0", "oo", Math.PI ** 4 / 15],
    ["sech(x)", "-oo", "oo", Math.PI],
    ["exp(-x)/sqrt(x)", "0", "oo", Math.sqrt(Math.PI)],
  ])("%s from %s to %s as a decimal", async (e, from, to, expected) => {
    const [value = "", error = ""] = (await op("numeric-integral", [e, "x", from, to])).split("\n");
    expect(Math.abs(Number(value) - expected)).toBeLessThan(1e-9);
    expect(Number(error)).toBeLessThan(1e-9);
  });
});

/** [equation, start conditions, start values, from, to] */
const EQUATIONS: [string, string, string, number, number][] = [
  ["y''-3*y'+2*y=exp(x)", "y(0)=1, y'(0)=0", "1,0", 0, 1],
  ["y''+2*y'+5*y=x^2", "y(0)=1, y'(0)=-1", "1,-1", 0, 2],
  ["y''+4*y=x*cos(2*x)", "y(0)=0, y'(0)=1", "0,1", 0, 2],
  ["y''+y=1/cos(x)", "y(0)=1, y'(0)=0", "1,0", 0, 1],
  ["y'''+3*y''+3*y'+y=exp(-x)", "y(0)=1, y'(0)=0, y''(0)=2", "1,0,2", 0, 2],
  ["x^2*y''+x*y'-4*y=0", "y(1)=1, y'(1)=0", "1,0", 1, 2],
  ["y'+y/x=x", "y(1)=2", "2", 1, 3],
  ["y'=x*(1+y)", "y(0)=0", "0", 0, 1.5],
  ["y'=y*(2-y)", "y(0)=1/3", "1/3", 0, 2],
  ["y'=1-y^2", "y(0)=0", "0", 0, 1],
  ["y'=x/y", "y(0)=-2", "-2", 0, 2],
  ["y'=1+y^2", "y(0)=1/4", "1/4", 0, 1],
  ["y'=exp(-y)*x", "y(0)=1/2", "1/2", 0, 2],
];

describe("differential equations", () => {
  test.each(EQUATIONS)("%s: the formula and the decimals agree", async (e, start, ys, a, b) => {
    const formula = await op("differential-equation", [e, "x", start]);
    expect(formula).toMatch(/^y = [^\n]*$/);
    const decimals = await op("numeric-differential-equation", [e, "x", `${a}`, `${b}`, ys, 1]);
    const end = Number(/: y = ([^,\n]+)/.exec(decimals)?.[1]);
    const exact = await at(formula.slice(4), b);
    expect(Math.abs(end - exact)).toBeLessThanOrEqual(1e-7 * (1 + Math.abs(exact)));
  });

  test.each([
    ["y''+w^2*y=0", "", "y = C1*cos(w*x)+C2*sin(w*x)"],
    ["y''+w^2*y=0", "y(0)=a, y'(0)=b", "y = a*cos(w*x)+b*w^-1*sin(w*x)"],
    ["m*y''+k*y=0", "", "y = C1*cos(x*sqrt(k*m^-1))+C2*sin(x*sqrt(k*m^-1))"],
    ["y''''-y=0", "", "y = C1*exp(-x)+C2*exp(x)+C3*cos(x)+C4*sin(x)"],
    ["y''=0", "", "y = C1+C2*x"],
    ["y'=y^2", "y(0)=0", "y = 0"],
  ])("%s with '%s'", async (e, start, expected) => {
    expect(await op("differential-equation", [e, "x", start])).toBe(expected);
  });

  test.each([
    ["differential-equation", ["y''+y=0", "x", "y(0)=0"], "give 2 starting conditions"],
    ["differential-equation", ["y=x", "x", ""], "there is no derivative"],
    [
      "differential-equation",
      ["y''+y^2=0", "x", ""],
      "it is not linear, and above the first order",
    ],
    ["numeric-differential-equation", ["y'=a*y", "x", "0", "1", "1", 1], "no value: a"],
    ["numeric-differential-equation", ["y''=y", "x", "0", "1", "1", 1], "for y, y'"],
    ["numeric-differential-equation", ["y'=1/x", "x", "0", "1", "1", 1], "no value at the start"],
    ["numeric-differential-equation", ["y'=y^2", "x", "0", "2", "1", 1], "stopped at x = 1"],
  ])("%s of %j is refused", async (name, args, message) => {
    const out = await op(name, args);
    expect(out).toMatch(/^error E_/);
    expect(out).toContain(message);
  });
});
