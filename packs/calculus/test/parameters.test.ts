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
 * Definite integrals with parameters. Expected values are quadrature of the integrand, computed independently at 50
 * digits, at fixed values of the parameter.
 */
import { beforeAll, describe, expect, test } from "vitest";
import { makeRunner } from "./helpers/runtime.js";
import type { Runner } from "./helpers/runtime.js";

let runner: Runner;
beforeAll(async () => {
  runner = await makeRunner();
}, 60_000);

const definite = (f: string, a: string, b: string): Promise<string> =>
  runner.text(`"${f}" "x" "${a}" sym:parse "${b}" sym:parse calculus:definite-integral`);

/** The value of a result, without its condition, at a = num/den. */
const at = async (out: string, num: number, den: number): Promise<[number, number]> => {
  const value = out.slice(4).split("  if ")[0];
  const text = await runner.text(
    `"${value}" sym:parse { { "a" ${num} ${den} rat:make } } >record sym:eval math:>num ` +
      `dup math:re math:>num swap math:im math:>num`,
  );
  const m = /^num:(\S+) num:(\S+)$/.exec(text);
  if (!m) throw new Error(`${out}: ${text}`);
  return [Number(m[1]), Number(m[2])];
};

type Row = readonly [a: string, num: number, den: number, re: number, im: number];

const check = async (f: string, from: string, to: string, row: Row): Promise<void> => {
  const [, num, den, re, im] = row;
  const [gre, gim] = await at(await definite(f, from, to), num, den);
  expect(Math.abs(gre - re)).toBeLessThan(1e-9);
  expect(Math.abs(gim - im)).toBeLessThan(1e-9);
};

describe("a parameter in the exponent or in the base of a power", () => {
  test.each<Row>([
    ["2", 2, 1, 1.4426950408889634, 0],
    ["1/2", 1, 2, 0.7213475204444817, 0],
    ["-3", -3, 1, -0.3967343460635731, 1.1345018801228812],
  ])("a^x from 0 to 1 at a = %s", async (...row) => {
    await check("a^x", "0", "1", row);
  });

  test.each<Row>([
    ["2", 2, 1, 2.3333333333333335, 0],
    ["-1/2", -1, 2, 0.8284271247461901, 0],
  ])("x^a from 1 to 2 at a = %s", async (...row) => {
    await check("x^a", "1", "2", row);
  });

  test("a power of x that may have a pole at 0 is refused", async () => {
    expect(await definite("x^a", "0", "1")).toMatch(/^error E_RANGE/);
    expect(await definite("x^a", "-1", "1")).toMatch(/^error E_RANGE/);
  });
});

describe("a logarithm whose argument has a parameter", () => {
  const f = "x+atan(x*a)";

  test("the result states that the parameter is real", async () => {
    expect(await definite(f, "0", "1")).toMatch(/ {2}if real\(a\)$/);
  });

  test.each<Row>([
    ["2", 2, 1, 1.2047892396855655, 0],
    ["-3/2", -3, 2, -0.08990872446678036, 0],
    ["10", 10, 1, 1.7403716484616716, 0],
  ])("x+atan(x*a) from 0 to 1 at a = %s", async (...row) => {
    await check(f, "0", "1", row);
  });

  test("where the condition fails the integrand need not be continuous", async () => {
    // at a = 3i the integrand is singular at x = 1/3, inside the interval: atan is not defined at i
    const out = await runner.text(
      `"${f}" sym:parse { { "a" cplx"0+3i" } { "x" 1 3 rat:make } } >record sym:eval math:>num`,
    );
    expect(out).toMatch(/^error E_/);
  });

  test("the word on expressions cannot carry the condition and refuses", async () => {
    expect(await runner.text('sym"x+atan(x*a)" "x" 0 1 calculus:integrate-def')).toMatch(
      /^error E_RANGE: .*real\(a\)/,
    );
  });

  test.each(["ln(x+a)", "1/(x+a)", "ln(x^2-a^2)", "ln(x^2+a)"])("%s is refused", async (g) => {
    expect(await definite(g, "0", "1")).toMatch(/^error E_RANGE/);
  });
});

describe("a pole at an irrational point outside the interval", () => {
  const value = async (f: string, a: string, b: string): Promise<number> => {
    const out = await runner.text(
      `"${f}" "x" "${a}" sym:parse "${b}" sym:parse calculus:definite-integral sym:parse ` +
        `{ } >record sym:eval math:>num math:re math:>num`,
    );
    if (!out.startsWith("num:")) throw new Error(out);
    return Number(out.slice(4));
  };

  test.each([
    ["1/(x^2-2)", "2", "3", 0.26127522869023995],
    ["1/(x^2-2)", "-3", "-2", 0.26127522869023995],
    ["1/(x^2-2)", "-1", "1", -1.246450480280461],
    ["1/(x^2-2)", "1.4143", "2", 3.0522588195709415],
    ["1/(x^2-2)^2", "2", "3", 0.07753833568458288],
    ["1/((x-1)^2*(x+1))", "2", "3", 0.1486337229729589],
    ["1/((x^2-3)*(x-5))", "2", "3", -0.14555499243066172],
    ["(x+1)/(x^2-2)^3", "3/2", "4", 6.552819363510053],
    ["1/(x^2+x-1)^2", "1", "2", 0.22783642361439838],
    ["1/(x^2-x-1)", "0", "1", -0.8608178819280081],
  ])("%s from %s to %s", async (f, a, b, integral) => {
    expect(Math.abs((await value(f, a, b)) - integral)).toBeLessThan(1e-9 * Math.abs(integral));
  });

  test.each([
    ["1/(x^2-2)", "1", "2"],
    ["1/(x^2-2)", "sqrt(2)", "3"],
    ["1/(x^2-2)", "1", "sqrt(2)"],
    ["1/(x^2-2)", "1.414213562373", "2"],
    ["1/(x^2-2)", "-2", "-1"],
    ["1/(x^2-2)^2", "0", "3"],
    ["1/(x^2-x-1)", "1", "2"],
    ["1/(x^2-x-1)", "-1", "0"],
  ])("%s from %s to %s is refused", async (f, a, b) => {
    expect(
      await runner.text(`"${f}" "x" "${a}" sym:parse "${b}" sym:parse calculus:definite-integral`),
    ).toMatch(/^error E_RANGE/);
  });
});

describe("sums", () => {
  const sum = (f: string, from: string, to: string): Promise<string> =>
    runner.text(`"${f}" "k" "${from}" sym:parse "${to}" sym:parse calculus:summation`);

  test("a constant factor of a sum of terms", async () => {
    const closed = await sum("a*(2^k+1)", "0", "n");
    for (const n of [-1, 0, 1, 5, 9]) {
      let want = 0;
      for (let k = 0; k <= n; k++) want += (3 / 7) * (2 ** k + 1);
      const got = await runner.text(
        `"${closed.slice(4)}" sym:parse { { "n" ${n} } { "a" 3 7 rat:make } } >record ` +
          `sym:eval math:>num`,
      );
      expect(Math.abs(Number(got.slice(4)) - want)).toBeLessThan(1e-9);
    }
  });

  test.each([
    ["0^(k-1)", "12", "n", "str:0"],
    ["3*0^(k-1)", "12", "n", "str:0"],
    ["0^(k-1)", "1", "5", "str:1"],
    ["0^(k-1)", "2", "5", "str:0"],
    ["0^(2*k-3)", "2", "n", "str:0"],
  ])("%s from %s to %s", async (f, from, to, want) => {
    expect(await sum(f, from, to)).toBe(want);
  });

  test("0^(k-1) from 1 to n is 1, and 0 for the empty sum", async () => {
    const closed = await sum("0^(k-1)", "1", "n");
    for (const [n, want] of [
      [0, 0],
      [1, 1],
      [7, 1],
    ] as const) {
      const got = await runner.text(
        `"${closed.slice(4)}" sym:parse { { "n" ${n} } } >record sym:eval math:>num`,
      );
      expect(Number(got.slice(4))).toBe(want);
    }
  });

  test.each([
    ["0^(k-1)", "0", "n"],
    ["0^(k-5)", "2", "n"],
    ["0^(3-k)", "1", "n"],
  ])("%s from %s to %s has a term with no value", async (f, from, to) => {
    expect(await sum(f, from, to)).toMatch(/^error E_/);
  });
});
