# forge-packs

The optional, off-by-default, first-party packs of [Forge](https://github.com/DarkCollective/forge),
the browser toolkit whose ops are written in FL. A pack is a bundle of vocabularies (and, for some,
kinds, viewers and primitives) that the user switches on; what a pack is, how it is described and what
it may do are in `docs/PACKS.md` of the Forge repository (sections 1, 2 and 3.1).

Licensed under the Apache License 2.0 (see LICENSE.txt and NOTICE).

## Packs

| id                | what it adds                                                                                                                                                                                                            | status |
| ----------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------ |
| `legacy-text`     | uuencode, xxencode and yEnc 1.3: encode and decode (FL only; no kinds, no primitives)                                                                                                                                   | stable |
| `identifiers`     | check digits and identifier encodings: `luhn`, `verhoeff`, `damm`, `isbn`, `ean`, `iban`, `iso7064`, `vin`, `bip39`, `bubblebabble`, `proquint` (FL only, no kinds, no primitives)                                      | stable |
| `national-crypto` | national cryptography: `gost28147`, `gost-mac`, `gost3410` (GOST) and `sm2`, `sm4` (SM); FL over a few private TypeScript primitives, and `@noble/curves`                                                               | stable |
| `binfmt`          | binary formats: `elf`, `pe` and `macho` (info reports in the layouts of readelf, objdump -x and llvm-objdump), `ar` (GNU and BSD) and `cpio` (newc, crc, odc, binary) list, extract and create, `bson` (Extended JSON v2), `thrift` (Binary and Compact, no IDL) and `ion` (Amazon Ion binary) decoding to JSON; FL only, no kinds, no primitives | stable |
| `machines`        | historical cipher machines: `enigma`, `typex`, `sigaba`, `lorenz`, `hagelin` (M-209, C-38) and `fialka` (M-125), and the `bombe` and `colossus` counting machines; classical systems: `myszkowski`, `double-columnar`, `route`, `scytale`, `grille`, `checkerboard`, `chaocipher`, `solitaire`, `homophonic`, `running-key`, `book-cipher`, `tap-code`, `keyboard-shift`, `multitap`; FL over two private TypeScript primitives (`bombe`, `sigaba`) and an internal `machutil` vocabulary | stable |
| `stego`           | steganography: `zerowidth` (zero-width characters and variation selectors, compatible with 330k's tool), `snow` (SNOW plain-mode trailing whitespace) and `bitplane` (bit-plane extract and embed on raw buffers, zsteg-style options); FL only, no kinds, no primitives | stable |
| `unicode-data`    | a code-point inspector with the names, general categories and scripts of Unicode 16.0.0: `codepoint:inspect` (a table), `codepoint:name` and `codepoint:lookup`, and `codepoint:names` and `codepoint:from-names` for a whole text, one line per character; confusable and mixed-script detection after UTS #39: `confusable:skeleton`, `confusable:confusable?`, `confusable:detect` and `confusable:mixed-script`; the data are generated from the Unicode Character Database and `confusables.txt` (FL, no kinds, one private primitive: the character loop of `skeleton`) | stable |
| `cryptanalysis`   | ciphers and generators broken from ciphertext or a known plaintext: `keylength`, `crib`, `lfsr`, `reedsolomon`, `bch`, `crcsearch`, `basen` and `subsolve` (FL over two private TypeScript primitives, `crcsearch` and `subsolve`, and a quadgram table)                 | stable |
| `statistics`      | a topic pack over `math`: descriptive statistics, counts in bins (`histogram`), `sums` of squares and products, quantiles (Hyndman and Fan type 7), covariance, correlation and least-squares regression, exact over fractions; `curve-fit` and `curve-predict` (linear, logarithmic, exponential and power curves, in decimals); the normal, Student t, chi-square, F, binomial and Poisson distributions and confidence intervals (decimals need `math.mode` = `approx`); exact `factorial`, `combinations` and `permutations`, and `gamma`; FL only, no kinds, no primitives | stable   |
| `numtheory`       | a topic pack over `math`: primality (proven below 3.3e24) and next and previous prime, factorisation, divisor functions, the Chinese remainder theorem and linear Diophantine equations, multiplicative order, primitive roots, Jacobi symbol and square roots modulo a prime, continued fractions, convergents, best rational approximation and Pell's equation; FL only, no kinds, no primitives | stable   |
| `calculus`        | topic pack (FL only): `calculus:derivative`, `limit`, `taylor`, `summation`, `antiderivative`, `definite-integral` and `numeric-integral` (adaptive G7/K15), both also to infinity, `differential-equation` (a formula) and `numeric-differential-equation` (a table, with a method for stiff equations), the rule library `calculus:lib` (sections `d` and `int`) and the words `deriv`, `integrate` and others on expressions | stable   |
| `linalg`          | a topic pack over `math`, `symbolic` and `solving`: `linalg:rank`, `row-reduce`, `null-space`, `eigenvalues`, `eigenvectors`, `lu`, `qr`, `lq`, `schur`, `singular-values`, `matrix-norm`, `condition-number`, `least-squares`, `fourier`, `coordinates` (cylindrical and spherical) and `random-matrix` (from a seed), exact over fractions and complex numbers (eigenvalues with radicals where needed), decimals by a shifted QR method for decimal cells or with `math.mode` = `approx`; at most 64 rows, 12 for eigenvalues and `schur`, 32 for `qr` and `lq`, 16 by 256 for singular values and least squares (FL only, no kinds, no primitives) | stable |
| `solving`         | equation solving (a topic pack over `math` and `symbolic`): `solving:isolate` (one letter, all branches, with conditions), `solving:quadratic` and `solving:polynomial` (exact roots with multiplicities), `solving:roots` (all complex roots, Durand-Kerner) and `solving:root` (one real root in a bracket), `solving:linear` (small systems) and `solving:from-roots` (a polynomial from its roots); every solution is checked by substitution (FL only, no kinds, no primitives) | stable   |
| `fields` | a topic pack over `math`: arithmetic in GF(p) and in small GF(p^n) (including the AES field), polynomials over GF(p) (division, gcd, irreducibility, roots) and elliptic curves over GF(p), for study only (not constant time); FL only, no kinds, no primitives | stable   |
| `constants`       | a topic pack over `math` and `qty`: physical constants as a unit library (`constants:lib`: the constants of `qty`, further CODATA 2022 values, IAU 2015 nominal solar and planetary values, the WGS 84 defining parameters) with `constants:describe`, `value`, `group` and `search`; FL only, no kinds, no primitives | stable   |
| `eqlib`           | a topic pack over `math`, `qty`, `symbolic`, `solving` and `constants`: 417 named equations in 21 topics (mechanics, beams and stress, fluids and gas flow, heat, circuits, magnetism, semiconductors, optics, waves, modern physics, chemistry, geometry) with their variables, units, conditions and source (`eqlib:list`, `search`, `show`), solved for a variable (`eqlib:solve`) or evaluated with units (`eqlib:evaluate`, by a search where there is no formula), and 30 ready sets of linked equations solved together (`eqlib:sets`, `eqlib:solve-set`); `engineering` has the friction factor of a pipe, the compressibility of a gas, the share of black-body radiation in a band and the carrier density of silicon; `eqform` is the engine of these and of the console's solver form; FL only, no kinds, no primitives | stable   |
| `finance` | a topic pack over `math` and `symbolic`: present and future value, payments, periods and rates, effective and nominal rates, net present value, internal rates of return (several are all listed), amortisation schedules, simple interest, percentage change and break-even, exact over fractions (results with no exact form need `math.mode` = `approx`), with the relations as a rule library (`finance:lib`); one FL file that also loads as an untrusted user unit; a calculation aid, not financial advice; FL only, no kinds, no primitives | stable   |

## Layout

```
packs/<id>/
  manifest.json        the pack's manifest (PACKS.md section 2)
  package.json         @forge/pack-<id>, as the demo pack's
  tsconfig.json, tsconfig.build.json, vitest.config.ts
  src/worker.ts        the worker entry (the vocabulary sources, and kinds if any)
  src/page.ts          the page entry (viewers and parameter helpers, if any)
  test/pack.test.ts    the manifest, the real loader, the baker and the vectors
  vocab/<name>.fth     the vocabularies, in FL
  vocab/<name>.test.json   the test vectors of each vocabulary
```

A pack here is laid out exactly as a pack in the `packs/` folder of Forge, and works when copied there
unchanged. The model is `packs/demo` in the Forge repository.

## Topic packs

A **topic pack** adds a subject (calculus, statistics, finance) on top of the kernel packs of
Forge (`math`, `qty`, `symbolic`), in FL only. A pack is a topic pack when its `requires.packs`
reaches a kernel pack. Forge's build then refuses it (`topic-profile`, PACKS.md section 2.4) if it
has any of these: a file in `src/prims/`, `kinds` (or a parameter helper), a page entry,
`capabilities.effects` or `capabilities.csp`, `externalCode`, or a required pack that is neither a
kernel pack nor a topic pack. A topic that needs one of them is not a topic pack (MATH.md, MD5).
Each topic pack has a vocabulary named after it, vectors, at least one guide and a budget.

`templates/topic-pack/` is the starting point. It is outside `packs/`, so no build discovers it.

1. Copy it to `packs/<id>` and replace `topic-template` with `<id>` in every file and file name.
2. Set `requires.packs`. For a kernel pack other than `math`, add it (with what it requires) to
   `devDependencies` in `package.json`. `test/pack.test.ts` needs no edit: it calls the shared topic pack test of Forge, which
   reads the manifest.
3. Replace the example op, its vectors and the guide (PACKS.md section 3.7; UI.md section 8.4 for
   the files of a guide and the rules on its prose). Every number of two or more digits in the prose
   must appear in what the stage shows.
4. Set the budget from the measured build (PACKS.md section 3.5) and keep the channel `internal`
   until the owner ships the pack. Guide pages are generated only for `stable` packs.

## How Forge uses this repository

Forge pins one commit of this repository. Before `npm ci`, its build copies each `packs/<id>` folder
into the `packs/<id>` folder of the Forge checkout, where the folder is a workspace like any other:
`npm run packs:gen` writes the registries and fragments, `npm run build` builds it, and the Forge
checks (`lint`, `typecheck`, `test`) cover it. This repository holds no copy of Forge and no
lock file; the dependencies of a pack are those of Forge's workspace (`@forge/lang`, `@forge/ops`,
and so on), plus whatever the pack's `package.json` lists.

## Developing a pack

1. Check out Forge and, in it, copy the pack into place:

   ```
   cp -r ../forge-packs/packs/legacy-text packs/legacy-text
   npm install
   ```

2. Run the Forge checks, which now include the pack:

   ```
   npm run lint && npm run typecheck && npm test && npm run build
   npm run packs:gen
   npx vitest run --project pack-legacy-text   # the pack's own tests and vectors
   ```

3. Edit the files here (not the copy) and copy them over again, or work in the copy and copy the
   changes back before committing. Do not commit `node_modules` or `dist`.

The pack's test (`test/pack.test.ts`) loads the pack through the real pack loader and the real baker
core, bakes its ops, and runs every vector of `vocab/*.test.json`: it expects the Forge checkout
around it (`../../packages/ops` is the core), which is why a pack is tested in Forge and not here.

See CLAUDE.md for the rules for contributors.
