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
 * Taylor polynomials at a branch point: where a derivative within the order asked would need zero to a negative power
 * the op refuses, and no result holds zero to a negative or non-integer power. Expected values by hand.
 */
import { beforeAll, describe, expect, test } from "vitest";
import { makeRunner } from "./helpers/runtime.js";
import type { Runner } from "./helpers/runtime.js";

let runner: Runner;
beforeAll(async () => {
  runner = await makeRunner();
}, 60_000);

const taylor = (f: string, point: string, order: number): Promise<string> =>
  runner.text(`"${f}" "x" "${point}" sym:parse ${order} calculus:taylor`);

const REFUSED = "error E_RANGE: the function is not analytic at that point";

describe("Taylor polynomials at a branch point", () => {
  test.each([
    ["x^(1/2)", "0", 1],
    ["x^(1/2)", "0", 2],
    ["6/x^(1/2)", "0", 2],
    ["x^(8/3)", "0", 3],
    ["x^(7/2)", "0", 4],
    ["x^(1/3)*x", "0", 3],
    ["(x-1)^(3/2)", "1", 2],
    ["(x^2)^(1/2)", "0", 2],
    ["atan(x^(3/2))", "0", 2],
    ["x^a", "0", 0],
    ["x^a", "0", 1],
  ])("%s at %s to order %s is refused", async (f, point, order) => {
    expect(await taylor(f, point, order)).toBe(REFUSED);
  });

  test.each([
    ["x^(1/2)", "0", 0, "str:0"],
    ["x^(8/3)", "0", 2, "str:0"],
    ["x^(7/2)", "0", 3, "str:0"],
    ["x^4", "0", 5, "str:x^4"],
  ])("%s at %s to order %s", async (f, point, order, want) => {
    expect(await taylor(f, point, order)).toBe(want);
  });
});

describe("the derivative of a power of 0", () => {
  const derivative = (f: string, order = 1): Promise<string> =>
    runner.text(`"${f}" "x" ${order} calculus:derivative`);

  // 0^x is 0 for x > 0, 1 at 0 and has no value for x < 0
  test.each(["0^x", "0^(x^2)", "(x-x)^x", "x*0^x", "0^sin(x)"])("%s is refused", async (f) => {
    expect(await derivative(f)).toMatch(/^error E_RANGE: .*ln\(0\)/);
    expect(await derivative(f, 2)).toMatch(/^error E_RANGE: .*ln\(0\)/);
  });

  test.each([
    ["0^x", 0, "str:0^x"],
    ["x+0^2", 1, "str:1"],
    ["0^a*x", 1, "str:0^a"],
  ])("%s to order %s", async (f, order, want) => {
    expect(await derivative(f, order)).toBe(want);
  });
});
