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
 * Points at which digits were lost: the density far out, a tail that is the difference of 1 and a number close to it,
 * deep tails of large shapes and the binomial close to n. The expected values were computed independently at 50 digits,
 * for the arguments as rounded to floats.
 */
import type { Baker } from "@forge/worker";
import { afterAll, beforeAll, describe, expect, test } from "vitest";
import { out, startBaker } from "./run.js";

let baker: Baker;
beforeAll(async () => {
  baker = await startBaker();
}, 60_000);
afterAll(async () => {
  await baker.dispose();
});

describe("precision", () => {
  test.each([
    ["normal", "34.87", { what: "pdf" }, 3.6975155096203997e-265, 1e-14],
    ["normal", "2.1196897", { what: "sf" }, 0.01701611109496696, 1e-14],
    [
      "chi-square",
      "1.5608",
      { what: "sf", df: "0.1" },
      0.01675286091877602,
      1e-13,
    ],
    [
      "chi-square",
      "45905.736",
      { what: "sf", df: "35605.6" },
      7.633583802269848e-275,
      5e-13,
    ],
    [
      "binomial",
      "897727",
      { what: "pmf", n: "897728", p: "0.99994424" },
      9.104805938479882e-21,
      5e-12,
    ],
    [
      "binomial",
      "0",
      { what: "pmf", n: "1000000", p: "0.00067685" },
      8.876754967693644e-295,
      5e-13,
    ],
  ] as const)("%s %s %o", async (op, input, params, want, bound) => {
    const got = Number(await out(baker, op, input, params, { approx: true }));
    expect([Math.abs(got / want - 1) < bound, got]).toEqual([true, got]);
  });
});

// Far in the lower tail of a large df the iteration overshot to where the density underflows, and dividing by the slope
// overflowed. The quantiles were solved at 50 digits.
describe("chi-square quantiles far in a tail", () => {
  test.each([
    ["8.230408146646e-16", "4102.6", 3422.133674524155],
    ["4.433758090896e-13", "497102", 490009.06317304965],
    ["1e-200", "4000", 1868.7462387464213],
    ["5.36456099748507e-26", "163.8", 38.876898661227465],
    ["1.487265968519415e-22", "32647.5", 30230.224046659896],
    ["2.1410654138148177e-13", "398481.8", 392047.0945715863],
    ["0.9999999999987321", "55141.3", 57498.46273778438],
    ["0.9999999999028684", "1263.6", 1610.418165612991],
  ])("p = %s with df %s", async (p, df, want) => {
    const got = Number(
      await out(
        baker,
        "chi-square",
        p,
        { what: "quantile", df },
        { approx: true },
      ),
    );
    expect([Math.abs(got / want - 1) < 1e-14, got]).toEqual([true, got]);
  });
});

// Near 1/2 the tail differs from 1/2 by little, and solving on the tail kept few digits of the difference. The first
// row holds the t quantile to the figure the op states above 100 degrees of freedom. Solved at 50 digits.
describe("normal and t quantiles", () => {
  test.each([
    ["student-t", "0.9847683", { df: "593488" }, 2.1640175511020976, 4e-11],
    [
      "student-t",
      "0.499999999998",
      { df: "100.822" },
      -5.025702728611473e-12,
      1e-13,
    ],
    ["normal", "0.500000000001", {}, 2.506628274631e-12, 1e-12],
  ] as const)("%s at p = %s %o", async (op, p, params, want, bound) => {
    const got = Number(
      await out(
        baker,
        op,
        p,
        { what: "quantile", ...params },
        { approx: true },
      ),
    );
    expect([Math.abs(got / want - 1) < bound, got]).toEqual([true, got]);
  });
});
