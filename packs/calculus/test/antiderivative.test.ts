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
 * Antiderivatives compared with quadrature of the integrand, computed independently at 50 digits, on seeded intervals
 * on each side of every singular point and cut: F(b) - F(a) is the integral from a to b.
 */
import { beforeAll, describe, expect, test } from "vitest";
import { makeRunner } from "./helpers/runtime.js";
import type { Runner } from "./helpers/runtime.js";

let runner: Runner;
beforeAll(async () => {
  runner = await makeRunner();
}, 60_000);

/** The integrand, the limits and the integral, with its imaginary part where the integrand is not real there. */
type Row = readonly [f: string, a: string, b: string, integral: number, imaginary?: number];

/** F(b) - F(a), as its real and imaginary parts. */
const difference = async (f: string, a: string, b: string): Promise<[number, number]> => {
  // exact points, so that a logarithm of a negative number is its complex value
  const exact = (x: string): string => `${Math.round(Number(x) * 10000)} 10000 rat:make`;
  const at = (x: string): string => `{ { "x" ${exact(x)} } } >record sym:eval math:>num`;
  const out = await runner.text(
    `"${f}" "x" calculus:antiderivative sym:parse dup ${at(b)} swap ${at(a)} - ` +
      `dup math:re math:>num swap math:im math:>num`,
  );
  const m = /^num:(\S+) num:(\S+)$/.exec(out);
  if (!m) throw new Error(`${f}: ${out}`);
  return [Number(m[1]), Number(m[2])];
};

const agrees = async ([f, a, b, integral, imaginary = 0]: Row): Promise<void> => {
  const [re, im] = await difference(f, a, b);
  const bound = 1e-9 * Math.max(1, Math.abs(integral), Math.abs(imaginary));
  expect(Math.abs(re - integral), `${f} from ${a} to ${b}: ${re}`).toBeLessThan(bound);
  expect(Math.abs(im - imaginary), `${f} from ${a} to ${b}: ${im}i`).toBeLessThan(bound);
};

describe("powers of a quadratic (reduction formula)", () => {
  test.each<Row>([
    ["1/(x^2+1)^2", "-2.8208", "-1.7467", 0.03151073447390614],
    ["1/(x^2+1)^2", "-1.4244", "-0.7304", 0.16091179108028958],
    ["1/(x^2+1)^2", "2.2759", "2.7281", 0.008749293297972449],
    ["1/(x^2+1)^2", "2.7408", "3.1118", 0.004099426663825624],
    ["x/(x^2+1)^2", "-0.9034", "0.1371", -0.21546473671379973],
    ["x/(x^2+1)^2", "-1.3743", "-0.3094", -0.283229265325099],
    ["(3*x+2)/(x^2+2*x+5)^3", "-4.5498", "-1.8836", -0.03668189093742537],
    ["(3*x+2)/(x^2+2*x+5)^3", "-1.9355", "-1.1105", -0.025397360560295554],
    ["(3*x+2)/(x^2+2*x+5)^3", "-0.9265", "3.8376", 0.028542730863405124],
    ["(3*x+2)/(x^2+2*x+5)^3", "0.1778", "4.5402", 0.020738468900328225],
    ["1/(x^2-2)^2", "-4.9926", "-2.7716", 0.019453230873452403],
    ["1/(x^2-2)^2", "-4.9668", "-1.9391", 0.10849487970162076],
    ["1/(x^2-2)^2", "-0.1813", "0.2515", 0.11006863587194106],
    ["1/(x^2-2)^2", "-0.5081", "0.9733", 0.5198531624874901],
    ["1/(x^2-2)^2", "2.6053", "3.7906", 0.021217800518709643],
    ["1/(x^2-2)^2", "1.9874", "4.8373", 0.09414765712211702],
    ["1/(x^2+x+1)^6", "-0.7331", "0.2815", 3.003242948305094],
    ["1/(x^2+x+1)^6", "-1.5241", "0.2171", 3.721699073422006],
    ["1/((x-1)^2*(x^2+4)^2)", "-1.4617", "0.2172", 0.04860800782188059],
    ["1/((x-1)^2*(x^2+4)^2)", "-1.8655", "-0.4309", 0.014330753086468547],
    ["1/((x-1)^2*(x^2+4)^2)", "1.432", "3.3977", 0.03567258551462777],
    ["1/((x-1)^2*(x^2+4)^2)", "2.1426", "2.472", 0.002294723972005155],
  ])("%s from %s to %s", async (...row) => {
    await agrees(row);
  });

  test("a quadratic to a power over 6 is refused", async () => {
    expect(await runner.text('"1/(x^2+1)^7" "x" calculus:antiderivative')).toMatch(
      /^error E_RANGE: no closed form found/,
    );
  });
});

describe("antiderivatives whose integrand is real on part of the line only", () => {
  test.each<Row>([
    ["sqrt(-x)", "-3.9442", "-0.8411", 4.707866473531511],
    ["sqrt(-x)", "-4.3535", "-0.3192", 5.935503553219531],
    ["sqrt(-x)", "3.0255", "4.9014", 0.0, 3.725811536013598],
    ["sqrt(-x)", "0.0179", "0.7357", 0.0, 0.4190911875514019],
    ["sqrt(x-3)", "0.4519", "0.7163", 0.0, 0.41090999860370897],
    ["sqrt(x-3)", "-2.3714", "1.0388", 0.0, 6.468258119454446],
    ["sqrt(x-3)", "3.7108", "4.6938", 1.0700974047883356],
    ["sqrt(x-3)", "5.951", "6.3415", 0.6925448543413816],
    ["x*ln(x-3)", "1.2862", "2.2706", 0.23319490792412018, 5.499851044491841],
    ["x*ln(x-3)", "-3.4539", "-0.0432", -9.872441986320466, -18.73576581770552],
    ["x*ln(x-3)", "5.8367", "7.6376", 16.00742163214902],
    ["x*ln(x-3)", "3.8578", "7.0154", 15.084207764576806],
    ["sqrt(x-100)", "85.8918", "98.5722", 0.0, 34.190373105087936],
    ["sqrt(x-100)", "81.9659", "93.3744", 0.0, 39.68679479698619],
    ["sqrt(x-100)", "108.9189", "127.2487", 77.06874907751654],
    ["sqrt(x-100)", "132.6101", "136.8003", 24.681186366266886],
  ])("%s from %s to %s", async (...row) => {
    await agrees(row);
  });
});
