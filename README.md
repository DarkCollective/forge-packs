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
