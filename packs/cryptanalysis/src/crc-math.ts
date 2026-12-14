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
 * Private helpers of the crcsearch primitive (src/prims/crcsearch.ts): the forward CRC of the Rocksoft/Williams model
 * (a private copy of the bit loop of the core crc primitive, bitwise and over BigInt so that one routine serves every
 * width from 1 to 64), and arithmetic on polynomials over GF(2), written as BigInt with bit i the coefficient of x^i.
 * This file is not in `prims/` because every file there is loaded as a vocabulary's primitive module.
 */

/** The bits of v (w of them) in the opposite order. */
export function reflect(v: bigint, w: number): bigint {
  let r = 0n;
  for (let i = 0; i < w; i++) r = (r << 1n) | ((v >> BigInt(i)) & 1n);
  return r;
}

const REFLECT8 = Uint8Array.from({ length: 256 }, (_, i) => Number(reflect(BigInt(i), 8)));

/** The CRC of data in the Rocksoft model (the register as an integer), width 1 to 64. */
export function crcOf(
  data: Uint8Array,
  w: number,
  poly: bigint,
  init: bigint,
  refin: boolean,
  refout: boolean,
  xorout: bigint,
): bigint {
  const mask = (1n << BigInt(w)) - 1n;
  const top = BigInt(w - 1);
  let reg = init;
  for (const byte of data) {
    const b = refin ? (REFLECT8[byte] as number) : byte;
    for (let k = 7; k >= 0; k--) {
      const bit = BigInt((b >> k) & 1);
      const feed = ((reg >> top) & 1n) ^ bit;
      reg = (reg << 1n) & mask;
      if (feed === 1n) reg ^= poly;
    }
  }
  if (refout) reg = reflect(reg, w);
  return reg ^ xorout;
}

/** Number of bits of a (0 for 0); the degree of a polynomial is this minus 1. */
export function bitLen(a: bigint): number {
  return a === 0n ? 0 : a.toString(2).length;
}

/** a mod p, for p of degree dp. */
export function pmod(a: bigint, p: bigint, dp: number): bigint {
  let r = a;
  for (let i = bitLen(r) - 1; i >= dp; i--) {
    if ((r >> BigInt(i)) & 1n) r ^= p << BigInt(i - dp);
  }
  return r;
}

/** The quotient of a by p (the remainder is dropped). */
export function pdiv(a: bigint, p: bigint): bigint {
  const dp = bitLen(p) - 1;
  let r = a;
  let q = 0n;
  for (let i = bitLen(r) - 1; i >= dp; i--) {
    if ((r >> BigInt(i)) & 1n) {
      r ^= p << BigInt(i - dp);
      q |= 1n << BigInt(i - dp);
    }
  }
  return q;
}

/** The carry-less product a * b. */
export function pmul(a: bigint, b: bigint): bigint {
  let r = 0n;
  let x = a;
  for (let y = b; y > 0n; y >>= 1n) {
    if (y & 1n) r ^= x;
    x <<= 1n;
  }
  return r;
}

export function pmulmod(a: bigint, b: bigint, p: bigint, dp: number): bigint {
  return pmod(pmul(a, b), p, dp);
}

export function pgcd(a: bigint, b: bigint): bigint {
  let x = a;
  let y = b;
  while (y !== 0n) {
    const dy = bitLen(y) - 1;
    x = pmod(x, y, dy);
    [x, y] = [y, x];
  }
  return x;
}

/** The inverse of a modulo p, or undefined when a and p are not coprime. */
export function pinv(a: bigint, p: bigint, dp: number): bigint | undefined {
  let r0 = p;
  let r1 = pmod(a, p, dp);
  let t0 = 0n;
  let t1 = 1n;
  while (r1 !== 0n) {
    const d1 = bitLen(r1) - 1;
    // r0 = q * r1 + r; t = t0 - q * t1
    let r = r0;
    let q = 0n;
    for (let i = bitLen(r) - 1; i >= d1; i--) {
      if ((r >> BigInt(i)) & 1n) {
        r ^= r1 << BigInt(i - d1);
        q |= 1n << BigInt(i - d1);
      }
    }
    const t = t0 ^ pmul(q, t1);
    r0 = r1;
    r1 = r;
    t0 = t1;
    t1 = t;
  }
  return r0 === 1n ? pmod(t0, p, dp) : undefined;
}
