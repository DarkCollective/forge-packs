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
 * The decimal results near a rate of 0, where (1 + e)^(1/m) - 1 and ln(1 + r) cancel in floating point. The expected
 * values were computed independently at 50 digits.
 */
import { createBakerCore } from "@forge/worker";
import type { Baker } from "@forge/worker";
import { afterAll, beforeAll, describe, expect, test } from "vitest";
import { KERNEL, loader, outcome } from "./helpers/run.js";

let baker: Baker;
beforeAll(async () => {
  baker = createBakerCore({ packLoader: loader(true) });
  await baker.init({ packs: [...KERNEL, "finance"] });
}, 60_000);
afterAll(async () => {
  await baker.dispose();
});

async function near(
  op: string,
  input: string,
  params: Record<string, string>,
  want: number,
): Promise<void> {
  const r = await outcome(baker, op, input, params, true);
  const text = r.ok ? r.text : r.message;
  const got = Number(text.replace("~", ""));
  expect([input, params, Math.abs(got / want - 1) < 1e-14, text]).toEqual([
    input,
    params,
    true,
    text,
  ]);
}

describe("decimals near a rate of 0", () => {
  test.each([
    ["0.041", "1000", 0.0401825969317537492143],
    ["0.000001", "12", 9.999995416669594905e-7],
    ["-0.5", "365", -0.6924894421679585167],
    ["0.05", "12", 0.04888948540377961926],
    ["-0.999", "2", -1.936754446796632413],
  ])("the nominal rate of %s compounded %s times", async (e, m, want) => {
    await near("finance:nominal-rate", e, { compounds: m }, want);
  });

  test.each([
    ["0.0000001", "2", 6931472.152173037598],
    ["0.00001", "2", 69315.06462900719115],
    ["0.0000001", "1.000001", 9.999995500003074998],
    ["0.00001", "1.000001", 0.10000044999895000472],
  ])("the number of periods at rate %s to %s", async (rate, fv, want) => {
    await near("finance:number-of-periods", "-1", { rate, pmt: "0", fv }, want);
  });
});
