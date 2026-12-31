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
 * The far tails of Student's t and the chi-square quantile that underflows. The expected values were computed
 * independently at 50 digits (the regularized incomplete beta and gamma functions, and their inverses).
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

const APPROX = { approx: true } as const;

const near = async (
  op: string,
  input: string,
  params: Record<string, string>,
  want: number,
): Promise<void> => {
  const got = Number(await out(baker, op, input, params, APPROX));
  expect([input, params, Math.abs(got / want - 1) < 5e-13, got]).toEqual([
    input,
    params,
    true,
    got,
  ]);
};

describe("Student's t far out", () => {
  test.each([
    ["-1e149", "1", "cdf", 3.183098861837907e-150],
    ["-1e151", "1", "cdf", 3.183098861837907e-152],
    ["-1e200", "1", "cdf", 3.1830988618379067e-201],
    ["1e200", "1", "sf", 3.1830988618379067e-201],
    ["-1e200", "0.1", "cdf", 4.173803137173218e-21],
    ["-1e308", "0.1", "cdf", 6.615032178778671e-32],
    ["-100000000000000000000", "3", "cdf", 1.1026577908435841e-60],
    ["1e155", "0.1", "pdf", 1.3198724418623565e-172],
    ["1e-149", "1", "quantile", -3.1830988618379066e148],
    ["1e-151", "1", "quantile", -3.183098861837907e150],
    ["1e-200", "1", "quantile", -3.183098861837907e199],
    ["1e-300", "1", "quantile", -3.1830988618379066e299],
    ["1e-20", "0.1", "quantile", -1.604425705666569e196],
  ])("%s df %s %s", async (x, df, what, want) => {
    await near("student-t", x, { what, df }, want);
  });

  test("a tail under the smallest float is 0, and a quantile over the largest is E_RANGE", async () => {
    expect(
      await out(
        baker,
        "student-t",
        "-1e200",
        { what: "cdf", df: "1000000" },
        APPROX,
      ),
    ).toBe("0.0");
    expect(
      await out(
        baker,
        "student-t",
        "1e-300",
        { what: "quantile", df: "0.1" },
        APPROX,
      ),
    ).toBe("error E_RANGE");
  });
});

describe("the chi-square quantile close to 0", () => {
  test.each([
    ["1e-14", "0.1", 1.1689264114572998e-280],
    ["1e-15", "0.1", 1.1689264114573e-300],
    ["1e-280", "2", 2e-280],
  ])("p %s df %s", async (p, df, want) => {
    await near("chi-square", p, { what: "quantile", df }, want);
  });

  test("is 0 under the smallest float", async () => {
    for (const [p, df] of [
      ["1e-200", "0.1"],
      ["1e-300", "1"],
    ] as const) {
      expect(
        await out(baker, "chi-square", p, { what: "quantile", df }, APPROX),
      ).toBe("0.0");
    }
  });
});
