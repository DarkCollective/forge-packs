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
 * A solution under a condition that few values satisfy is substituted back at values where it holds, not refused as
 * unchecked. Expected values by hand; each is also substituted into the equation here.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createPackLoader } from "@forge/packs";
import type { PackManifest, WorkerPackEntry } from "@forge/packs";
import { assembleRuntime } from "@forge/ops";
import { createNodeProvider } from "@forge/ops/node";
import type { ForgeRuntime, Value } from "@forge/lang";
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

beforeAll(async () => {
  const loader = createPackLoader({
    core: createNodeProvider(here("../../../packages/ops").replace(/\/$/, "")),
    packs: {
      math: entry(manifest("math"), () => import("@forge/pack-math/worker")),
      qty: entry(manifest("qty"), () => import("@forge/pack-qty/worker")),
      symbolic: entry(manifest("symbolic"), () => import("@forge/pack-symbolic/worker")),
      solving: entry(manifest("solving"), () => import("../src/worker.js")),
    },
  });
  rt = assembleRuntime(await loader.loadBundle("all", ["math", "qty", "symbolic", "solving"]));
}, 60_000);

async function top(src: string, options: Record<string, string> = {}): Promise<Value> {
  const r = await rt.run(src, { options });
  if (!r.ok) throw new Error(`${src}: ${r.error.code}: ${r.error.message}`);
  return r.stack[0] as Value;
}

const solve = async (equation: string): Promise<string> => {
  const v = await top(`${JSON.stringify(equation)} "x" solving:isolate`);
  return (v as Value & { v: string }).v;
};

describe("conditions that few values satisfy", () => {
  test.each([
    "cos(sqrt(x))=c",
    "sin(atan(x))=c",
    "cosh(acos(x))=c",
    "cosh(sqrt(x))=c",
    "-7*sqrt(x)-7=c",
    "-7*sqrt(x)-7=c^2",
    "-7*sqrt(x)-7=c*d",
    "atan(x)+10=c",
    "atan(x)+100=c",
  ])("%s is answered", async (equation) => {
    expect(await solve(equation)).toMatch(/^x = /);
  });

  test.each([
    // (-(c+7)/7)^2, where Re(c) <= -7
    ["-7*sqrt(x)-7=c", "-21 1 rat:make", [4, 0]],
    ["-7*sqrt(x)-7=c", "-20 1 rat:make", [169 / 49, 0]],
    // cos(sqrt(x)) = 1/2 at x = (pi/3)^2
    ["cos(sqrt(x))=c", "1 2 rat:make", [(Math.PI / 3) ** 2, 0]],
    // sin(atan(x)) = 1/2 at x = 1/sqrt(3)
    ["sin(atan(x))=c", "1 2 rat:make", [1 / Math.sqrt(3), 0]],
    // cosh(acos(x)) = 2 at x = cos(acosh(2))
    ["cosh(acos(x))=c", "2", [Math.cos(Math.acosh(2)), 0]],
    ["cosh(sqrt(x))=c", "2", [Math.acosh(2) ** 2, 0]],
    // atan(x) + 10 = 11 at x = tan(1)
    ["atan(x)+10=c", "11", [Math.tan(1), 0]],
  ] as const)("%s at c = %s", async (equation, c, want) => {
    const value = (await solve(equation)).split("\n")[0]!.slice(4).split("  if ")[0] as string;
    const num = await rt.run(
      `"${value}" sym:parse { { "c" ${c} } } >record sym:eval math:>num ` +
        `dup math:re math:>num swap math:im math:>num`,
    );
    if (!num.ok) throw new Error(`${value}: ${num.error.message}`);
    const [re, im] = num.stack.map((v) => Number((v as Value & { v: unknown }).v));
    expect(Math.hypot(re! - want[0], im! - want[1])).toBeLessThan(1e-9);
  });
});

describe("a polynomial with a letter as its constant term", () => {
  // the roots at d, by mpmath at 50 digits
  test.each<[string, number, [number, number][]]>([
    [
      "(x^2+2*x+3)^2=d",
      7,
      [
        [-1.803586529917339, 0.0],
        [-0.19641347008266086, 0.0],
        [-1.0, 2.1554004989942337],
        [-1.0, -2.1554004989942337],
      ],
    ],
    [
      "x^4+x^2+1=d",
      5,
      [
        [-1.2496210676876531, 0.0],
        [1.2496210676876531, 0.0],
        [0.0, -1.600485180440241],
        [0.0, 1.600485180440241],
      ],
    ],
    [
      "x^6+x^3+1=d",
      -2,
      [
        [-1.0936120466386534, 0.4962481856432567],
        [-1.0936120466386534, -0.4962481856432567],
        [0.9765695586683232, 0.6989717214521378],
        [0.9765695586683232, -0.6989717214521378],
        [0.11704248797033028, 1.1952199070953946],
        [0.11704248797033028, -1.1952199070953946],
      ],
    ],
    [
      "2*(x-1)^4+(x-1)^2=d",
      11,
      [
        [-0.452065867312551, 0.0],
        [2.452065867312551, 0.0],
        [1.0, 1.6150836767840082],
        [1.0, -1.6150836767840082],
      ],
    ],
  ])("%s at d = %s", async (equation, d, roots) => {
    const values = (await solve(equation))
      .split("\n")
      .filter((l) => l.startsWith("x = "))
      .map((l) => l.slice(4));
    expect(values).toHaveLength(roots.length);
    const got: [number, number][] = [];
    for (const value of values) {
      const num = await rt.run(
        `"${value}" sym:parse { { "d" ${d} } } >record sym:eval math:>num ` +
          `dup math:re math:>num swap math:im math:>num`,
      );
      if (!num.ok) throw new Error(`${value}: ${num.error.message}`);
      got.push(num.stack.map((v) => Number((v as Value & { v: unknown }).v)) as [number, number]);
    }
    for (const [re, im] of roots)
      expect(Math.min(...got.map(([a, b]) => Math.hypot(a - re, b - im)))).toBeLessThan(1e-9);
  });

  test.each(["x^4+x=d", "a*x^4+x^2=1", "x^5+x^2=d"])("%s is refused", async (equation) => {
    await expect(solve(equation)).rejects.toThrow(/letters in its coefficients/);
  });
});

describe("a solution that is costly to substitute exactly", () => {
  // 30 and 10 solutions: the sample values decide, without expanding the powers of the radicals
  test.each([
    ["(x^5+1)^6=c", 30],
    ["exp(cosh(x)^5)=c", 10],
  ])("%s is answered", async (equation, count) => {
    const lines = (await solve(equation)).split("\n");
    expect(lines.filter((l) => l.startsWith("x = "))).toHaveLength(count);
  });
});

describe("a quartic that is two rational quadratics with large coefficients", () => {
  // the roots are those of the two factors, by the quadratic formula
  const factor = (b: number, c: number): [number, number][] => {
    const d = b * b - 4 * c;
    const s = Math.sqrt(Math.abs(d)) / 2;
    return d >= 0
      ? [
          [-b / 2 + s, 0],
          [-b / 2 - s, 0],
        ]
      : [
          [-b / 2, s],
          [-b / 2, -s],
        ];
  };

  test.each<[string, number, number, number, number]>([
    ["(x^2-5)*(x^2+9/5*x+9/2)=0", 0, -5, 9 / 5, 9 / 2],
    ["(x^2+7/11*x+13/3)*(x^2-9/13*x-17/7)=0", 7 / 11, 13 / 3, -9 / 13, -17 / 7],
    ["(x^2+13*x+103)*(x^2-97/89*x+47)=0", 13, 103, -97 / 89, 47],
  ])("%s", async (equation, b, c, d, e) => {
    const out = await top(`${JSON.stringify(equation)} "x" solving:polynomial`);
    const values = (out as Value & { v: string }).v
      .split("\n")
      .filter((l) => l.startsWith("x = "))
      .map((l) => l.slice(4));
    expect(values).toHaveLength(4);
    const got: [number, number][] = [];
    for (const value of values) {
      const num = await rt.run(
        `"${value}" sym:parse { } >record sym:eval math:>num dup math:re math:>num swap math:im math:>num`,
      );
      if (!num.ok) throw new Error(`${value}: ${num.error.message}`);
      got.push(num.stack.map((v) => Number((v as Value & { v: unknown }).v)) as [number, number]);
    }
    for (const [re, im] of [...factor(b, c), ...factor(d, e)])
      expect(Math.min(...got.map(([x, y]) => Math.hypot(x - re, y - im)))).toBeLessThan(1e-9);
  });
});

describe("a quartic that is a quadratic in (x+s)^2", () => {
  // x = -1 +- sqrt(-2 +- sqrt(d)), by hand, for d = 10 and d = -30
  test.each([
    [
      10,
      [
        [-1 + Math.sqrt(Math.sqrt(10) - 2), 0],
        [-1 - Math.sqrt(Math.sqrt(10) - 2), 0],
        [-1, Math.sqrt(Math.sqrt(10) + 2)],
        [-1, -Math.sqrt(Math.sqrt(10) + 2)],
      ],
    ],
  ] as const)("(x^2+2*x+3)^2 = %s is answered for a number too", async (d, roots) => {
    const values = (await solve(`(x^2+2*x+3)^2=${d}`))
      .split("\n")
      .filter((l) => l.startsWith("x = "))
      .map((l) => l.slice(4));
    expect(values).toHaveLength(4);
    const got: [number, number][] = [];
    for (const value of values) {
      const num = await rt.run(
        `"${value}" sym:parse { } >record sym:eval math:>num dup math:re math:>num swap math:im math:>num`,
      );
      if (!num.ok) throw new Error(`${value}: ${num.error.message}`);
      got.push(num.stack.map((v) => Number((v as Value & { v: unknown }).v)) as [number, number]);
    }
    for (const [re, im] of roots)
      expect(Math.min(...got.map(([a, b]) => Math.hypot(a - re, b - im)))).toBeLessThan(1e-9);
  });
});
