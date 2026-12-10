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
 * The two digest S-boxes that `gost28147` uses as the named sets `test` and `cryptopro`. They mirror `SBOXES` of
 * `prims/gost.ts` of the core ops package (the GOST R 34.11-94 hash, which stays in core and is not exported), in the
 * same layout: RFC 4357 section 11.2, 64 bytes, four per index i = 0..15, byte 4i+p holding the nibbles K(2p+1)[i]
 * (high) and K(2p+2)[i] (low). This file is not in `prims/` because every file there is loaded as a vocabulary's
 * primitive module.
 */
export const SBOXES: Readonly<Record<string, string>> = {
  // id-GostR3411-94-TestParamSet; the same table as RFC 5831 section 7.1.
  test:
    "4e5764d1ab8dcbbf941a7a4d2cd11010d6a057358d38f2f70f49d15aea2f8d9462ee4309b3f4a6a218c698e3c17ce57e" +
    "706b0966f7023c8b5595bf2839b32ecc",
  // id-GostR3411-94-CryptoProParamSet.
  cryptopro:
    "a57477d14ffa66e354c7424a60ecb41982909d751d4fc90b3b122f547908a0afd13e1a38c7b181c6e656058703" +
    "25ebfe9c6df86d2eabde20ba893c92f8d353bc",
};
