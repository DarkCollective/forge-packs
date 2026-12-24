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
 * The range conditions of an inverse: `solving:isolate` answers f(x) = w exactly when f(f^-1(w)) = w in Forge, where f
 * is an inverse function, sqrt, ln or an n-th root. The expected column is derived by hand from the branch cut table of
 * the math pack (packs/math/README.md): an exact operand's zero part counts as +0, so
 * asin(cosh b) = pi/2 + ib and acos(cosh b) = -ib for b > 0, atan(i coth b) = pi/2 + ib, asinh(i cosh a) = a + i pi/2
 * for a >= 0, atanh(coth a) = a - i pi/2 for a > 0 and acosh(-cosh a) = a + i pi. Each row is also checked against
 * Forge's own value of f at the exact x.
 */
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { createPackLoader } from "@forge/packs";
import type { PackManifest, WorkerPackEntry } from "@forge/packs";
import { assembleRuntime } from "@forge/ops";
import { createNodeProvider } from "@forge/ops/node";
import { extText } from "@forge/lang";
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

/** Whether the pipeline op answers the equation (true) or says that there is no solution (false). */
async function solves(equation: string, options: Record<string, string> = {}): Promise<boolean> {
  const v = await top(`${JSON.stringify(equation)} "x" solving:isolate`, options);
  const text = (v as Value & { v: string }).v;
  if (text.startsWith("x = ")) return true;
  if (text.startsWith("no solution")) return false;
  throw new Error(`${equation}: ${text}`);
}

/** A number or complex number as its two parts. */
function parts(v: Value): [number, number] {
  if (v.tag !== "ext") return [Number((v as Value & { v: unknown }).v), 0];
  const t = extText(v.kind, v.v);
  if (!t.endsWith("i")) return [Number(t), 0];
  const body = t.slice(0, -1);
  // The sign that starts the imaginary part: the last one that is not the sign of an exponent.
  let at = body.length - 1;
  while (at > 0 && !("+-".includes(body[at] as string) && body[at - 1] !== "e")) at -= 1;
  const tail = body.slice(at);
  const im = tail === "" || tail === "+" ? 1 : tail === "-" ? -1 : Number(tail.replace("+-", "-"));
  return [Number(body.slice(0, at)), im];
}

const num = (src: string): string =>
  `${JSON.stringify(src)} sym:parse { } >record sym:eval math:>num`;

/** Whether the value the FL source leaves is w. */
async function isValue(src: string, w: readonly [number, number]): Promise<boolean> {
  const [re, im] = parts(await top(src));
  return Math.hypot(re - w[0], im - w[1]) < 1e-9 * Math.max(1, Math.hypot(...w));
}

const P = Math.PI;
const H = Math.PI / 2;
const C = Math.cosh(1);
const K = Math.cosh(1) / Math.sinh(1);
const atanAt = (y: number): string => `0.0 ${y} cplx:make atan`;

/** f, w as text, w as parts, whether w is in the range, and the FL source of f at the exact x = f^-1(w). */
type Row = [string, string, [number, number], boolean, string?];

const EDGES: Row[] = [
  ["asin", "pi/2+i", [H, 1], true, num("asin(cosh(1))")],
  ["asin", "pi/2-i", [H, -1], false, num("asin(cosh(1))")],
  ["asin", "-pi/2+i", [-H, 1], true, num("asin(-cosh(1))")],
  ["asin", "-pi/2-i", [-H, -1], false, num("asin(-cosh(1))")],
  ["asin", "pi/2", [H, 0], true, num("asin(1)")],
  ["asin", "-pi/2", [-H, 0], true, num("asin(-1)")],
  ["acos", "i", [0, 1], false, num("acos(cosh(1))")],
  ["acos", "-i", [0, -1], true, num("acos(cosh(1))")],
  ["acos", "pi+i", [P, 1], false, num("acos(-cosh(1))")],
  ["acos", "pi-i", [P, -1], true, num("acos(-cosh(1))")],
  ["acos", "0", [0, 0], true, num("acos(1)")],
  ["acos", "pi", [P, 0], true, num("acos(-1)")],
  ["atan", "pi/2+i", [H, 1], true, atanAt(K)],
  ["atan", "pi/2-i", [H, -1], true, atanAt(-K)],
  ["atan", "-pi/2+i", [-H, 1], false, atanAt(K)],
  ["atan", "-pi/2-i", [-H, -1], false, atanAt(-K)],
  ["atan", "pi/2", [H, 0], false],
  ["atan", "-pi/2", [-H, 0], false],
  ["asinh", "1+pi/2*i", [1, H], true, num("asinh(i*cosh(1))")],
  ["asinh", "-1+pi/2*i", [-1, H], false, num("asinh(i*cosh(1))")],
  ["asinh", "1-pi/2*i", [1, -H], false, num("asinh(-i*cosh(1))")],
  ["asinh", "-1-pi/2*i", [-1, -H], true, num("asinh(-i*cosh(1))")],
  ["asinh", "pi/2*i", [0, H], true, num("asinh(i)")],
  ["asinh", "-pi/2*i", [0, -H], true, num("asinh(-i)")],
  ["atanh", "1+pi/2*i", [1, H], false, num("atanh(cosh(1)/sinh(1))")],
  ["atanh", "1-pi/2*i", [1, -H], true, num("atanh(cosh(1)/sinh(1))")],
  ["atanh", "-1+pi/2*i", [-1, H], true, num("atanh(-cosh(1)/sinh(1))")],
  ["atanh", "-1-pi/2*i", [-1, -H], false, num("atanh(-cosh(1)/sinh(1))")],
  ["atanh", "pi/2*i", [0, H], false],
  ["atanh", "-pi/2*i", [0, -H], false],
  ["acosh", "1+pi*i", [1, P], true, num("acosh(-cosh(1))")],
  ["acosh", "1-pi*i", [1, -P], false, num("acosh(-cosh(1))")],
  ["acosh", "-1+pi*i", [-1, P], false, num("acosh(-cosh(1))")],
  ["acosh", "-1-pi*i", [-1, -P], false, num("acosh(-cosh(1))")],
  ["acosh", "pi/2*i", [0, H], true, num("acosh(cos(pi/2))")],
  ["acosh", "-pi/2*i", [0, -H], false, num("acosh(cos(pi/2))")],
  ["acosh", "pi*i", [0, P], true, num("acosh(-1)")],
  ["acosh", "-pi*i", [0, -P], false, num("acosh(-1)")],
  ["acosh", "pi/3*i", [0, P / 3], true, num("acosh(1/2)")],
  ["acosh", "2*pi/3*i", [0, (2 * P) / 3], true, num("acosh(-1/2)")],
  ["acosh", "0", [0, 0], true, num("acosh(1)")],
  ["acosh", "1", [1, 0], true, num("acosh(cosh(1))")],
  ["acosh", "-1", [-1, 0], false, num("acosh(cosh(1))")],
  ["sqrt", "i", [0, 1], true, num("sqrt(-1)")],
  ["sqrt", "-i", [0, -1], false, num("sqrt(-1)")],
  ["sqrt", "0", [0, 0], true, num("sqrt(0)")],
  ["sqrt", "1", [1, 0], true, num("sqrt(1)")],
  ["sqrt", "-1", [-1, 0], false, num("sqrt(1)")],
  ["ln", "pi*i", [0, P], true, num("ln(-1)")],
  ["ln", "-pi*i", [0, -P], false, num("ln(-1)")],
  ["ln", "1+pi*i", [1, P], true, num("ln(-exp(1))")],
  ["ln", "1-pi*i", [1, -P], false, num("ln(-exp(1))")],
  ["ln", "0", [0, 0], true, num("ln(1)")],
];

/** The n-th roots: the edges and corners of the sector (-pi/n, pi/n]. */
const ROOTS: [number, string, [number, number], boolean, number][] = [
  [3, "1/2+1/2*i*sqrt(3)", [0.5, Math.sqrt(3) / 2], true, -1],
  [3, "1/2-1/2*i*sqrt(3)", [0.5, -Math.sqrt(3) / 2], false, -1],
  [4, "1-i", [1, -1], false, -4],
  [3, "0", [0, 0], true, 0],
  [3, "1", [1, 0], true, 1],
  [3, "-1", [-1, 0], false, -1],
];

describe("range conditions at the edges and corners", () => {
  test.each(EDGES)("%s(x) = %s", async (f, w, at, inside, src) => {
    expect(await solves(`${f}(x)=${w}`)).toBe(inside);
    if (src !== undefined) expect(await isValue(src, at)).toBe(inside);
  });

  test.each(ROOTS)("x^(1/%s) = %s", async (n, w, at, inside, x) => {
    expect(await solves(`x^(1/${n})=${w}`)).toBe(inside);
    expect(await isValue(`cplx"${x}+0i" 1 ${n} rat:ratio fpow`, at)).toBe(inside);
  });

  test("x^(1/4) = 1+i is on the edge of the sector: not refused by the condition", async () => {
    // x = -4: the check by substitution then fails, as sym:eval has no value for (-4)^(1/4); not "no solution".
    await expect(solves("x^(1/4)=1+i")).rejects.toThrow("could not be checked");
    expect(await isValue('cplx"-4+0i" 1 4 rat:ratio fpow', [1, 1])).toBe(true);
  });

  test.each([
    ["sqrt(x)=-1/10^13", false],
    ["sqrt(x)=1/10^13", true],
    ["sqrt(x)=-1/10^13+i", false],
    ["sqrt(x)=1/10^13-i", true],
    ["asin(x)=pi/2-i/10^13", false],
    ["asin(x)=pi/2+i/10^13", true],
    ["asin(x)=-pi/2-i/10^13", false],
    ["acos(x)=i/10^13", false],
    ["ln(x)=(pi+1/10^9)*i", false],
    ["ln(x)=(pi-1/10^9)*i", true],
    ["acosh(x)=(pi+1/10^9)*i", false],
    ["acosh(x)=-1/10^9+i", false],
    ["acosh(x)=1/10^9-i", true],
  ])("near an edge: %s", async (equation, inside) => {
    expect(await solves(equation)).toBe(inside);
  });

  test("in degrees a real angle has the range in degrees and a complex one in radians", async () => {
    const deg = { "math.angle": "deg" };
    expect(await solves("asin(x)=90", deg)).toBe(true);
    expect(await solves("acos(x)=180", deg)).toBe(true);
    expect(await solves("atan(x)=90", deg)).toBe(false);
    expect(await solves("atan(x)=89", deg)).toBe(true);
    expect(await solves("asin(x)=1+i", deg)).toBe(true);
    expect(await solves("asin(x)=2+i", deg)).toBe(false);
    expect(await solves("asin(x)=90+i", deg)).toBe(false);
  });
});

/** mulberry32: a seeded generator of integers in [lo, hi]. */
function rng(seed: number): (lo: number, hi: number) => number {
  let s = seed >>> 0;
  return (lo, hi) => {
    s = (s + 0x6d2b79f5) >>> 0;
    let t = Math.imul(s ^ (s >>> 15), s | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return lo + Math.floor((((t ^ (t >>> 14)) >>> 0) / 4294967296) * (hi - lo + 1));
  };
}

/** f, its inverse, and the range away from its edges. */
const RANGES: [string, string, (a: number, b: number) => boolean][] = [
  ["asin", "sin", (a) => Math.abs(a) < H],
  ["acos", "cos", (a) => a > 0 && a < P],
  ["atan", "tan", (a) => Math.abs(a) < H],
  ["asinh", "sinh", (_, b) => Math.abs(b) < H],
  ["acosh", "cosh", (a, b) => a > 0 && Math.abs(b) < P],
  ["atanh", "tanh", (_, b) => Math.abs(b) < H],
  ["ln", "exp", (_, b) => Math.abs(b) < P],
];

describe("range conditions at seeded points", () => {
  test.each(RANGES)("%s: inside and outside", async (f, inverse, inRange) => {
    const r = rng(7101 + f.length);
    const seen = new Set<boolean>();
    for (let i = 0; i < 24; i += 1) {
      const [p, q] = [r(1, 399) * (r(0, 1) * 2 - 1), r(1, 399) * (r(0, 1) * 2 - 1)];
      const w = `${p}/100${q < 0 ? "-" : "+"}${Math.abs(q)}/100*i`;
      const inside = inRange(p / 100, q / 100);
      seen.add(inside);
      expect([w, await solves(`${f}(x)=${w}`)]).toEqual([w, inside]);
      expect([w, await isValue(num(`${f}(${inverse}(${w}))`), [p / 100, q / 100])]).toEqual([
        w,
        inside,
      ]);
    }
    expect(seen.size).toBe(2);
  });

  test("sqrt and the cube root: inside and outside", async () => {
    const r = rng(7102);
    for (let i = 0; i < 24; i += 1) {
      const [a, b] = [r(1, 99) * (r(0, 1) * 2 - 1), r(1, 99) * (r(0, 1) * 2 - 1)];
      const w = `${a}${b < 0 ? "-" : "+"}${Math.abs(b)}*i`;
      expect([w, await solves(`sqrt(x)=${w}`)]).toEqual([w, a > 0]);
      expect([w, await solves(`x^(1/3)=${w}`)]).toEqual([w, Math.abs(Math.atan2(b, a)) < P / 3]);
    }
  });
});
