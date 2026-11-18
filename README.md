# Storage Delight for Horizon

A native Horizon port of **Storage Delight** (`axperty/storagedelight`, MIT) for
Minecraft 26.3: barrel-like storage furniture.

Slice 1 is the **oak family** — fourteen blocks, each a barrel-shaped 27-slot
container whose slots every face reaches, opened with the vanilla three-row chest
menu, drawn on the plain 176×166 chest screen, with the barrel's `open` state
driven by its viewer count:

- `oak_drawer`, `oak_drawer_with_door`, `oak_drawer_with_books`, `small_oak_drawers`,
  `oak_bookshelf_with_door`;
- `glass_oak_cabinet`, `oak_cabinet_with_glass_doors`, `oak_single_door_cabinet`;
- six `oak_cabinet_with_<material>_countertop` blocks (polished deepslate, polished
  andesite, polished tuff, polished blackstone, polished diorite, stone bricks).

The blockstates, models, item definitions, textures, recipes, advancements, loot
tables and language names are the upstream mod's own MIT assets, rewritten for
26.3; the block entity types, container, screen and `open` state are a
clean-room Rust rewrite.

**Format: the SDK package (Horizon mod API 0.2).** One flat `storagedelight.hmod`
holds `horizon-mod.toml`, `Cargo.toml`, `src/lib.rs` (the one
`impl mod_api::Hooks`), `src/support.rs` (game glue), `src/runtime.rs` (the pure
model, 6 unit tests, byte-identical to the retired `.hnmod` port), and the content
in `assets/` + `data/`. See
[notes.md § "Migration to the SDK format"](notes.md#migration-to-the-sdk-format)
for the file map, the helper→hook table and the traps.

Not ported yet: the other eleven wood families, the per-block GUI texture and
title, the per-block open/close sound, the `OPEN_BARREL` statistic and the piglin
anger on opening. See [notes.md](notes.md) for the upstream analysis, the gaps
and the evidence.

## Build and test

No staging step and no mixin plan: the crate is compiled in place against the
SDK the build fetches into `.horizon/sdk/` (gitignored).

```sh
CARGO_INCREMENTAL=0 cargo test                        # runtime + glue tests
CARGO_INCREMENTAL=0 cargo clippy --all-targets -- -D warnings
cargo fmt --check                                     # not --all: that checks the SDK
rm -f Cargo.lock                                      # a packed lock changes the artifact
CARGO_INCREMENTAL=0 cargo horizon-mod build           # -> target/horizon-mod/storagedelight.hmod
cp target/horizon-mod/storagedelight.hmod ./storagedelight.hmod
cargo horizon-mod check storagedelight.hmod           # the registry's own check
cargo horizon-mod fits storagedelight.hmod --build nightly
sha256sum storagedelight.hmod
```

In the campaign tree every compile runs through a build slot, e.g.

```sh
BUILD_LOCAL=1 ports/tools/build-slot.sh run --job storagedelight-sdk --port ports/storagedelight \
    --step test -- bash -c 'cd ports/storagedelight && CARGO_INCREMENTAL=0 cargo test --offline'
```

`tools/gen_content.py` regenerates `assets/` and `data/` from an upstream checkout
(analysis aid; the carried files are in the tree).

`tools/e2e.sh` is the in-game scenario. A native `.hmod` needs a game the launcher
built with this package (`horizon-launcher native-build ports/storagedelight
--instance <i> --trust-native-code`) and `horizon-ctl` at the same pin:

```sh
GAME=<launcher-built horizon-client> CTL=<horizon-ctl> tools/e2e.sh
```

The pinned revisions are `[native]` in `horizon-mod.toml` (SDK `0b14f8a`, mixins
`e59da90`, game 26.3). Minecraft 26.3 assets come only from the campaign's
prepared root (`/home/adlf/Desktop/horizon/.local/horizon-client/26.3`).
