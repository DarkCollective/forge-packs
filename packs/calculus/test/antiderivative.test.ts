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
    await agrees(row as unknown as Row);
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
    await agrees(row as unknown as Row);
  });
});

describe("one over the square root of a quadratic", () => {
  test.each<Row>([
    ["1/sqrt(4-x^2)", "1.0143", "1.675", 0.4608172115522842],
    ["1/sqrt(4-x^2)", "-0.5259", "1.0341", 0.8094794400495803],
    ["1/sqrt(x^2-4)", "-7.1908", "-6.5752", 0.09354828343867917],
    ["1/sqrt(x^2-4)", "-7.1333", "-6.9733", 0.023656576510521086],
    ["1/sqrt(x^2-4)", "3.2416", "5.0719", 0.5189098721088669],
    ["1/sqrt(x^2-4)", "3.0456", "5.9095", 0.7640678384000873],
    ["1/sqrt(x^2-4)", "-0.1244", "0.8786", 0.0, -0.5170594871309202],
    ["1/sqrt(x^2-4)", "-1.317", "1.7698", 0.0, -1.8051031509473758],
    ["1/sqrt(3+x^2)", "-6.1817", "5.8673", 3.918849735998299],
    ["1/sqrt(3+x^2)", "-5.9546", "-0.377", 1.7325380347046626],
    ["1/sqrt(2*x^2+3*x+5)", "-1.2346", "-0.5987", 0.31816709288133327],
    ["1/sqrt(2*x^2+3*x+5)", "-4.2164", "5.9444", 2.770438887399144],
    ["1/sqrt(2*x^2-3*x-7)", "-4.8867", "-4.5757", 0.043160200636641825],
    ["1/sqrt(2*x^2-3*x-7)", "-4.9759", "-1.4068", 0.9422309222832748],
    ["1/sqrt(2*x^2-3*x-7)", "3.7849", "5.385", 0.3587297875935441],
    ["1/sqrt(2*x^2-3*x-7)", "3.1058", "5.9328", 0.7242725752501278],
    ["1/sqrt(2*x^2-3*x-7)", "1.8756", "2.559", 0.0, -0.3688138271663487],
    ["1/sqrt(2*x^2-3*x-7)", "-0.2011", "1.9431", 0.0, -0.7954153948398442],
    ["5/sqrt(-3*x^2+2*x+4)", "-0.1848", "0.5972", 1.925692533191293],
    ["5/sqrt(-3*x^2+2*x+4)", "-0.0212", "0.1537", 0.4313339640318547],
    ["1/sqrt(-x^2+100*x-2499)", "49.6884", "50.3034", 0.6251352307226792],
    ["1/sqrt(-x^2+100*x-2499)", "50.2005", "50.9287", 0.9890234227547275],
    ["1/sqrt(1-100*x^2)", "-0.066", "-0.0038", 0.06828096095890059],
    ["1/sqrt(1-100*x^2)", "-0.0016", "0.0834", 0.10023186101578488],
  ])("%s from %s to %s", async (...row) => {
    await agrees(row as unknown as Row);
  });

  test.each(["1/sqrt(-x^2-1)", "1/sqrt((x-1)^2)", "1/sqrt(a*x^2+1)", "1/sqrt(x^4+1)"])(
    "%s is refused",
    async (f) => {
      expect(await runner.text(`"${f}" "x" calculus:antiderivative`)).toMatch(/^error E_RANGE/);
    },
  );

  test("a definite integral through the inverse sine or hyperbolic sine", async () => {
    const definite = (f: string, a: string, b: string): Promise<string> =>
      runner.text(`"${f}" "x" "${a}" sym:parse "${b}" sym:parse calculus:definite-integral`);
    // asinh(1/sqrt(3)) and asin(1/2)
    expect(await definite("1/sqrt(3+x^2)", "0", "1")).not.toMatch(/^error/);
    expect(await definite("1/sqrt(4-x^2)", "0", "1")).toBe("str:1/6*pi");
    expect(await definite("1/sqrt(4-x^2)", "0", "3")).toMatch(/^error E_RANGE/);
    expect(await definite("1/sqrt(x^2-4)", "1", "3")).toMatch(/^error E_RANGE/);
    expect(await definite("1/sqrt(x^2-4)", "-3", "3")).toMatch(/^error E_RANGE/);
  });

  test.each<[string, string, string, number]>([
    ["1/sqrt(x^2-4)", "3", "4", 0.3545342468056098],
    ["1/sqrt(x^2-4)", "-4", "-3", 0.3545342468056098],
    ["1/sqrt(2*x^2-3*x-7)", "-4", "-2", 0.47540143530599],
    ["1/sqrt(3+x^2)", "0", "1", 0.5493061443340549],
    ["1/sqrt(x^2-1)", "2", "3", 0.44578927711426936],
  ])("the definite integral of %s from %s to %s", async (f, a, b, integral) => {
    const out = await runner.text(
      `"${f}" "x" "${a}" sym:parse "${b}" sym:parse calculus:definite-integral sym:parse ` +
        `{ } >record sym:eval math:>num math:re math:>num`,
    );
    expect(out).toMatch(/^num:/);
    expect(Math.abs(Number(out.slice(4)) - integral)).toBeLessThan(1e-9);
  });
});

describe("squares of the hyperbolic functions", () => {
  test.each<Row>([
    ["sinh(x)^2", "-0.5592", "2.7407", 28.71401456558683],
    ["sinh(x)^2", "-2.1436", "-1.9236", 3.128547188052909],
    ["cosh(x)^2", "-0.0155", "2.2092", 11.489024254581672],
    ["cosh(x)^2", "-1.6433", "2.2346", 16.187672658979608],
    ["1/sinh(x)^2", "-2.8609", "-2.0722", 0.02564748642754097],
    ["1/sinh(x)^2", "-1.477", "-0.6729", 0.5939177792055313],
    ["1/sinh(x)^2", "1.71", "2.9165", 0.06176169210063712],
    ["1/sinh(x)^2", "2.6413", "2.9926", 0.005166164875493475],
    ["3*sinh(2*x-1)^2", "-1.6002", "-0.0213", 830.6385902909556],
    ["3*sinh(2*x-1)^2", "-0.4059", "1.916", 57.59370143227492],
    ["cosh(x/3+2)^2", "1.0604", "1.0883", 0.7934558195480967],
    ["cosh(x/3+2)^2", "-2.8705", "-0.4679", 13.205536792464008],
    ["1/sinh(1-2*x)^2", "-0.7175", "-0.3151", 0.032171593940137834],
    ["1/sinh(1-2*x)^2", "-0.2993", "-0.2936", 0.0010257626719865297],
    ["1/sinh(1-2*x)^2", "1.5146", "1.7047", 0.009438135717383108],
    ["1/sinh(1-2*x)^2", "0.9578", "2.3592", 0.19020023175992273],
    ["sin(-2*x)^2", "-2.4561", "2.1759", 2.282100047204552],
    ["sin(-2*x)^2", "-1.9858", "0.0815", 0.869115130291989],
  ])("%s from %s to %s", async (...row) => {
    await agrees(row as unknown as Row);
  });
});

test("1/sinh(x)^2 has no definite integral across 0", async () => {
  const definite = (a: string, b: string): Promise<string> =>
    runner.text(`"1/sinh(x)^2" "x" "${a}" sym:parse "${b}" sym:parse calculus:definite-integral`);
  expect(await definite("-1", "1")).toMatch(/^error E_RANGE/);
  expect(await definite("1", "2")).not.toMatch(/^error/);
});
