# Working on forge-packs with Claude Code

This repository holds the optional first-party packs of Forge. It has no build of its own: a pack is
developed and tested in a Forge checkout (see README.md).

## Rules for everyone

- Commits and PRs carry no AI/tool attribution trailers (no Co-Authored-By).
- Do not push, publish, or change GitHub settings without the owner's go-ahead.
- Every new source file (`.ts`, `.mjs`, `.fth`) starts with the Apache-2.0 licence header
  ("Copyright 2026 Darkcollective, LLC"), in the form the Forge files use (the block comment in
  TypeScript, the one-line `\ ` comment in `.fth`).
- A pack in `packs/<id>` is laid out exactly like a pack in the `packs/` folder of Forge
  (docs/PACKS.md section 3.1 of the Forge repository), and must work when copied there unchanged.
- A pack obeys docs/PACKS.md section 1.2 and the pack rules of Forge's `eslint.config.js`: no
  network, no `eval`, no browser storage, no markup building.
- Do not edit the frozen `packages/*` of Forge from here; a pack depends only on their public
  exports.
- The web app runs under a strict CSP: see docs/UI.md section 4 of the Forge repository.
- FL source (`.fth`, `.fl`) follows the FL style guide, `docs/FL-STYLE.md` in the forge-plugin
  repository (checked out next to the Forge one: `../forge-plugin/docs/FL-STYLE.md`). New and edited
  FL code should already be in that style. Prefer `cond`/`case` to nested `if` chains in new code.
- Every op has test vectors (`vocab/<name>.test.json`) with their source (`ref`): a standard, an
  RFC, a real tool, or a hand computation. Include the empty input, round trips and malformed input.
