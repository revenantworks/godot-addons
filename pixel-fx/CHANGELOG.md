# Changelog

All notable changes to Pixel FX Starter. Versions follow semantic versioning.

## [Unreleased]

## [0.1.1] - 2026-12-03

A fix for `pixelate`, and a sharper demo. If you use `pixelate` on the screen, update.

### Fixed

- `pixelate` in screen mode drew thin wrong lines at the edges of its big pixels, most
  visible with a `pixel_size` that is not a power of two. Every big pixel is now one
  colour. No parameter changed. The render test now also checks a `pixel_size` of 12.

### Changed

- The demo has a new sprite: a 64x64 wizard in 16 colours, made for this demo with AI
  help, with three hand-picked palettes (ember, moss, frost). It replaces the 16x16 tile
  by Kenney. `demo/art/CREDITS.md` says how it was made.
- The demo layout: bigger sprites at a whole-number scale, a card and a clear title for
  each shader. The demo starts with `pixel_size` 4 and `block_size` 2, which suit the
  bigger sprite. The shaders' own defaults are the same.
- The screenshots are new, at 1920x1080.
- `CONTRIBUTING.md` says that the demo sprite was made with AI help. Contributed art still
  has to be CC0 or your own, with no AI-made images, sounds or fonts.
- `SECURITY.md` says in plain words that no reply or fix is guaranteed.

## [0.1.0] - 2026-10-31

First public release.

### Added

- Five `canvas_item` shaders in `addons/pixel_fx/shaders/`: `outline`, `hit_flash`,
  `palette_swap`, `dissolve` and `pixelate`. Each reads whole texels with `texelFetch`, so
  no shader blends half pixels, whatever filter the node uses.
- Demo scene `demo/demo.tscn`: each shader on one sprite, a slider or toggle per setting,
  an animate mode, and keys (Space, P, A).
- Tests: 30 tests in 3 files. 9 run headless; 21 render on a GPU and check exact pixels.
- Tools: `make_palette.gd` builds a palette texture from a sprite;
  `capture_screenshots.gd` takes store screenshots from the real demo scene;
  `check.sh` and `check.ps1` run every check.
- Apache-2.0 `LICENSE` and a `NOTICE` file, at the root and inside `addons/pixel_fx/`.
- Demo sprite: the wizard from Tiny Dungeon by Kenney (CC0), credited in `demo/art/CREDITS.md`.
- Repository: security policy, support, code of conduct, contributing and accessibility
  guides, issue and pull request templates, CODEOWNERS and Dependabot for Actions.
- CI on every push to `main`: the full test suite on Godot 4.7.2 (hash-checked download),
  a PII scan of every file and commit identity, and CodeQL on the workflows.
- Three screenshots of the real demo scene in `screenshots/`.
- A PII pre-commit hook (`.githooks/`), armed with `git config core.hooksPath .githooks`.
